using System;
using System.Windows;
using System.Windows.Forms;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

extension SDLWindowSession
{
	private TextEditor PrepareExtractedEditor(Point point)
	{
		if (HitTestPopup(point) != null)
			return null;
		let target = HitTest(mForm, point.x, point.y);
		let host = target as ITextEditorHost;
		if (host == null)
			return null;

		let local = target.RootToLocalPoint(point);
		let size = (target as ComboBox)?.EditSize ?? target.Size;
		if (local.x >= size.width || local.y >= size.height)
			return null;

		// A list-only field can dismiss its popup even though it has no active editor.
		let handle = target.HandleGeneration;
		let popup = OpenPopup;
		if ((popup == target && !DismissPopup(popup)) || !target.IsCurrentHandle(handle))
			return null;

		return host.Editor;
	}

	internal void ApplyExtractedDraft(Control target, StringView original, StringView draft)
	{
		let editor = (target as ITextEditorHost)?.Editor;
		if (editor == null)
			return;

		let window = mWindowGeneration;
		let handle = target.HandleGeneration;
		if (!IsCurrentControl(target, window, handle) || editor.ReadOnly ||
			!target.IsEffectivelyEnabled || !target.IsEffectivelyVisible || editor.Text != original)
			return;

		let text = scope String();
		for (int i = 0; i < draft.Length; i++)
		{
			let character = draft[i];
			if (character == '\r' || character == '\n')
			{
				if (character == '\r' && i + 1 < draft.Length && draft[i + 1] == '\n')
					i++;
				if (editor.Multiline)
					text.Append(editor.LineBreak);
			}
			else
				text.Append(character);
		}
		if (original == text)
			return;

		int start = 0;
		while (start < original.Length && start < text.Length && original[start] == text[start])
			start++;
		start = TextEncodingHelper.CharacterBoundary(original, start);
		int oldEnd = original.Length, newEnd = text.Length;
		while (oldEnd > start && newEnd > start && original[oldEnd - 1] == text[newEnd - 1])
		{
			oldEnd--;
			newEnd--;
		}
		while (oldEnd < original.Length && ((uint8)original[oldEnd] & 0xC0) == 0x80)
		{
			oldEnd++;
			newEnd++;
		}

		let accepted = scope String();
		if (newEnd == start)
		{
			let press = scope KeyPressEventArgs('\b');
			target.DispatchInput(.KeyPress, press);
			if (press.Handled)
				return;
			if (press.KeyChar != '\b')
				accepted.Append(press.KeyChar);
		}
		else
		{
			target.FilterTextInput(.(text, start, newEnd - start), accepted);
			if (accepted.IsEmpty)
				return;
		}

		if (!IsCurrentControl(target, window, handle) || editor.ReadOnly ||
			!target.IsEffectivelyEnabled || !target.IsEffectivelyVisible || editor.Text != original)
			return;
		editor.ReplaceRange(start, oldEnd, accepted);
	}

#if BF_PLATFORM_WASM
	[CLink]
	private static extern void BeefForms_InstallTextEditor(void* context,
		function void(void*, float, float) open, function void(void*, char8*) done, function void(void*) cancel);
	[CLink]
	private static extern void BeefForms_UninstallTextEditor(void* context);
	[CLink]
	private static extern void BeefForms_OpenTextEditor(char8* text, int32 multiline, int32 start, int32 length);
	[CLink]
	private static extern void BeefForms_CloseTextEditor();

	private void InstallExtractedEditor()
	{
		BeefForms_InstallTextEditor(Internal.UnsafeCastToPtr(this), => OpenExtractedEditor, => FinishExtractedEditor, => DismissExtractedEditor);
	}

	private void UninstallExtractedEditor()
	{
		CancelExtractedEditor();
		BeefForms_UninstallTextEditor(Internal.UnsafeCastToPtr(this));
	}

	private void CancelExtractedEditor()
	{
		mExtractedEditor = null;
		mExtractedOriginal.Clear();
		BeefForms_CloseTextEditor();
	}

	private static void OpenExtractedEditor(void* context, float x, float y)
	{
		let session = (SDLWindowSession)Internal.UnsafeCastToObject(context);
		using (session.Retain())
		{
			let window = session.mWindowGeneration;
			if (!session.IsCurrentWindow(window))
				return;

			SDL.GetWindowSize(session.mWindow, var width, var height);
			let point = Point((int32)(x * width), (int32)(y * height));
			let editor = session.PrepareExtractedEditor(point);
			if (editor == null || editor.ReadOnly)
				return;

			let target = editor.Owner;
			let handle = target.HandleGeneration;
			session.Focus(target);
			if (!session.IsCurrentControl(target, window, handle) || editor.ReadOnly ||
				!target.IsEffectivelyVisible || !target.IsEffectivelyEnabled)
				return;

			session.ReleaseCapture();
			session.EndPress();
			session.mExtractedEditor = target;
			session.mExtractedHandle = handle;
			session.mExtractedOriginal.Set(editor.Text);
			BeefForms_OpenTextEditor(editor.Text.ToScopeCStr!(), editor.Multiline ? 1 : 0,
				(int32)editor.SelectionStart, (int32)editor.SelectionLength);
		}
	}

	private static void FinishExtractedEditor(void* context, char8* draft)
	{
		let session = (SDLWindowSession)Internal.UnsafeCastToObject(context);
		using (session.Retain())
		{
			let editor = session.mExtractedEditor;
			let handle = session.mExtractedHandle;
			let original = scope String(session.mExtractedOriginal);
			session.CancelExtractedEditor();
			if (editor != null && editor.IsCurrentHandle(handle))
				session.ApplyExtractedDraft(editor, original, .(draft));
		}
	}

	private static void DismissExtractedEditor(void* context)
	{
		let session = (SDLWindowSession)Internal.UnsafeCastToObject(context);
		using (session.Retain())
		{
			session.CancelExtractedEditor();
		}
	}
#endif
}
