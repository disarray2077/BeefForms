using System.Collections;
using System.Drawing;
using BeefForms.Backends;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace System.Windows.Forms;

public enum TabControlAction
{
	Selecting,
	Selected,
	Deselecting,
	Deselected
}

public class TabControlEventArgs : EventArgs
{
	public readonly TabPage TabPage;
	public readonly int TabPageIndex;
	public readonly TabControlAction Action;

	public this(TabPage page, int index, TabControlAction action)
	{
		TabPage = page;
		TabPageIndex = index;
		Action = action;
	}
}

public class TabControlCancelEventArgs : System.ComponentModel.CancelEventArgs
{
	public readonly TabPage TabPage;
	public readonly int TabPageIndex;
	public readonly TabControlAction Action;

	public this(TabPage page, int index, bool cancel, TabControlAction action) : base(cancel)
	{
		TabPage = page;
		TabPageIndex = index;
		Action = action;
	}
}

public delegate void TabControlEventHandler(Object sender, TabControlEventArgs args);
public delegate void TabControlCancelEventHandler(Object sender, TabControlCancelEventArgs args);

public class TabControl : Control
{
	public class TabControlCollection : Control.ControlCollection
	{
		private TabControl mOwner;

		public this(TabControl owner) : base(owner)
		{
			mOwner = owner;
		}

		public override void Insert(int index, Control value)
		{
			if (!(value is TabPage))
				Runtime.FatalError("TabControl accepts only TabPage children");
			if (!InsertCore(index, value))
				return;
			mOwner.AddPage((TabPage)value, index);
			CompleteInsert(value);
		}

		public override void RemoveAt(int index)
		{
			if (this[index].Parent != mOwner)
				return;
			mOwner.RemovePage((TabPage)RemoveCore(index));
			mOwner.PerformLayout();
		}

		public override void Clear()
		{
			while (Count > 0)
				mOwner.RemovePage((TabPage)RemoveCore(Count - 1));
			mOwner.PerformLayout();
		}
	}

	public class TabPageCollection : IEnumerable<TabPage>
	{
		private TabControl mOwner;

		public this(TabControl owner)
		{
			mOwner = owner;
		}

		public int Count => mOwner.mPages.Count;
		public TabPage this[int index] => mOwner.mPages[index];
		public TabPage this[StringView name]
		{
			get
			{
				for (let page in mOwner.mPages)
				{
					if (page.Name.Equals(name, true))
						return page;
				}
				return null;
			}
		}

		public int IndexOf(TabPage page)
			=> mOwner.mPages.IndexOf(page);
		public bool Contains(TabPage page)
			=> IndexOf(page) >= 0;

		public void Add(TabPage page)
		{
			mOwner.Controls.Add(page);
		}

		public void Add(StringView text)
		{
			Add(new TabPage(text));
		}

		public void AddRange(Span<TabPage> pages)
		{
			for (let page in pages)
				Add(page);
		}

		public void Insert(int index, TabPage page)
		{
			mOwner.Controls.Insert(index, page);
		}

		public void Remove(TabPage page)
		{
			mOwner.Controls.Remove(page);
		}

		public void RemoveAt(int index)
		{
			Remove(this[index]);
		}

		public void Clear()
		{
			mOwner.Controls.Clear();
		}

		public List<TabPage>.Enumerator GetEnumerator()
			=> mOwner.mPages.GetEnumerator();
	}

	// Controls owns the pages; header order is independent of sibling z-order.
	private append List<TabPage> mPages = .();
	public readonly TabPageCollection TabPages ~ delete _;
	private int mSelectedIndex = -1;
	private Point mTabPadding = .(6, 3);
	private Generation mSelectionGeneration;
	public int TabCount => mPages.Count;

	// WinForms hides Control.Padding so tab headers can have independent horizontal and vertical padding.
	public new Point Padding
	{
		get => mTabPadding;
		set
		{
			mTabPadding = .(Math.Max(0, value.x), Math.Max(0, value.y));
			RefreshTabs();
		}
	}

