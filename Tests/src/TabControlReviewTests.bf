using System;
using System.Drawing;
using System.Windows;
using System.Windows.Forms;
using SDL2;
using BeefGL;
using BeefForms.Backends;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class TabControlReviewTests
{
	private class CollectionCheckedPage : TabPage
	{
		public int CreationChecks;
		protected internal override void CreateHandle()
		{
			let tabs = (TabControl)Parent;
			Test.Assert(tabs.Controls.Contains(this) && tabs.TabPages.Contains(this));
			Test.Assert(tabs.Controls.Count == tabs.TabCount);
			CreationChecks++;
			base.CreateHandle();
		}
	}

	private static void VerifyCollectionBookkeepingBeforeCreation(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(400, 300);
		let tabs = new TabControl();
		form.Controls.Add(tabs);
		form.Show();
		let first = new CollectionCheckedPage();
		tabs.Controls.Add(first);
		Test.Assert(first.CreationChecks > 0 && tabs.SelectedTab == first);
		let inserted = new CollectionCheckedPage();
		tabs.Controls.Insert(0, inserted);
		Test.Assert(tabs.SelectedTab == first && tabs.TabPages[0] == inserted);
		tabs.SelectedIndex = 0;
		Test.Assert(inserted.CreationChecks > 0);
		tabs.Controls.RemoveAt(0);
		Test.Assert(inserted.Parent == null && tabs.SelectedTab == first && tabs.TabCount == 1);
		delete inserted;
		tabs.Controls.Clear();
		Test.Assert(first.Parent == null && tabs.TabCount == 0 && tabs.SelectedIndex == -1);
		delete first;
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLCollectionBookkeepingPrecedesPageHandleCreation()
	{
		VerifyCollectionBookkeepingBeforeCreation(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeCollectionBookkeepingPrecedesPageHandleCreation()
	{
		VerifyCollectionBookkeepingBeforeCreation(.Win32);
	}
#endif

	private class ParentAssignmentControl : Control
	{
		public Control PreviousParent;
		public bool WasPresentBeforeAssignment;
		public bool WasConsistentAfterAssignment;
		public int Detachments;
		protected internal override void AssignParent(Control parent)
		{
			if (parent != null)
			{
				PreviousParent = Parent;
				WasPresentBeforeAssignment = Parent == null && parent.Controls.Contains(this);
			}
			else
				Detachments++;
			base.AssignParent(parent);
			if (parent != null)
				WasConsistentAfterAssignment = Parent == parent && parent.Controls.Contains(this);
		}
	}

	[Test]
	public static void ParentAssignmentRunsAfterDetachmentAndCollectionInsertion()
	{
		let previous = scope Control();
		let destination = scope Control();
		let child = new ParentAssignmentControl();
		previous.Controls.Add(child);
		Test.Assert(child.PreviousParent == null && child.WasConsistentAfterAssignment);
		destination.Controls.Insert(0, child);
		Test.Assert(child.PreviousParent == null && child.WasPresentBeforeAssignment);
		Test.Assert(child.WasConsistentAfterAssignment);
		Test.Assert(previous.Controls.Count == 0 && destination.Controls[0] == child);
		Test.Assert(child.Parent == destination && child.Detachments == 1);
		destination.Controls.Remove(child);
		Test.Assert(child.Parent == null && child.Detachments == 2);
		delete child;
	}

	[Test(ShouldFail = true)]
	public static void NegativeInsertionIndexIsRejectedBeforeTheSameParentShortcut()
	{
		let parent = scope Control();
		let child = new Control();
		parent.Controls.Add(child);
		parent.Controls.Insert(-1, child);
	}

	[Test(ShouldFail = true)]
	public static void PastEndInsertionIndexIsRejectedBeforeTheSameParentShortcut()
	{
		let parent = scope Control();
		let child = new Control();
		parent.Controls.Add(child);
		parent.Controls.Insert(parent.Controls.Count + 1, child);
	}

	[Test]
	public static void ReparentingAtTheEndCommitsCollectionMembershipBeforeAssignmentReturns()
	{
		let previous = scope Control();
		let destination = scope Control();
		let sibling = new Control();
		destination.Controls.Add(sibling);
		let child = new ParentAssignmentControl();
		previous.Controls.Add(child);
		destination.Controls.Insert(destination.Controls.Count, child);
		Test.Assert(child.WasPresentBeforeAssignment && child.WasConsistentAfterAssignment);
		Test.Assert(destination.Controls.Count == 2 && destination.Controls[0] == sibling && destination.Controls[1] == child);
		Test.Assert(previous.Controls.Count == 0);
	}

	[Test]
	public static void SpecializedTabCollectionHandlesAddInsertAndReparenting()
	{
		let previous = scope TabControl();
		let destination = scope TabControl();
		Test.Assert(previous.Controls is TabControl.TabControlCollection);
		let first = new TabPage("First");
		let second = new TabPage("Second");
		previous.Controls.Add(first);
		destination.TabPages.Add(second);
		destination.Controls.Insert(0, first);
		Test.Assert(previous.TabCount == 0 && previous.Controls.Count == 0);
		Test.Assert(destination.TabPages[0] == first && destination.TabPages[1] == second);
		Test.Assert(first.Parent == destination);
		destination.TabPages.Clear();
		Test.Assert(first.Parent == null && second.Parent == null);
		delete first;
		delete second;
	}

	[Test(ShouldFail = true)]
	public static void TabCollectionRejectsOrdinaryControlThroughAdd()
	{
		let previous = scope Control();
		let tabs = scope TabControl();
		let child = new Control();
		previous.Controls.Add(child);
		tabs.Controls.Add(child);
	}

	[Test(ShouldFail = true)]
	public static void TabCollectionRejectsOrdinaryControlThroughInsert()
	{
		let previous = scope Control();
		let tabs = scope TabControl();
		let child = new Control();
		previous.Controls.Add(child);
		tabs.Controls.Insert(0, child);
	}

	[Test(ShouldFail = true)]
	public static void TabPageRejectsReparentingToOrdinaryControl()
	{
		let tabs = scope TabControl();
		let destination = scope Control();
		let page = new TabPage();
		tabs.TabPages.Add(page);
		destination.Controls.Add(page);
	}

	private static void VerifyPageLayoutMutation(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(400, 300);
		let tabs = new TabControl();
		let first = new TabPage("First");
		let removed = new TabPage("Removed");
		let last = new TabPage("Last");
		tabs.TabPages.AddRange(scope TabPage[](first, removed, last));
		form.Controls.Add(tabs);
		form.Show();
		first.SizeChanged.Add(new (sender, args) =>
		{
			if (tabs.TabPages.Contains(removed))
				tabs.TabPages.Remove(removed);
		});
		tabs.Size = .(350, 250);
		let body = tabs.DisplayRectangle;
		Test.Assert(tabs.TabCount == 2 && removed.Parent == null);
		Test.Assert(first.Size == .(body.Width, body.Height) && last.Size == first.Size);
		Test.Assert(first.Visible && !last.Visible);
		delete removed;
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLPageLayoutCanRemoveTheNextPageDuringIteration()
	{
		VerifyPageLayoutMutation(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativePageLayoutCanRemoveTheNextPageDuringIteration()
	{
		VerifyPageLayoutMutation(.Win32);
	}
#endif

	private static void VerifySelectionCompatibility(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		let tabs = new TabControl();
		let first = new TabPage("A");
		let second = new TabPage("B");
		let third = new TabPage("C");
		let editor = new TextBox();
		second.Controls.Add(editor);
		tabs.TabPages.AddRange(scope TabPage[](first, second, third));
		form.Controls.Add(tabs);
		Test.Assert(!tabs.IsHandleCreated && tabs.SelectedIndex == -1);
		let body = tabs.DisplayRectangle;
		Test.Assert(tabs.IsHandleCreated && tabs.SelectedIndex == 0 && body.Width > 0);
		form.Show();
		bool removing = false;
		TabPage replacement = second;
		let events = scope String();
		tabs.Deselecting.Add(new [&] (sender, args) =>
		{
			Test.Assert(args.TabPage == (removing ? null : first));
			Test.Assert(args.TabPageIndex == (removing ? -1 : 0));
			events.Append('d');
		});
		tabs.Deselected.Add(new [&] (sender, args) =>
		{
			Test.Assert(args.TabPage == (removing ? null : first));
			Test.Assert(args.TabPageIndex == (removing ? -1 : 0));
			events.Append('D');
		});
		tabs.Selecting.Add(new [&] (sender, args) =>
		{
			Test.Assert(args.TabPage == replacement);
			Test.Assert(args.TabPageIndex == (removing ? (replacement == null ? -1 : 0) : 1));
			events.Append('s');
		});
		tabs.Selected.Add(new [&] (sender, args) =>
		{
			Test.Assert(args.TabPage == replacement);
			Test.Assert(args.TabPageIndex == (removing ? (replacement == null ? -1 : 0) : 1));
			if (!removing)
			{
				Test.Assert(first.Visible && !second.Visible);
				Test.Assert(!editor.Focus());
			}
			events.Append('S');
		});
		tabs.SelectedIndexChanged.Add(new (sender, args) => events.Append('I'));
		tabs.SelectedIndex = 1;
		Test.Assert(events == "dDsSI" && second.Visible && !first.Visible);
		removing = true;
		replacement = first;
		events.Clear();
		tabs.TabPages.Remove(second);
		delete second;
		Test.Assert(events == "dDsSI" && tabs.SelectedTab == first);
		replacement = third;
		events.Clear();
		tabs.TabPages.Remove(first);
		delete first;
		Test.Assert(events == "dDsSI" && tabs.SelectedTab == third);
		replacement = null;
		events.Clear();
		tabs.TabPages.Remove(third);
		delete third;
		Test.Assert(events == "dDsSI" && tabs.SelectedIndex == -1);
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLSelectionEventsAndDisplayQueryMatchDotNet()
	{
		VerifySelectionCompatibility(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeZeroTabPaddingRestoresDefaultHeaderSpacing()
	{
		Application.UseBackend(.Win32);
		let form = scope Form();
		let tabs = new TabControl();
		tabs.Font = new System.Drawing.Font("Segoe UI", 9);
		tabs.TabPages.Add("");
		form.Controls.Add(tabs);
		form.Show();
		let defaultHeader = tabs.GetTabRect(0);
		tabs.Padding = .(0, 0);
		let restored = tabs.GetTabRect(0);
		Test.Assert(tabs.Padding == .(0, 0));
		Test.Assert(restored.Width == defaultHeader.Width && restored.Height == defaultHeader.Height);
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void NativeSelectionEventsAndDisplayQueryMatchDotNet()
	{
		VerifySelectionCompatibility(.Win32);
	}
#endif

	[Test]
	public static void SDLHeaderOffsetClampsAfterResizeAndCaptionShrink()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		let tabs = new TabControl();
		tabs.Size = .(200, 100);
		for (int i < 12)
			tabs.TabPages.Add("Long caption");
		form.Controls.Add(tabs);
		form.Show();
		tabs.SelectedIndex = 11;
		let originalOffset = tabs.HeaderOffset;
		Test.Assert(originalOffset > 0);
		tabs.Size = .(500, 100);
		let extent = tabs.GetTabRect(11).Right + tabs.HeaderOffset;
		let maximumPixelOffset = extent - 500 + TabControl.HeaderButtonsWidth;
		Test.Assert(tabs.HeaderOffset >= maximumPixelOffset && tabs.HeaderOffset < maximumPixelOffset + tabs.GetTabRect(0).Width);
		Test.Assert(tabs.HeaderOffset < originalOffset);
		for (let page in tabs.TabPages)
			page.Text = "";
		let reducedExtent = tabs.GetTabRect(11).Right + tabs.HeaderOffset;
		let reducedMaximum = reducedExtent - 500 + TabControl.HeaderButtonsWidth;
		Test.Assert(tabs.HeaderOffset >= reducedMaximum && tabs.HeaderOffset < reducedMaximum + tabs.GetTabRect(0).Width);
		tabs.SelectedIndex = -1;
		tabs.Size = .(800, 100);
		Test.Assert(tabs.HeaderOffset == 0);
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLPartiallyVisibleHeadersRevealTheNextTabWhenSelected()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(520, 320);
		let tabs = new TabControl();
		tabs.Location = .(12, 12);
		tabs.Size = .(496, 296);
		tabs.Font = new System.Drawing.Font("Segoe UI", 9);
		tabs.TabPages.Add("General");
		tabs.TabPages.Add("Options");
		for (int i < 5)
			tabs.TabPages.Add(scope $"Additional page {i + 1}");
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		let right = tabs.ClientSize.width - TabControl.HeaderButtonsWidth;
		int clicks = 0;
		while (tabs.SelectedIndex < tabs.TabCount - 1)
		{
			int partial = -1;
			for (int i < tabs.TabCount)
			{
				let header = tabs.GetTabRect(i);
				if (header.X < right && header.Right > right)
					partial = i;
			}
			Test.Assert(partial > tabs.SelectedIndex && clicks < tabs.TabCount);
			let header = tabs.GetTabRect(partial);
			let previousOffset = tabs.HeaderOffset;
			SDL.Event input = .();
			input.type = .MouseButtonDown;
			input.button.button = 1;
			input.button.x = tabs.Location.x + header.X + (right - header.X) / 2;
			input.button.y = tabs.Location.y + header.Y + header.Height / 2;
			SDLTestInput.SetWindow(ref input, form);
			backend.[Friend]ProcessEvent(ref input);
			input.type = .MouseButtonUp;
			backend.[Friend]ProcessEvent(ref input);
			Test.Assert(tabs.SelectedIndex == partial && tabs.HeaderOffset > previousOffset);
			Test.Assert(tabs.GetTabRect(partial).Right <= right);
			bool aligned = false;
			for (int i < tabs.TabCount)
				aligned |= tabs.GetTabRect(i).X == 2;
			Test.Assert(aligned);
			clicks++;
		}
		Test.Assert(clicks >= 2);
		tabs.SelectedIndex = 0;
		Test.Assert(tabs.HeaderOffset == 0);
		form.Close();
		backend.Run(form);
	}

	private class ConstrainedControl : Control
	{
		public Rectangle RequiredBounds;
		public bool Constrained;
		public int BoundsCalls;
		protected override void SetBoundsCore(Point location, Size size, bool updateAnchors, bool updateSpecifiedSize = false)
		{
			BoundsCalls++;
			if (Constrained)
				base.SetBoundsCore(.(RequiredBounds.X, RequiredBounds.Y), .(RequiredBounds.Width, RequiredBounds.Height), updateAnchors, updateSpecifiedSize);
			else
				base.SetBoundsCore(location, size, updateAnchors, updateSpecifiedSize);
		}
	}

	[Test]
	public static void SetBoundsCoreAppliesTheEntireRectangleBeforeNotifying()
	{
		let control = scope ConstrainedControl();
		control.Size = .(10, 10);
		let initialCalls = control.BoundsCalls;
		control.Constrained = true;
		let events = scope String();
		control.LocationChanged.Add(new (sender, args) =>
		{
			let required = control.RequiredBounds;
			Test.Assert(control.Location == .(required.X, required.Y) && control.Size == .(required.Width, required.Height));
			Test.Assert(control.ClientSize == control.Size);
			events.Append('L');
		});
		control.SizeChanged.Add(new (sender, args) =>
		{
			let required = control.RequiredBounds;
			Test.Assert(control.Location == .(required.X, required.Y) && control.Size == .(required.Width, required.Height));
			Test.Assert(control.ClientSize == control.Size);
			events.Append('S');
		});
		control.RequiredBounds = .(20, 30, 100, 60);
		control.Location = .(1, 2);
		Test.Assert(events == "LS");
		events.Clear();
		control.RequiredBounds = .(40, 50, 140, 90);
		control.Size = control.Size;
		Test.Assert(events == "LS");
		events.Clear();
		control.RequiredBounds = .(40, 50, 160, 100);
		control.Location = control.Location;
		Test.Assert(events == "S");
		events.Clear();
		control.RequiredBounds = .(60, 70, 180, 120);
		control.SetLayoutBounds(.(0, 0), .(1, 1));
		Test.Assert(events == "LS" && control.PreferredSize == .(140, 90));
		Test.Assert(control.BoundsCalls == initialCalls + 4);
	}

	[Test]
	public static void TabPageAcceptsRequestedBoundsBeforeParentHandleCreation()
	{
		let tabs = scope TabControl();
		let page = new TabPage();
		tabs.TabPages.Add(page);
		Test.Assert(!tabs.IsHandleCreated);
		page.Location = .(12, 18);
		page.Size = .(160, 90);
		Test.Assert(page.Location == .(12, 18) && page.Size == .(160, 90));
		page.SetLayoutBounds(.(20, 30), .(180, 110));
		Test.Assert(page.Location == .(20, 30) && page.Size == .(180, 110));
	}

	private static void VerifyStalePageBounds(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(400, 300);
		let tabs = new TabControl();
		tabs.Size = .(300, 200);
		let page = new TabPage("Page");
		tabs.TabPages.Add(page);
		form.Controls.Add(tabs);
		form.Show();
		let events = scope String();
		page.LocationChanged.Add(new (sender, args) => events.Append('L'));
		page.SizeChanged.Add(new (sender, args) => events.Append('S'));
		tabs.SuspendLayout();
		tabs.Padding = .(6, 8);
		let font = new System.Drawing.Font("Segoe UI", 18);
		tabs.Font = font;
		tabs.Size = .(320, 230);
		page.Size = page.Size;
		let body = tabs.DisplayRectangle;
		Test.Assert(page.Location == .(body.X, body.Y) && page.Size == .(body.Width, body.Height));
		Test.Assert(events == "LS");
		tabs.ResumeLayout(true);
		events.Clear();
		tabs.SuspendLayout();
		tabs.Size = .(350, 260);
		page.Location = page.Location;
		let resized = tabs.DisplayRectangle;
		Test.Assert(page.Location == .(resized.X, resized.Y) && page.Size == .(resized.Width, resized.Height));
		Test.Assert(events == "S");
		tabs.ResumeLayout(true);
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLPageSettersRepairStaleBoundsDuringSuspendedLayout()
	{
		VerifyStalePageBounds(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativePageSettersRepairStaleBoundsDuringSuspendedLayout()
	{
		VerifyStalePageBounds(.Win32);
	}
#endif

	[Test]
	public static void SDLEmptyAndShortTabsKeepASelectableWidth()
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form();
		form.ClientSize = .(300, 150);
		let tabs = new TabControl();
		tabs.Size = .(280, 130);
		tabs.TabPages.Add("");
		tabs.TabPages.Add("A");
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		for (let padding in scope Point[](.(6, 3), .(0, 3), .(0, 0)))
		{
			tabs.Padding = padding;
			Test.Assert(tabs.Padding == padding);
			let first = tabs.GetTabRect(0);
			let second = tabs.GetTabRect(1);
			let expectedWidth = padding == .(0, 0) ? 48 : 36 + padding.x * 2;
			Test.Assert(first.Width == expectedWidth && second.Width == first.Width);
			Test.Assert(first.Height == 20);
			Test.Assert(second.X == first.Right);
			tabs.SelectedIndex = 0;
			SDL.Event input = .();
			input.type = .MouseButtonDown;
			input.button.button = 1;
			input.button.x = second.X + second.Width / 2;
			input.button.y = second.Y + second.Height / 2;
			SDLTestInput.SetWindow(ref input, form);
			backend.[Friend]ProcessEvent(ref input);
			input.type = .MouseButtonUp;
			backend.[Friend]ProcessEvent(ref input);
			Test.Assert(tabs.SelectedIndex == 1);
		}
		form.Close();
		backend.Run(form);
	}

	[Test]
	public static void SDLUndersizedTabControlsDoNotDrawAPhantomFrame()
	{
		Application.UseBackend(.SDL2OpenGL, render: true);
		let form = scope Form();
		form.ClientSize = .(160, 100);
		let tabs = new TabControl();
		tabs.Location = .(10, 10);
		tabs.Size = .(100, 40);
		tabs.TabPages.Add("A");
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		let window = SDL.GL_GetCurrentWindow();
		let context = SDL.GL_GetCurrentContext();
		backend.GetSession(form).MakeCurrent();
		defer { Test.Assert(SDL.GL_MakeCurrent(window, context) == 0); }
		GL.glReadBuffer(GL.GL_FRONT);
		defer GL.glReadBuffer(GL.GL_BACK);
		for (let height in scope int32[](1, 2, 10, 21, 22, 23))
		{
			tabs.Size = .(100, height);
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(ReadShade(form, 90, 10 + height - 1) == 240);
			SDLTestInput.AssertNoGLError(form);
		}
		tabs.Size = .(1, 40);
		backend.[Friend]RenderIfNeeded(true);
		Test.Assert(ReadShade(form, 10, 45) == 240);
		SDLTestInput.AssertNoGLError(form);
		form.Close();
		backend.Run(form);
	}

	private static void VerifyCancelledLayout(ApplicationBackend backend)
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
		tabs.TabPages.Add(first);
		tabs.TabPages.Add(second);
		form.Controls.Add(tabs);
		form.Show();
		if (let sdl = Application.Backend as SDLBackend)
			SDLTestInput.Activate(sdl);
		Test.Assert(editor.Focus());
		int changes = 0;
		tabs.SelectedIndexChanged.Add(new [&] (sender, args) => changes++);
		tabs.Selecting.Add(new (sender, args) =>
		{
			tabs.PerformLayout();
			tabs.Size = .(280, 180);
			args.Cancel = true;
		});
		tabs.SelectedIndex = 1;
		Test.Assert(tabs.SelectedIndex == 0 && first.Visible && !second.Visible && editor.Focused && changes == 0);
		let body = tabs.DisplayRectangle;
		Test.Assert(first.Location == .(body.X, body.Y) && first.Size == .(body.Width, body.Height));
#if BF_PLATFORM_WINDOWS
		if (backend == .Win32)
			Test.Assert((int)(void*)Win32.SendMessage(tabs.Handle, Win32.TCM_GETCURSEL, null, null) == 0);
#endif
		form.Close();
		Application.Backend.Run(form);
	}

	private static void VerifyPageBounds(ApplicationBackend backend)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(520, 320);
		let tabs = new TabControl();
		tabs.Size = .(496, 296);
		let first = new TabPage("General");
		let second = new TabPage("Options");
		first.Location = .(20, 30);
		first.Size = .(50, 60);
		Test.Assert(first.Location == .(20, 30) && first.Size == .(50, 60));
		tabs.TabPages.Add(first);
		tabs.TabPages.Add(second);
		form.Controls.Add(tabs);
		form.Show();
		int changes = 0;
		first.LocationChanged.Add(new [&] (sender, args) => changes++);
		first.SizeChanged.Add(new [&] (sender, args) => changes++);
		Control page = first;
		page.Size = .(50, 50);
		page.Location = .(60, 60);
		page.ClientSize = .(25, 25);
		first.SetLayoutBounds(.(80, 80), .(20, 20));
		let body = tabs.DisplayRectangle;
		Test.Assert(first.Location == .(body.X, body.Y) && first.Size == .(body.Width, body.Height) && changes == 0);
		second.Location = .(30, 30);
		second.Size = .(10, 10);
		Test.Assert(second.Location == first.Location && second.Size == first.Size);
		tabs.Size = .(400, 250);
		let resized = tabs.DisplayRectangle;
		Test.Assert(first.Size == .(resized.Width, resized.Height) && second.Size == first.Size);
		tabs.TabPages.Remove(first);
		first.Location = .(10, 10);
		first.Size = .(40, 40);
		Test.Assert(first.Location == .(10, 10) && first.Size == .(40, 40));
		delete first;
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLCancelledSelectionRestoresLayoutAndFocus()
	{
		VerifyCancelledLayout(.SDL2OpenGL);
	}

	[Test]
	public static void SDLPageBoundsStayWithinTheTabBody()
	{
		VerifyPageBounds(.SDL2OpenGL);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeCancelledSelectionRestoresLayoutAndFocus()
	{
		VerifyCancelledLayout(.Win32);
	}

	[Test]
	public static void NativePageBoundsStayWithinTheTabBody()
	{
		VerifyPageBounds(.Win32);
	}

	[Import("user32.dll"), CLink]
	private static extern int32 PrintWindow(void* window, void* context, uint32 flags);
	private static uint32 GetPixel(void* context, int32 x, int32 y)
		=> DoubleBufferedTests.[Friend]GetPixel(context, x, y);

	[Test]
	public static void NativeTabPageDoesNotPaintItsHeaderCaption()
	{
		Application.UseBackend(.Win32);
		let form = scope Form();
		form.ClientSize = .(300, 180);
		let tabs = new TabControl();
		tabs.Size = .(280, 160);
		let page = new TabPage("Caption must not be painted");
		tabs.TabPages.Add(page);
		form.Controls.Add(tabs);
		form.Show();
		let windowContext = Win32.GetDC(page.Handle);
		defer Win32.ReleaseDC(page.Handle, windowContext);
		let context = Win32.CreateCompatibleDC(windowContext);
		defer Win32.DeleteDC(context);
		let bitmap = Win32.CreateCompatibleBitmap(windowContext, page.Size.width, page.Size.height);
		defer Win32.DeleteObject(bitmap);
		let previous = Win32.SelectObject(context, bitmap);
		defer Win32.SelectObject(context, previous);
		Test.Assert(PrintWindow(page.Handle, context, 0) != 0);
		let background = GetPixel(context, 0, 0);
		for (int32 y < 20)
		{
			for (int32 x < 180)
				Test.Assert(GetPixel(context, x, y) == background);
		}
		page.Text = "Changed header caption";
		Test.Assert(PrintWindow(page.Handle, context, 0) != 0);
		for (int32 y < 20)
		{
			for (int32 x < 180)
				Test.Assert(GetPixel(context, x, y) == background);
		}
	}
#endif

	private static uint8 ReadShade(Form form, int32 x, int32 y)
	{
		uint8[4] pixel = .();
		let session = ((SDLBackend)Application.Backend).GetSession(form);
		let metrics = session.[Friend]mCanvas.Metrics;
		GL.glReadPixels((int32)(x * metrics.ScaleX), metrics.PixelHeight - 1 - (int32)(y * metrics.ScaleY),
			1, 1, GL.GL_RGBA, GL.GL_UNSIGNED_BYTE, &pixel);
		return pixel[0];
	}

	private static void VerifyAnchoredEditorSizing(ApplicationBackend backend, bool setPageSize)
	{
		Application.UseBackend(backend);
		let form = scope Form();
		form.ClientSize = .(520, 320);
		let tabs = new TabControl();
		tabs.Size = .(496, 296);
		let page = new TabPage("General");
		Test.Assert(page.Size == .(200, 100));
		if (setPageSize)
			page.Size = .(488, 268);
		let editor = new TextBox();
		editor.Location = .(100, 16);
		editor.Size = .(350, 26);
		editor.Anchor = .Top | .Left | .Right;
		page.Controls.Add(editor);
		tabs.TabPages.Add(page);
		form.Controls.Add(tabs);
		form.Show();
		int32 expectedWidth = setPageSize ? 350 : 638;
		let expectedHeight = editor.GetPreferredSize(editor.Size).height;
		Test.Assert(page.Size == .(488, 268) && editor.Size == .(expectedWidth, expectedHeight));
		tabs.Size = .(536, 296);
		Test.Assert(editor.Size == .(expectedWidth + 40, expectedHeight));
		form.Close();
		Application.Backend.Run(form);
	}

	[Test]
	public static void SDLAnchoredEditorSizingMatchesDotNetPageDefaults()
	{
		VerifyAnchoredEditorSizing(.SDL2OpenGL, false);
		VerifyAnchoredEditorSizing(.SDL2OpenGL, true);
	}

#if BF_PLATFORM_WINDOWS
	[Test]
	public static void NativeAnchoredEditorSizingMatchesDotNetPageDefaults()
	{
		VerifyAnchoredEditorSizing(.Win32, false);
		VerifyAnchoredEditorSizing(.Win32, true);
	}
#endif

	[Test]
	public static void SDLTabFrameConnectsToTheSelectedHeader()
	{
		Application.UseBackend(.SDL2OpenGL, render: true);
		let form = scope Form();
		form.ClientSize = .(520, 320);
		let tabs = new TabControl();
		tabs.Location = .(12, 12);
		tabs.Size = .(496, 296);
		tabs.TabPages.Add("General");
		tabs.TabPages.Add("Options");
		let editor = new TextBox();
		editor.Location = .(100, 60);
		editor.Size = .(80, 26);
		tabs.TabPages[0].Controls.Add(editor);
		form.Controls.Add(tabs);
		form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		Test.Assert(tabs.Focus());
		backend.[Friend]RenderIfNeeded(true);
		Test.Assert(tabs.GetTabRect(0).Y == 2 && tabs.GetTabRect(0).Height == 20);
		Test.Assert(tabs.DisplayRectangle.Y == 24 && tabs.DisplayRectangle.Height == 268);
		let window = SDL.GL_GetCurrentWindow();
		let context = SDL.GL_GetCurrentContext();
		backend.GetSession(form).MakeCurrent();
		defer { Test.Assert(SDL.GL_MakeCurrent(window, context) == 0); }
		GL.glReadBuffer(GL.GL_FRONT);
		defer GL.glReadBuffer(GL.GL_BACK);
		let origin = tabs.Location;
		let first = tabs.GetTabRect(0);
		let page = tabs.TabPages[0];
		let borderShade = ReadShade(form, origin.x + page.Location.x + editor.Location.x, origin.y + page.Location.y + editor.Location.y);
		Test.Assert(borderShade < 240);
		Test.Assert(ReadShade(form, origin.x + 100, origin.y + 22) == borderShade);
		Test.Assert(ReadShade(form, origin.x, origin.y + 100) == borderShade);
		Test.Assert(ReadShade(form, origin.x + 1, origin.y + 100) == 240);
		Test.Assert(ReadShade(form, origin.x + 100, origin.y + 23) == 240);
		Test.Assert(ReadShade(form, origin.x + 10, origin.y + 23) == 240);
		Test.Assert(ReadShade(form, origin.x + 10, origin.y) == borderShade);
		Test.Assert(ReadShade(form, origin.x + 4, origin.y + 4) == 0);
		tabs.SelectedIndex = 1;
		backend.[Friend]RenderIfNeeded(true);
		Test.Assert(ReadShade(form, origin.x + first.X + 10, origin.y + 22) == borderShade);
		Test.Assert(ReadShade(form, origin.x + tabs.GetTabRect(1).X + 10, origin.y + 23) == 240);
		SDLTestInput.AssertNoGLError(form);
		form.Close();
		backend.Run(form);
	}
}
