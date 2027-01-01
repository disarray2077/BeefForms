using System;
using System.Windows.Forms;
using BeefForms.Backends;
using SDL2;
using BeefGL;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class SDLBackendTests
{
	[Test]
	public static void BorderedPanelsOffsetMouseTargetsToTheirClientArea()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(300, 150);
		let panel = new Panel();
		panel.Location = .(10, 10);
		panel.Size = .(200, 100);
		panel.BorderStyle = .Fixed3D;
		let button = new Button();
		button.Size = .(100, 25);
		panel.Controls.Add(button);
		form.Controls.Add(panel);
		int clicks = 0;
		button.Click.Add(new [&] (sender, args) => { clicks++; });
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		PushClick(10, 10);
		backend.ProcessEvents();
		Test.Assert(clicks == 0);
		PushClick(12, 12);
		backend.ProcessEvents();
		Test.Assert(clicks == 1);
	}

	private class TestForm : Form
	{
		public int Clicks;
		public TextBox Input = new .();
		public ProgressBar Progress = new .();
		public Panel Group = new .();

		public this()
		{
			Text = "BeefForms SDL/OpenGL";
			ClientSize = .(400, 240);
			let button = new Button();
			button.Text = "Advance";
			button.Location = .(10, 10);
			button.Size = .(120, 30);
			button.Click.Add(new => Clicked);
			Controls.Add(button);
			Input.Location = .(10, 60);
			Input.Size = .(200, 26);
			Input.Anchor = .Top | .Left | .Right;
			Input.TabIndex = 1;
			Controls.Add(Input);
			Group.Location = .(220, 60);
			Group.Size = .(160, 60);
			Group.Anchor = .Top | .Right;
			Controls.Add(Group);
			let nested = new Button();
			nested.Text = "Nested";
			nested.Location = .(10, 10);
			nested.Size = .(110, 30);
			nested.TabIndex = 2;
			nested.Click.Add(new => Clicked);
			Group.Controls.Add(nested);
			let disabled = new Button();
			disabled.Location = .(10, 100);
			disabled.Size = .(120, 30);
			disabled.Enabled = false;
			disabled.Click.Add(new => Clicked);
			Controls.Add(disabled);
			Progress.Location = .(10, 160);
			Progress.Size = .(370, 24);
			Controls.Add(Progress);
		}

		private void Clicked(Object sender, EventArgs args)
		{
			Clicks++;
			Progress.Value += 25;
		}
	}

	private static void PushClick(int32 x, int32 y)
	{
		SDL.Event input = .();
		input.type = .MouseButtonDown;
		input.button.button = 1;
		input.button.x = x;
		input.button.y = y;
		SDLTestInput.PushEvent(ref input);
		input.type = .MouseButtonUp;
		SDLTestInput.PushEvent(ref input);
	}

	[Test]
	public static void SDLDoubleClickDoesNotCaptureDisabledEditor()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(240, 160);
		let editor = new TextBox();
		editor.Size = .(160, 30);
		editor.Text = "seed";
		form.Controls.Add(editor);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		editor.Focus();
		editor.Select(2, 0);
		editor.MouseDoubleClick.Add(new (sender, args) => editor.Enabled = false);

		SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, 10, clicks: 2);
		Test.Assert(!editor.Enabled && !editor.Capture && editor.SelectionStart == 2 && editor.SelectionLength == 0);
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void SDLKeyDownDoesNotRedirectDefaultToNewFocus()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		let first = new TextBox();
		form.Controls.Add(first);
		let second = new TextBox();
		second.Location = .(0, 40);
		second.Text = "seed";
		form.Controls.Add(second);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		first.Focus();
		first.Text = "original";
		first.SelectAll();
		second.SelectAll();
		bool disable = false;
		first.KeyDown.Add(new [&] (sender, args) =>
		{
			if (disable)
				first.Enabled = false;
			second.Focus();
		});

		SDLTestInput.Key(backend, form, .DELETE);
		Test.Assert(second.Focused && second.Text == "seed" && first.Text.IsEmpty);

		disable = true;
		first.Focus();
		first.Text = "preserved";
		first.SelectAll();
		SDLTestInput.Key(backend, form, .DELETE);
		Test.Assert(second.Focused && second.Text == "seed" && first.Text == "preserved");
		form.Close();
		backend.Run(form);
	}

	private static void DispatchKey(SDLBackend backend, Form form, SDL.Keycode key)
	{
		SDLTestInput.Key(backend, form, key);
		SDLTestInput.Key(backend, form, key, .KeyUp);
	}

	[Test]
	public static void SpaceClicksOnReleaseWhileFocusIsRetained()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		let first = new Button();
		let second = new Button();
		second.Location = .(0, 40);
		form.Controls.Add(first);
		form.Controls.Add(second);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		Test.Assert(first.Focus());
		let events = scope String();
		first.Click.Add(new (sender, args) => events.Append('C'));
		second.Click.Add(new (sender, args) => events.Append('S'));
		first.KeyUp.Add(new (sender, args) => events.Append('U'));
		SDLTestInput.Key(backend, form, .SPACE);
		SDLTestInput.Key(backend, form, .SPACE, isRepeat: true);
		Test.Assert(events.IsEmpty);
		SDLTestInput.Key(backend, form, .SPACE, .KeyUp);
		Test.Assert(events == "CU");

		SDLTestInput.Key(backend, form, .SPACE);
		Test.Assert(second.Focus());
		SDLTestInput.Key(backend, form, .SPACE, .KeyUp);
		Test.Assert(first.Focus());
		SDLTestInput.Key(backend, form, .SPACE, .KeyUp);
		Test.Assert(events == "CUU");
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void DesktopInputAndResize()
	{
		Application.UseBackend(.SDL2OpenGL);
		{
			let form = new TestForm();
			defer delete form;
			form.Show();
			let backend = (SDLBackend)Application.Backend;
			backend.FrameLimit = 2;
			SDLTestInput.Activate(backend);
			SDLTestInput.Click(backend, form, 20, 20);
			SDLTestInput.Click(backend, form, 240, 80);
			SDLTestInput.Click(backend, form, 20, 110);
			SDLTestInput.Click(backend, form, 20, 70);
			SDL.Event input = .();
			input.type = .TextInput;
			Internal.MemCpy(&input.text.text, "Beef".Ptr, 4);
			SDLTestInput.SetWindow(ref input, form);
			backend.[Friend]ProcessEvent(ref input);
			DispatchKey(backend, form, .LEFT);
			DispatchKey(backend, form, .BACKSPACE);
			DispatchKey(backend, form, .TAB);
			DispatchKey(backend, form, .SPACE);
			SDL.SetWindowSize((SDL.Window*)form.Handle, 500, 300);
			backend.ProcessEvents();
			form.Location = .(80, 90);
			backend.Run(form);
			Test.Assert(form.Input.Text == "Bef");
			Test.Assert(form.Clicks == 3 && form.Progress.Value == 75);
			Test.Assert(form.Input.Size.width == 300 && form.Group.Location.x == 320);
			SDL.GetWindowPosition((SDL.Window*)form.Handle, var actualX, var actualY);
			SDL.GetWindowBordersSize((SDL.Window*)form.Handle, var top, var left, var bottom, var right);
			Test.Assert(form.Location.x == actualX - left && form.Location.y == actualY - top);
		}
#if BF_PLATFORM_WINDOWS
		Application.UseBackend(.Win32);
#else
		Application.UseBackend(.SDL2OpenGL);
#endif
	}
}
