using System.Drawing;
using BeefForms.Backends;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace System.Windows.Forms;

public enum ComboBoxStyle
{
	Simple,
	DropDown,
	DropDownList
}

public class ComboBox : ListControl, ITextEditorHost
{
	// Appending the collection would create a type layout cycle through its owner :(
	public readonly ObjectCollection Items ~ delete _;
	internal readonly append TextEditor Editor = .(this);

	private int mSelectedIndex = -1;
	private int? mPreviewSelectedIndex;
	private ComboBoxStyle mStyle = .DropDown;

	private enum DropDownState
	{
		Closed,
		Opening,
		Open
	}

	private DropDownState mDropDownState;
	private bool mSimpleListCreated;
	private bool mCommitting;
	private Generation mStyleGeneration;
	private bool mSorted, mItemsDirty;
	private int mUpdateDepth;
	private int32 mMaxDropDownItems = 8;
	private int32 mDropDownWidth;
	private int32 mRequestedHeight = 150;
	private Generation mSelectionGeneration;

	public ref Event<EventHandler> SelectedIndexChanged { get; set; } ~ _.Dispose();
	public ref Event<EventHandler> SelectionChangeCommitted { get; set; } ~ _.Dispose();
	public ref Event<EventHandler> DropDown { get; set; } ~ _.Dispose();
	public ref Event<EventHandler> DropDownClosed { get; set; } ~ _.Dispose();
	public ref Event<EventHandler> DropDownStyleChanged { get; set; } ~ _.Dispose();
	public ref Event<EventHandler> TextUpdate { get; set; } ~ _.Dispose();

	public this()
	{
		Items = new .(this);
		TabStop = true;
		Size = .(121, mRequestedHeight);
	}

	public ~this()
	{
		if (!IsDisposed)
			Dispose();
		DestroyHandle();
	}

	public ComboBoxStyle DropDownStyle
	{
		get => mStyle;
		set
		{
			if (mStyle == value || IsDisposingOrDisposed)
				return;
			mStyle = value;
			mStyleGeneration.Advance();
			let transition = mStyleGeneration;
			CloseDropDown();
			if (IsDisposingOrDisposed || !mStyleGeneration.IsCurrent(transition))
				return;

			let focused = Focused;
			SetLayoutBounds(Location, .(Size.width, mRequestedHeight), true);
			if (IsDisposingOrDisposed || !mStyleGeneration.IsCurrent(transition))
				return;
			RecreateHandle();
			if (focused && mStyleGeneration.IsCurrent(transition))
				Focus();
			if (!IsDisposingOrDisposed && mStyleGeneration.IsCurrent(transition))
				OnDropDownStyleChanged(.Empty);
		}
	}

	public bool DroppedDown
	{
		get => IsPopupOpen || (mStyle == .Simple && mSimpleListCreated && IsHandleCreated);
		set
		{
			if (mStyle == .Simple || IsDisposingOrDisposed)
				return;
			if (value)
				OpenDropDown();
			else
				CloseDropDown();
		}
	}

	internal bool IsPopupOpen => mDropDownState == .Open;
	internal bool IsOpeningDropDown => mDropDownState == .Opening;

	private void OpenDropDown()
	{
		if (mDropDownState != .Closed || !CanSelect)
			return;
		if (!IsHandleCreated)
			CreateHandle();
		if (!IsHandleCreated || IsDisposingOrDisposed || mStyle == .Simple || mDropDownState != .Closed || !CanSelect)
			return;

		let handle = HandleGeneration;
		mDropDownState = .Opening;
		OnDropDown(.Empty);
		if (!IsCurrentHandle(handle) || !IsOpeningDropDown)
			return;
		let opened = CanSelect && Application.Backend.TryOpenComboDropDown(this);
		if (IsCurrentHandle(handle) && IsOpeningDropDown)
			mDropDownState = opened ? .Open : .Closed;
	}

	private void CloseDropDown()
	{
		if (IsOpeningDropDown)
		{
			mDropDownState = .Closed;
			return;
		}
		if (!IsPopupOpen)
			return;
		let handle = HandleGeneration;
		mDropDownState = .Closed;
		UpdateBackend(.CloseDropDown);
		if (IsCurrentHandle(handle) && mDropDownState == .Closed)
			OnDropDownClosed(.Empty);
	}

	internal void NotifyDropDown(bool open)
	{
		if (!IsHandleCreated || mStyle == .Simple || IsOpeningDropDown || IsPopupOpen == open)
			return;
		mDropDownState = open ? .Open : .Closed;
		if (open)
			OnDropDown(.Empty);
		else
			OnDropDownClosed(.Empty);
	}

	protected internal override void CreateHandle()
	{
		if (!IsHandleCreated && !IsDisposed)
		{
			mSimpleListCreated = mStyle == .Simple;
			if ((mStyle == .DropDownList || mSelectedIndex >= 0) && Text != SelectionText)
			{
				SetDisplayText(SelectionText);
				mSelectionGeneration.Advance();
			}
		}
		base.CreateHandle();
	}

