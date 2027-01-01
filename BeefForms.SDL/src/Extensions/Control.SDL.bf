namespace System.Windows.Forms;

extension Control
{
	// Some native controls change state before raising MouseDown.
	protected internal virtual void OnBeforeMouseDown_SDL(MouseEventArgs args)
	{
	}

}
