/* cne-core.cpp - the core's calls: what Chimera asks of the machine, and the
 * machine's frame.
 *
 * Init starts Codename Engine as its own program starts (hxcpp's
 * hxRunLibrary runs the Haxe main), on a coroutine of its own (coro.c),
 * with the core's disk (cne-files.c), clock and random numbers
 * (cne-seams.c). The program runs until Lime's main loop is about to run
 * its first frame, where it gives control back (chimera_lime_yield, patch
 * lime/0002), and Init returns.
 *
 * A frame: the controls that changed become SDL's events for the window
 * (keys, the mouse), the clock moves one frame on, and the program runs one
 * pass of Lime's loop - its events, its update, its drawing - which ends
 * where it gives control back again. Then exactly that frame's sound is
 * mixed, from OpenAL's loopback device (patch lime/0003): rate / fps
 * samples, the remainder carried, so a second holds the whole rate.
 *
 * The picture is what the program drew into its window: the window's
 * OpenGL is Mesa's llvmpipe behind OSMesa, compiled into the core, drawing
 * into the core's memory; SDL's window hands its OpenGL calls to the
 * functions below (patch lime/0005), and a swap of the window is the frame's
 * picture.
 */
#define _GNU_SOURCE
#include <emulibc.h>
#include <waterbox_settings.h>
#include <waterbox_slots.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <SDL3/SDL.h>
#include <GL/osmesa.h>
#define AL_ALEXT_PROTOTYPES
#include <AL/al.h>
#include <AL/alc.h>
#include <AL/alext.h>

#include "coro.h"
#include "cne-core.h"
#include "cne-inputs.h"

/* this core's windows in Chimera's Emulator menu: miniBox's ready-made ones
 * for the exports the core has (Chimera issue 610) */
#define WBX_WINDOWS_IMPLEMENTATION
#include <waterbox_windows.h>

extern "C" {
/* hxcpp, the program built as a library (static_link) */
const char *hxRunLibrary();
void hxcpp_set_top_of_stack();
/* Lime's native functions, registered for hxcpp to find by name */
int lime_register_prims();
/* patch lime/0003: the loopback device Lime opened, or none yet */
ALCdevice *chimera_lime_alc_device(void);

/* SDL's own calls a video driver makes for its window's events */
bool SDL_SendKeyboardKey(Uint64 timestamp, SDL_KeyboardID keyboardID, int rawcode, SDL_Scancode scancode, bool down);
bool SDL_SetKeyboardFocus(SDL_Window *window);
void SDL_SetMouseFocus(SDL_Window *window);
void SDL_SendMouseMotion(Uint64 timestamp, SDL_Window *window, SDL_MouseID mouseID, bool relative, float x, float y);
void SDL_SendMouseButton(Uint64 timestamp, SDL_Window *window, SDL_MouseID mouseID, Uint8 button, bool down);
void SDL_SendMouseWheel(Uint64 timestamp, SDL_Window *window, SDL_MouseID mouseID, float x, float y, SDL_MouseWheelDirection direction);
void SDL_SendKeyboardText(const char *text);
}

/* hxcpp's command line (Sys.args), which Codename Engine reads for the mod
 * to start in and a song to start at */
extern int _hxcpp_argc;
extern char **_hxcpp_argv;

#define MIX_RATE 44100
#define MAX_W 1920
#define MAX_H 1080

/* ---- the controls ------------------------------------------------------- */

enum { MB, MW, KEY };
struct input_def
{
	int kind;
	int code;       /* SDL scancode, mouse button or wheel direction */
	char lower;     /* the character the key types, or 0 */
	char upper;     /* with Shift */
};

#define IN(name, token, kind, code) { kind, 0, 0, 0 },
static input_def g_inputs[] = { CNE_INPUTS };
#undef IN
#define INPUT_COUNT ((int)(sizeof g_inputs / sizeof g_inputs[0]))
#define AX(name, token, neutral) neutral,
static const int g_axis_neutral[] = { CNE_AXES };
#undef AX
#define AXIS_COUNT ((int)(sizeof g_axis_neutral / sizeof g_axis_neutral[0]))

