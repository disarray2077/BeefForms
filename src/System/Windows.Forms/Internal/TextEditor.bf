using System.Text;
using BeefForms.Backends;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace System.Windows.Forms;

internal interface ITextEditorHost
{
	TextEditor Editor { get; }
	bool ReadOnly { get; }
	bool Multiline { get; }
	StringView LineBreak { get; }

	void CommitEdit(StringView text, int caret, bool userInput);
}

internal class TextEditor
{
	public readonly Control Owner;
	private readonly ITextEditorHost mHost;
	private int mAnchor, mCaret;
	private int mCachedAnchorUtf16, mCachedCaretUtf16;

	public this(Control owner)
	{
		Owner = owner;
		mHost = (ITextEditorHost)owner;
	}

	public StringView Text => Owner.Text;
	public bool ReadOnly => mHost.ReadOnly;
	public bool Multiline => mHost.Multiline;
	public StringView LineBreak => mHost.LineBreak;
	public int SelectionAnchor => mAnchor;
	public int Caret => mCaret;
	public int SelectionByteStart => Math.Min(mCaret, mAnchor);
	public int SelectionByteLength => Math.Abs(mCaret - mAnchor);
	public StringView SelectedText => Text.Substring(SelectionByteStart, SelectionByteLength);
	public int SelectionStart => TextEncodingHelper.ToUtf16Offset(Text, SelectionByteStart);
	public int SelectionLength => TextEncodingHelper.ToUtf16Offset(Text, SelectionByteStart + SelectionByteLength) - SelectionStart;

	public void CacheSelection(StringView text)
	{
		mCachedAnchorUtf16 = TextEncodingHelper.ToUtf16Offset(text, mAnchor);
		mCachedCaretUtf16 = TextEncodingHelper.ToUtf16Offset(text, mCaret);
	}

	// Unrealized text boxes retain their requested UTF-16 offsets across text changes.
	public void RestoreSelection()
	{
		mAnchor = TextEncodingHelper.ToUtf8Offset(Text, mCachedAnchorUtf16);
		mCaret = TextEncodingHelper.ToUtf8Offset(Text, mCachedCaretUtf16);
	}

	// Native selection reads and compound text edits must not echo an update to the backend.
	public void SetSelectionBytes(int anchor, int caret, StringView text)
	{
		mAnchor = TextEncodingHelper.CharacterBoundary(text, anchor);
		mCaret = TextEncodingHelper.CharacterBoundary(text, caret);
		CacheSelection(text);
	}

	public void SetSelectionUtf16(int start, int length, StringView text)
	{
		let textLength = UTF16.GetEncodedLen(text);
		let position = Math.Clamp(start, 0, textLength);
		let end = position + Math.Clamp(length, -position, textLength - position);
		SetSelectionBytes(TextEncodingHelper.ToUtf8Offset(text, position), TextEncodingHelper.ToUtf8Offset(text, end), text);
	}

	public void Select(int start, int length)
	{
		SetSelectionUtf16(start, length, Text);
		Owner.UpdateBackend(.Selection);
	}

	public void SelectAll()
	{
		SetSelectionBytes(0, Text.Length, Text);
		Owner.UpdateBackend(.Selection);
	}

	public void SetCaret(int position, bool extend)
	{
		SetSelectionBytes(extend ? mAnchor : position, position, Text);
		Owner.UpdateBackend(.Selection);
	}

	public void MoveCaret(bool forward, bool extend)
	{
		let position = !extend && SelectionByteLength > 0
			? SelectionByteStart + (forward ? SelectionByteLength : 0)
			: TextEncodingHelper.AdjacentPosition(Text, mCaret, forward, Multiline);
		SetCaret(position, extend);
	}

	public void MoveToLineBoundary(bool end, bool extend)
	{
		let position = end ? (Multiline ? Text.LineEnd(mCaret) : Text.Length)
			: (Multiline ? Text.LineStart(mCaret) : 0);
		SetCaret(position, extend);
	}

	public void ReplaceRange(int start, int end, StringView value, bool userInput = true)
	{
		if (ReadOnly)
			return;
		let text = scope String(Text, 0, start);
		text.Append(value);
		text.Append(Text, end);
		mHost.CommitEdit(text, start + value.Length, userInput);
	}

	public void ReplaceSelection(StringView value, bool userInput = true)
	{
		ReplaceRange(SelectionByteStart, SelectionByteStart + SelectionByteLength, value, userInput);
	}

	public void DeleteText(bool backward)
	{
		if (SelectionByteLength > 0)
		{
			ReplaceSelection("");
			return;
		}

		let adjacent = TextEncodingHelper.AdjacentPosition(Text, mCaret, !backward, Multiline);
		if (adjacent != mCaret)
			ReplaceRange(Math.Min(mCaret, adjacent), Math.Max(mCaret, adjacent), "");
	}
}
