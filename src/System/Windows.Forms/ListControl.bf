namespace System.Windows.Forms;

public abstract class ListControl : Control
{
	public abstract int SelectedIndex { get; set; }
	public ref Event<EventHandler> SelectedValueChanged { get; set; } ~ _.Dispose();

	protected virtual void OnSelectedValueChanged(EventArgs args)
	{
		SelectedValueChanged.Invoke(this, args);
	}

	protected virtual void OnSelectedIndexChanged(EventArgs args)
	{
		OnSelectedValueChanged(.Empty);
	}

	public void GetItemText(Object item, String output)
	{
		item?.ToString(output);
	}
}