/* the code of each control: scancodes need SDL's names, which the table
 * gives without their prefix */
#define MB_CODE(code) code
#define MW_CODE(code) code
#define KEY_CODE(code) SDL_SCANCODE_##code
#define IN(name, token, kind, code) kind##_CODE(code),
static const int g_codes[] = { CNE_INPUTS };
#undef IN

/* the character a US keyboard types for a key, and with Shift */
static void key_chars(int sc, char *lo, char *up)
{
	*lo = *up = 0;
	if (sc >= SDL_SCANCODE_A && sc <= SDL_SCANCODE_Z) { *lo = (char)('a' + sc - SDL_SCANCODE_A); *up = (char)('A' + sc - SDL_SCANCODE_A); return; }
	static const char digits[] = "1234567890", shifted[] = "!@#$%^&*()";
	if (sc >= SDL_SCANCODE_1 && sc <= SDL_SCANCODE_0) { *lo = digits[sc - SDL_SCANCODE_1]; *up = shifted[sc - SDL_SCANCODE_1]; return; }
	struct { int sc; char lo, up; } t[] = {
		{ SDL_SCANCODE_SPACE, ' ', ' ' }, { SDL_SCANCODE_MINUS, '-', '_' }, { SDL_SCANCODE_EQUALS, '=', '+' },
		{ SDL_SCANCODE_LEFTBRACKET, '[', '{' }, { SDL_SCANCODE_RIGHTBRACKET, ']', '}' }, { SDL_SCANCODE_BACKSLASH, '\\', '|' },
		{ SDL_SCANCODE_SEMICOLON, ';', ':' }, { SDL_SCANCODE_APOSTROPHE, '\'', '"' }, { SDL_SCANCODE_GRAVE, '`', '~' },
		{ SDL_SCANCODE_COMMA, ',', '<' }, { SDL_SCANCODE_PERIOD, '.', '>' }, { SDL_SCANCODE_SLASH, '/', '?' },
		{ SDL_SCANCODE_KP_DIVIDE, '/', '/' }, { SDL_SCANCODE_KP_MULTIPLY, '*', '*' }, { SDL_SCANCODE_KP_MINUS, '-', '-' },
		{ SDL_SCANCODE_KP_PLUS, '+', '+' }, { SDL_SCANCODE_KP_PERIOD, '.', '.' },
		{ SDL_SCANCODE_KP_1, '1', '1' }, { SDL_SCANCODE_KP_2, '2', '2' }, { SDL_SCANCODE_KP_3, '3', '3' },
		{ SDL_SCANCODE_KP_4, '4', '4' }, { SDL_SCANCODE_KP_5, '5', '5' }, { SDL_SCANCODE_KP_6, '6', '6' },
		{ SDL_SCANCODE_KP_7, '7', '7' }, { SDL_SCANCODE_KP_8, '8', '8' }, { SDL_SCANCODE_KP_9, '9', '9' },
		{ SDL_SCANCODE_KP_0, '0', '0' },
	};
	for (size_t i = 0; i < sizeof t / sizeof t[0]; i++)
		if (t[i].sc == sc) { *lo = t[i].lo; *up = t[i].up; return; }
}

static int is_modifier(int sc)
{
	return sc == SDL_SCANCODE_LSHIFT || sc == SDL_SCANCODE_RSHIFT || sc == SDL_SCANCODE_LCTRL ||
	       sc == SDL_SCANCODE_RCTRL || sc == SDL_SCANCODE_LALT || sc == SDL_SCANCODE_RALT;
}

/* ---- the machine -------------------------------------------------------- */

