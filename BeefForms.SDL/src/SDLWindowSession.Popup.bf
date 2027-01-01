using System;
using System.Drawing;
using System.Windows;
using System.Windows.Forms;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

extension SDLWindowSession
{
	// A ComboBox's dropdown can extend beyond its bounds, so the session must
	// paint it last, hit-test it first, and dismiss it on outside clicks.
	// TODO: When other controls need popups, replace this lookup with a shared popup abstraction.
	private ComboBox mPopupOwner;
	private ComboBox OpenPopup => mPopupOwner?.IsPopupOpen == true ? mPopupOwner : null;

	private Control HitTestPopup(Point point)
	{
		let popup = OpenPopup;
		return popup?.ListBounds.Contains(point.x, point.y) == true ? popup : null;
	}

	internal bool TryOpenComboDropDown(ComboBox owner)
	{
		let window = mWindowGeneration;
		let handle = owner.HandleGeneration;
		if (!IsCurrentWindow(window) || !DismissPopup(OpenPopup) ||
			!IsCurrentInputTarget(owner, window, handle) || !owner.IsOpeningDropDown || OpenPopup != null)
			return false;
		mPopupOwner = owner;
		// Windows keeps the last popup height for Page Up and Page Down after closing.
		owner.DropDownPageSize = Math.Max(1, owner.VisibleRows - 1);
		owner.RevealItem(owner.SelectedIndex);
		return true;
	}

	private bool DismissPopup(ComboBox popup, Generation? focusTransition = null)
	{
		if (popup == null)
			return true;

		// DropDownClosed may close the window or supersede a pending focus change.
		let window = mWindowGeneration;
		popup.DroppedDown = false;
		return mWindowGeneration.IsCurrent(window) &&
			(!focusTransition.HasValue || mFocusGeneration.IsCurrent(focusTransition.Value));
	}
}
