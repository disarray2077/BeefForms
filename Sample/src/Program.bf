using System;
using System.Windows.Forms;
using BeefForms.Backends;

using internal BeefForms.Backends; // For SDLBackend

namespace BeefForms.Sample
{
	class Program
	{
		public static int Main(String[] args)
		{
			bool showTabs = false;
			for (let arg in args)
			{
				if (arg == "--tabs")
					showTabs = true;
			}
#if !BF_PLATFORM_WASM
			let capturePath = scope String();
			for (let arg in args)
			{
				if (arg == "--sdl")
					Application.UseBackend(.SDL2OpenGL);
			}

#if BF_DEPENDS_BEEFFORMS_SDL
			if (let backend = Application.[Friend]Backend as SDLBackend)
			{
				for (let arg in args)
				{
					if (arg.StartsWith("--frames="))
						backend.FrameLimit = int.Parse(.(arg, 9)).GetValueOrDefault();
					if (arg.StartsWith("--capture="))
					{
						capturePath.Set(.(arg, 10));
						backend.CapturePath = capturePath;
					}
				}
			}
#endif
#endif
			Application.EnableVisualStyles();
			Application.SetCompatibleTextRenderingDefault(defaultValue: false);
			Form form = showTabs ? (Form)new TabControlForm() : new DownloaderMockForm();
			Application.Run(form);
			return 0;
		}
	}
}