/* All of it is in guest memory: a savestate carries it. */
static struct
{
	coro *engine;
	int started;           /* Init got to the first frame */
	int ended;             /* the program returned */
	char engine_error[512];
	uint8_t buttons[128], sent[128];
	int32_t axes[8], sent_axes[8];
	int audio_frames;
	int16_t audio[MIX_RATE * 2];
	int pic_w, pic_h;      /* the picture's size, worked out at every swap */
	int frame_swapped;     /* the program swapped its window this frame */
	int focused;
} g;

/* The picture handed out, and the drawing switch below, are in no savestate.
 * A Turbo seek runs frames without drawing them and stores states on the
 * way; each must be the same bytes as a state stored after the same frames
 * drawn. Every frame drawn copies the whole window into it and nothing reads
 * it back, so it is only output. */
ECL_INVISIBLE static uint32_t g_picture[MAX_W * MAX_H];

/* The game's state, as the program gives it after every frame
 * (ChimeraState.hx, patch CodenameEngine/0003): the "Game State" memory
 * domain, which the property table below names. */
struct game_state
{
	double song_position;   /* 0 */
	double beat;            /* 8 */
	int32_t step;           /* 16 */
	int32_t score;          /* 20 */
	double health;          /* 24 */
	int32_t misses;         /* 32 */
	int32_t combo;          /* 36 */
	double accuracy;        /* 40 */
	uint8_t in_song;        /* 48 */
	uint8_t pad[3];
	int32_t random_seed;    /* 52 */
	uint64_t frame;         /* 56 */
};
static_assert(sizeof(game_state) == 64, "the property table's offsets");
static game_state g_state;

extern "C" void chimera_game_state(double song_position, double beat, int step, double health, int score, int misses,
                                   int combo, double accuracy, int in_song, int random_seed)
{
	g_state.song_position = song_position;
	g_state.beat = beat;
	g_state.step = step;
	g_state.health = health;
	g_state.score = score;
	g_state.misses = misses;
	g_state.combo = combo;
	g_state.accuracy = accuracy;
	g_state.in_song = in_song ? 1 : 0;
	g_state.random_seed = random_seed;
}

static char g_load_error[1024];
ECL_INVISIBLE static int g_render = 1;

/* ---- the window's OpenGL: Mesa's OSMesa ---------------------------------- */

struct cne_gl
{
	OSMesaContext ctx;
	uint32_t *buffer;
	int w, h;
};
static cne_gl *g_current;

extern "C" bool chimera_gl_load_library(void) { return true; }

extern "C" SDL_FunctionPointer chimera_gl_get_proc_address(const char *proc)
{
	return (SDL_FunctionPointer)OSMesaGetProcAddress(proc);
}

/* The "drawingCode" setting, asked by Mesa (waterbox/mesa-patches/0002) when
 * llvmpipe starts: AVX2, the default (as in the Godot cores, owner
 * 2026-10-28), lets it make x86-64-v3 code on a computer that has those
 * instructions; "Baseline", and a computer without them, the baseline
 * x86-64's, the same everywhere. */
extern "C" int chimera_llvmpipe_avx2(void)
{
	char code[16] = "";
	wbx_setting_str("drawingCode", code, (int)sizeof code);
	return strcmp(code, "Baseline") == 0 ? 0 : 1;
}

/* jit-symbols.c: the same, for a library that looks for libGL by name */
extern "C" void *chimera_gl_lookup(const char *name) { return (void *)OSMesaGetProcAddress(name); }

static bool gl_bind(cne_gl *gl, int w, int h)
{
	if (w <= 0 || h <= 0) { w = gl->w ? gl->w : 1; h = gl->h ? gl->h : 1; }
	if (w > MAX_W) w = MAX_W;
	if (h > MAX_H) h = MAX_H;
	if (!gl->buffer || w != gl->w || h != gl->h)
	{
		uint32_t *b = (uint32_t *)realloc(gl->buffer, (size_t)w * h * 4);
		if (!b) return false;
		memset(b, 0, (size_t)w * h * 4);
		gl->buffer = b;
		gl->w = w;
		gl->h = h;
	}
	if (!OSMesaMakeCurrent(gl->ctx, gl->buffer, GL_UNSIGNED_BYTE, w, h)) return false;
	OSMesaPixelStore(OSMESA_Y_UP, 0);   /* the first row is the top one */
	g_current = gl;
	return true;
}

