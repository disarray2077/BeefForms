using System.Drawing;
using System.Windows;
using internal System.Windows.Forms;

namespace System.Windows.Forms;

public class TabPage : Panel
{
	public this()
	{
		Size = .(200, 100);
	}

	public this(StringView text) : this()
	{
		Text = text;
	}

	public bool UseVisualStyleBackColor { get; set; }

	protected override void SetBoundsCore(Point location, Size size, bool updateAnchors, bool updateSpecifiedSize = false)
	{
		if (let tabs = Parent as TabControl)
		{
			if (tabs.IsHandleCreated)
			{
				let bounds = tabs.DisplayRectangle;
				base.SetBoundsCore(.(bounds.X, bounds.Y), .(bounds.Width, bounds.Height), updateAnchors, updateSpecifiedSize);
				return;
			}
		}
		base.SetBoundsCore(location, size, updateAnchors, updateSpecifiedSize);
	}

	protected internal override void AssignParent(Control parent)
	{
		if (parent != null && !(parent is TabControl))
			Runtime.FatalError("TabPage requires a TabControl parent");
		base.AssignParent(parent);
	}

	public override StringView Text
	{
		get => base.Text;
		set
		{
			if (!SetTextValue(value))
				return;
			(Parent as TabControl)?.RefreshTabs();
			NotifyTextChanged();
		}
	}
}
