using System;
using System.Collections;
using System.Drawing;
using BeefForms.Backends;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace System.Windows.Forms;

extension ComboBox
{
	internal const int32 ArrowWidth = 18;
	internal const int32 ScrollWidth = 12;

	internal int TopIndex;
	internal int HighlightIndex { get; private set; } = -1;
	private bool mPressedList;
	internal int DropDownPageSize;

	private uint64 mSearchTime;
	private append String mSearch = .();
	private append List<SDLTextRenderer.TextTexture> mRowTextures = .();

	internal SDLTextRenderer.TextTexture GetRowTexture(int row)
	{
		while (mRowTextures.Count <= row)
			mRowTextures.Add(new .());
		return mRowTextures[row];
	}

	// Textures must be deleted while the owning window's GL context is current.
	internal void ReleaseRowTextures()
	{
		ClearAndDeleteItems!(mRowTextures);
	}

	private int32 EditWidth => Math.Max(0, Size.width - (DropDownStyle == .Simple ? 0 : ArrowWidth));
	internal Size EditSize => .(EditWidth, PreferredHeight);
	private bool ListVisible => IsPopupOpen || DropDownStyle == .Simple;
	private bool TrackingList => IsPopupOpen || mPressedList;

	internal Rectangle ListBounds
	{
		get
		{
			let origin = LocalToRootPoint(.(0, 0));
			if (DropDownStyle == .Simple)
				return .(origin.x, origin.y + PreferredHeight, Size.width, Math.Max(0, Size.height - PreferredHeight));

			let client = FindForm()?.ClientSize ?? Size;
			let width = Math.Min(client.width, Math.Max(Size.width, DropDownWidth));
			let x = Math.Clamp(origin.x, 0, client.width - width);
			let below = Math.Max(0, client.height - origin.y - Size.height);
			let above = Math.Max(0, origin.y);
			let up = below < ListHeight && above > below;
			let height = Math.Min(ListHeight, up ? above : below);
			return .(x, up ? origin.y - height : origin.y + Size.height, width, height);
		}
	}

	internal int VisibleRows => Math.Max(1, (ListBounds.Height - 2) / ItemHeight);
	internal int LastTopIndex => Math.Max(0, Items.Count - VisibleRows);

	internal void RevealItem(int index)
	{
		HighlightIndex = index;
		if (index >= 0)
			TopIndex = Math.Clamp(TopIndex, index - VisibleRows + 1, index);
		TopIndex = Math.Clamp(TopIndex, 0, LastTopIndex);
		Invalidate();
	}

	private int ItemAt(Point point)
	{
		let bounds = ListBounds;
		if (!bounds.Contains(point.x, point.y) || point.y <= bounds.Y || point.y >= bounds.Bottom - 1)
			return -1;
		if (LastTopIndex > 0 && point.x >= bounds.Right - ScrollWidth)
			return -1;
		let index = TopIndex + (point.y - bounds.Y - 1) / ItemHeight;
		return index < Items.Count ? index : -1;
	}

	protected internal override void OnMouseWheel_SDL(MouseEventArgs args)
	{
		if (!ListVisible && !Focused)
		{
			base.OnMouseWheel_SDL(args);
			return;
		}

		let snapshot = HandleGeneration;
		let scrollList = ListVisible;
		DispatchInput(.MouseWheel, args);
		if (args.Handled || args.Delta == 0 || !IsCurrentHandle(snapshot) || Items.IsEmpty)
			return;

		let rows = -args.Delta / 120;
		if (scrollList)
			ScrollList(rows);
		else
		{
			let index = Math.Clamp(SelectedIndex + rows, 0, Items.Count - 1);
			if (index != SelectedIndex)
				CommitSelection(index);
		}
	}

	private void ScrollList(int rows)
	{
		TopIndex = Math.Clamp(TopIndex + rows, 0, LastTopIndex);
		Invalidate();
	}

	internal void CommitSelection(int index)
	{
		let popup = IsPopupOpen;
		if (!NotifySelectionCommitted(index))
			return;
		if (popup)
		{
			let handle = HandleGeneration;
			CloseDropDown();
			if (!IsCurrentHandle(handle))
				return;
		}
		// Commit and close handlers can both replace the selection.
		ApplyListSelection(mSelectedIndex);
	}

	private void ApplyListSelection(int index)
	{
		let handle = HandleGeneration;
		RevealItem(index);
		NotifySelectionChanged(index);
		if (IsCurrentHandle(handle) && SelectedIndex == index && Focused && Text == SelectionText)
			SelectAll();
	}

