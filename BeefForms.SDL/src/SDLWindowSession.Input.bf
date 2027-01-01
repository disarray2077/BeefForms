using System;
using System.Collections;
using System.Drawing;
using System.Windows.Forms;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

extension SDLWindowSession
{
	private Control HitTest(Control control, int x, int y)
	{
		if (control.IsDisposingOrDisposed || !control.IsHandleCreated || !control.IsEffectivelyEnabled || !control.IsEffectivelyVisible ||
			x < 0 || y < 0 || x >= control.Size.width || y >= control.Size.height)
			return null;
		int32 border = (control is Form) ? 0 : control.BorderWidth;
		if (x < border || y < border || x >= border + control.ViewportSize.width || y >= border + control.ViewportSize.height)
			return control;
		for (int i = control.Controls.Count - 1; i >= 0; i--)
		{
			let child = control.Controls[i];
			if (let found = HitTest(child, x - border - child.Location.x + control.ContentOffset.x, y - border - child.Location.y + control.ContentOffset.y))
				return found;
		}
		return control;
	}

	public bool IsFocused(Control control)
		=> mActive && mFocused == control;

	private void PrepareEditorFocus()
	{
		if (let editor = (mFocused as ITextEditorHost)?.Editor)
		{
			editor.RestartCaretBlink(SDL.GetTicks64());
			editor.RequestCaretReveal();
		}
	}

	public bool HasCapture(Control control)
		=> mCaptured == control;

	public void SetCapture(Control control, bool capture)
	{
		if (!capture && mCaptured != control)
			return;
		let previous = mCaptured;
		mCaptured = capture ? control : null;
		mAutomaticCapture = false;
		SDL.CaptureMouse(capture ? .True : .False);
		if (previous != null && previous != mCaptured && previous == mPressed)
			EndPress();
	}

	public bool FocusControl(Control control)
	{
		if (!control.CanSelect)
			return false;
		Focus(control);
		return true;
	}

	internal void ReleaseCapture()
	{
		if (mCaptured != null)
			SetCapture(mCaptured, false);
	}

	internal void Deactivate()
	{
		SetActive(false);
	}

	private void Focus(Control control)
	{
#if BF_PLATFORM_WASM
		if (mExtractedEditor != null && mExtractedEditor != control)
			CancelExtractedEditor();
#endif
		if (mFocused == control)
			return;

		let snapshot = mWindowGeneration;
		mFocusGeneration.Advance();
		let transition = mFocusGeneration;
		let previous = mFocused;
		let popup = OpenPopup;

		// Clear first so callbacks cannot recursively notify the same control of focus loss.
		mFocused = null;
		if (!DismissPopup(popup, transition))
			return;
		if (mActive)
			previous?.NotifyFocus(false);
		if (!mWindowGeneration.IsCurrent(snapshot) || !mFocusGeneration.IsCurrent(transition))
			return;

		if (control != null && (!IsCurrentControl(control, snapshot) || !control.CanSelect))
			return;
		mFocused = control;
		RequestRedraw();
		UpdateTextInput();
		if (mActive)
		{
			PrepareEditorFocus();
			mFocused?.NotifyFocus(true);
		}
	}

	private void EndPress(bool performDefault = false)
	{
		let pressed = mPressed;
		if (pressed == null)
			return;
		mPressed = null;
		RequestRedraw();
		if (mAutomaticCapture && mCaptured == pressed)
			SetCapture(pressed, false);
		pressed.OnPressEnded_SDL(mPointerPosition, performDefault);
	}

	private void SetActive(bool active)
	{
		if (!active)
		{
			if (!DismissPopup(OpenPopup))
				return;
			mSuppressTextInput = false;
			EndPress();
			if (mCaptured != null)
				SetCapture(mCaptured, false);
		}
		if (mActive == active)
			return;
		mActive = active;
		RequestRedraw();
		UpdateTextInput();
		if (active)
			PrepareEditorFocus();
		mFocused?.NotifyFocus(active);
	}

	private void UpdateTextInput()
	{
		if (mActive && mFocused is ITextEditorHost)
		{
			SDL.StartTextInput();
			let point = mFocused.LocalToRootPoint(.(0, 0));
			let size = (mFocused as ComboBox)?.EditSize ?? mFocused.Size;
			SDL.Rect input = .(point.x, point.y, size.width, size.height);
			SDL.SetTextInputRect(&input);
		}
		else if (SDL.GetKeyboardFocus() == mWindow || SDL.GetKeyboardFocus() == null)
			SDL.StopTextInput();
	}

