using System;
using System.Drawing;
using System.Windows.Forms;
using BeefForms.Backends;
using SDL2;
using BeefGL;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class ComboBoxTests
{
	private class Item
	{
		public override void ToString(String output)
		{
			output.Append("Gamma");
		}
	}

	[Test]
	public static void ItemsSearchAndSelection()
	{
		let item = scope Item();
		let combo = scope ComboBox();
		Test.Assert(combo.TabStop && !combo.IsHandleCreated && combo.DropDownStyle == .DropDown);
		Test.Assert(combo.SelectedIndex == -1 && combo.SelectedItem == null && combo.Text.IsEmpty);

		Test.Assert(combo.Items.Add("Beta") == 0);
		combo.Items.AddRange(scope Object[]("Alpha", item, "Alpine"));
		Test.Assert(combo.FindString("AL") == 1 && combo.FindString("al", 1) == 3);
		Test.Assert(combo.FindString("al", 3) == 1 && combo.FindStringExact("al") == -1);
		Test.Assert(combo.FindStringExact("gamma") == 2);

		let events = scope String();
		combo.TextChanged.Add(new (sender, args) => events.Append('T'));
		combo.SelectedValueChanged.Add(new (sender, args) => events.Append('V'));
		combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
		combo.SelectionChangeCommitted.Add(new (sender, args) => events.Append('C'));
		combo.SelectedItem = item;
		combo.SelectedIndex = 2;
		Test.Assert(combo.Text == "Gamma" && combo.SelectedItem == item && events == "TVI");

		combo.Items.Insert(0, "First");
		combo.Items.Remove("Beta");
		Test.Assert(combo.SelectedIndex == 1 && combo.Text == "Gamma" && events == "TVI");

		combo.Sorted = true;
		Test.Assert(combo.SelectedIndex == -1 && combo.Text.IsEmpty);
		combo.SelectedItem = item;
		events.Clear();
		let delta = StringView("Delta");
		Test.Assert(combo.SelectedIndex == 3 && combo.Items.Add(delta) == 2);
		Test.Assert(combo.SelectedIndex == 3 && combo.Text == "Gamma");
		combo.Items[3] = "Ahead";
		Test.Assert(combo.Text == "Gamma" && combo.SelectedIndex == 3 && events.IsEmpty);
		combo.Items.RemoveAt(3);
		Test.Assert(combo.SelectedIndex == -1 && combo.Text.IsEmpty && events == "T");

		combo.Text = "ALPHA";
		Test.Assert(combo.SelectedIndex == 1 && combo.Text == "Alpha");
		combo.Text = "custom";
		combo.Items.Clear();
		Test.Assert(combo.Text == "custom" && combo.SelectedIndex == -1);

		events.Clear();
		combo.DropDownStyle = .DropDownList;
		Test.Assert(events.IsEmpty);
		combo.Text = "absent";
		Test.Assert(combo.Text == "custom" && !combo.IsHandleCreated);
	}

	[Test]
	public static void DeferredCollectionChanges()
	{
		for (let style in scope ComboBoxStyle[](.Simple, .DropDown, .DropDownList))
		{
			let combo = scope ComboBox();
			combo.DropDownStyle = style;
			combo.Items.AddRange(scope String[]("B", "C", "A"));
			combo.SelectedIndex = 1;
			let events = scope String();
			combo.TextChanged.Add(new (sender, args) => events.Append('T'));
			combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
			combo.Items.Insert(0, "Z");
			Test.Assert(combo.SelectedIndex == 1 && combo.Text == "C" && events.IsEmpty);
			combo.Items[1] = "New";
			Test.Assert(combo.SelectedIndex == 1 && combo.Text == "C" && events.IsEmpty);
			combo.Items.RemoveAt(1);
			Test.Assert(combo.SelectedIndex == -1 && combo.Text.IsEmpty && events == "T");
			combo.SelectedIndex = 1;
			events.Clear();
			combo.Items.Clear();
			Test.Assert(!combo.IsHandleCreated && combo.SelectedIndex == -1 && combo.Text == "C" && events.IsEmpty);
		}
	}

	private static void VerifyProgrammaticSelection(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		let combo = new ComboBox();
		form.Controls.Add(combo);
		combo.Items.AddRange(scope String[]("Alpha", "Beta", "Alpha"));
		combo.SelectedIndex = 0;
		let events = scope String();
		combo.TextChanged.Add(new (sender, args) => events.Append('T'));
		combo.SelectedValueChanged.Add(new (sender, args) => events.Append('V'));
		combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
		combo.SelectedIndex = 2;
		Test.Assert(combo.SelectionStart == 0 && combo.SelectionLength == 0 && events == "VI");
		combo.Items[2] = "New";
		Test.Assert(combo.Text == "Alpha" && events == "VI");
		form.Show();
		Test.Assert(combo.Text == "New");
		events.Clear();
		combo.Items[2] = "Alpha";
		Test.Assert(combo.Text == "Alpha" && events == "TVI");
		combo.SelectAll();
		events.Clear();
		combo.SelectedIndex = 0;
		Test.Assert(combo.SelectionStart == 0 && combo.SelectionLength == 0 && events == "TVI");
		events.Clear();
		combo.Text = "Beta";
		Test.Assert(combo.SelectedIndex == 1 && combo.Text == "Beta" && events == "TTVI");
		combo.DropDownStyle = .DropDownList;
		events.Clear();
		combo.Text = "missing";
		Test.Assert(combo.Text == "Beta" && events == "T");
		combo.Items.Insert(0, "Z");
		Test.Assert(combo.SelectedIndex == 2 && combo.Text == "Beta");
		combo.Items.Clear();
		Test.Assert(combo.SelectedIndex == -1 && combo.Text.IsEmpty && events == "T");
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLProgrammaticSelection()
	{
		VerifyProgrammaticSelection(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeProgrammaticSelection()
	{
		VerifyProgrammaticSelection(.Win32);
	}
#endif

	private static void VerifyStyleChange(ApplicationBackend backend, ComboBoxStyle initial, ComboBoxStyle next)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		let combo = new ComboBox();
		combo.Items.Add("One");
		combo.DropDownStyle = initial;
		let originalText = initial == .DropDownList ? "One" : "custom";
		combo.Text = originalText;
		form.Controls.Add(combo);
		form.Show();
		if (let sdl = Application.Backend as SDLBackend)
			SDLTestInput.Activate(sdl);
		combo.Focus();
		combo.DroppedDown = true;
		Test.Assert(combo.DroppedDown);

		let events = scope String();
		combo.TextChanged.Add(new (sender, args) => events.Append('T'));
		combo.DropDownClosed.Add(new (sender, args) =>
		{
			events.Append('C');
			Test.Assert(combo.DropDownStyle == next && !combo.DroppedDown);
			Test.Assert(combo.Text == originalText);
			combo.DropDownStyle = next;
			events.Append('R');
		});
		combo.DropDownStyleChanged.Add(new (sender, args) =>
		{
			events.Append('S');
			Test.Assert(combo.DropDownStyle == next);
			Test.Assert(combo.DroppedDown == (next == .Simple));
			Test.Assert(combo.Text == (next == .DropDownList ? "" : originalText));
		});
		combo.DropDownStyle = next;
		Test.Assert(events == "CRS");
		Test.Assert(combo.DroppedDown == (next == .Simple));
		form.Close();
		Application.Backend.Run(form);
	}

	private static void VerifyDeferredListText(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		let combo = new ComboBox();
		combo.Text = "custom";
		form.Controls.Add(combo);

		let events = scope String();
		combo.TextChanged.Add(new (sender, args) => events.Append('T'));
		combo.DropDownStyleChanged.Add(new (sender, args) => events.Append('S'));
		combo.DropDownStyle = .DropDownList;
		Test.Assert(!combo.IsHandleCreated && combo.Text == "custom" && events == "S");
		form.Show();
		Test.Assert(combo.IsHandleCreated && combo.Text.IsEmpty && events == "S");
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLStyleChangeMatchesWinForms()
	{
		VerifyStyleChange(.SDL2OpenGL, .DropDown, .Simple);
		VerifyStyleChange(.SDL2OpenGL, .DropDownList, .Simple);
		VerifyStyleChange(.SDL2OpenGL, .DropDown, .DropDownList);
		VerifyDeferredListText(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeStyleChangeMatchesWinForms()
	{
		VerifyStyleChange(.Win32, .DropDown, .Simple);
		VerifyStyleChange(.Win32, .DropDownList, .Simple);
		VerifyStyleChange(.Win32, .DropDown, .DropDownList);
		VerifyDeferredListText(.Win32);
	}
#endif

	[Test(ShouldFail = true)]
	public static void NegativeSelectionStartIsRejected()
	{
		let combo = scope ComboBox();
		combo.SelectionStart = -1;
	}

	[Test]
	public static void ReentrantChangesKeepTheLastChoice()
	{
		let combo = scope ComboBox();
		combo.Items.AddRange(scope String[]("First", "Second", "Third"));
		let events = scope String();
		combo.TextChanged.Add(new (sender, args) =>
		{
			if (combo.SelectedIndex == 0)
				combo.SelectedIndex = 1;
		});
		combo.SelectedIndexChanged.Add(new (sender, args) => events.Append(combo.Text));
		combo.SelectedIndex = 0;
		Test.Assert(events == "Second" && combo.SelectedIndex == 1);

		combo.SelectionChangeCommitted.Add(new (sender, args) => combo.Items.Clear());
		combo.CommitSelection(2);
		Test.Assert(combo.Items.IsEmpty && combo.SelectedIndex == -1 && events == "Second");
	}

	[Test]
	public static void SDLExtractedEditorRespectsFieldBoundsAndPopupOwnership()
	{
		WithSDLCombo(.(300, 180), scope (form, combo, backend) =>
		{
			combo.Location = .(10, 10);
			combo.Items.AddRange(scope String[]("One", "Two"));
			let textBox = new TextBox();
			textBox.Location = .(150, 10);
			textBox.Size = .(120, 24);
			form.Controls.Add(textBox);
			SDLTestInput.ShowAndActivate(backend, form);
			let session = backend.GetSession(form);

			combo.DroppedDown = true;
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(122, 19)) == null);
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(20, combo.ListBounds.Y + 4)) == null);
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(160, 19)) == textBox.Editor);
			Test.Assert(combo.DroppedDown);
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(20, 19)) == combo.Editor);
			Test.Assert(!combo.DroppedDown);

			combo.DropDownStyle = .DropDownList;
			combo.DroppedDown = true;
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(20, 19)) == null);
			Test.Assert(!combo.DroppedDown);

			combo.DropDownStyle = .DropDown;
			int styleChanges = 0;
			combo.DropDownStyleChanged.Add(new [&] (sender, args) => styleChanges++);
			combo.DropDownClosed.Add(new (sender, args) => combo.DropDownStyle = .Simple);
			combo.DroppedDown = true;
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(20, 19)) == null);
			Test.Assert(combo.DropDownStyle == .Simple);
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(20, combo.ListBounds.Y + 4)) == null);
			Test.Assert(session.[Friend]PrepareExtractedEditor(.(122, 19)) == combo.Editor);

			combo.DropDownStyle = .DropDown;
			combo.DroppedDown = true;
			styleChanges = 0;
			combo.DropDownStyle = .Simple;
			Test.Assert(styleChanges == 1 && combo.DroppedDown);
		});
	}

	[Test]
	public static void SDLExtractedEditorAndClosure()
	{
		WithSDLCombo(.(260, 160), scope (form, combo, backend) =>
		{
			combo.Items.AddRange(scope String[]("One", "Two"));
			SDLTestInput.ShowAndActivate(backend, form);

			combo.Text = "a😀z";
			combo.Select(1, 2);
			Test.Assert(combo.SelectedText == "😀");
			combo.SelectedText = "B";
			Test.Assert(combo.Text == "aBz" && combo.SelectionStart == 2 && combo.SelectionLength == 0);

			backend.GetSession(form).ApplyExtractedDraft(combo, "aBz", "aXz");
			Test.Assert(combo.Text == "aXz");
			combo.DropDownStyle = .DropDownList;
			backend.GetSession(form).ApplyExtractedDraft(combo, "", "One");
			Test.Assert(combo.SelectedIndex == -1);

			combo.DroppedDown = true;
			combo.SelectionChangeCommitted.Add(new (sender, args) => form.Close());
			SDLTestInput.Click(backend, form, 8, combo.ListBounds.Y + 4);
			Test.Assert(!form.IsHandleCreated && !combo.DroppedDown);
		});
	}

	private static void WithSDLCombo<F>(Size? clientSize, F test, bool render = false) where F : delegate void(Form, ComboBox, SDLBackend)
	{
		Application.UseBackend(.SDL2OpenGL, render: render);
		let form = scope Form();
		if (clientSize.HasValue)
			form.ClientSize = clientSize.Value;
		let combo = new ComboBox();
		form.Controls.Add(combo);
		let backend = (SDLBackend)Application.Backend;
		test(form, combo, backend);
		if (form.IsHandleCreated)
			form.Close();
		backend.Run(form);
	}

	private static void VerifyListSelection(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		for (let style in scope ComboBoxStyle[](.Simple, .DropDown, .DropDownList))
		{
			let form = scope Form();
			form.ClientSize = .(260, 200);
			let combo = new ComboBox();
			combo.DropDownStyle = style;
			combo.Items.AddRange(scope String[]("One", "Two", "Three"));
			combo.SelectedIndex = 1;
			form.Controls.Add(combo);
			form.Show();
			let sdl = Application.Backend as SDLBackend;
			if (sdl != null)
				SDLTestInput.Activate(sdl);
			Test.Assert(combo.Focus());

			let events = scope String();
			let list = style == .DropDownList;
			bool clicking = false;
			bool reenter = false;
			combo.SelectionChangeCommitted.Add(new [&] (sender, args) =>
			{
				events.Append('C');
				if (clicking)
				{
					Test.Assert(combo.DroppedDown && combo.SelectedIndex == 2);
					Test.Assert(combo.Text == (list ? "Three" : "Two"));
				}
				if (reenter)
					combo.SelectedIndex = 0;
			});
			combo.DropDownClosed.Add(new [&] (sender, args) =>
			{
				events.Append('X');
				if (clicking)
				{
					Test.Assert(!combo.DroppedDown && combo.SelectedIndex == (reenter ? 0 : 2));
					Test.Assert(combo.Text == (reenter ? "One" : (list ? "Three" : "Two")));
				}
			});
			combo.TextChanged.Add(new (sender, args) => events.Append('T'));
			combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));

			void Press(Keys key, SDL.Keycode code)
			{
				if (sdl != null)
					SDLTestInput.Key(sdl, form, code);
#if BF_PLATFORM_WINDOWS
				else
				{
					Win32.PostMessage(Win32.GetFocus(), Win32.WM_KEYDOWN, (uint*)(void*)(int)key, (int*)(void*)1);
					Win32.PostMessage(Win32.GetFocus(), Win32.WM_KEYUP, (uint*)(void*)(int)key, null);
					Application.DoEvents();
				}
#endif
			}
			if (style != .Simple)
			{
				Press(.PageDown, .PAGEDOWN);
				Press(.PageUp, .PAGEUP);
				Test.Assert(events.IsEmpty && combo.SelectedIndex == 1);
			}
			Press(.Down, .DOWN);
			Test.Assert(events == (list ? "CI" : "CTI") && combo.Text == "Three");
			combo.SelectedIndex = 1;
			events.Clear();
			if (style != .Simple)
			{
				combo.DroppedDown = true;
				Press(.Down, .DOWN);
				Press(.Escape, .ESCAPE);
				Test.Assert(!combo.DroppedDown && combo.SelectedIndex == 2 && events == (list ? "IX" : "TIX"));
				Press(.PageUp, .PAGEUP);
				Test.Assert(combo.SelectedIndex == 0);
				combo.SelectedIndex = 1;
			}

			void ClickThirdRow()
			{
				events.Clear();
				combo.DroppedDown = true;
				let y = 2 * combo.ItemHeight + 5;
				if (sdl != null)
					SDLTestInput.Click(sdl, form, 8, combo.ListBounds.Y + y);
#if BF_PLATFORM_WINDOWS
				else
				{
					Win32.COMBOBOXINFO info = .();
					info.cbSize = sizeof(Win32.COMBOBOXINFO);
					Test.Assert(Win32.GetComboBoxInfo(combo.Handle, ref info) != 0);
					let pos = (int*)(void*)(int)((y << 16) | 8);
					Win32.SendMessage(info.hwndList, Win32.WM_LBUTTONDOWN, (uint*)(void*)1, pos);
					Win32.SendMessage(info.hwndList, Win32.WM_LBUTTONUP, null, pos);
				}
#endif
			}
			clicking = true;
			ClickThirdRow();
			Test.Assert(events == (style == .Simple ? "CTI" : (list ? "CXI" : "CXTI")));
			Test.Assert(combo.SelectedIndex == 2 && combo.Text == "Three");
			combo.SelectedIndex = 1;
			reenter = true;
			ClickThirdRow();
			Test.Assert(events == (style == .Simple ? "CTII" : "CTIXI"));
			Test.Assert(combo.SelectedIndex == 0 && combo.Text == "One");
			form.Close();
			Application.Backend.Run(form);
		}
	}

	[Test]
	public static void SDLListSelection()
	{
		VerifyListSelection(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeListSelection()
	{
		VerifyListSelection(.Win32);
	}
#endif

	[Test]
	public static void SDLPublicHandlersCanCancelListDefaults()
	{
		WithSDLCombo(.(280, 180), scope (form, combo, backend) =>
		{
			combo.Location = .(10, 10);
			combo.MaxDropDownItems = 2;
			combo.Items.AddRange(scope String[]("One", "Two", "Three"));
			combo.SelectedIndex = 0;
			SDLTestInput.ShowAndActivate(backend, form);
			combo.Focus();

			bool cancel = true;
			combo.KeyDown.Add(new [&] (sender, args) => args.Handled = cancel);
			combo.MouseDown.Add(new [&] (sender, args) => args.Handled = cancel && !combo.DroppedDown);
			combo.MouseUp.Add(new [&] (sender, args) => args.Handled = cancel);
			combo.MouseMove.Add(new [&] (sender, args) => args.Handled = cancel);
			combo.MouseWheel.Add(new [&] (sender, args) => args.Handled = cancel);
			SDLTestInput.Key(backend, form, .F4);
			Test.Assert(!combo.DroppedDown);
			SDLTestInput.Click(backend, form, 122, 19);
			Test.Assert(!combo.DroppedDown);

			cancel = false;
			SDLTestInput.Key(backend, form, .DOWN, modifiers: .LCtrl);
			Test.Assert(combo.SelectedIndex == 1);
			SDLTestInput.Key(backend, form, .UP, modifiers: .LCtrl);
			Test.Assert(combo.SelectedIndex == 0);
			SDLTestInput.Key(backend, form, .F4);
			SDLTestInput.Key(backend, form, .END, modifiers: .LCtrl);
			Test.Assert(combo.SelectedIndex == 0 && combo.SelectionStart == 3);
			SDLTestInput.Key(backend, form, .F4, isRepeat: true);
			Test.Assert(combo.DroppedDown);
			let secondRow = combo.ListBounds.Y + combo.ItemHeight + 3;
			cancel = true;
			SDLTestInput.MouseMove(backend, form, 20, secondRow);
			SDLTestInput.Wheel(backend, form, 20, 19, -1);
			Test.Assert(combo.HighlightIndex == 0 && combo.TopIndex == 0);

			cancel = false;
			SDLTestInput.MouseMove(backend, form, 20, secondRow);
			Test.Assert(combo.HighlightIndex == 1 && combo.SelectedIndex == 0);
			cancel = true;
			SDLTestInput.Click(backend, form, 20, secondRow);
			Test.Assert(combo.DroppedDown && combo.SelectedIndex == 0);
			Test.Assert(!combo.[Friend]mPressedList && !combo.Capture);
			cancel = false;
			SDLTestInput.Click(backend, form, 20, secondRow);
			Test.Assert(!combo.DroppedDown && combo.SelectedIndex == 1);
		});
	}

	private static void VerifyProgrammaticDropDown(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(280, 180);
		let combo = new ComboBox();
		combo.Items.Add("One");
		form.Controls.Add(combo);
		let button = new Button();
		button.Location = .(150, 10);
		form.Controls.Add(button);
		form.Show();
		let sdl = Application.Backend as SDLBackend;
		if (sdl != null)
			SDLTestInput.Activate(sdl);
		Test.Assert(button.Focus());

		let events = scope String();
		bool cancel = true;
		combo.DropDown.Add(new [&] (sender, args) =>
		{
			Test.Assert(!combo.DroppedDown && button.Focused);
#if BF_PLATFORM_WINDOWS
			if (backend == .Win32)
				Test.Assert(Win32.SendMessage(combo.Handle, Win32.CB_GETDROPPEDSTATE, null, null) == null);
#endif
			events.Append('D');
			if (cancel)
				combo.DroppedDown = false;
		});
		combo.DropDownClosed.Add(new (sender, args) => events.Append('C'));
		combo.DroppedDown = true;
		Test.Assert(!combo.DroppedDown && button.Focused && events == "D");
		cancel = false;
		combo.DroppedDown = true;
		Test.Assert(combo.DroppedDown && button.Focused && events == "DD");
		if (sdl != null)
		{
			SDLTestInput.Click(sdl, form, 10, combo.ListBounds.Y + 3);
			Test.Assert(combo.SelectedIndex == 0);
		}
		else
			combo.DroppedDown = false;
		Test.Assert(!combo.DroppedDown && button.Focused && events == "DDC");

		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLProgrammaticDropDownOpensAfterEventWithoutTakingFocus()
	{
		VerifyProgrammaticDropDown(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeProgrammaticDropDownOpensAfterEventWithoutTakingFocus()
	{
		VerifyProgrammaticDropDown(.Win32);
	}
#endif

	[Test]
	public static void SDLSimpleListDragPublishesSelectionOnRelease()
	{
		WithSDLCombo(.(260, 180), scope (form, combo, backend) =>
		{
			combo.DropDownStyle = .Simple;
			combo.Items.AddRange(scope String[]("One", "Two", "Three"));
			combo.SelectedIndex = 0;
			SDLTestInput.ShowAndActivate(backend, form);

			let events = scope String();
			bool verifySecondCommit = false;
			bool sawCommitState = false;
			combo.SelectionChangeCommitted.Add(new [&] (sender, args) =>
			{
				Test.Assert(combo.SelectedIndex == 2 && combo.Text == (verifySecondCommit ? "Three" : "One"));
				sawCommitState = true;
				events.Append('C');
			});
			combo.TextChanged.Add(new [&] (sender, args) =>
			{
				Test.Assert(combo.SelectedIndex == 2 && combo.Text == "Three");
				events.Append('T');
			});
			combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));

			let secondRow = combo.ListBounds.Y + combo.ItemHeight + 3;
			SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, secondRow);
			Test.Assert(combo.[Friend]mPressedList && combo.Capture);
			SDLTestInput.MouseButton(backend, form, .MouseButtonUp, 270, secondRow);
			Test.Assert(!combo.[Friend]mPressedList && !combo.Capture && combo.SelectedIndex == 0);

			SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, secondRow);
			Test.Assert(combo.SelectedIndex == 1 && (String)combo.SelectedItem == "Two");
			Test.Assert(combo.Text == "One" && events.IsEmpty);

			let thirdRow = secondRow + combo.ItemHeight;
			SDLTestInput.MouseMove(backend, form, 10, thirdRow);
			Test.Assert(combo.SelectedIndex == 2 && combo.Text == "One" && events.IsEmpty);

			SDLTestInput.MouseButton(backend, form, .MouseButtonUp, 10, thirdRow);
			Test.Assert(sawCommitState && combo.SelectedIndex == 2 && combo.Text == "Three" && events == "CTI");

			events.Clear();
			verifySecondCommit = true;
			sawCommitState = false;
			SDLTestInput.Click(backend, form, 10, thirdRow);
			Test.Assert(sawCommitState && combo.SelectedIndex == 2 && combo.Text == "Three" && events == "CI");
		});
	}

	[Test]
	public static void SDLCaptureLossEndsComboListPress()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		let other = scope Form();
		form.ClientSize = .(260, 160);
		let combo = new ComboBox();
		combo.DropDownStyle = .Simple;
		combo.Items.Add("One");
		form.Controls.Add(combo);
		let button = new Button();
		other.Controls.Add(button);
		form.Show();
		other.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);

		let row = combo.ListBounds.Y + 3;
		SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, row);
		Test.Assert(combo.Capture && combo.[Friend]mPressedList && combo.SelectedIndex == 0 && combo.Text.IsEmpty);
		combo.Capture = false;
		Test.Assert(!combo.Capture && !combo.[Friend]mPressedList && combo.SelectedIndex == -1);

		SDLTestInput.MouseButton(backend, form, .MouseButtonDown, 10, row);
		Test.Assert(combo.Capture && combo.[Friend]mPressedList);
		button.Capture = true;
		Test.Assert(button.Capture && !combo.Capture && !combo.[Friend]mPressedList);
		SDLTestInput.MouseButton(backend, form, .MouseButtonUp, 10, row);
		Test.Assert(combo.SelectedIndex == -1);
		other.Close();
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void SDLClosingPopupDoesNotMoveCaretInDisabledCombo()
	{
		WithSDLCombo(.(260, 160), scope (form, combo, backend) =>
		{
			combo.Location = .(10, 10);
			SDLTestInput.ShowAndActivate(backend, form);
			combo.Text = "seed";
			combo.SelectAll();
			combo.DroppedDown = true;
			Test.Assert(combo.DroppedDown);
			combo.DropDownClosed.Add(new (sender, args) => combo.Enabled = false);

			SDLTestInput.Click(backend, form, 20, 15);
			Test.Assert(!combo.Enabled && combo.SelectedText == "seed");
		});
	}

	[Test]
	public static void SDLTextInputDoesNotEditDisabledCombo()
	{
		WithSDLCombo(null, scope (form, combo, backend) =>
		{
			SDLTestInput.ShowAndActivate(backend, form);
			combo.Focus();
			combo.TextInput.Add(new (sender, args) => combo.Enabled = false);

			SDLTestInput.TypeText(backend, "a");
			Test.Assert(!combo.Enabled && combo.Text.IsEmpty);
		});
	}

	[Test]
	public static void SDLPopupDismissalPrecedesFocusLoss()
	{
		WithSDLCombo(null, scope (form, combo, backend) =>
		{
			let button = new Button();
			button.Location = .(0, 60);
			form.Controls.Add(button);
			SDLTestInput.ShowAndActivate(backend, form);

			let events = scope String();
			combo.DropDownClosed.Add(new (sender, args) => events.Append('C'));
			combo.LostFocus.Add(new (sender, args) => events.Append('L'));
			combo.Focus();
			combo.DroppedDown = true;
			button.Focus();
			Test.Assert(!combo.DroppedDown && button.Focused && events == "CL");

			combo.Focus();
			events.Clear();
			combo.DroppedDown = true;
			SDLTestInput.SetActive(backend, false);
			Test.Assert(!combo.DroppedDown && !combo.Focused && events == "CL");

			SDLTestInput.SetActive(backend, true);
			events.Clear();
			combo.DroppedDown = true;
			combo.DropDownClosed.Add(new (sender, args) => Test.Assert(combo.Focus()));
			button.Focus();
			Test.Assert(combo.Focused && !button.Focused && !combo.DroppedDown && events == "C");
			form.Close();
		});
	}

	[Test]
	public static void SDLPopupDismissalCanCloseWindowBeforeOutsideClick()
	{
		WithSDLCombo(.(260, 160), scope (form, combo, backend) =>
		{
			let button = new Button();
			button.Location = .(150, 10);
			form.Controls.Add(button);
			SDLTestInput.ShowAndActivate(backend, form);

			combo.DropDownClosed.Add(new (sender, args) => form.Close());
			button.MouseDown.Add(new (sender, args) => Test.FatalError("MouseDown ran after DropDownClosed closed the form"));
			combo.DroppedDown = true;
			SDLTestInput.Click(backend, form, 155, 15);
			Test.Assert(!form.IsHandleCreated && !combo.DroppedDown);
		});
	}

	[Test]
	public static void SDLEditableComboCaretAndSelection()
	{
		WithSDLCombo(.(260, 160), scope (form, combo, backend) =>
		{
			combo.Size = .(75, 24);
			SDLTestInput.ShowAndActivate(backend, form);
			Test.Assert(combo.Focus());

			SDLTestInput.TypeText(backend, "WWWWWWWWWWWWWW");
			backend.[Friend]RenderIfNeeded();
			Test.Assert(combo.Editor.ScrollX > 0);
			SDLTestInput.Key(backend, form, .HOME);
			backend.[Friend]RenderIfNeeded();
			Test.Assert(combo.SelectionStart == 0 && combo.Editor.ScrollX == 0);

			combo.Items.Add("Two");
			combo.SelectedIndex = 0;
			combo.SelectAll();
			combo.TextUpdate.Add(new (sender, args) =>
			{
				if (combo.Text == "A😀B")
				{
					Test.Assert(combo.SelectionStart == 4 && combo.SelectedIndex == -1);
					combo.Select(1, 2);
				}
			});
			SDLTestInput.TypeText(backend, "A😀B");
			Test.Assert(combo.Text == "A😀B" && combo.SelectedText == "😀");
			SDLTestInput.Key(backend, form, .DELETE);
			Test.Assert(combo.Text == "AB" && combo.SelectionStart == 1);
		}, render: true);
	}

	[Test]
	public static void SDLWheelUsesTheOriginalTargetUntilItsHandleChanges()
	{
		WithSDLCombo(.(240, 150), scope (form, combo, backend) =>
		{
			combo.Location = .(10, 10);
			combo.Items.AddRange(scope String[]("One", "Two", "Three"));
			combo.SelectedIndex = 0;
			SDLTestInput.ShowAndActivate(backend, form);
			Test.Assert(combo.Focus());
			bool recreate = false;
			combo.MouseWheel.Add(new [&] (sender, args) =>
			{
				if (recreate)
					combo.DropDownStyle = .DropDownList;
				else
					combo.Enabled = false;
			});
			SDLTestInput.Wheel(backend, form, 20, 19, -1);
			Test.Assert(!combo.Enabled);
			Test.Assert(combo.SelectedIndex == 1);
			recreate = true;
			combo.Enabled = true;
			Test.Assert(combo.Focus());
			SDLTestInput.Wheel(backend, form, 20, 19, -1);
			Test.Assert(combo.DropDownStyle == .DropDownList && combo.SelectedIndex == 1);
		});
	}

	[Test]
	public static void SDLSimpleRowsUseParentEnabledState()
	{
		Application.UseBackend(.SDL2OpenGL, render: true);
		let form = scope Form();
		form.ClientSize = .(240, 150);
		let panel = new Panel();
		panel.Size = form.ClientSize;
		let combo = new ComboBox();
		combo.DropDownStyle = .Simple;
		combo.Items.Add("MMMMMMM");
		panel.Controls.Add(combo);
		form.Controls.Add(panel);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		let session = backend.GetSession(form);
		uint8 RowShade()
		{
			backend.[Friend]RenderIfNeeded(true);
			using (backend.[Friend]UseContext(session))
			{
				let metrics = session.[Friend]mCanvas.Metrics;
				let width = (int32)(80 * metrics.ScaleX);
				let height = (int32)(combo.ItemHeight * metrics.ScaleY);
				let x = (int32)(4 * metrics.ScaleX);
				let y = metrics.PixelHeight - (int32)((combo.ListBounds.Y + 1) * metrics.ScaleY) - height;
				let pixels = scope uint8[width * height * 4] (?);
				GL.glReadBuffer(GL.GL_FRONT);
				defer GL.glReadBuffer(GL.GL_BACK);
				GL.glReadPixels(x, y, width, height, GL.GL_RGBA, GL.GL_UNSIGNED_BYTE, pixels.Ptr);
				uint8 darkest = 255;
				for (int i < width * height)
					darkest = Math.Min(darkest, pixels[i * 4]);
				return darkest;
			}
		}
		let enabled = RowShade();
		panel.Enabled = false;
		let inherited = RowShade();
		panel.Enabled = true;
		combo.Enabled = false;
		Test.Assert(enabled < inherited && inherited == RowShade());
		SDLTestInput.AssertNoGLError(form);
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void SDLKeyboardDropDownCommitAndTypeAhead()
	{
		WithSDLCombo(.(280, 180), scope (form, combo, backend) =>
		{
			combo.DropDownStyle = .DropDownList;
			combo.MaxDropDownItems = 2;
			combo.Items.AddRange(scope String[]("One", "Two", "Three", "Four"));
			combo.SelectedIndex = 1;
			SDLTestInput.ShowAndActivate(backend, form);
			Test.Assert(combo.Focus());
			let events = scope String();
			combo.DropDown.Add(new (sender, args) => events.Append('D'));
			combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
			combo.DropDownClosed.Add(new (sender, args) => events.Append('X'));

			SDLTestInput.Key(backend, form, .F4);
			SDLTestInput.Key(backend, form, .END);
			Test.Assert(combo.TopIndex == 2);
			SDLTestInput.Key(backend, form, .ESCAPE);
			Test.Assert(combo.SelectedIndex == 3 && events == "DIX");

			SDLTestInput.Key(backend, form, .F4);
			SDLTestInput.Key(backend, form, .UP);
			SDLTestInput.Key(backend, form, .RETURN);
			Test.Assert(combo.SelectedIndex == 2 && !combo.DroppedDown);
			SDLTestInput.TypeText(backend, "f");
			Test.Assert(combo.Text == "Four" && combo.SelectedIndex == 3);
		});
	}

	[Test]
	public static void SDLPopupGeometryAndRowTextures()
	{
		WithSDLCombo(.(280, 180), scope (form, combo, backend) =>
		{
			combo.Location = .(10, 10);
			combo.MaxDropDownItems = 2;
			combo.DropDownWidth = 160;
			combo.Items.AddRange(scope String[]("One", "Two", "Three", "Four"));
			let button = new Button();
			button.Location = .(10, 40);
			button.Size = .(160, 45);
			form.Controls.Add(button);
			SDLTestInput.ShowAndActivate(backend, form);

			let events = scope String();
			combo.DropDown.Add(new (sender, args) => events.Append('D'));
			combo.DropDownClosed.Add(new (sender, args) => events.Append('X'));
			combo.SelectionChangeCommitted.Add(new (sender, args) => events.Append('C'));
			combo.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));

			SDLTestInput.Click(backend, form, 122, 19);
			Test.Assert(combo.Focused && combo.DroppedDown && events == "D");
			backend.[Friend]RenderIfNeeded();
			SDLTestInput.AssertNoGLError(form);
			let popup = combo.ListBounds;
			Test.Assert(popup.Width == 160 && combo.VisibleRows == 2);
			let rows = combo.[Friend]mRowTextures;
			Test.Assert(rows.Count == 2);
			let first = rows[0];
			Test.Assert(first.Text == "One" && rows[1].Text == "Two");

			SDLTestInput.Wheel(backend, form, 20, 19, -1);
			Test.Assert(combo.TopIndex == 1 && combo.SelectedIndex == -1);
			backend.[Friend]RenderIfNeeded();
			Test.Assert(rows[0] == first && first.Text == "Two" && rows[1].Text == "Three");
			SDLTestInput.Wheel(backend, form, 20, 19, 1);
			SDLTestInput.Click(backend, form, 145, popup.Y + combo.ItemHeight + 3);
			Test.Assert(combo.SelectedIndex == 1 && combo.Text == "Two" && events == "DCXI");
			Test.Assert(button.IsMouseOver && !combo.IsMouseOver);

			combo.DropDownStyle = .DropDownList;
			Test.Assert(combo.Focused && combo.Text == "Two");
			Test.Assert(rows.IsEmpty);

			combo.Location = .(10, 145);
			combo.DroppedDown = true;
			Test.Assert(combo.ListBounds.Bottom == 145);
			SDLTestInput.Click(backend, form, 20, 45);
			Test.Assert(!combo.DroppedDown && button.Focused);

			combo.Location = .(10, 10);
			button.Visible = false;
			combo.DropDownStyle = .Simple;
			SDLTestInput.Click(backend, form, 20, combo.ListBounds.Y + 3);
			Test.Assert(combo.SelectedIndex == 0 && combo.DroppedDown);
			backend.[Friend]RenderIfNeeded();
			SDLTestInput.AssertNoGLError(form);
			Test.Assert(!rows.IsEmpty);

			form.Close();
			Test.Assert(rows.IsEmpty);
		}, render: true);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeComboBox()
	{
		Application.UseBackend(.Win32);
		let form = scope Form();
		form.ClientSize = .(260, 180);
		let panel = new Panel();
		panel.Size = .(220, 130);
		form.Controls.Add(panel);
		let combo = new ComboBox();
		panel.Controls.Add(combo);
		combo.Items.AddRange(scope String[]("One", "Two", "Three"));
		combo.SelectedIndex = 1;
		form.Show();
		Test.Assert((int)(void*)Win32.SendMessage(combo.Handle, Win32.CB_GETCOUNT, null, null) == 3);
		Test.Assert((int)(void*)Win32.SendMessage(combo.Handle, Win32.CB_GETCURSEL, null, null) == 1);
		Test.Assert(combo.Focus() && combo.Focused);

		let events = scope String();
		combo.TextUpdate.Add(new (sender, args) =>
		{
			Test.Assert(combo.SelectedText.IsEmpty);
			Test.Assert((combo.Text == "Z" && combo.SelectionStart == 1) ||
				(combo.Text == "Z\u{FFFD}" && combo.SelectionStart == 2) ||
				(combo.Text == "Z😀" && combo.SelectionStart == 3));
			events.Append('U');
		});
		combo.TextChanged.Add(new (sender, args) => events.Append('T'));
		combo.DropDown.Add(new (sender, args) =>
		{
			Test.Assert(!combo.DroppedDown && Win32.SendMessage(combo.Handle, Win32.CB_GETDROPPEDSTATE, null, null) == null);
			events.Append('D');
		});
		combo.DropDownClosed.Add(new (sender, args) => events.Append('X'));
		combo.SelectionChangeCommitted.Add(new (sender, args) => events.Append('C'));
		let keys = scope String();
		combo.KeyDown.Add(new (sender, args) => keys.Append('K'));

		Win32.SendMessage(Win32.GetFocus(), Win32.WM_KEYDOWN, (uint*)(void*)(int)Keys.Down, null);
		Test.Assert(keys == "K" && combo.SelectedIndex == 2 && combo.Text == "Three");

		events.Clear();
		combo.SelectAll();
		Win32.SendMessage(Win32.GetFocus(), Win32.WM_CHAR, (uint*)(void*)(int)'Z', null);
		Test.Assert(combo.Text == "Z" && combo.SelectedIndex == -1 && events == "UT");
		events.Clear();
		combo.KeyPress.Add(new (sender, args) =>
		{
			Test.Assert((uint32)args.KeyChar == (events.IsEmpty ? 0xD83D : 0xDE00));
			events.Append('K');
		});
		Win32.SendMessage(Win32.GetFocus(), Win32.WM_CHAR, (uint*)(void*)0xD83D, null);
		Test.Assert(events == "KUT");
		Win32.SendMessage(Win32.GetFocus(), Win32.WM_CHAR, (uint*)(void*)0xDE00, null);
		Test.Assert(combo.Text == "Z😀" && events == "KUTKUT");

		combo.Text = "A😀B";
		combo.Select(1, 2);
		Test.Assert(combo.SelectedText == "😀");
		combo.SelectedText = "xy";
		Test.Assert(combo.Text == "AxyB" && combo.SelectionStart == 3 && combo.SelectionLength == 0);

		combo.Text = "One";
		Test.Assert(combo.SelectedIndex == 0);
		combo.DropDownStyle = .DropDownList;
		Test.Assert(combo.Focused && combo.Text == "One");

		events.Clear();
		combo.DroppedDown = true;
		Test.Assert(combo.DroppedDown && Win32.SendMessage(combo.Handle, Win32.CB_GETDROPPEDSTATE, null, null) != null);
		combo.DroppedDown = false;
		Test.Assert(!combo.DroppedDown && events == "DX");

		events.Clear();
		Win32.SendMessage(combo.Handle, Win32.WM_KEYDOWN, (uint*)(void*)(int)Keys.Down, null);
		Test.Assert(combo.SelectedIndex == 1 && combo.Text == "Two" && events == "C");
		combo.Items.Insert(0, "Zero");
		Test.Assert((int)(void*)Win32.SendMessage(combo.Handle, Win32.CB_GETCURSEL, null, null) == 2);
		combo.DropDownStyle = .Simple;
		Test.Assert(combo.Size.height == 150 && combo.Text == "Two");

		form.Close();
		Application.Backend.Run(form);
	}
#endif
}
