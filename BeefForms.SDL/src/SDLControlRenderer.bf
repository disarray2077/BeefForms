using System;
using System.Drawing;
using System.Windows;
using System.Windows.Forms;

using internal System.Windows.Forms;
using internal System.Drawing;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

internal class SDLControlRenderer
{
	private const float ControlBorderShade = 0.68f;

	public struct PaintState : this(bool Focused, bool Hovered, bool Pressed, uint64 Ticks);

	private SDLCanvas mCanvas;
	private SDLTextRenderer mText;
	private SDLTextService mTextService;

	public this(SDLCanvas canvas, SDLTextRenderer text, SDLTextService textService)
	{
		mCanvas = canvas;
		mText = text;
		mTextService = textService;
	}

	private void Text(Control control, int x, int y)
	{
		mText.Draw(control, x, y, control.IsEffectivelyEnabled ? 0f : 109f / 255);
	}

	public void PaintControl(Control control, Rectangle bounds, Rectangle clip, PaintState state)
	{
		mCanvas.Clip(clip);
		let enabled = control.IsEffectivelyEnabled;
		let lineHeight = mTextService.LineHeight(control);
		if (control is ScrollableControl || control is GroupBox)
			mCanvas.Fill(bounds, 240f / 255, 240f / 255, 240f / 255);
		if (let tabs = control as TabControl)
			PaintTabs(tabs, bounds, clip, state);
		else if (let checkBox = control as CheckBox)
		{
			int32 side = Math.Min(13, Math.Max(0, bounds.Height));
			let indicator = Rectangle(bounds.X, bounds.Y + (bounds.Height - side) / 2, side, side);
			mCanvas.Fill(indicator, 1, 1, 1);
			mCanvas.Border(indicator, enabled ? 0.45f : 0.7f, enabled ? 0.45f : 0.7f, enabled ? 0.45f : 0.7f);
			if (checkBox.Checked)
			{
				for (int32 x < Math.Max(0, side - 4))
				{
					let y = x < 3 ? x : 6 - x;
					mCanvas.Fill(.(indicator.X + x + 2, indicator.Y + side / 2 + y - 1, 2, 2), 0.15f, 0.4f, 0.65f);
				}
			}
			Text(control, bounds.X + side + 4, bounds.Y + (bounds.Height - lineHeight) / 2);
			if (state.Focused)
				mCanvas.Border(bounds, 0.35f, 0.5f, 0.7f);
		}
		else if (let radio = control as RadioButton)
		{
			int32 side = Math.Min(13, Math.Max(0, bounds.Height));
			let indicator = Rectangle(bounds.X, bounds.Y + (bounds.Height - side) / 2, side, side);
			let shade = enabled ? 0.45f : 0.7f;
			mCanvas.FillEllipse(indicator, shade, shade, shade);
			mCanvas.FillEllipse(.(indicator.X + 1, indicator.Y + 1, side - 2, side - 2), 1, 1, 1);
			if (radio.Checked)
				mCanvas.FillEllipse(.(indicator.X + 4, indicator.Y + 4, side - 8, side - 8), shade, shade, shade);
			Text(control, bounds.X + side + 4, bounds.Y + (bounds.Height - lineHeight) / 2);
			if (state.Focused)
				mCanvas.Border(bounds, 0.35f, 0.5f, 0.7f);
		}
		else if (let button = control as Button)
		{
			let pressed = button.SpacePressed || (state.Pressed && state.Hovered);
			let shade = pressed ? 0.9f : enabled && state.Hovered ? 0.96f : 253f / 255;
			if (state.Focused)
				mCanvas.RoundedFill(bounds, 0, 120f / 255, 215f / 255);
			else
				mCanvas.RoundedFill(bounds, enabled ? 0.8f : 0.9f, enabled ? 0.8f : 0.9f, enabled ? 0.8f : 0.9f);
			mCanvas.RoundedFill(.(bounds.X + 1, bounds.Y + 1, bounds.Width - 2, bounds.Height - 2), shade, shade, shade);
			let textWidth = mTextService.Measure(control, control.Text);
			Text(control, bounds.X + (bounds.Width - textWidth) / 2, bounds.Y + (bounds.Height - lineHeight) / 2);
		}
		else if (let progress = control as ProgressBar)
			PaintProgressBar(progress, bounds, clip, state.Ticks);
		else if (let combo = control as ComboBox)
			PaintCombo(combo, bounds, clip, state);
		else if (let textBox = control as TextBoxBase)
			PaintEditor(textBox.Editor, bounds, clip, state, textBox.BorderStyle != .None);
		else if (control is GroupBox)
		{
			mCanvas.Border(.(bounds.X, bounds.Y + lineHeight / 2, bounds.Width, bounds.Height - lineHeight / 2), 0.7f, 0.7f, 0.72f);
			mCanvas.Fill(.(bounds.X + 7, bounds.Y, mTextService.Measure(control, control.Text) + 6, lineHeight), 240f / 255, 240f / 255, 240f / 255);
			Text(control, bounds.X + 10, bounds.Y);
		}
		else if (let label = control as Label)
			PaintLabel(label, bounds);
		else if (control.BorderStyle != .None)
			mCanvas.Border(bounds, 100f / 255, 100f / 255, 100f / 255);
	}