extern "C" void *chimera_gl_create_context(int major, int minor, int profile, int flags, int width, int height)
{
	(void)flags;
	if (profile == SDL_GL_CONTEXT_PROFILE_ES) return NULL;
	int attribs[] = {
		OSMESA_FORMAT, OSMESA_BGRA,
		OSMESA_DEPTH_BITS, 24,
		OSMESA_STENCIL_BITS, 8,
		OSMESA_ACCUM_BITS, 0,
		OSMESA_PROFILE, profile == SDL_GL_CONTEXT_PROFILE_CORE ? OSMESA_CORE_PROFILE : OSMESA_COMPAT_PROFILE,
		OSMESA_CONTEXT_MAJOR_VERSION, major > 0 ? major : 2,
		OSMESA_CONTEXT_MINOR_VERSION, major > 0 ? minor : 1,
		0,
	};
	OSMesaContext ctx = OSMesaCreateContextAttribs(attribs, g_current ? g_current->ctx : NULL);
	if (!ctx) return NULL;
	cne_gl *gl = (cne_gl *)calloc(1, sizeof *gl);
	gl->ctx = ctx;
	if (!gl_bind(gl, width, height))
	{
		OSMesaDestroyContext(ctx);
		free(gl);
		return NULL;
	}
	return gl;
}

extern "C" bool chimera_gl_make_current(void *context, int width, int height)
{
	if (!context)
	{
		OSMesaMakeCurrent(NULL, NULL, 0, 0, 0);
		g_current = NULL;
		return true;
	}
	return gl_bind((cne_gl *)context, width, height);
}

extern "C" bool chimera_gl_swap(int width, int height)
{
	cne_gl *gl = g_current;
	if (!gl) return true;
	static void (*finish)(void);
	if (!finish) finish = (void (*)(void))OSMesaGetProcAddress("glFinish");
	finish();
	const int w = gl->w, h = gl->h;
	if (g_render)
		for (int i = 0; i < w * h; i++) g_picture[i] = gl->buffer[i] | 0xff000000u;
	g.pic_w = w;
	g.pic_h = h;
	g.frame_swapped = 1;
	/* a window resized since: the next frame draws at its new size */
	if (width != gl->w || height != gl->h) gl_bind(gl, width, height);
	return true;
}

extern "C" void chimera_gl_destroy_context(void *context)
{
	cne_gl *gl = (cne_gl *)context;
	if (!gl) return;
	if (g_current == gl)
	{
		OSMesaMakeCurrent(NULL, NULL, 0, 0, 0);
		g_current = NULL;
	}
	OSMesaDestroyContext(gl->ctx);
	free(gl->buffer);
	free(gl);
}

extern "C" void chimera_display_size(int *width, int *height)
{
	*width = MAX_W;
	*height = MAX_H;
}

/* ---- the program, on its coroutine ---------------------------------------- */

/* the program's command line, from the project's settings: always given, so
 * hxcpp never looks for the computer's (/proc/<pid>/cmdline) */
static char g_arg_mod[256], g_arg_song[256], g_arg_diff[64];
static char *g_argv[8];