	internal void Hover(Control control)
	{
		let previous = mHovered;
		if (previous == control)
			return;
		mHovered = control;
		RequestRedraw();
		Control.UpdateMouseOver(previous, control);
	}

	private void UpdateHover()
	{
		if (!mPointerInside || mForm == null)
		{
			Hover(null);
			return;
		}

		var target = HitTestPopup(mPointerPosition);
		if (target == null)
		{
			target = HitTest(mForm, mPointerPosition.x, mPointerPosition.y);
		}

		Hover(target);
	}

	private void UpdateHover(int32 x, int32 y)
	{
		mPointerPosition = .(x, y);
		mPointerInside = true;
		UpdateHover();
	}

	private void AdvanceFocus(bool backward)
	{
		if (let next = Control.NextTabControl(mForm, mFocused, backward))
			Focus(next);
	}

	private static MouseButtons MouseButton(uint8 button)
	{
		switch (button)
		{
		case 1:
			return .Left;
		case 2:
			return .Middle;
		case 3:
			return .Right;
		case 4:
			return .XButton1;
		case 5:
			return .XButton2;
		default:
			return .None;
		}
	}

	internal void ProcessEvent(ref SDL.Event input)
	{
#if BF_PLATFORM_WASM
		if (mExtractedEditor != null && input.type != .WindowEvent && input.type != .Quit)
			return;
#endif
		let snapshot = mWindowGeneration;
		if (!IsCurrentWindow(snapshot))
			return;
		switch (input.type)
		{
		case .Quit:
			mForm.Close();
		case .WindowEvent:
			switch (input.window.windowEvent)
			{
			case .Close:
				mForm.Close();
			case .Exposed:
				if (!mHandledExposureTimestamp.HasValue || (int32)(input.window.timestamp &- mHandledExposureTimestamp.Value) > 0)
					InvalidateTree(mForm);
			case .SizeChanged:
				UpdateFormSize();
			case .Shown, .Hidden, .Minimized, .Restored, .DISPLAY_CHANGED:
				RequestRedraw();
			case .Moved:
				mForm.NotifyMove(GetFormLocation());
			case .Focus_lost:
				SetActive(false);
			case .FocusGained:
				SetActive(true);
			case .Enter:
				SDL.GetMouseState(var x, var y);
				UpdateHover(x, y);
			case .Leave:
				mPointerInside = false;
				Hover(null);
			default:
			}
		case .MouseMotion:
			UpdateHover(input.motion.x, input.motion.y);
			if (!IsCurrentWindow(snapshot))
				break;
			let target = mCaptured ?? mHovered;
			if (target != null)
			{
				let handleSnapshot = target.HandleGeneration;
				let point = target.RootToLocalPoint(.(input.motion.x, input.motion.y));
				let args = scope MouseEventArgs(.None, 0, point.x, point.y);
				target.DispatchInput(.MouseMove, args);
				if (args.Handled || !IsCurrentControl(target, snapshot, handleSnapshot))
					break;
				target.OnMouseMove_SDL(args, mPointerPosition);
				if (args.Handled || !IsCurrentControl(target, snapshot, handleSnapshot))
					break;

				if (let editor = (mPressed as ITextEditorHost)?.Editor)
				{
					let position = mPressed.RootToLocalPoint(.(input.motion.x, input.motion.y));
					editor.SetCaret(mBackend.TextService.HitText(editor, position.x, position.y), true);
				}
			}
		case .MouseButtonDown:
			UpdateHover(input.button.x, input.button.y);
			if (!IsCurrentWindow(snapshot))
				break;
			let popup = OpenPopup;
			if (popup != null && popup != mHovered)
			{
				if (!DismissPopup(popup))
					break;
				UpdateHover();
				if (!IsCurrentWindow(snapshot))
					break;
			}
			let target = mCaptured ?? mHovered;
			if (target == null)
				break;

			let handleSnapshot = target.HandleGeneration;
			let point = target.RootToLocalPoint(.(input.button.x, input.button.y));

			let args = scope MouseEventArgs(MouseButton(input.button.button), input.button.clicks, point.x, point.y);
			if (args.Button == .Left && target != mForm && target.CanSelect && HitTestPopup(mPointerPosition) != target)
			{
				Focus(target);
				if (!IsCurrentInputTarget(target, snapshot, handleSnapshot))
					break;
			}

			target.OnBeforeMouseDown_SDL(args);
			if (!IsCurrentInputTarget(target, snapshot, handleSnapshot))
				break;

			target.DispatchInput(.MouseDown, args);
			if (!IsCurrentInputTarget(target, snapshot, handleSnapshot))
				break;
			if (args.Clicks >= 2 && !args.Handled)
			{
				target.DispatchInput(.MouseDoubleClick, args);
				if (!IsCurrentInputTarget(target, snapshot, handleSnapshot))
					break;
			}

			if (args.Button == .Left && !args.Handled)
			{
				EndPress();
				mPressed = target;
				RequestRedraw();
				if (mCaptured == null)
				{
					mBackend.SetCapture(target, true);
					mAutomaticCapture = true;
				}

				target.OnMouseDown_SDL(args, mPointerPosition);
				if (args.Handled || !IsCurrentInputTarget(target, snapshot, handleSnapshot))
					break;
				if (let editor = (target as ITextEditorHost)?.Editor)
				{
					if (args.Clicks >= 2)
						editor.SelectAll();
					else
						editor.SetCaret(mBackend.TextService.HitText(editor, point.x, point.y), (SDL.GetModState() & .SHIFT) != 0);
				}
			}
		case .MouseButtonUp:
			UpdateHover(input.button.x, input.button.y);
			if (!IsCurrentWindow(snapshot))
				break;
			let button = MouseButton(input.button.button);
			let target = mCaptured ?? mHovered;
			if (target == null)
			{
				if (button == .Left)
					EndPress();
				break;
			}
			let handleSnapshot = target.HandleGeneration;
			let point = target.RootToLocalPoint(.(input.button.x, input.button.y));
			let args = scope MouseEventArgs(button, input.button.clicks, point.x, point.y);
			target.DispatchInput(.MouseUp, args);
			if (button == .Left && IsCurrentWindow(snapshot))
				EndPress(!args.Handled && target == mPressed && mHovered == target && target.IsCurrentHandle(handleSnapshot));
		case .MouseWheel:
			int32 x, y;
			if (mWheelHasPosition)
			{
				x = input.wheel.mouseX;
				y = input.wheel.mouseY;
			}
			else
				SDL.GetMouseState(out x, out y);
			UpdateHover(x, y);
			if (!IsCurrentWindow(snapshot))
				break;
			let target = mHovered;
			if (target != null)
			{
				let point = target.RootToLocalPoint(.(x, y));
				let direction = input.wheel.direction == 1 ? -120 : 120;
				let args = scope MouseEventArgs(.None, 0, point.x, point.y, (int32)(input.wheel.y * direction), (int32)(input.wheel.x * direction));
				target.OnMouseWheel_SDL(args);
			}
		case .TextInput:
			if (!mActive || mSuppressTextInput)
				break;
			let target = mFocused ?? mForm;
			let handleSnapshot = target.HandleGeneration;
			if (!target.IsEffectivelyEnabled || !target.IsEffectivelyVisible)
				break;
			let text = scope String((char8*)&input.text.text);
			let accepted = scope String();
			target.FilterTextInput(text, accepted);
			if (!IsCurrentInputTarget(target, snapshot, handleSnapshot))
				break;
			if (accepted.IsEmpty)
				break;

			target.OnTextInput_SDL(accepted);
		case .KeyDown:
			if (!mActive)
				break;
			let focused = mFocused;
			let target = focused ?? mForm;
			let handleSnapshot = target.HandleGeneration;
			if (!target.IsEffectivelyEnabled || !target.IsEffectivelyVisible)
				break;
			let args = scope KeyEventArgs(TranslateKey(input.key));
			if (TabControl.ProcessTabKey(target, args))
			{
				mSuppressTextInput = true;
				break;
			}
			if (input.key.keysym.sym == .TAB)
			{
				AdvanceFocus((input.key.keysym.mod & .SHIFT) != 0);
				mSuppressTextInput = true;
				break;
			}
			target.DispatchInput(.KeyDown, args);
			if (!IsCurrentControl(target, snapshot, handleSnapshot))
				break;
			mSuppressTextInput = args.SuppressKeyPress;
			if (focused != null && !args.Handled && !args.SuppressKeyPress && focused.IsCurrentInputTarget(handleSnapshot))
				DefaultKeyDown(focused, args, input.key.isRepeat != 0);
		case .KeyUp:
			if (!mActive)
				break;
			let target = mFocused ?? mForm;
			let handleSnapshot = target.HandleGeneration;
			if (!target.IsEffectivelyEnabled || !target.IsEffectivelyVisible)
				break;
			let args = scope KeyEventArgs(TranslateKey(input.key));
			target.DispatchInput(.KeyUp, args);
			if (!IsCurrentControl(target, snapshot, handleSnapshot))
				break;
			mSuppressTextInput = false;
		default:
		}
	}

