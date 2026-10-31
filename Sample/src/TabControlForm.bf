using System;
using System.Windows.Forms;

namespace BeefForms.Sample;

class TabControlForm : Form
{
	public this()
	{
		Text = "TabControl sample";
		ClientSize = .(520, 320);
		let tabs = new TabControl();
		tabs.Location = .(12, 12);
		tabs.Size = .(496, 296);
		tabs.Anchor = .Top | .Bottom | .Left | .Right;
		let general = new TabPage("General");
		general.Name = "general";
		general.Size = .(488, 268);
		let label = new Label();
		label.Text = "Name:";
		label.Location = .(16, 20);
		label.Size = .(80, 24);
		let editor = new TextBox();
		editor.Location = .(100, 16);
		editor.Size = .(350, 26);
		editor.Anchor = .Top | .Left | .Right;
		editor.Text = "BeefForms";
		general.Controls.Add(label);
		general.Controls.Add(editor);
		let options = new TabPage("Options");
		let check = new CheckBox();
		check.Location = .(16, 20);
		check.Size = .(240, 24);
		check.Text = "Enable notifications";
		options.Controls.Add(check);
		tabs.TabPages.Add(general);
		tabs.TabPages.Add(options);
		for (int i < 5)
		{
			let page = new TabPage(scope $"Additional page {i + 1}");
			tabs.TabPages.Add(page);
		}
		Controls.Add(tabs);
	}
}