	private void PaintTabs(TabControl tabs, Rectangle bounds, Rectangle clip, PaintState state)
	{
		const float background = 240f / 255;
		mCanvas.Fill(bounds, background, background, background);
		let body = tabs.TabDisplayRectangle;
		let frame = Rectangle(bounds.X, bounds.Y + body.Y - 2, Math.Max(0, bounds.Width), Math.Max(0, bounds.Height - body.Y + 2));
		if (frame.Width >= 2 && frame.Height >= 2)
			mCanvas.Border(frame, ControlBorderShade, ControlBorderShade, ControlBorderShade);
		let overflow = tabs.HeadersOverflow;
		let headerWidth = Math.Max(0, bounds.Width - (overflow ? TabControl.HeaderButtonsWidth : 0));
		mCanvas.Clip(clip.Intersect(.(bounds.X, bounds.Y, headerWidth, body.Y)));

		int32 x = 2 - tabs.HeaderOffset;
		Rectangle selectedHeader = default;
		int32 selectedTextWidth = 0;
		for (int i < tabs.TabCount)
		{
			let textWidth = mTextService.Measure(tabs, tabs.TabPages[i].Text);
			let header = Rectangle(x, 2, tabs.GetHeaderWidth(textWidth), tabs.HeaderHeight);
			x = header.Right;
			if (i == tabs.SelectedIndex)
			{
				selectedHeader = header;
				selectedTextWidth = textWidth;
			}
			else
				PaintTabHeader(tabs, i, header, textWidth, bounds, state);
		}
		if (tabs.SelectedIndex >= 0 && tabs.SelectedIndex < tabs.TabCount)
			PaintTabHeader(tabs, tabs.SelectedIndex, selectedHeader, selectedTextWidth, bounds, state);
		mCanvas.Clip(clip);

		if (overflow)
		{
			let top = bounds.Y + 2;
			let height = tabs.HeaderHeight;
			let left = bounds.Right - TabControl.HeaderButtonsWidth;
			mCanvas.Fill(.(left, top, TabControl.HeaderButtonsWidth, height), background, background, background);
			for (int32 button < 2)
			{
				let buttonX = left + button * TabControl.HeaderButtonWidth;
				mCanvas.Border(.(buttonX, top, TabControl.HeaderButtonWidth, height), 0.7f, 0.7f, 0.7f);
				for (int32 i < 4)
					mCanvas.Fill(.(buttonX + (button == 0 ? 5 + i : 10 - i), top + height / 2 - i, 1, i * 2 + 1), 0.2f, 0.2f, 0.2f);
			}
		}
	}

	private void PaintTabHeader(TabControl tabs, int index, Rectangle header, int32 textWidth, Rectangle bounds, PaintState state)
	{
		const float background = 240f / 255;
		var header;
		header.X += bounds.X;
		header.Y += bounds.Y;
		let selected = index == tabs.SelectedIndex;
		if (selected)
		{
			header.X -= 2;
			header.Y -= 2;
			header.Width += 4;
			header.Height += 4;
		}
		mCanvas.Fill(header, background, background, background);
		let border = selected ? ControlBorderShade : 0.8f;
		mCanvas.Border(header, border, border, border);
		if (selected)
			mCanvas.Fill(.(header.X + 1, header.Bottom - 2, header.Width - 2, 2), background, background, background);
		let textY = header.Y + (header.Height - mTextService.LineHeight(tabs)) / 2;
		mText.Draw(tabs.TabPages[index], header.X + (header.Width - textWidth) / 2, textY,
			tabs.IsEffectivelyEnabled ? 0f : 109f / 255, tabs);
		if (selected && state.Focused)
		{
			let focus = Rectangle(header.X + 4, header.Y + 4, Math.Max(0, header.Width - 8), Math.Max(0, header.Height - 8));
			for (int32 x = focus.X; x < focus.Right; x += 2)
			{
				mCanvas.Fill(.(x, focus.Y, 1, 1), 0, 0, 0);
				mCanvas.Fill(.(x, focus.Bottom - 1, 1, 1), 0, 0, 0);
			}
			for (int32 y = focus.Y; y < focus.Bottom; y += 2)
			{
				mCanvas.Fill(.(focus.X, y, 1, 1), 0, 0, 0);
				mCanvas.Fill(.(focus.Right - 1, y, 1, 1), 0, 0, 0);
			}
		}
	}

