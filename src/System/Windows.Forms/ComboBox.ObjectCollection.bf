using System.Collections;

namespace System.Windows.Forms;

extension ComboBox
{
	/// Strings are copied. Other items remain caller-owned while in the collection.
	public class ObjectCollection : IEnumerable<Object>
	{
		private class Entry
		{
			public Object Value;
			public append String Text = .();

			public this(ComboBox owner, Object value)
			{
				if (value == null)
					Runtime.FatalError("ComboBox items cannot be null");
				owner.GetItemText(value, Text);
				Value = (value is String) ? Text : value;
			}
		}

		private ComboBox mOwner;
		private append List<Entry> mItems = .() ~ ClearAndDeleteItems!(_);

		internal this(ComboBox owner)
		{
			mOwner = owner;
		}

		public int Count => mItems.Count;
		public bool IsEmpty => mItems.IsEmpty;
		public Object this[int index]
		{
			get => mItems[index].Value;
			set
			{
				let selected = index == mOwner.mSelectedIndex;
				let previous = mItems[index];
				let replacement = new Entry(mOwner, value);
				mItems[index] = replacement;
				delete previous;
				if (mOwner.Sorted)
					Sort();

				if (selected && mOwner.IsHandleCreated)
					mOwner.ChangeSelection(mOwner.mSelectedIndex, replacement: true);
				else
					mOwner.ItemsChanged();
			}
		}

		internal StringView TextAt(int index)
			=> mItems[index].Text;

		public int IndexOf(Object value)
		{
			for (let item in mItems)
			{
				if (item.Value == value || (value is String && item.Value is String && (String)item.Value == (String)value))
					return @item.Index;
			}
			return -1;
		}

		public bool Contains(Object value)
			=> IndexOf(value) >= 0;

		public int Add(Object value)
		{
			return InsertItem(Count, value);
		}

		public int Add(StringView text)
		{
			return Add((Object)scope String(text));
		}

		public void AddRange(Span<Object> items)
		{
			mOwner.BeginUpdate();
			defer mOwner.EndUpdate();
			for (let item in items)
				Add(item);
		}

		public void AddRange(Span<String> items)
		{
			mOwner.BeginUpdate();
			defer mOwner.EndUpdate();
			for (let item in items)
				Add(item);
		}

		public void Insert(int index, Object value)
		{
			if (index < 0 || index > Count)
				Runtime.FatalError("ComboBox insertion index is outside the collection");
			InsertItem(index, value);
		}

		private int InsertItem(int index, Object value)
		{
			var index;
			let entry = new Entry(mOwner, value);
			if (mOwner.Sorted)
			{
				int low = 0, high = Count;
				while (low < high)
				{
					let middle = (low + high) / 2;
					if (String.Compare(mItems[middle].Text, entry.Text, true) <= 0)
						low = middle + 1;
					else
						high = middle;
				}
				index = low;
			}

			mItems.Insert(index, entry);
			if (mOwner.IsHandleCreated && index <= mOwner.mSelectedIndex)
				mOwner.mSelectedIndex++;
			mOwner.ItemsChanged();
			return index;
		}

		internal void Sort()
		{
			let selected = mOwner.IsHandleCreated && mOwner.mSelectedIndex >= 0 ? mItems[mOwner.mSelectedIndex] : null;
			mItems.Sort(scope (a, b) => String.Compare(a.Text, b.Text, true));
			if (selected != null)
				mOwner.mSelectedIndex = mItems.IndexOf(selected);
		}

		public void Remove(Object value)
		{
			let index = IndexOf(value);
			if (index >= 0)
				RemoveAt(index);
		}

		public void RemoveAt(int index)
		{
			let entry = mItems[index];
			mItems.RemoveAt(index);
			delete entry;

			bool notify = false;
			if (index == mOwner.mSelectedIndex)
			{
				mOwner.mSelectedIndex = -1;
				notify = mOwner.SetDisplayText("") && !mOwner.IsHandleCreated;
			}
			else if (index < mOwner.mSelectedIndex)
				mOwner.mSelectedIndex--;
			mOwner.ItemsChanged();
			if (notify)
				mOwner.NotifyTextChanged();
		}

		public void Clear()
		{
			ClearAndDeleteItems!(mItems);
			mOwner.mSelectedIndex = -1;
			if (mOwner.IsHandleCreated && mOwner.DropDownStyle == .DropDownList)
				mOwner.SetDisplayText("");
			mOwner.ItemsChanged();
		}

		public Enumerator GetEnumerator()
			=> .(this);

		public struct Enumerator : IEnumerator<Object>
		{
			private ObjectCollection mCollection;
			private int mIndex;

			public this(ObjectCollection collection)
			{
				mCollection = collection;
				mIndex = 0;
			}

			public Result<Object> GetNext() mut
				=> mIndex < mCollection.Count ? .Ok(mCollection[mIndex++]) : .Err;

			public void Remove() mut
			{
				mCollection.RemoveAt(--mIndex);
			}
		}
	}
}
