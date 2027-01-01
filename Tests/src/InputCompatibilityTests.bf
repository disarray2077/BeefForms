using System;
using System.Windows.Forms;
using BeefForms.Backends;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class InputCompatibilityTests
{
	private static void PressTab(Control focused)
	{
		if (let backend = Application.Backend as SDLBackend)
		{
			SDL.Event input = .();
			input.type = .KeyDown;
			input.key.keysym.sym = .TAB;
			SDLTestInput.PushEvent(ref input);
			backend.ProcessEvents();
		}
#if BF_PLATFORM_WINDOWS
		else
			Win32.SendMessage(focused.Handle, Win32.WM_KEYDOWN, (uint*)(void*)(uint)Keys.Tab, null);
#endif
	}

	private static void VerifyContainerTabOrder(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(300, 200);
		let group = new Panel();
		group.Size = .(150, 150);
		group.TabIndex = 0;
		let first = new Button();
		first.Size = .(80, 25);
		first.TabIndex = 10;
		let second = new Button();
		second.Size = first.Size;
		second.Location = .(0, 30);
		second.TabIndex = 10;
		group.Controls.Add(first);
		group.Controls.Add(second);
		let outside = new Button();
		outside.Size = first.Size;
		outside.Location = .(180, 0);
		outside.TabIndex = 1;
		form.Controls.Add(group);
		form.Controls.Add(outside);
		form.KeyPreview = true;
		int tabEvents = 0;
		form.KeyDown.Add(new [&] (sender, args) => { tabEvents++; args.Handled = true; });
		form.Show();
		defer { form.Close(); Application.Backend.Run(form); }
		if (let sdl = Application.Backend as SDLBackend) SDLTestInput.Activate(sdl);

		outside.Focus();
		PressTab(outside);
		Test.Assert(second.Focused);
		PressTab(second);
		Test.Assert(first.Focused);
		PressTab(first);
		Test.Assert(outside.Focused);
		first.BringToFront();
		PressTab(outside);
		Test.Assert(first.Focused);
		Test.Assert(Control.NextTabControl(form, first, true) == outside);
		group.Enabled = false;
		outside.Focus();
		PressTab(outside);
		Test.Assert(outside.Focused && tabEvents == 0);
	}

	[Test]
	public static void SDLTabOrderStaysWithinEachContainer() => VerifyContainerTabOrder(.SDL2OpenGL);
#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeTabOrderStaysWithinEachContainer() => VerifyContainerTabOrder(.Win32);
#endif

	public static void Click(Control control, int32 x = 10, int32 y = 10)
	{
		if (let backend = Application.Backend as SDLBackend)
		{
			SDL.Event input = .();
			input.type = .MouseButtonDown;
			input.button.button = 1;
			input.button.clicks = 1;
			input.button.x = (control is Form) ? x : control.Location.x + x;
			input.button.y = (control is Form) ? y : control.Location.y + y;
			SDLTestInput.PushEvent(ref input);
			input.type = .MouseButtonUp;
			SDLTestInput.PushEvent(ref input);
			backend.ProcessEvents();
		}
#if BF_PLATFORM_WINDOWS
		else
		{
			let point = (int*)(void*)(int)((y << 16) | x);
			Win32.SendMessage(control.Handle, Win32.WM_LBUTTONDOWN, (uint*)(void*)1, point);
			Win32.SendMessage(control.Handle, Win32.WM_LBUTTONUP, null, point);
		}
#endif
	}

	private static void VerifyMouseDownFocus(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(240, 320);
		let editor = new TextBox();
		form.Controls.Add(editor);
		let combo = new ComboBox();
		combo.DropDownStyle = .DropDownList;
		let button = new Button();
		let targets = scope Control[](button, new TextBox(), new CheckBox(), new RadioButton(),
			combo, new Control(), new Panel(), new Label());
		int32 y = 36;
		for (let target in targets)
		{
			target.Location = .(0, y);
			target.Size = .(140, 26);
			form.Controls.Add(target);
			y += 34;
		}
		form.Show();
		if (let sdl = Application.Backend as SDLBackend)
			SDLTestInput.Activate(sdl);

		let events = scope String();
		for (let target in targets)
		{
			Test.Assert(editor.Focus());
			events.Clear();
			target.GotFocus.Add(new (sender, args) => events.Append("GotFocus "));
			target.MouseDown.Add(new (sender, args) =>
			{
				Test.Assert(target.Focused == target.CanSelect);
				Test.Assert(editor.Focused == !target.CanSelect);
				events.Append("MouseDown");
				args.Handled = true;
			});
			Click(target);
			Test.Assert(events == (target.CanSelect ? "GotFocus MouseDown" : "MouseDown"));
		}

		events.Clear();
		button.GotFocus.Add(new (sender, args) => button.Enabled = false);
		Click(button);
		Test.Assert(events == "GotFocus ");
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLFocusPrecedesHandledMouseDown()
	{
		VerifyMouseDownFocus(.SDL2OpenGL);
	}

	[Test]
	public static void SDLRightAndMiddleMouseDownPreserveFocus()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(240, 120);
		let editor = new TextBox();
		form.Controls.Add(editor);
		let button = new Button();
		button.Location = .(0, 40);
		button.Size = .(120, 26);
		form.Controls.Add(button);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		Test.Assert(editor.Focus());

		MouseButtons buttons = .None;
		button.MouseDown.Add(new [&] (sender, args) =>
		{
			Test.Assert(editor.Focused && !button.Focused);
			buttons |= args.Button;
		});
		SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, 50, button: 3);
		SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, 50, button: 2);
		Test.Assert(buttons == (.Right | .Middle) && editor.Focused);
		form.Close();
		backend.Run(form);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeRightAndMiddleMouseDownPreserveFocus()
	{
		Application.UseBackend(.Win32);
		let form = scope Form();
		let editor = new TextBox();
		form.Controls.Add(editor);
		let button = new Button();
		button.Location = .(0, 40);
		form.Controls.Add(button);
		form.Show();
		Test.Assert(editor.Focus());

		let buttons = scope String();
		button.MouseDown.Add(new (sender, args) =>
		{
			Test.Assert(editor.Focused);
			if (args.Button == .Right)
				buttons.Append('R');
			else if (args.Button == .Middle)
				buttons.Append('M');
		});
		SendNativeMouseDown(button, Win32.WM_RBUTTONDOWN, 2);
		SendNativeMouseDown(button, Win32.WM_MBUTTONDOWN, 16);
		Test.Assert(buttons == "RM");
		Test.Assert(editor.Focused);
		form.Close();
		Application.Backend.Run(form);
	}

	private static void SendNativeMouseDown(Control target, uint32 message, uint buttonState)
	{
		Win32.SendMessage(target.Handle, message, (uint*)(void*)buttonState, (int*)(void*)0x000A000A);
	}

	[Test]
	public static void NativeFocusPrecedesHandledMouseDown()
	{
		VerifyMouseDownFocus(.Win32);
	}
