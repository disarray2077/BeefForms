using System;
using System.Drawing;
using internal System.Windows.Forms;

namespace System.Windows.Forms;

extension TabControl
{
	internal const int32 HeaderButtonWidth = 16;
	internal const int32 HeaderButtonsWidth = HeaderButtonWidth * 2;
	internal const int32 MinimumHeaderWidth = 36;
	internal int32 HeaderOffset;
	internal Point HeaderPadding => Padding == .(0, 0) ? .(6, 3) : Padding;
	internal int32 HeaderHeight => Math.Max(1, Application.Backend.GetFontHeight(this) + HeaderPadding.y * 2 - 2);
	internal Rectangle TabDisplayRectangle => .(4, HeaderHeight + 4, Math.Max(0, ClientSize.width - 8), Math.Max(0, ClientSize.height - HeaderHeight - 8));
	internal bool HeadersOverflow => TabCount > 0 && GetTabRect(TabCount - 1).Right + HeaderOffset > ClientSize.width;

	internal int32 GetHeaderWidth(int32 textWidth)
		=> Math.Max(MinimumHeaderWidth, textWidth) + HeaderPadding.x * 2;

	internal void RevealSelectedHeader()
	{
		if (!IsHandleCreated)
			return;
		if (!HeadersOverflow)
		{
			HeaderOffset = 0;
			return;
		}
		let extent = GetTabRect(TabCount - 1).Right + HeaderOffset;
		HeaderOffset = Math.Clamp(HeaderOffset, 0, Math.Max(0, extent - ClientSize.width + HeaderButtonsWidth));
		if (SelectedTab == null)
			return;
		let header = GetTabRect(SelectedIndex);
		if (header.X < 2)
			HeaderOffset = Math.Max(0, HeaderOffset + header.X - 2);
		else if (header.Right > ClientSize.width - HeaderButtonsWidth)
		{
			let requiredOffset = HeaderOffset + header.Right - ClientSize.width + HeaderButtonsWidth;
			int32 offset = 0;
			for (int i = 0; i < SelectedIndex && offset < requiredOffset; i++)
				offset = GetTabRect(i).Right + HeaderOffset - 2;
			HeaderOffset = offset;
		}
	}

	protected internal override void OnBeforeMouseDown_SDL(MouseEventArgs args)
	{
		if (args.Button != .Left)
			return;

		if (HeadersOverflow && args.X >= ClientSize.width - HeaderButtonsWidth && args.Y < DisplayRectangle.Y)
		{
			let extent = GetTabRect(TabCount - 1).Right + HeaderOffset;
			HeaderOffset = Math.Clamp(HeaderOffset + (args.X < ClientSize.width - HeaderButtonWidth ? -80 : 80),
				0, Math.Max(0, extent - ClientSize.width + HeaderButtonsWidth));
			Invalidate();
			return;
		}
		for (int i < TabCount)
		{
			if (GetTabRect(i).Contains(args.X, args.Y))
			{
				SelectedIndex = i;
				break;
			}
		}
	}
}