	private static Keys TranslateKey(SDL.KeyboardEvent key)
	{
		let code = key.keysym.sym;
		Keys result = .None;
		if (code >= .A && code <= .Z)
			result = (Keys)((int32)code - (int32)SDL.Keycode.A + (int32)Keys.A);
		else if (code >= .Num0 && code <= .Num9)
			result = (Keys)((int32)code);
		else if (code >= .F1 && code <= .F12)
			result = (Keys)((int32)code - (int32)SDL.Keycode.F1 + (int32)Keys.F1);
		else
		{
			switch (code)
			{
			case .BACKSPACE:
				result = .Back;
			case .TAB:
				result = .Tab;
			case .RETURN:
				result = .Enter;
			case .ESCAPE:
				result = .Escape;
			case .SPACE:
				result = .Space;
			case .DELETE:
				result = .Delete;
			case .INSERT:
				result = .Insert;
			case .HOME:
				result = .Home;
			case .END:
				result = .End;
			case .LEFT:
				result = .Left;
			case .RIGHT:
				result = .Right;
			case .UP:
				result = .Up;
			case .DOWN:
				result = .Down;
			case .PAGEUP:
				result = .PageUp;
			case .PAGEDOWN:
				result = .PageDown;
			default:
			}
		}
		if ((key.keysym.mod & .SHIFT) != 0)
			result |= .Shift;
		if ((key.keysym.mod & .CTRL) != 0)
			result |= .Control;
		if ((key.keysym.mod & .ALT) != 0)
			result |= .Alt;
		return result;
	}