#endif

	private static void VerifyBackgroundClickFocus(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(240, 160);
		let editor = new TextBox();
		editor.Size = .(100, 25);
		let button = new Button();
		button.Location = .(0, 40);
		button.Size = .(100, 25);
		form.Controls.Add(editor);
		form.Controls.Add(button);
		form.Show();
		defer { form.Close(); Application.Backend.Run(form); }
		if (let sdl = Application.Backend as SDLBackend) SDLTestInput.Activate(sdl);
		Click(editor);
		Test.Assert(editor.Focused);
		Click(form, 220, 140);
		Test.Assert(editor.Focused);
		Click(button);
		Test.Assert(button.Focused);
		Click(form, 220, 140);
		Test.Assert(button.Focused);
	}

	[Test]
	public static void SDLBackgroundClicksPreserveChildFocus() => VerifyBackgroundClickFocus(.SDL2OpenGL);
#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeBackgroundClicksPreserveChildFocus() => VerifyBackgroundClickFocus(.Win32);
#endif

	[Test]
	public static void FormKeyPreviewRunsBeforeTheTargetAndCanCancelIt()
	{
		let form = scope Form();
		let panel = new Panel();
		let editor = new TextBox();
		panel.Controls.Add(editor);
		form.Controls.Add(panel);
		let events = scope String();
		bool cancel = false;
		form.KeyDown.Add(new [&] (sender, args) => { events.Append('F'); args.SuppressKeyPress = cancel; });
		panel.KeyDown.Add(new [&] (sender, args) => events.Append('P'));
		editor.KeyDown.Add(new [&] (sender, args) => events.Append('C'));
		editor.DispatchInput(.KeyDown, scope KeyEventArgs(.A));
		Test.Assert(events == "C");
		events.Clear();
		form.KeyPreview = true;
		editor.DispatchInput(.KeyDown, scope KeyEventArgs(.A));
		Test.Assert(events == "FC");
		events.Clear();
		cancel = true;
		editor.DispatchInput(.KeyDown, scope KeyEventArgs(.A));
		Test.Assert(events == "F");
		form.KeyPress.Add(new (sender, args) => { args.KeyChar = 'b'; });
		let accepted = scope String();
		editor.FilterTextInput("a", accepted);
		Test.Assert(accepted == "b");
	}
}