static void make_command_line(void)
{
	int n = 0;
	static char program[] = "CodenameEngine";
	static char opt_mod[] = "-mod", opt_song[] = "-song";
	g_argv[n++] = program;
	wbx_setting_str("mod", g_arg_mod, (int)sizeof g_arg_mod);
	if (g_arg_mod[0])
	{
		g_argv[n++] = opt_mod;
		g_argv[n++] = g_arg_mod;
	}
	/* "song" or "song difficulty" */
	char song[320] = "";
	wbx_setting_str("startSong", song, (int)sizeof song);
	if (song[0])
	{
		char *space = strchr(song, ' ');
		if (space) { *space = 0; snprintf(g_arg_diff, sizeof g_arg_diff, "%s", space + 1); }
		snprintf(g_arg_song, sizeof g_arg_song, "%s", song);
		g_argv[n++] = opt_song;
		g_argv[n++] = g_arg_song;
		if (g_arg_diff[0]) g_argv[n++] = g_arg_diff;
	}
	g_argv[n] = NULL;
	_hxcpp_argc = n;
	_hxcpp_argv = g_argv;
}

static void engine_main(void)
{
	hxcpp_set_top_of_stack();
	lime_register_prims();
	const char *err = hxRunLibrary();
	if (err) snprintf(g.engine_error, sizeof g.engine_error, "%s", err);
	g.ended = 1;
	fprintf(stderr, "cne-core: the program ended%s%s\n", err ? ": " : "", err ? err : "");
}

/* patch lime/0002: before every pass of Lime's loop, the core's turn */
extern "C" void chimera_lime_yield(void)
{
	g.started = 1;
	coro_yield(g.engine);
}

extern "C" double chimera_lime_frame_ms(void) { return 1000.0 / cne_clock_fps(); }

/* ---- the frame's events ---------------------------------------------------- */

static SDL_Window *the_window(void)
{
	int n = 0;
	SDL_Window **list = SDL_GetWindows(&n);
	SDL_Window *w = (list && n > 0) ? list[0] : NULL;
	SDL_free(list);
	return w;
}

static void send_key(int i, bool down, SDL_Window *win)
{
	const int sc = g_codes[i];
	SDL_SendKeyboardKey(0, 0, sc, (SDL_Scancode)sc, down);
	if (down && win && SDL_TextInputActive(win))
	{
		char lo, up;
		key_chars(sc, &lo, &up);
		bool shift = false;
		for (int k = 0; k < INPUT_COUNT; k++)
			if (g_inputs[k].kind == KEY && (g_codes[k] == SDL_SCANCODE_LSHIFT || g_codes[k] == SDL_SCANCODE_RSHIFT) && g.buttons[k])
				shift = true;
		char text[2] = { shift ? up : lo, 0 };
		if (text[0]) SDL_SendKeyboardText(text);
	}
}

static void send_inputs(void)
{
	SDL_Window *win = the_window();
	if (!win) return;
	if (!g.focused)
	{
		/* once, as a desktop tells a window it has just opened */
		SDL_SetKeyboardFocus(win);
		SDL_SetMouseFocus(win);
		g.focused = 1;
	}
	/* the mouse's place, in the window's pixels */
	int ww = 1, wh = 1;
	SDL_GetWindowSize(win, &ww, &wh);
	if (g.axes[0] != g.sent_axes[0] || g.axes[1] != g.sent_axes[1])
	{
		const float x = (float)((double)g.axes[0] * ww / 65536.0), y = (float)((double)g.axes[1] * wh / 65536.0);
		SDL_SendMouseMotion(0, win, 0, false, x, y);
		g.sent_axes[0] = g.axes[0];
		g.sent_axes[1] = g.axes[1];
	}
	/* modifiers down first, then the other keys and buttons; the others
	 * up, then the modifiers: Shift and A pressed together type "A" */
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < INPUT_COUNT; i++)
		{
			if (g.buttons[i] == g.sent[i] || !g.buttons[i]) continue;
			const int mod = g_inputs[i].kind == KEY && is_modifier(g_codes[i]);
			if (mod != (pass == 0)) continue;
			if (g_inputs[i].kind == KEY) send_key(i, true, win);
			else if (g_inputs[i].kind == MB) SDL_SendMouseButton(0, win, 0, (Uint8)g_codes[i], true);
			else SDL_SendMouseWheel(0, win, 0, 0.0f, (float)g_codes[i], SDL_MOUSEWHEEL_NORMAL);
			g.sent[i] = 1;
		}
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < INPUT_COUNT; i++)
		{
			if (g.buttons[i] == g.sent[i] || g.buttons[i]) continue;
			const int mod = g_inputs[i].kind == KEY && is_modifier(g_codes[i]);
			if (mod != (pass == 1)) continue;
			if (g_inputs[i].kind == KEY) send_key(i, false, win);
			else if (g_inputs[i].kind == MB) SDL_SendMouseButton(0, win, 0, (Uint8)g_codes[i], false);
			g.sent[i] = 0;
		}
}