	public void PaintScrollbars(Control control, Rectangle bounds, Rectangle clip)
	{
		int32 border = (control is Form) ? 0 : control.BorderWidth;
		if (let scrollable = control as ScrollableControl)
		{
			mCanvas.Clip(clip);
			for (let horizontal in scope bool[](true, false))
			{
				var track = scrollable.ScrollTrack(horizontal);
				if (track.Width == 0 || track.Height == 0)
					continue;
				var thumb = scrollable.ScrollThumb(horizontal);
				track.X += bounds.X + border; track.Y += bounds.Y + border;
				thumb.X += bounds.X + border; thumb.Y += bounds.Y + border;
				mCanvas.Fill(track, 0.88f, 0.89f, 0.90f);
				mCanvas.Fill(thumb, 0.58f, 0.60f, 0.64f);
			}
		}
	}

	private void PaintCombo(ComboBox combo, Rectangle bounds, Rectangle clip, PaintState state)
	{
		let size = combo.EditSize;
		let field = Rectangle(bounds.X, bounds.Y, bounds.Width, size.height);
		let edit = Rectangle(field.X, field.Y, size.width, size.height);

		let enabled = combo.IsEffectivelyEnabled;
		if (combo.DropDownStyle == .DropDownList)
		{
			let shade = enabled ? 1f : 0.94f;
			mCanvas.Fill(edit, shade, shade, shade);
			mCanvas.Clip(clip.Intersect(edit));
			Text(combo, field.X + 4, field.Y + 4);
		}
		else
			PaintEditor(combo.Editor, edit, clip, state, drawBorder: true);

		mCanvas.Clip(clip);

		if (combo.DropDownStyle != .Simple)
		{
			let button = Rectangle(edit.Right, field.Y, ComboBox.ArrowWidth, field.Height);
			let shade = combo.IsPopupOpen ? 0.84f : (state.Hovered && enabled ? 0.9f : 0.95f);
			mCanvas.Fill(button, shade, shade, shade);

			const int32 arrowHeight = 4;
			const int32 arrowWidth = arrowHeight * 2 - 1;
			let x = button.X + (button.Width - arrowWidth) / 2;
			let y = button.Y + (button.Height - arrowHeight) / 2;
			for (int32 i < arrowHeight)
				mCanvas.Fill(.(x + i, y + i, arrowWidth - i * 2, 1), 0.3f, 0.3f, 0.3f);
		}

		if (state.Focused)
			mCanvas.Border(field, 0, 120f / 255, 215f / 255);
		else
			mCanvas.Border(field, ControlBorderShade, ControlBorderShade, ControlBorderShade);

		if (combo.DropDownStyle == .Simple)
			PaintComboList(combo, clip);
	}

	public void PaintComboList(ComboBox combo, Rectangle parentClip)
	{
		let bounds = combo.ListBounds;
		let clip = bounds.Intersect(parentClip);
		if (clip.Width < 1 || clip.Height < 1)
			return;

		mCanvas.Clip(clip);
		mCanvas.Fill(bounds, 1, 1, 1);

		let last = combo.LastTopIndex;
		let width = Math.Max(0, bounds.Width - 2 - (last > 0 ? ComboBox.ScrollWidth : 0));
		let height = combo.ItemHeight;
		let enabled = combo.IsEffectivelyEnabled;
		let selected = combo.IsPopupOpen ? combo.HighlightIndex : combo.SelectedIndex;

		for (int row < combo.Items.Count - combo.TopIndex)
		{
			let y = bounds.Y + 1 + (int32)row * height;
			if (y >= bounds.Bottom - 1)
				break;

			let item = Rectangle(bounds.X + 1, y, width, height);
			mCanvas.Clip(clip.Intersect(item));

			let index = combo.TopIndex + row;
			let highlighted = index == selected;
			if (highlighted)
				mCanvas.Fill(item, 0, 120f / 255, 215f / 255);
			let shade = highlighted ? 1f : (enabled ? 0f : 0.45f);
			mText.Draw(combo.GetRowTexture(row), combo.Items.TextAt(index), combo, item.X + 3, y, shade);
		}

		mCanvas.Clip(clip);

		if (last > 0)
		{
			let track = Rectangle(bounds.Right - ComboBox.ScrollWidth, bounds.Y + 1, ComboBox.ScrollWidth - 1, bounds.Height - 2);
			let thumb = Math.Min(track.Height, Math.Max(8, (int32)(track.Height * combo.VisibleRows / combo.Items.Count)));
			let offset = (int32)((track.Height - thumb) * combo.TopIndex / last);
			mCanvas.Fill(track, 0.94f, 0.94f, 0.94f);
			mCanvas.Fill(.(track.X + 2, track.Y + offset, track.Width - 4, thumb), 0.6f, 0.6f, 0.6f);
		}

		mCanvas.Border(bounds, 0.5f, 0.5f, 0.5f);
	}

