using System;
using System.Windows.Forms;
using BeefForms.Backends;
using SDL2;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class TabControlTests
{
	private static void VerifySelection(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(320, 220);
		let tabs = new TabControl();
		tabs.Size = .(300, 200);
		let first = new TabPage("First");
		let second = new TabPage("Second");
		let editor = new TextBox();
		editor.Size = .(100, 24);
		first.Controls.Add(editor);
		let next = new Button();
		next.Size = .(80, 24);
		second.Controls.Add(next);
		tabs.TabPages.Add(first);
		tabs.TabPages.Add(second);
		form.Controls.Add(tabs);
		let events = scope String();
		tabs.Deselecting.Add(new (sender, args) => events.Append('d'));
		tabs.Deselected.Add(new (sender, args) => events.Append('D'));
		tabs.Selecting.Add(new (sender, args) => events.Append('s'));
		tabs.Selected.Add(new (sender, args) => events.Append('S'));
		tabs.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
		Test.Assert(tabs.SelectedIndex == -1 && !first.Visible && !second.Visible);
		tabs.SelectedIndex = 1;
		Test.Assert(events.IsEmpty);
		form.Show();
		if (let sdl = Application.Backend as SDLBackend)
			SDLTestInput.Activate(sdl);
		Test.Assert(tabs.SelectedTab == second && !first.Visible && second.Visible && events.IsEmpty);
		Test.Assert(!editor.IsHandleCreated && next.IsHandleCreated);
		tabs.SelectedIndex = 0;
		Test.Assert(events == "dDsSI" && first.Visible && !second.Visible);
		Test.Assert(editor.IsHandleCreated && editor.Focus());
		tabs.SelectedIndex = 1;
		Test.Assert(next.Focused && !editor.Focused);
		let bounds = tabs.DisplayRectangle;
		Test.Assert(second.Location == .(bounds.X, bounds.Y) && second.Size == .(bounds.Width, bounds.Height));
		tabs.Selecting.Add(new (sender, args) => args.Cancel = true);
		events.Clear();
		tabs.SelectedIndex = 0;
		Test.Assert(tabs.SelectedIndex == 1 && events == "dDs" && second.Visible);
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLSelectionMatchesReferenceProbe()
	{
		VerifySelection(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeSelectionMatchesReferenceProbe()
	{
		VerifySelection(.Win32);
	}
#endif

	[Test]
	public static void SDLHeaderInputAndPageOwnership()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(320, 220);
		let tabs = new TabControl();
		tabs.Size = .(300, 200);
		let first = new TabPage("First");
		let second = new TabPage("Second");
		tabs.TabPages.AddRange(scope TabPage[](first, second));
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		let header = tabs.GetTabRect(1);
		SDL.Event input = .();
		input.type = .MouseButtonDown;
		input.button.button = 1;
		input.button.x = header.X + 8;
		input.button.y = header.Y + 8;
		SDLTestInput.SetWindow(ref input, form);
		backend.[Friend]ProcessEvent(ref input);
		Test.Assert(tabs.SelectedTab == second);
		let key = scope KeyEventArgs(.Control | .Shift | .Tab);
		Test.Assert(TabControl.ProcessTabKey(second, key) && tabs.SelectedTab == first);
		tabs.TabPages.Remove(first);
		Test.Assert(first.Parent == null && !first.IsDisposed && tabs.SelectedTab == second);
		delete first;
		second.Text = "Changed";
		Test.Assert(tabs.TabCount == 1 && tabs.Controls.Count == 1);
		second.Dispose();
		Test.Assert(tabs.TabCount == 0 && tabs.SelectedIndex == -1);
		delete second;
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void SelectionCallbacksCanRemovePagesAndDisposeTheOwner()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		let tabs = new TabControl();
		let first = new TabPage("First");
		tabs.TabPages.Add(first);
		let removed = new TabPage("Removed");
		tabs.TabPages.Add(removed);
		form.Controls.Add(tabs);
		form.Show();
		tabs.Selecting.Add(new (sender, args) => tabs.TabPages.Remove(removed));
		tabs.SelectedIndex = 1;
		Test.Assert(tabs.TabCount == 1 && tabs.SelectedIndex == 0 && tabs.SelectedTab.Visible);
		tabs.SelectedIndexChanged.Add(new (sender, args) => form.Dispose());
		tabs.TabPages.Clear();
		Test.Assert(form.IsDisposed && tabs.IsDisposed && tabs.TabCount == 0);
		delete first;
		delete removed;
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeNestedHeadersSynchronizeMouseSelectionAndCancellation()
	{
		Application.UseBackend(.Win32);
		let form = scope Form();
		form.ClientSize = .(320, 240);
		let panel = new Panel();
		panel.Size = .(300, 220);
		let tabs = new TabControl();
		tabs.TabPages.Add("First");
		tabs.TabPages.Add("Second");
		panel.Controls.Add(tabs);
		form.Controls.Add(panel);
		form.Show();
		let rect = tabs.GetTabRect(1);
		let point = (rect.X + 8) | ((rect.Y + 8) << 16);
		Win32.SendMessage(tabs.Handle, Win32.WM_LBUTTONDOWN, (uint*)(void*)1, (int*)(void*)(int)point);
		Win32.SendMessage(tabs.Handle, Win32.WM_LBUTTONUP, null, (int*)(void*)(int)point);
		Test.Assert(tabs.SelectedIndex == 1 && tabs.TabPages[1].Visible && !tabs.TabPages[0].Visible);
		tabs.Selecting.Add(new (sender, args) => args.Cancel = true);
		let first = tabs.GetTabRect(0);
		let firstPoint = (first.X + 8) | ((first.Y + 8) << 16);
		Win32.SendMessage(tabs.Handle, Win32.WM_LBUTTONDOWN, (uint*)(void*)1, (int*)(void*)(int)firstPoint);
		Win32.SendMessage(tabs.Handle, Win32.WM_LBUTTONUP, null, (int*)(void*)(int)firstPoint);
		Test.Assert(tabs.SelectedIndex == 1 && (int)(void*)Win32.SendMessage(tabs.Handle, Win32.TCM_GETCURSEL, null, null) == 1);
		form.Close();
		Application.Backend.Run(form);
	}
#endif

	[Test]
	public static void SDLTabCaptionsRenderAndReleaseUncreatedPages()
	{
		Application.UseBackend(.SDL2OpenGL, render: true);
		let form = scope Form();
		form.ClientSize = .(220, 150);
		let tabs = new TabControl();
		tabs.Size = .(200, 130);
		tabs.TabPages.Add("First");
		let hidden = new TabPage("Long hidden caption");
		tabs.TabPages.Add(hidden);
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		backend.[Friend]RenderIfNeeded();
		SDLTestInput.AssertNoGLError(form);
		Test.Assert(!hidden.IsHandleCreated);
		let renderer = backend.GetSession(form).[Friend]mTextRenderer;
		Test.Assert(renderer.[Friend]mText.ContainsKey(hidden));
		tabs.TabPages.Remove(hidden);
		Test.Assert(!renderer.[Friend]mText.ContainsKey(hidden));
		delete hidden;
		backend.[Friend]RenderIfNeeded();
		SDLTestInput.AssertNoGLError(form);
		form.Close();
		backend.Run(form);
	}
}