/* ---- Chimera's calls --------------------------------------------------------- */

ECL_EXPORT const char *GetLoadError(void) { return g_load_error; }

ECL_EXPORT int Init(void)
{
	g_load_error[0] = 0;
	if (g.engine)
	{
		snprintf(g_load_error, sizeof g_load_error, "error.already_running");
		return 0;
	}
	long fps = wbx_setting_long("frameRate", 60);
	if (fps < 1 || fps > 1000) fps = 60;
	long long start = (long long)wbx_setting_long("startTime", 946684800L);
	unsigned long long seed = wbx_setting_ulong("randomSeed", 0);
	cne_clock_set((uint32_t)fps, start);
	cne_random_seed(seed);
	for (int a = 0; a < AXIS_COUNT; a++) g.axes[a] = g.sent_axes[a] = g_axis_neutral[a];

	if (!cne_files_load(g_load_error, (int)sizeof g_load_error)) return 0;
	cne_saves_init();
	make_command_line();

	/* the program's stack: guest memory, as big as hscript's recursion may want */
#ifdef CNE_BREAK_STACK_INVISIBLE
	g.engine = coro_create(engine_main, (size_t)32 << 20);
#else
	g.engine = coro_create(engine_main, (size_t)64 << 20);
#endif
	if (!g.engine)
	{
		snprintf(g_load_error, sizeof g_load_error, "error.out_of_memory");
		return 0;
	}
	coro_resume(g.engine);
	if (!g.started)
	{
		snprintf(g_load_error, sizeof g_load_error, "error.engine_did_not_start" TEXT_ARG "%s",
		         g.engine_error[0] ? g.engine_error : "?");
		return 0;
	}
	return 1;
}

ECL_EXPORT void SetButton(int32_t index, int32_t state)
{
	if (index >= 0 && index < INPUT_COUNT) g.buttons[index] = state ? 1 : 0;
}

ECL_EXPORT void SetAxis(int32_t index, int32_t value)
{
	if (index >= 0 && index < AXIS_COUNT) g.axes[index] = value;
}

ECL_EXPORT void SetRenderingEnabled(int on) { g_render = on != 0; }

ECL_EXPORT void FrameAdvance(uint64_t packed)
{
	(void)packed;
	const uint64_t frame = cne_clock_frame();
	const uint32_t fps = cne_clock_fps();
	const int n = (int)(((frame + 1) * MIX_RATE) / fps - (frame * MIX_RATE) / fps);
	g.frame_swapped = 0;
	if (g.started && !g.ended)
	{
		send_inputs();
		cne_clock_advance();
		coro_resume(g.engine);
	}
	else
	{
		cne_clock_advance();
	}
	g_state.frame = cne_clock_frame();
	ALCdevice *dev = chimera_lime_alc_device();
	if (dev && !g.ended)
		alcRenderSamplesSOFT(dev, g.audio, n);
	else
		memset(g.audio, 0, (size_t)n * 4);
	g.audio_frames = n;
}