	private void PaintEditor(TextEditor editor, Rectangle bounds, Rectangle parentClip, PaintState state, bool drawBorder)
	{
		const int32 textInset = SDLTextService.EditorTextInset;
		let background = editor.ReadOnly ? 240f / 255 : 1f;
		mCanvas.Fill(bounds, background, background, background);
		if (drawBorder)
		{
			if (state.Focused)
				mCanvas.Border(bounds, 0, 120f / 255, 215f / 255);
			else
				mCanvas.Border(bounds, ControlBorderShade, ControlBorderShade, ControlBorderShade);
		}
		let clip = parentClip.Intersect(.(bounds.X + 2, bounds.Y + 2, Math.Max(0, bounds.Width - 4), Math.Max(0, bounds.Height - 4)));
		mCanvas.Clip(clip);
		if (state.Focused)
		{
			let lineHeight = mTextService.LineHeight(editor.Owner);
			if (editor.SelectionByteLength > 0)
			{
				int start = editor.SelectionByteStart;
				let end = start + editor.SelectionByteLength;
				while (start < end)
				{
					var lineEnd = editor.Multiline ? editor.Text.IndexOf('\n', start) : -1;
					if (lineEnd < 0 || lineEnd > end)
						lineEnd = end;
					let a = mTextService.TextPosition(editor, start);
					let b = mTextService.TextPosition(editor, lineEnd);
					mCanvas.Fill(.(bounds.X + textInset + a.x - editor.ScrollX, bounds.Y + textInset + a.y - editor.ScrollY,
						Math.Max(2, b.x - a.x), lineHeight), 0.65f, 0.8f, 1);
					start = lineEnd + 1;
				}
			}
			if (!editor.ReadOnly && editor.IsCaretVisible(state.Ticks))
			{
				let caret = mTextService.TextPosition(editor, editor.Caret);
				mCanvas.Fill(.(bounds.X + textInset + caret.x - editor.ScrollX, bounds.Y + textInset + caret.y - editor.ScrollY,
					1, lineHeight), 0.1f, 0.1f, 0.1f);
			}
		}
		Text(editor.Owner, bounds.X + textInset - editor.ScrollX, bounds.Y + textInset - editor.ScrollY);
	}

	private void PaintLabel(Label label, Rectangle bounds)
	{
		var bounds;
		bounds.X += label.Padding.Left;
		bounds.Y += label.Padding.Top;
		bounds.Width = Math.Max(0, bounds.Width - label.Padding.Horizontal);
		bounds.Height = Math.Max(0, bounds.Height - label.Padding.Vertical);

		let size = mTextService.MeasureText(label);
		int32 x = bounds.X + mTextService.LabelPadding(label), y = bounds.Y;
		if (label.TextAlign.Horizontal == .Center)
			x += (bounds.Width - size.width) / 2;
		if (label.TextAlign.Horizontal == .Right)
			x += bounds.Width - size.width;
		if (label.TextAlign.Vertical == .Middle)
			y += (bounds.Height - size.height) / 2;
		if (label.TextAlign.Vertical == .Bottom)
			y += bounds.Height - size.height;
		Text(label, x, y);
	}

	private void PaintProgressBar(ProgressBar progress, Rectangle bounds, Rectangle clip, uint64 now)
	{
		mCanvas.Fill(bounds, 230f / 255, 230f / 255, 230f / 255);
		let track = Rectangle(bounds.X + 1, bounds.Y + 1, Math.Max(0, bounds.Width - 2), Math.Max(0, bounds.Height - 2));
		mCanvas.Clip(clip.Intersect(track));
		if (progress.Style == .Marquee)
		{
			if (progress.MarqueeAnimationSpeed > 0 && track.Width > 0 && track.Height > 0)
			{
				let segment = Math.Max(8, track.Width / 4);
				let step = progress.GetMarqueeStep(now);
				// Match the native marquee's six-pixel movement per timer tick.
				let position = (step + 1) * 6;
				let offset = (int)(position % (uint64)(track.Width + segment)) - segment;
				mCanvas.Fill(.((int32)(track.X + offset), track.Y, (int32)segment, track.Height), 0, 128f / 255, 0);
			}
		}
		else
		{
			let range = progress.Maximum - progress.Minimum;
			int32 width = range == 0 ? 0 : (int32)((int64)track.Width * (progress.Value - progress.Minimum) / range);
			// Themed Win32 progress bars use a solid fill for both determinate styles.
			mCanvas.Fill(.(track.X, track.Y, width, track.Height), 0, 128f / 255, 0);
		}
		mCanvas.Clip(clip);
		mCanvas.Border(bounds, 188f / 255, 188f / 255, 188f / 255);
	}
}