	protected internal override void OnMouseMove_SDL(MouseEventArgs args, Point pointer)
	{
		if (ListVisible && ListBounds.Contains(pointer.x, pointer.y))
		{
			let index = ItemAt(pointer);
			if (mPressedList && DropDownStyle == .Simple && index >= 0)
				SetSelectionPreview(index);
			if (IsPopupOpen && HighlightIndex != index)
			{
				HighlightIndex = index;
				FindForm()?.SDLSession?.RequestRedraw();
			}
			args.Handled = true;
		}
		else if (TrackingList)
			args.Handled = true;
	}

	protected internal override void OnMouseDown_SDL(MouseEventArgs args, Point pointer)
	{
		let bounds = ListBounds;
		mPressedList = ListVisible && bounds.Contains(pointer.x, pointer.y);
		if (mPressedList)
		{
			if (LastTopIndex > 0 && pointer.x >= bounds.Right - ScrollWidth)
				ScrollList((pointer.y - bounds.Y) * LastTopIndex / Math.Max(1, bounds.Height - 1) - TopIndex);
			else
			{
				let index = ItemAt(pointer);
				if (DropDownStyle == .Simple && index >= 0)
					SetSelectionPreview(index);
				else
					HighlightIndex = index;
				Invalidate();
			}
			args.Handled = true;
			return;
		}

		if (DropDownStyle != .Simple && (DropDownStyle == .DropDownList || RootToLocalPoint(pointer).x >= EditWidth))
		{
			args.Handled = true;
			DroppedDown = !IsPopupOpen;
			return;
		}

		if (IsPopupOpen)
			DroppedDown = false;
	}

	protected internal override void OnPressEnded_SDL(Point pointer, bool performDefault)
	{
		let choose = performDefault && ListVisible && TrackingList;
		let simpleListPress = mPressedList && DropDownStyle == .Simple;
		mPressedList = false;
		SetSelectionPreview(null);
		if (choose)
		{
			let index = ItemAt(pointer);
			if (simpleListPress || index >= 0)
				CommitSelection(index);
		}
	}

	protected internal override void OnKeyDown_SDL(KeyEventArgs args, bool isRepeat)
	{
		let key = args.KeyCode;
		if (DropDownStyle != .Simple && (key == .F4 || (args.Alt && (key == .Up || key == .Down))))
		{
			args.Handled = true;
			if (!isRepeat)
				DroppedDown = !IsPopupOpen;
			return;
		}
		if (IsPopupOpen && (key == .Enter || key == .Escape))
		{
			args.Handled = true;
			if (key == .Enter && HighlightIndex >= 0 && HighlightIndex != SelectedIndex)
				CommitSelection(HighlightIndex);
			else if (key == .Enter && DropDownStyle == .DropDownList && SelectedIndex >= 0)
			{
				if (NotifySelectionCommitted(SelectedIndex))
					CloseDropDown();
			}
			else
				DroppedDown = false;
			return;
		}

		if (args.Control && DropDownStyle != .DropDownList && key != .Up && key != .Down)
			return;
		let current = IsPopupOpen ? HighlightIndex : SelectedIndex;
		int next;
		switch (key)
		{
		case .Up, .Down:
			next = current + (key == .Down ? 1 : -1);
		case .PageDown, .PageUp:
			let page = DropDownStyle == .Simple ? Math.Max(1, VisibleRows - 1) : DropDownPageSize;
			if (page == 0)
				return;
			next = current + (key == .PageDown ? page : -page);
		case .Home, .End:
			if (!IsPopupOpen && DropDownStyle != .DropDownList)
				return;
			next = key == .Home ? 0 : Items.Count - 1;
		default:
			return;
		}

		args.Handled = true;
		if (Items.IsEmpty)
			return;

		next = Math.Clamp(next, 0, Items.Count - 1);
		if (IsPopupOpen)
			NavigatePopup(next);
		else if (next != SelectedIndex)
			CommitSelection(next);
	}

	private void NavigatePopup(int index)
	{
		if (index == SelectedIndex)
			RevealItem(index);
		else
			ApplyListSelection(index);
	}

	protected internal override void OnTextInput_SDL(StringView text)
	{
		if (DropDownStyle != .DropDownList)
		{
			base.OnTextInput_SDL(text);
			return;
		}

		let now = SDL.GetTicks64();
		if (now - mSearchTime > 1000)
			mSearch.Clear();
		mSearchTime = now;
		mSearch.Append(text);

		let current = IsPopupOpen ? HighlightIndex : SelectedIndex;
		var index = FindString(mSearch, mSearch.Length == text.Length ? current : -1);
		if (index < 0)
		{
			mSearch.Set(text);
			index = FindString(text, current);
		}

		if (index >= 0)
		{
			if (!IsPopupOpen)
				CommitSelection(index);
			else
				NavigatePopup(index);
		}
	}
}