ECL_EXPORT uint32_t *GetVideoBgra(void) { return g_picture; }
ECL_EXPORT int GetVideoWidth(void) { return g.pic_w ? g.pic_w : 1280; }
ECL_EXPORT int GetVideoHeight(void) { return g.pic_h ? g.pic_h : 720; }
ECL_EXPORT int16_t *GetAudio(void) { return g.audio; }
ECL_EXPORT int GetAudioSampleCount(void) { return g.audio_frames; }
ECL_EXPORT int GetVsyncNumerator(void) { return (int)cne_clock_fps(); }
ECL_EXPORT int GetVsyncDenominator(void) { return 1; }
/* Lime takes the window's events on every pass of its loop */
ECL_EXPORT int InputWasRead(void) { return 1; }
ECL_EXPORT uint64_t GetCycleCount(void) { return cne_clock_frame(); }

ECL_EXPORT int GetMemoryDomainCount(void) { return 1; }
ECL_EXPORT const char *GetMemoryDomainName(int index) { return index == 0 ? "Game State" : ""; }
ECL_EXPORT uint8_t *GetMemoryDomainPtr(int index) { return index == 0 ? (uint8_t *)&g_state : NULL; }
ECL_EXPORT int64_t GetMemoryDomainSize(int index) { return index == 0 ? (int64_t)sizeof g_state : 0; }
ECL_EXPORT int GetMemoryDomainWritable(int index) { (void)index; return 0; }

/* the game's properties (Chimera's docs/game-cores.md): read only, as the
 * program gives them; a poke would change nothing of the game */
ECL_EXPORT const char *GetGameProperties(void)
{
	return "{\"properties\": ["
	       "{\"name\": \"Song.Position\", \"domain\": \"Game State\", \"offset\": 0, \"type\": \"f64\", \"group\": \"Song\", \"writable\": false, \"description\": \"prop.song_position\"},"
	       "{\"name\": \"Song.Beat\", \"domain\": \"Game State\", \"offset\": 8, \"type\": \"f64\", \"group\": \"Song\", \"writable\": false, \"description\": \"prop.beat\"},"
	       "{\"name\": \"Song.Step\", \"domain\": \"Game State\", \"offset\": 16, \"type\": \"s32\", \"group\": \"Song\", \"writable\": false, \"description\": \"prop.step\"},"
	       "{\"name\": \"Play.Score\", \"domain\": \"Game State\", \"offset\": 20, \"type\": \"s32\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.score\"},"
	       "{\"name\": \"Play.Health\", \"domain\": \"Game State\", \"offset\": 24, \"type\": \"f64\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.health\"},"
	       "{\"name\": \"Play.Misses\", \"domain\": \"Game State\", \"offset\": 32, \"type\": \"s32\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.misses\"},"
	       "{\"name\": \"Play.Combo\", \"domain\": \"Game State\", \"offset\": 36, \"type\": \"s32\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.combo\"},"
	       "{\"name\": \"Play.Accuracy\", \"domain\": \"Game State\", \"offset\": 40, \"type\": \"f64\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.accuracy\"},"
	       "{\"name\": \"Play.In Song\", \"domain\": \"Game State\", \"offset\": 48, \"type\": \"bool\", \"group\": \"Play\", \"writable\": false, \"description\": \"prop.in_song\"},"
	       "{\"name\": \"Random.Seed\", \"domain\": \"Game State\", \"offset\": 52, \"type\": \"s32\", \"group\": \"Random\", \"writable\": false, \"description\": \"prop.random_seed\"},"
	       "{\"name\": \"Frame\", \"domain\": \"Game State\", \"offset\": 56, \"type\": \"u64\", \"writable\": false, \"description\": \"prop.frame\"}"
	       "]}";
}

/* Export Save Data (miniBox's ready-made window): what the engine wrote in
 * its save folder (cne-files.c) */
ECL_EXPORT int32_t GetSaveDataFileCount(void) { return cne_saves_count(); }
ECL_EXPORT const char *GetSaveDataFileName(int32_t index) { return cne_saves_name(index); }
ECL_EXPORT int64_t GetSaveDataFileSize(int32_t index) { return cne_saves_size(index); }
ECL_EXPORT const uint8_t *GetSaveDataFileBuffer(int32_t index) { return cne_saves_data(index); }