	public ref Event<EventHandler> SelectedIndexChanged { get; set; } ~ _.Dispose();
	public ref Event<TabControlCancelEventHandler> Selecting { get; set; } ~ _.Dispose();
	public ref Event<TabControlCancelEventHandler> Deselecting { get; set; } ~ _.Dispose();
	public ref Event<TabControlEventHandler> Selected { get; set; } ~ _.Dispose();
	public ref Event<TabControlEventHandler> Deselected { get; set; } ~ _.Dispose();

	public this()
	{
		TabPages = new .(this);
		Size = .(200, 100);
		TabStop = true;
	}

	public ~this()
	{
		if (!IsDisposed)
			Dispose();
		DestroyHandle();
	}

	public int SelectedIndex
	{
		get => mSelectedIndex;
		set
		{
			ChangeSelection(value);
		}
	}

	private void ChangeSelection(int value, bool force = false)
	{
		if (value < -1)
			Runtime.FatalError("SelectedIndex must be at least -1");
		if (value == mSelectedIndex && !force)
			return;
		if (!IsHandleCreated)
		{
			mSelectedIndex = value;
			return;
		}

		let index = value < TabCount ? value : -1;
		mSelectionGeneration.Advance();
		let generation = mSelectionGeneration;
		let oldPage = SelectedTab;
		let oldFocus = oldPage == null ? null : FindFocusedControl(oldPage);
		let deselect = scope TabControlCancelEventArgs(oldPage, mSelectedIndex, false, .Deselecting);
		OnDeselecting(deselect);
		if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
			return;
		if (deselect.Cancel)
		{
			RestoreSelection(mSelectedIndex, oldFocus, generation);
			return;
		}
		OnDeselected(scope .(oldPage, mSelectedIndex, .Deselected));
		if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
			return;

		let previous = mSelectedIndex;
		mSelectedIndex = index;
		let select = scope TabControlCancelEventArgs(SelectedTab, index, false, .Selecting);
		OnSelecting(select);
		if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
			return;
		if (select.Cancel)
		{
			RestoreSelection(previous, oldFocus, generation);
			return;
		}

		UpdateBackend(.Selection);
		OnSelected(scope .(SelectedTab, index, .Selected));
		if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
			return;
		UpdatePages();
		if (oldFocus != null && !IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(generation))
		{
			let next = SelectedTab == null ? null : Control.NextTabControl(SelectedTab, null, false);
			(next ?? this).Focus();
		}
		if (!IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(generation))
			OnSelectedIndexChanged(.Empty);
	}

	private void RestoreSelection(int index, Control focused, Generation generation)
	{
		mSelectedIndex = index;
		UpdateBackend(.Selection);
		UpdatePages();
		if (!IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(generation) && focused != null)
			focused.Focus();
	}

	public TabPage SelectedTab
	{
		get => mSelectedIndex >= 0 && mSelectedIndex < TabCount ? mPages[mSelectedIndex] : null;
		set => SelectedIndex = mPages.IndexOf(value);
	}

	public void SelectTab(int index)
	{
		if (index < 0 || index >= TabCount)
			Runtime.FatalError("Tab index is outside the collection");
		SelectedIndex = index;
	}

	public void SelectTab(TabPage page)
	{
		SelectTab(mPages.IndexOf(page));
	}

	public void SelectTab(StringView name)
	{
		SelectTab(TabPages[name]);
	}

	public override Rectangle DisplayRectangle
	{
		get
		{
			if (!IsHandleCreated && !IsDisposingOrDisposed)
				CreateHandle();
			return Application.Backend.GetTabDisplayRectangle(this);
		}
	}

	protected override void UpdateAutoSize()
	{
		base.UpdateAutoSize();
		PerformLayout();
	}

	public Rectangle GetTabRect(int index)
	{
		if (index < 0 || index >= TabCount)
			Runtime.FatalError("Tab index is outside the collection");
		return Application.Backend.GetTabRectangle(this, index);
	}

	protected override Control.ControlCollection CreateControlsInstance()
		=> new TabControlCollection(this);

