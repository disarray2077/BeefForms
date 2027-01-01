using System.Windows;

namespace System.Windows.Forms;

extension Control
{
	// Some native controls change state before raising MouseDown.
	protected internal virtual void OnBeforeMouseDown_SDL(MouseEventArgs args)
	{
	}


	// Every tracked press ends here. Canceled presses only release control state.
	protected internal virtual void OnPressEnded_SDL(Point pointer, bool performDefault)
	{
	}

	protected internal virtual void OnKeyDown_SDL(KeyEventArgs args, bool isRepeat)
	{
	}
}
