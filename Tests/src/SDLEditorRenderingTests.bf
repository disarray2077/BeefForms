using System;
using System.Drawing;
using System.Windows.Forms;
using BeefForms.Backends;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Tests;

class SDLEditorRenderingTests
{
	[Test]
	public static void CaretCyclesAreIndependentAndRestartVisible()
	{
		let first = scope TextBox();
		let second = scope TextBox();
		first.Editor.RestartCaretBlink(100);
		second.Editor.RestartCaretBlink(400);
		Test.Assert(first.Editor.IsCaretVisible(649) && !first.Editor.IsCaretVisible(650));
		Test.Assert(second.Editor.IsCaretVisible(650));
		Test.Assert(first.Editor.GetNextCaretTick(650) == 1100 && second.Editor.GetNextCaretTick(650) == 950);
		Test.Assert(!first.Editor.IsCaretVisible(1099) && first.Editor.IsCaretVisible(1100));
		first.Editor.RestartCaretBlink(700);
		Test.Assert(first.Editor.IsCaretVisible(700) && first.Editor.GetNextCaretTick(700) == 1250);
	}

	[Test]
	public static void MarqueeCyclesBelongToTheirControls()
	{
		let first = scope ProgressBar(); first.Style = .Marquee; first.MarqueeAnimationSpeed = 100;
		let second = scope ProgressBar(); second.Style = .Marquee; second.MarqueeAnimationSpeed = 100;
		first.RestartMarquee(100);
		second.RestartMarquee(150);
		Test.Assert(first.GetMarqueeStep(300) == 2 && second.GetMarqueeStep(300) == 1);
		Test.Assert(first.GetNextMarqueeTick(300) == 400 && second.GetNextMarqueeTick(300) == 350);
		first.MarqueeAnimationSpeed = 0;
		Test.Assert(first.GetNextMarqueeTick(300) == uint64.MaxValue);
	}

	private static void WithEditor<F>(F test) where F : delegate void(RichTextBox, TextBox, SDLBackend)
	{
		Application.UseBackend(.SDL2OpenGL);
		let form = scope Form(); form.ClientSize = .(320, 180);
		let editor = new RichTextBox(); editor.Size = .(130, 70);
		let content = scope String();
		for (int row < 20)
		{
			for (int column < 60) content.Append('W');
			content.Append('\n');
		}
		content.Append("last line with a long ending WWWWWWWWWWWWWWWWWWWWW");
		editor.Text = content;
		let other = new TextBox(); other.Location = .(0, 100); other.Size = .(130, 25);
		form.Controls.Add(editor); form.Controls.Add(other); form.Show();
		let backend = (SDLBackend)Application.Backend;
		SDLTestInput.Activate(backend);
		editor.Focus(); editor.Editor.SetCaret(editor.Text.Length, false);
		backend.[Friend]RenderIfNeeded(true);
		Test.Assert(editor.Editor.ScrollX > 0 && editor.Editor.ScrollY > 0);
		test(editor, other, backend);
	}

	[Test]
	public static void RepaintsPreserveExplicitScrollUntilCaretMovement()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			editor.Editor.SetScrollOffset(.(0, 0));
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0 && !editor.Editor.NeedsScrollPreparation);
			editor.Invalidate();
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0);
			editor.Editor.SetCaret(editor.Editor.Caret - 1, false);
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX > 0 && editor.Editor.ScrollY > 0);
		});
	}

	[Test]
	public static void UnfocusedTextReplacementClampsBothScrollAxes()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			other.Focus();
			editor.Text = "short";
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0);
		});
	}

	[Test]
	public static void DeletingSelectionClampsScrollAndRevealsTheNewCaret()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			editor.SelectAll(); editor.Editor.ReplaceSelection("x");
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.Caret == 1 && editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0);
		});
	}

	[Test]
	public static void GeometryChangesClampWithoutRequestingCaretReveal()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			editor.Editor.SetScrollOffset(.(0, 0));
			backend.[Friend]RenderIfNeeded(true);
			editor.Size = .(110, 60);
			editor.Font = new System.Drawing.Font("Segoe UI", 16);
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0);
			editor.Editor.SetCaret(editor.Text.Length, false);
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX > 0 && editor.Editor.ScrollY > 0);
			editor.Size = .(2000, 2000);
			backend.[Friend]RenderIfNeeded(true);
			Test.Assert(editor.Editor.ScrollX == 0 && editor.Editor.ScrollY == 0);
		});
	}

	[Test]
	public static void TrailingEmptyLineIsIncludedInTheScrollRange()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			editor.Text = "first\n\n";
			let lineHeight = backend.TextService.LineHeight(editor);
			editor.Size = .(130, lineHeight + 8);
			editor.Editor.SetCaret(editor.Text.Length, false);
			backend.[Friend]RenderIfNeeded(true);
			let caret = backend.TextService.TextPosition(editor.Editor, editor.Editor.Caret);
			Test.Assert(editor.Editor.ScrollY > 0 && caret.y + lineHeight - editor.Editor.ScrollY <= editor.Size.height - 8);
		});
	}

	[Test]
	public static void FocusTypingAndCaretMovementRestartBlinking()
	{
		WithEditor(scope (editor, other, backend) =>
		{
			editor.Editor.RestartCaretBlink(uint64.MaxValue);
			editor.Editor.SetCaret(editor.Editor.Caret - 1, false);
			Test.Assert(editor.Editor.[Friend]mCaretBlinkStartedAt <= SDL.GetTicks64());
			editor.Editor.RestartCaretBlink(uint64.MaxValue);
			SDLTestInput.TypeText(backend, "x");
			Test.Assert(editor.Editor.[Friend]mCaretBlinkStartedAt <= SDL.GetTicks64());
			other.Focus(); editor.Editor.RestartCaretBlink(uint64.MaxValue); editor.Focus();
			Test.Assert(editor.Editor.[Friend]mCaretBlinkStartedAt <= SDL.GetTicks64());
			SDLTestInput.SetActive(backend, false);
			editor.Editor.RestartCaretBlink(uint64.MaxValue);
			SDLTestInput.SetActive(backend, true);
			Test.Assert(editor.Editor.[Friend]mCaretBlinkStartedAt <= SDL.GetTicks64());
		});
	}
}
