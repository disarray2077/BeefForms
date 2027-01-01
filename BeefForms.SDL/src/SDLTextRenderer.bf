using System;
using System.Collections;
using System.Drawing;
using System.Windows.Forms;
using SDL2;

using internal System.Windows.Forms;
using internal BeefForms.Backends;

namespace BeefForms.Backends;

internal class SDLTextRenderer
{
	public class TextTexture
	{
		public SDLCanvas.Texture Image ~ delete _;
		public int32 Width, Height, FontKey, LayoutWidth;
		public HorizontalAlignment Alignment;
		public float RasterScale;
		public bool Ellipsis, Multiline;
		public append String Text = .();
	}

	private SDLCanvas mCanvas;
	private SDLTextService mTextService;
	private append Dictionary<Control, TextTexture> mText = .() ~ DeleteDictionaryValues!(_);

	public this(SDLCanvas canvas, SDLTextService textService)
	{
		mCanvas = canvas;
		mTextService = textService;
	}

	public void Forget(Control control)
	{
		if (mText.GetAndRemove(control) case .Ok(let texture))
			delete texture.value;
	}

	private TextTexture GetText(Control control, Control appearance = null)
	{
		TextTexture texture;
		if (!mText.TryGetValue(control, out texture))
		{
			texture = new .();
			mText.Add(control, texture);
		}
		return PrepareTexture(texture, control.Text, appearance ?? control, control);
	}

	private TextTexture PrepareTexture(TextTexture texture, StringView content, Control appearance, Control source = null)
	{
		let key = SDLTextService.FontKey(appearance);
		let layoutWidth = mTextService.LayoutWidth(appearance);
		let alignment = SDLTextService.Alignment(appearance);
		let ellipsis = SDLTextService.HasEllipsis(appearance);
		let multiline = (source as ITextEditorHost)?.Multiline == true;
		let rasterScale = mCanvas.Metrics.RasterScale;
		if (texture.Text == content && texture.FontKey == key && texture.LayoutWidth == layoutWidth && texture.Alignment == alignment && texture.Ellipsis == ellipsis && texture.Multiline == multiline && texture.RasterScale == rasterScale)
			return texture;
		delete texture.Image;
		texture.Image = null;
		texture.Text.Set(content);
		texture.FontKey = key;
		texture.LayoutWidth = layoutWidth;
		texture.Alignment = alignment;
		texture.Ellipsis = ellipsis;
		texture.Multiline = multiline;
		texture.RasterScale = rasterScale;
		texture.Width = 0;
		texture.Height = 0;

		if (content.IsEmpty)
			return texture;

		let displayText = scope String();
		if (source == null)
			displayText.Set(content);
		else
			mTextService.GetDisplayText(source, displayText);

		let lines = scope List<SDLTextService.TextLine>();
		let size = mTextService.LayoutText(appearance, displayText, rasterScale == 1 ? null : lines);
		let surface = RasterizeText(appearance, displayText, rasterScale, size, lines);
		if (surface == null)
			Runtime.FatalError(scope $"Could not render UI text: {StringView(SDL.GetError())}");
		defer SDL.FreeSurface(surface);

		let rgba = SDL.ConvertSurfaceFormat(surface, SDL.PIXELFORMAT_ABGR8888, 0);
		if (rgba == null)
			Runtime.FatalError("Could not convert UI text pixels");
		defer SDL.FreeSurface(rgba);

		texture.Width = size.width;
		texture.Height = size.height;
		texture.Image = mCanvas.Upload(rgba);
		return texture;
	}

	private SDL.Surface* RasterizeText(Control control, String text, float scale, Size size, List<SDLTextService.TextLine> lines)
	{
		let font = mTextService.GetFont(control, scale);
		let alignment = SDLTextService.Alignment(control);
		if (scale == 1)
		{
			SDLTTF.SetFontWrappedAlign(font, (int32)alignment);
			defer SDLTTF.SetFontWrappedAlign(font, (int32)HorizontalAlignment.Left);
			return SDLTTF.RenderUTF8_Blended_Wrapped(font, text, .(255, 255, 255, 255),
				SDLTextService.HasEllipsis(control) ? 0 : (uint32)mTextService.LayoutWidth(control));
		}
		// Keep logical line breaks, alignment and bounds even when font hinting at
		// the drawable resolution produces slightly different glyph advances.
		let surface = SDL.CreateRGBSurfaceWithFormat(0, (.)Math.Ceiling(size.width * scale),
			(.)Math.Ceiling(size.height * scale), 32, SDL.PIXELFORMAT_ABGR8888);
		if (surface == null)
			return null;
		if (SDL.FillRect(surface, null, 0) != 0)
			Runtime.FatalError("Could not clear UI text pixels");
		let lineSkip = mTextService.LineHeight(control);
		for (let line in lines)
		{
			if (line.Width == 0 || line.Length == 0)
				continue;

			let content = scope String(text, line.Start, line.Length);
			let rendered = SDLTTF.RenderUTF8_Blended(font, content, .(255, 255, 255, 255));
			if (rendered == null)
				Runtime.FatalError(scope $"Could not render UI text: {StringView(SDL.GetError())}");
			defer SDL.FreeSurface(rendered);

			let row = @line.Index;
			let x = alignment == .Center ? (size.width - line.Width) / 2 : alignment == .Right ? size.width - line.Width : 0;
			SDL.Rect destination = .((.)Math.Round(x * scale), (.)Math.Round(row * lineSkip * scale),
				(.)Math.Ceiling(line.Width * scale), (.)Math.Ceiling(line.Height * scale));
			if (SDL.SetSurfaceBlendMode(rendered, .None) != 0 || SDL.BlitScaled(rendered, null, surface, &destination) != 0)
				Runtime.FatalError(scope $"Could not compose UI text: {StringView(SDL.GetError())}");
		}
		return surface;
	}

	public void Draw(Control control, int x, int y, float shade, Control appearance = null)
	{
		DrawTexture(GetText(control, appearance), x, y, shade);
	}

	public void Draw(TextTexture cache, StringView text, Control appearance, int x, int y, float shade)
	{
		DrawTexture(PrepareTexture(cache, text, appearance), x, y, shade);
	}

	private void DrawTexture(TextTexture texture, int x, int y, float shade)
	{
		if (texture.Image == null)
			return;
		mCanvas.Image(.((.)x, (.)y, texture.Width, texture.Height), texture.Image, shade);
	}
}
