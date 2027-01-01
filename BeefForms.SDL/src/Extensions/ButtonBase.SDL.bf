using System.Windows;
using internal System.Windows.Forms;

namespace System.Windows.Forms;

extension ButtonBase
{
	internal bool SpacePressed { get; private set; }

	protected internal override void OnPressEnded_SDL(Point pointer, bool performDefault)
	{
		if (performDefault)
			PerformClick();
	}

	protected internal override void OnKeyDown_SDL(KeyEventArgs args, bool isRepeat)
	{
		if (isRepeat || !Focused)
			return;
		if (args.KeyData == .Space)
		{
			args.Handled = true;
			SpacePressed = true;
			Invalidate();
		}
		else if (args.KeyCode == .Enter && this is Button)
		{
			args.Handled = true;
			PerformClick();
		}
	}

	protected override void OnKeyUp(KeyEventArgs args)
	{
		if (SpacePressed && args.KeyCode == .Space)
		{
			SpacePressed = false;
			Invalidate();
			args.Handled = true;
			let handle = HandleGeneration;
			PerformClick();
			if (!IsCurrentHandle(handle))
				return;
		}
		base.OnKeyUp(args);
	}

	protected override void OnLostFocus(EventArgs args)
	{
		SpacePressed = false;
		base.OnLostFocus(args);
	}
}
