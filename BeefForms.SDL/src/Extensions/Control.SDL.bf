using System.Windows;
using internal System.Windows.Forms;

namespace System.Windows.Forms;

extension Control
{
	// Some native controls change state before raising MouseDown.
	protected internal virtual void OnBeforeMouseDown_SDL(MouseEventArgs args)
	{
	}

	// Default actions run after public handlers. The window-relative pointer stays
	// valid if a handler moves the control or changes the event's local coordinates.
	protected internal virtual void OnMouseMove_SDL(MouseEventArgs args, Point pointer)
	{
	}

	protected internal virtual void OnMouseDown_SDL(MouseEventArgs args, Point pointer)
	{
	}

	// Every tracked press ends here. Canceled presses only release control state.
	protected internal virtual void OnPressEnded_SDL(Point pointer, bool performDefault)
	{
	}

	// Wheel handling also owns dispatch because the control decides whether
	// unhandled input can bubble to its parent.
	protected internal virtual void OnMouseWheel_SDL(MouseEventArgs args)
	{
		DispatchMouseWheel(args);
	}

	protected internal virtual void OnKeyDown_SDL(KeyEventArgs args, bool isRepeat)
	{
	}

	protected internal virtual void OnTextInput_SDL(StringView text)
	{
		if (let editor = (this as ITextEditorHost)?.Editor)
			editor.ReplaceSelection(text);
	}
}
