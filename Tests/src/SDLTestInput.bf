using System;
using System.Windows.Forms;
using SDL2;
using BeefGL;
using BeefForms.Backends;
using internal BeefForms.Backends;
using internal System.Windows.Forms;

namespace BeefForms.Tests;

static class SDLTestInput
{
	public static void AssertNoGLError(Form form)
	{
		let window = SDL.GL_GetCurrentWindow();
		let context = SDL.GL_GetCurrentContext();
		((SDLBackend)Application.Backend).GetSession(form).MakeCurrent();
		defer { Test.Assert(SDL.GL_MakeCurrent(window, context) == 0); }
		Test.Assert(GL.glGetError() == GL.GL_NO_ERROR);
	}

	public static void SetWindow(ref SDL.Event input, Form form)
	{
		let id = SDL.GetWindowID((SDL.Window*)form.Handle);
		switch (input.type)
		{
		case .WindowEvent: input.window.windowID = id;
		case .KeyDown, .KeyUp: input.key.windowID = id;
		case .TextInput: input.text.windowID = id;
		case .MouseMotion: input.motion.windowID = id;
		case .MouseButtonDown, .MouseButtonUp: input.button.windowID = id;
		case .MouseWheel: input.wheel.windowID = id;
		default:
		}
	}

	public static void MouseButton(SDLBackend backend, Form form, SDL.EventType type, int32 x, int32 y, uint8 button = 1, uint8 clicks = 1)
	{
		SDL.Event input = .();
		input.type = type;
		input.button.button = button;
		input.button.clicks = clicks;
		input.button.x = x;
		input.button.y = y;
		SetWindow(ref input, form);
		backend.[Friend]ProcessEvent(ref input);
	}

	public static void Click(SDLBackend backend, Form form, int32 x, int32 y)
	{
		let handle = form.HandleGeneration;
		MouseButton(backend, form, .MouseButtonDown, x, y);
		if (form.IsCurrentHandle(handle))
			MouseButton(backend, form, .MouseButtonUp, x, y);
	}

	public static void Key(SDLBackend backend, Form form, SDL.Keycode key, SDL.EventType type = .KeyDown,
		bool isRepeat = false, SDL.KeyMod modifiers = .None)
	{
		SDL.Event input = .();
		input.type = type;
		input.key.keysym.sym = key;
		input.key.keysym.mod = modifiers;
		input.key.isRepeat = isRepeat ? 1 : 0;
		SetWindow(ref input, form);
		backend.[Friend]ProcessEvent(ref input);
	}

	public static void PushEvent(ref SDL.Event input, Form form = null)
	{
		let backend = (SDLBackend)Application.Backend;
		let target = form ?? backend.[Friend]mSessions[0].mForm;
		// Preserve explicit IDs, including stale IDs used by routing tests.
		if (SDLBackend.[Friend]EventWindowID(input) == 0) SetWindow(ref input, target);
		SDL.PushEvent(ref input);
	}

	public static void MouseMove(SDLBackend backend, Form form, int32 x, int32 y)
	{
		SDL.Event input = .();
		input.type = .MouseMotion;
		input.motion.x = x;
		input.motion.y = y;
		SetWindow(ref input, form);
		backend.[Friend]ProcessEvent(ref input);
	}

	public static void Wheel(SDLBackend backend, Form form, int32 x, int32 y, int32 rows)
	{
		SDL.Event input = .();
		input.type = .MouseWheel;
		input.wheel.mouseX = x;
		input.wheel.mouseY = y;
		input.wheel.y = rows;
		SetWindow(ref input, form);
		backend.[Friend]ProcessEvent(ref input);
	}

	public static void ShowAndActivate(SDLBackend backend, Form form)
	{
		form.Show();
		Activate(backend);
	}

	public static void Activate(SDLBackend backend)
	{
		backend.[Friend]RenderIfNeeded();
		backend.ProcessEvents();
		SetActive(backend, true);
	}

	public static void SetActive(SDLBackend backend, bool active)
	{
		SDL.Event input = .();
		input.type = .WindowEvent;
		input.window.windowEvent = active ? .FocusGained : .Focus_lost;
		PushEvent(ref input);
		backend.ProcessEvents();
	}

	public static void TypeText(SDLBackend backend, StringView text)
	{
		SDL.Event input = .();
		input.type = .TextInput;
		Internal.MemCpy(&input.text.text, text.Ptr, text.Length);
		PushEvent(ref input);
		backend.ProcessEvents();
	}
}