	protected internal override void DestroyHandle()
	{
		mPreviewSelectedIndex = null;
		mSimpleListCreated = false;
		mDropDownState = .Closed;
		base.DestroyHandle();
	}

	public int32 MaxDropDownItems
	{
		get => mMaxDropDownItems;
		set
		{
			if (value < 1 || value > 100)
				Runtime.FatalError("MaxDropDownItems must be between 1 and 100");
			mMaxDropDownItems = value;
			UpdateBackend(.Bounds);
		}
	}

	public int32 DropDownWidth
	{
		get => mDropDownWidth == 0 ? Size.width : mDropDownWidth;
		set
		{
			if (value < 1)
				Runtime.FatalError("DropDownWidth must be positive");
			mDropDownWidth = value;
			UpdateBackend(.Bounds);
		}
	}

	public int32 ItemHeight => Application.Backend.GetFontHeight(this);
	public int32 PreferredHeight => ItemHeight + 8;
	internal int32 ListHeight => (int32)Math.Clamp(Items.Count, 1, MaxDropDownItems) * ItemHeight + 2;

	public override Size GetPreferredSize(Size proposedSize)
		=> .(Size.width, PreferredHeight);

	protected override void SetBoundsCore(Point location, Size size, bool updateAnchors, bool updateSpecifiedSize = false)
	{
		var size;
		if (updateSpecifiedSize)
			mRequestedHeight = size.height;
		if (mStyle != .Simple)
			size.height = PreferredHeight;
		base.SetBoundsCore(location, size, updateAnchors, updateSpecifiedSize);
	}

	protected override void UpdateAutoSize()
	{
		if (mStyle != .Simple && Size.height != PreferredHeight)
			SetLayoutBounds(Location, Size, true);
		base.UpdateAutoSize();
	}

	public bool Sorted
	{
		get => mSorted;
		set
		{
			if (value == mSorted)
				return;
			mSorted = value;
			if (value)
				Items.Sort();
			ItemsChanged();
			SelectedIndex = -1;
		}
	}

	public void BeginUpdate()
	{
		mUpdateDepth++;
	}

	public void EndUpdate()
	{
		if (mUpdateDepth == 0)
			return;
		mUpdateDepth--;
		if (mUpdateDepth == 0 && mItemsDirty)
			ItemsChanged();
	}

	private void ItemsChanged()
	{
		mPreviewSelectedIndex = null;
		mSelectionGeneration.Advance();
		mItemsDirty = mUpdateDepth > 0;
		if (!mItemsDirty)
			UpdateBackend(.Items);
	}

	public override int SelectedIndex
	{
		get => mPreviewSelectedIndex ?? mSelectedIndex;
		set => ChangeSelection(value);
	}

	public Object SelectedItem
	{
		get => SelectedIndex < 0 ? null : Items[SelectedIndex];
		set
		{
			let index = Items.IndexOf(value);
			if (value == null || index >= 0)
				SelectedIndex = index;
		}
	}

	private StringView SelectionText => mSelectedIndex < 0 ? "" : Items.TextAt(mSelectedIndex);

	private void ChangeSelection(int index, bool replacement = false)
	{
		if (index < -1 || index >= Items.Count)
			Runtime.FatalError("SelectedIndex is outside the ComboBox collection");
		SetSelectionPreview(null);
		if (index == mSelectedIndex && !replacement)
			return;

		mSelectedIndex = index;
		mSelectionGeneration.Advance();
		let changed = SetDisplayText(SelectionText, selectAll: mStyle == .Simple && Focused);
		if (replacement)
			ItemsChanged();
		else if (!mItemsDirty)
			UpdateBackend(.Value);
		PublishSelection(changed || IsHandleCreated);
	}

	private void PublishSelection(bool textChanged)
	{
		let snapshot = mSelectionGeneration;
		if (textChanged)
			NotifyTextChanged();
		if (!IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(snapshot))
			OnSelectedIndexChanged(.Empty);
	}

	// The list has already moved at CBN_SELENDOK, but the edit still shows its old text.
	internal bool NotifySelectionCommitted(int index)
	{
		if (mCommitting || index < -1 || index >= Items.Count)
			return false;
		let handle = HandleGeneration;
		mSelectedIndex = index;
		mSelectionGeneration.Advance();
		if (mStyle == .DropDownList)
			SetDisplayText(SelectionText);
		mCommitting = true;
		OnSelectionChangeCommitted(.Empty);
		mCommitting = false;
		return IsCurrentHandle(handle);
	}

	internal void NotifySelectionChanged(int index)
	{
		if (index < -1 || index >= Items.Count)
			return;
		mSelectedIndex = index;
		mSelectionGeneration.Advance();
		let changed = Text != SelectionText;
		if (changed)
		{
			SetDisplayText(SelectionText);
			if (mStyle != .DropDownList)
				UpdateBackend(.Text);
		}
		PublishSelection(changed && mStyle != .DropDownList);
	}

