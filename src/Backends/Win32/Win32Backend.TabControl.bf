using System;
using System.Drawing;
using System.Windows.Forms;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

#if BF_PLATFORM_WINDOWS
extension Win32Backend
{
	private void UpdateTabs(TabControl tabs)
	{
		Win32.SendMessage(tabs.GetHandle(), Win32.TCM_DELETEALLITEMS, null, null);
		Win32.SendMessage(tabs.GetHandle(), Win32.TCM_SETPADDING, null,
			(int*)(void*)(int)(tabs.Padding.x | (tabs.Padding.y << 16)));
		for (int i < tabs.TabCount)
		{
			Win32.TCITEM item = .();
			item.mask = 1;
			item.text = tabs.TabPages[i].Text.ToScopedNativeWChar!();
			Win32.SendMessage(tabs.GetHandle(), Win32.TCM_INSERTITEMW, (uint*)(void*)i, (int*)&item);
		}
		Win32.SendMessage(tabs.GetHandle(), Win32.TCM_SETCURSEL, (uint*)(void*)tabs.SelectedIndex, null);
	}

	private void HandleTabNotification(int32* data)
	{
		let header = (Win32.NMHDR*)data;
		if (header == null || header.code != Win32.TCN_SELCHANGE)
			return;
		if (mControls.TryGetValue(header.window, let control))
		{
			if (let tabs = control as TabControl)
				tabs.SelectedIndex = (int)(void*)Win32.SendMessage(header.window, Win32.TCM_GETCURSEL, null, null);
		}
	}

	public override Rectangle GetTabDisplayRectangle(TabControl tabs)
	{
		if (tabs.GetHandle() == null)
			return base.GetTabDisplayRectangle(tabs);
		Win32.RECT bounds = .(0, 0, tabs.ClientSize.width, tabs.ClientSize.height);
		Win32.SendMessage(tabs.GetHandle(), Win32.TCM_ADJUSTRECT, null, (int*)&bounds);
		return .(bounds.left, bounds.top, Math.Max(0, bounds.right - bounds.left), Math.Max(0, bounds.bottom - bounds.top));
	}

	public override Rectangle GetTabRectangle(TabControl tabs, int index)
	{
		if (tabs.GetHandle() == null)
			return base.GetTabRectangle(tabs, index);
		Win32.RECT bounds = default;
		Win32.SendMessage(tabs.GetHandle(), Win32.TCM_GETITEMRECT, (uint*)(void*)index, (int*)&bounds);
		return .(bounds.left, bounds.top, bounds.right - bounds.left, bounds.bottom - bounds.top);
	}
}
#endif
