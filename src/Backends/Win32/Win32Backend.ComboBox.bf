using System;
using System.Windows.Forms;
using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

#if BF_PLATFORM_WINDOWS
extension Win32Backend
{
	private static void SubclassComboEditor(ComboBox combo)
	{
		if (combo.DropDownStyle == .DropDownList)
			return;
		Win32.COMBOBOXINFO info = .();
		info.cbSize = sizeof(Win32.COMBOBOXINFO);
		if (Win32.GetComboBoxInfo(combo.GetHandle(), ref info) != 0 && info.hwndItem != null)
			Win32.SetWindowSubclass(info.hwndItem, => ComboEditorProc, 1, (uint)combo.GetHandle());
	}

	private static Win32.LRESULT ComboEditorProc(void* window, uint32 message, uint32* wParam, int32* lParam, uint id, uint data)
	{
		let backend = (Win32Backend)Application.Backend;
		if (message == Win32.WM_NCDESTROY)
			Win32.RemoveWindowSubclass(window, => ComboEditorProc, id);
		if (!backend.mControls.TryGetValue((void*)data, let control) || !control.IsHandleCreated)
			return Win32.DefSubclassProc(window, message, wParam, lParam);

		let combo = (ComboBox)control;
		let snapshot = combo.HandleGeneration;
		switch (message)
		{
		case Win32.WM_KEYDOWN, Win32.WM_KEYUP, Win32.WM_SYSKEYDOWN, Win32.WM_SYSKEYUP:
			if (backend.DispatchNativeInput(combo, message, wParam, lParam))
				return 0;
		case Win32.WM_CHAR:
			backend.HandleCharacter(combo, (char16)(uint)(void*)wParam, lParam, window);
			if (combo.IsCurrentHandle(snapshot))
				SyncComboSelection(combo, combo.Text);
			return 0;
		default:
		}

		let result = Win32.DefSubclassProc(window, message, wParam, lParam);
		if (combo.IsCurrentHandle(snapshot))
		{
			switch (message)
			{
			case Win32.WM_KEYDOWN, Win32.WM_KEYUP, Win32.WM_LBUTTONUP, Win32.WM_SETFOCUS,
				Win32.WM_PASTE, Win32.WM_CUT, Win32.EM_SETSEL, Win32.EM_REPLACESEL:
				SyncComboSelection(combo, combo.Text);
			default:
			}
		}
		return result;
	}

	private static void SyncComboSelection(ComboBox combo, StringView text)
	{
		uint32 start = 0, end = 0;
		Win32.SendMessage(combo.GetHandle(), Win32.CB_GETEDITSEL, (uint*)&start, (int*)&end);
		combo.Editor.SetSelectionUtf16(start, end - start, text);
	}

	public override bool TryOpenComboDropDown(ComboBox combo)
	{
		let handle = combo.HandleGeneration;
		let window = combo.GetHandle();
		Win32.SendMessage(window, Win32.CB_SHOWDROPDOWN, (uint*)(void*)1, null);
		if (!combo.IsCurrentHandle(handle))
			return false;
		let opened = Win32.SendMessage(window, Win32.CB_GETDROPPEDSTATE, null, null) != null;
		if (opened && !combo.IsOpeningDropDown && !combo.IsPopupOpen)
		{
			Win32.SendMessage(window, Win32.CB_SHOWDROPDOWN, null, null);
			return false;
		}
		return opened;
	}

	private void UpdateComboBox(ComboBox combo, ControlChange change, bool updateBounds)
	{
		let window = combo.GetHandle();
		if (change == .CloseDropDown)
		{
			Win32.SendMessage(window, Win32.CB_SHOWDROPDOWN, null, null);
			return;
		}

		let refresh = change == .All || change == .Items;
		if (updateBounds)
			Win32.SendMessage(window, Win32.CB_SETDROPPEDWIDTH, (uint*)(void*)(int)combo.DropDownWidth, null);

		if (!refresh && change != .Text && change != .Value && change != .Selection)
			return;
		let start = combo.SelectionStart;
		let end = start + combo.SelectionLength;
		if (refresh)
		{
			Win32.SendMessage(window, Win32.CB_RESETCONTENT, null, null);
			for (int index < combo.Items.Count)
				Win32.SendMessage(window, Win32.CB_ADDSTRING, null, (int*)combo.Items.TextAt(index).ToScopedNativeWChar!());
		}
		if (refresh || change == .Value || (change == .Text && combo.SelectedIndex < 0))
			Win32.SendMessage(window, Win32.CB_SETCURSEL, (uint*)(void*)combo.SelectedIndex, null);

		if (combo.DropDownStyle == .DropDownList)
			return;
		if (change == .Text || (refresh && (combo.SelectedIndex < 0 || combo.Text != combo.Items.TextAt(combo.SelectedIndex))))
			Win32.SetWindowText(window, combo.Text.ToScopedNativeWChar!());
		Win32.SendMessage(window, Win32.CB_SETEDITSEL, null, (int*)(void*)((end << 16) | (start & 0xFFFF)));
	}

	private void HandleComboCommand(ComboBox combo, uint notification)
	{
		if (!combo.IsHandleCreated || combo.IsDisposingOrDisposed)
			return;
		let window = combo.GetHandle();
		switch (notification)
		{
		case Win32.CBN_SETFOCUS, Win32.CBN_KILLFOCUS:
			NotifyFocus(combo, notification == Win32.CBN_SETFOCUS);
		case Win32.CBN_DROPDOWN:
			let handle = combo.HandleGeneration;
			combo.NotifyDropDown(true);
			if (!combo.IsCurrentHandle(handle) || (!combo.IsOpeningDropDown && !combo.IsPopupOpen))
				return;
			// Page navigation depends on the native list height, even while it is closed.
			Win32.COMBOBOXINFO info = .();
			info.cbSize = sizeof(Win32.COMBOBOXINFO);
			if (Win32.GetComboBoxInfo(window, ref info) != 0 && info.hwndList != null)
				Win32.SetWindowPos(info.hwndList, null, 0, 0, Math.Max(combo.Size.width, combo.DropDownWidth),
					combo.ListHeight, Win32.SWP_NOMOVE | Win32.SWP_NOZORDER);
		case Win32.CBN_CLOSEUP:
			combo.NotifyDropDown(false);
		case Win32.CBN_SELCHANGE, Win32.CBN_SELENDOK:
			let index = (int)(void*)Win32.SendMessage(window, Win32.CB_GETCURSEL, null, null);
			if (notification == Win32.CBN_SELENDOK)
				combo.NotifySelectionCommitted(index);
			else
				combo.NotifySelectionChanged(index);
		case Win32.CBN_EDITCHANGE:
			NotifyNativeText(combo);
		default:
		}
	}
}
#endif
