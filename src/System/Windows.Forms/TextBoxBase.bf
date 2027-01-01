using BeefForms.Backends;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace System.Windows.Forms;

public class TextBoxBase : Control, ITextEditorHost
{
	internal readonly append TextEditor Editor = .(this);
	private bool mMultiline;
	private int32 mRequestedHeight;
	public ref Event<EventHandler> MultilineChanged { get; set; } ~ _.Dispose();

	protected virtual void OnMultilineChanged(EventArgs args)
	{
		MultilineChanged.Invoke(this, args);
	}

	protected internal virtual StringView LineBreak => "\r\n";
	public virtual bool Multiline
	{
		get => mMultiline;
		set
		{
			if (mMultiline == value)
				return;
			mMultiline = value;
			{
				let updating = UpdatingText;
				UpdatingText = true;
				defer { UpdatingText = updating; }
				UpdateBackend(.Multiline);
			}
			if (IsDisposingOrDisposed)
				return;
			let height = AutoSize && !Multiline ? Application.Backend.GetTextBoxHeight(this) : mRequestedHeight;
			SetLayoutBounds(Location, .(Size.width, height), true);
			base.UpdateAutoSize();
			OnMultilineChanged(.Empty);
		}
	}

	protected override void RestoreSpecifiedSize()
	{
		SetLayoutBounds(Location, .(Size.width, mRequestedHeight), true);
	}

	protected internal override bool SelfAutoSize => true;

	public override System.Drawing.Size GetPreferredSize(System.Drawing.Size proposedSize)
	{
		let border = BorderWidth * 2;
		System.Drawing.Size constraints = .(proposedSize.width > border ? proposedSize.width - border : 0,
			proposedSize.height > border ? proposedSize.height - border : 0);
		let text = Application.Backend.MeasureText(this, Multiline ? constraints : default);
		return .(text.width + border, Math.Max(text.height + border,
			Application.Backend.GetTextBoxHeight(this)));
	}

	protected override void UpdateAutoSize()
	{
		if (AutoSize && !Multiline)
			SetLayoutBounds(Location, .(Size.width, Application.Backend.GetTextBoxHeight(this)), true);
		base.UpdateAutoSize();
	}

	public this()
	{
		TabStop = true;
		BorderStyle = .Fixed3D;
		AutoSize = true;
		mRequestedHeight = Size.height;
	}

	public override System.Drawing.Size Size
	{
		get => base.Size;
		set
		{
			mRequestedHeight = value.height;
			var size = value;
			if (AutoSize && !Multiline)
				size.height = Application.Backend.GetTextBoxHeight(this);
			base.Size = size;
		}
	}

	private bool mReadOnly;
	public bool ReadOnly
	{
		get => mReadOnly;
		set
		{
			mReadOnly = value;
			UpdateBackend(.ReadOnly);
		}
	}

	/// Selection positions and lengths use UTF-16 code units.
	public int SelectionStart
	{
		get => Editor.SelectionStart;
		set
		{
			if (value < 0)
				Runtime.FatalError("SelectionStart must not be negative");
			Select(value, SelectionLength);
		}
	}
	public int SelectionLength
	{
		get => Editor.SelectionLength;
		set
		{
			if (value < 0)
				Runtime.FatalError("SelectionLength must not be negative");
			Select(SelectionStart, value);
		}
	}
	internal bool UpdatingText { get; private set; }

	public override StringView Text
	{
		get => base.Text;
		set
		{
			if (!SetTextValue(value))
				return;
			if (IsHandleCreated)
				Editor.SetSelectionBytes(0, 0, Text);
			else
				Editor.RestoreSelection();
			PublishEdit(changed: true, forceNotification: false);
		}
	}

	TextEditor ITextEditorHost.Editor => Editor;
	StringView ITextEditorHost.LineBreak => LineBreak;

	void ITextEditorHost.CommitEdit(StringView text, int caret, bool userInput)
	{
		let changed = SetTextValue(text);
		Editor.SetSelectionBytes(caret, caret, Text);
		PublishEdit(changed, userInput);
	}

	private void PublishEdit(bool changed, bool forceNotification)
	{
		UpdatingText = true;
		if (changed)
			UpdateBackend(.Text);
		UpdateBackend(.Selection);
		UpdatingText = false;

		// No selection writes after notification: reentrant handlers own their final state.
		if (changed || forceNotification)
			NotifyTextChanged();
	}

	/// Selects text by UTF-16 indices; positions inside surrogate pairs snap to the character's start.
	public void Select(int start, int length)
	{
		Editor.Select(start, length);
	}

	public void SelectAll()
	{
		Editor.SelectAll();
	}

	protected internal override void CreateHandle()
	{
		base.CreateHandle();
		if (IsHandleCreated)
			Editor.CacheSelection(Text);
	}
}