	private void DefaultKeyDown(Control target, KeyEventArgs args, bool isRepeat)
	{
		let snapshot = mWindowGeneration;
		let handleSnapshot = target.HandleGeneration;

		target.OnKeyDown_SDL(args, isRepeat);
		if (args.Handled || !IsCurrentControl(target, snapshot, handleSnapshot))
			return;

		let editor = (target as ITextEditorHost)?.Editor;
		if (editor == null)
			return;

		if (args.Control)
		{
			HandleShortcut(editor, args);
			return;
		}

		switch (args.KeyCode)
		{
		case .Back, .Enter:
			let press = scope KeyPressEventArgs(args.KeyCode == .Back ? '\b' : '\r');
			target.DispatchInput(.KeyPress, press);
			if (!IsCurrentControl(target, snapshot, handleSnapshot) || press.Handled)
				return;
			if (press.KeyChar >= ' ')
				editor.ReplaceSelection(scope String()..Append(press.KeyChar));
			else if (args.KeyCode == .Back && press.KeyChar == '\b')
				editor.DeleteText(true);
			else if (args.KeyCode == .Enter && editor.Multiline && (press.KeyChar == '\r' || press.KeyChar == '\n'))
				editor.ReplaceSelection(editor.LineBreak);
		case .Delete:
			editor.DeleteText(false);
		default:
			HandleNavigation(editor, args);
		}
	}

	private static void HandleShortcut(TextEditor editor, KeyEventArgs args)
	{
		switch (args.KeyCode)
		{
		case .A:
			editor.SelectAll();
		case .Home:
			editor.SetCaret(0, args.Shift);
		case .End:
			editor.SetCaret(editor.Text.Length, args.Shift);
		case .C, .X:
			if (editor.SelectionByteLength == 0)
				return;
			let selection = scope String(editor.SelectedText);
			SDL.SetClipboardText(selection);
			if (args.KeyCode == .X)
				editor.ReplaceSelection("");
		case .V:
			let clipboard = SDL.GetClipboardText();
			if (clipboard == null)
				return;
			let text = scope String(clipboard);
			SDL.free(clipboard);
			if (!editor.Multiline)
			{
				text.Replace("\n", "");
				text.Replace("\r", "");
			}
			editor.ReplaceSelection(text);
		default:
		}
	}

	private void HandleNavigation(TextEditor editor, KeyEventArgs args)
	{
		switch (args.KeyCode)
		{
		case .Left, .Right:
			editor.MoveCaret(args.KeyCode == .Right, args.Shift);
		case .Home, .End:
			editor.MoveToLineBoundary(args.KeyCode == .End, args.Shift);
		case .Up, .Down:
			if (!editor.Multiline)
				return;
			let text = mBackend.TextService;
			let position = text.TextPosition(editor, editor.Caret);
			let delta = args.KeyCode == .Down ? 1 : -1;
			let inset = SDLTextService.EditorTextInset - editor.Owner.BorderWidth;
			editor.SetCaret(text.HitText(editor, position.x + inset - editor.ScrollX,
				position.y + delta * text.LineHeight(editor.Owner) + inset - editor.ScrollY), args.Shift);
		default:
		}
	}
}
