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

		let languageLabel = new Label();
		languageLabel.Text = "Language:";
		languageLabel.Location = .(16, 56);
		languageLabel.Size = .(80, 24);
		let language = new ComboBox();
		language.DropDownStyle = .DropDownList;
		language.Location = .(100, 52);
		language.Size = .(350, 26);
		language.Anchor = .Top | .Left | .Right;
		language.Items.AddRange(scope String[]("English", "French", "German", "Portuguese", "Spanish"));
		language.SelectedIndex = 0;
		general.Controls.Add(languageLabel);
		general.Controls.Add(language);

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