	internal void SetSelectionPreview(int? index)
	{
		if (mPreviewSelectedIndex == index)
			return;
		mPreviewSelectedIndex = index;
		Invalidate();
	}

	public override StringView Text
	{
		get => base.Text;
		set
		{
			if (value == Text)
				return;
			var index = FindItem(value, -1, true, false);
			if (index < 0)
				index = FindStringExact(value);
			if (mStyle == .DropDownList && !IsHandleCreated && index < 0 && !value.IsEmpty)
				return;

			if (mStyle != .DropDownList || !IsHandleCreated)
			{
				SetDisplayText(value);
				UpdateBackend(.Text);
			}
			mSelectionGeneration.Advance();
			let snapshot = mSelectionGeneration;
			NotifyTextChanged();
			if (index >= 0 && !IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(snapshot))
				SelectedIndex = index;
		}
	}

	private bool SetDisplayText(StringView value, bool selectAll = false)
	{
		let changed = SetTextValue(value);
		Editor.SetSelectionBytes(0, selectAll ? Text.Length : 0, Text);
		return changed;
	}

	TextEditor ITextEditorHost.Editor => mStyle == .DropDownList ? null : Editor;
	bool ITextEditorHost.ReadOnly => mStyle == .DropDownList;
	bool ITextEditorHost.Multiline => false;
	StringView ITextEditorHost.LineBreak => "";

	void ITextEditorHost.CommitEdit(StringView text, int caret, bool userInput)
	{
		let changed = SetTextValue(text);
		Editor.SetSelectionBytes(caret, caret, Text);
		if (!changed)
		{
			UpdateBackend(.Selection);
			return;
		}

		PublishEdit(userInput, .Text);
	}

	internal void NotifyEdit(StringView value)
	{
		if (SetTextValue(value))
			PublishEdit(true, .Paint);
	}

	private void PublishEdit(bool userInput, ControlChange change)
	{
		mPreviewSelectedIndex = null;
		mSelectedIndex = -1;
		mSelectionGeneration.Advance();
		UpdateBackend(change);
		if (!userInput)
		{
			NotifyTextChanged();
			return;
		}

		let snapshot = mSelectionGeneration;
		OnTextUpdate(.Empty);
		if (!IsDisposingOrDisposed && mSelectionGeneration.IsCurrent(snapshot))
			NotifyTextChanged();
	}

	public StringView SelectedText
	{
		get => mStyle == .DropDownList ? "" : Editor.SelectedText;
		set
		{
			if (mStyle != .DropDownList)
				Editor.ReplaceSelection(value, userInput: false);
		}
	}

	public int SelectionStart
	{
		get => mStyle == .DropDownList ? 0 : Editor.SelectionStart;
		set
		{
			if (value < 0)
				Runtime.FatalError("SelectionStart must not be negative");
			Select(value, SelectionLength);
		}
	}

	public int SelectionLength
	{
		get => mStyle == .DropDownList ? 0 : Editor.SelectionLength;
		set => Select(SelectionStart, value);
	}

	public void Select(int start, int length)
	{
		if (mStyle == .DropDownList)
			return;
		Editor.Select(start, length);
	}

	public void SelectAll()
	{
		if (mStyle == .DropDownList)
			return;
		Editor.SelectAll();
	}

	public int FindString(StringView text, int startIndex = -1)
		=> FindItem(text, startIndex, false, true);

	public int FindStringExact(StringView text, int startIndex = -1)
		=> FindItem(text, startIndex, true, true);

	private int FindItem(StringView text, int startIndex, bool exact, bool ignoreCase)
	{
		if (Items.IsEmpty || text.IsNull)
			return -1;
		if (startIndex < -1 || startIndex >= Items.Count)
			Runtime.FatalError("Search start index is outside the ComboBox collection");

		for (int offset < Items.Count)
		{
			let index = (startIndex + 1 + offset) % Items.Count;
			let item = Items.TextAt(index);
			if (exact ? item.Equals(text, ignoreCase) : item.StartsWith(text, .OrdinalIgnoreCase))
				return index;
		}
		return -1;
	}

	protected override void OnSelectedIndexChanged(EventArgs args)
	{
		base.OnSelectedIndexChanged(args);
		if (!IsDisposingOrDisposed)
			SelectedIndexChanged.Invoke(this, args);
	}

	protected virtual void OnSelectionChangeCommitted(EventArgs args)
	{
		SelectionChangeCommitted.Invoke(this, args);
	}

	protected virtual void OnDropDown(EventArgs args)
	{
		DropDown.Invoke(this, args);
	}

	protected virtual void OnDropDownClosed(EventArgs args)
	{
		DropDownClosed.Invoke(this, args);
	}

	protected virtual void OnDropDownStyleChanged(EventArgs args)
	{
		DropDownStyleChanged.Invoke(this, args);
	}

	protected virtual void OnTextUpdate(EventArgs args)
	{
		TextUpdate.Invoke(this, args);
	}
}