	private void AddPage(TabPage page, int index)
	{
		mSelectionGeneration.Advance();
		if (IsHandleCreated && index <= mSelectedIndex)
			mSelectedIndex++;
		mPages.Insert(Math.Min(index, TabCount), page);
		if (IsHandleCreated && mSelectedIndex < 0)
			mSelectedIndex = 0;
		page.Visible = false;
		RefreshTabs();
	}

	private void RemovePage(TabPage page)
	{
		Application.Backend.ForgetTabPage(this, page);
		mSelectionGeneration.Advance();
		let removed = mPages.IndexOf(page);
		let selected = removed == mSelectedIndex;
		mPages.Remove(page);
		if (selected)
			mSelectedIndex = -1;
		else if (removed < mSelectedIndex)
			mSelectedIndex--;
		let generation = mSelectionGeneration;
		RefreshTabs();
		if (selected && IsHandleCreated && !IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(generation))
			ChangeSelection(TabCount == 0 ? -1 : 0, true);
	}

	internal void RefreshTabs()
	{
		UpdateBackend(.Tabs);
		PerformLayout();
	}

	private static Control FindFocusedControl(Control parent)
	{
		if (parent.Focused)
			return parent;
		for (let child in parent.Controls)
		{
			if (let focused = FindFocusedControl(child))
				return focused;
		}
		return null;
	}

	protected internal override void CreateHandle()
	{
		if (mSelectedIndex == -1 && TabCount > 0)
			mSelectedIndex = 0;
		else if (mSelectedIndex >= TabCount)
			mSelectedIndex = -1;
		base.CreateHandle();
		UpdatePages();
	}

	protected override void LayoutChildren()
	{
		UpdatePages();
	}

	private void UpdatePages()
	{
		if (!IsHandleCreated || IsDisposingOrDisposed)
			return;
		let bounds = DisplayRectangle;
		let generation = mSelectionGeneration;
		for (let page in mPages)
		{
			page.SetLayoutBounds(.(bounds.X, bounds.Y), .(bounds.Width, bounds.Height));
			if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
				return;
			page.Visible = page == SelectedTab;
			if (IsDisposingOrDisposed || !mSelectionGeneration.IsCurrent(generation))
				return;
		}
	}

	internal static bool ProcessTabKey(Control focused, KeyEventArgs args)
	{
		for (var current = focused; current != null; current = current.Parent)
		{
			if (let tabs = current as TabControl)
			{
				let backward = args.Shift || args.KeyCode == .PageUp;
				if (args.Control && (args.KeyCode == .Tab || args.KeyCode == .PageUp || args.KeyCode == .PageDown) ||
					current == focused && (args.KeyCode == .Left || args.KeyCode == .Right))
				{
					if (tabs.TabCount > 0 && tabs.SelectedIndex >= 0)
						tabs.SelectedIndex = (tabs.SelectedIndex + tabs.TabCount + (backward || args.KeyCode == .Left ? -1 : 1)) % tabs.TabCount;
					return true;
				}
			}
		}
		return false;
	}

	protected virtual void OnSelectedIndexChanged(EventArgs args)
	{
		SelectedIndexChanged.Invoke(this, args);
	}

	protected virtual void OnSelecting(TabControlCancelEventArgs args)
	{
		Selecting.Invoke(this, args);
	}

	protected virtual void OnDeselecting(TabControlCancelEventArgs args)
	{
		Deselecting.Invoke(this, args);
	}

	protected virtual void OnSelected(TabControlEventArgs args)
	{
		Selected.Invoke(this, args);
	}

	protected virtual void OnDeselected(TabControlEventArgs args)
	{
		Deselected.Invoke(this, args);
	}

	protected override void Dispose(bool disposing)
	{
		mSelectionGeneration.Advance();
		for (let page in mPages)
			Application.Backend.ForgetTabPage(this, page);
		mPages.Clear();
		mSelectedIndex = -1;
		base.Dispose(disposing);
	}

	protected internal override void DestroyHandle()
	{
		if (!IsHandleCreated)
			return;
		for (let page in mPages)
			Application.Backend.ForgetTabPage(this, page);
		base.DestroyHandle();
	}
}
