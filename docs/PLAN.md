# The Codename Engine core: plan and design log

Chimera issue #785 asked for Codename Engine
(https://github.com/CodenameCrew/CodenameEngine), a Friday Night Funkin' mod
engine written in Haxe on HaxeFlixel, OpenFL and Lime, whose mods are
scripts in HScript (an interpreter of a Haxe subset). The owner decided on
2026-12-09 to build it now, as a game core (Chimera's docs/game-cores.md).
No mod or tool-assisted run has been named yet.

## The answers before any code (Chimera's docs/new-core.md, section 1)

- **A new core?** Yes. No core here runs a Haxe program.
- **Licence.** Codename Engine is Apache-2.0. Its libraries are MIT
  (HaxeFlixel, flixel-addons, OpenFL, Lime, hscript-improved, foxlite,
  nape-haxe4, hxWebSockets, markdown), hxcpp's runtime is MIT, and the C
  libraries Lime carries are MIT, BSD, zlib or FreeType licences, with
  OpenAL Soft under the LGPL (version 2 or later) and cairo under the LGPL
  2.1 or the MPL 1.1. Binary and modified redistribution are allowed; the
  package carries the texts.

  The engine's README asks, under "Usage Info", "Please do not": "Release
  the entirety of Codename Engine on platforms (mods that use Codename Engine
  as source are fine)". That is a wish, not a term of the licence; it is put
  to the owner before anything was published; the owner decided to publish
  with clear credit (below, "Publishing, the licences and the names").
  flixel-animate's licence is MIT with a ban on using the software to train
  machine-learning models ("MIT NON-AI License"); it allows redistribution.
- **Content.** Friday Night Funkin's own art, music and charts (the
  engine's `assets/` and `art/` folders) are "All rights reserved" and may
  not be distributed. The core never carries them, and the build never
  reads them (`waterbox/prepare-src.sh` leaves both folders out of its
  copy of the engine). The user brings the `assets` folder of the matching
  Codename Engine release as a zip, and mods as zips (the engine reads
  zipped mods itself). The test scripts use a placeholder assets pack this
  repository makes (`tests/make-placeholder-assets.py`).
- **One thread on one clock?** Yes, with changes:
  - Lime's main loop runs one pass a frame: the program runs on a coroutine
    of the core's, and gives control back before each pass (patch
    lime/0002). No frame is paced or waited for.
  - hxcpp's garbage collector marks with one thread (patch hxcpp/0001);
    `Thread.create` fails with a message instead of starting a thread.
  - Codename Engine's `ALLOW_MULTITHREADING` is off (its asynchronous work
    runs at once), Lime's work queues are synchronous (`force-synchronous`).
  - Lime's streamed sounds are refilled once a frame by the application's
    update, not by a thread (patch lime/0003).
  - OpenAL Soft starts no event thread (patch lime/0004).
- **The clock.** Every clock the program reads (SDL's ticks, hxcpp's
  timer, Haxe's Date, OpenAL's) is the frame clock: it stands still within a
  frame and moves one frame's time between two (core/cne-seams.c).
- **The song's position.** The engine's Conductor reads the song's position
  from FlxSound.time, which is OpenAL's sample offset smoothed with the
  frame clock. The sound is mixed by OpenAL's loopback device, exactly one
  frame's samples a frame (patch lime/0003), so the position moves by a fixed
  step: the song follows the frame clock.
- **Random numbers.** Math.random and Std.random use the C library's rand(),
  whose sequence differs between glibc and musl; the core gives its own,
  seeded by the Random Seed setting (core/cne-seams.c).
- **The picture.** OpenGL only: OpenFL draws with it, and mods bring GLSL
  shaders. The OpenGL is Mesa's llvmpipe behind OSMesa, compiled into the
  core as the Godot cores have it (Mesa 24.0.9 with LLVM 18.1.8, one CPU,
  the build scripts copied from chimera-core-godot47). SDL's window has the
  dummy video driver, with its OpenGL handed to the core (patch lime/0005).
  The GPU bridge can come later.
- **Turned off.** Networking (update checks, the GitHub API, Discord),
  video cutscenes (hxvlc and libVLC), mods' own native libraries, curl,
  mbedTLS and file watching (patches CodenameEngine/0001 and lime/0001).
- **What the user brings.** The `assets` folder of the Codename Engine
  release this core is built from (v1.1.0-rc4), zipped; and the mods to
  play, zipped.
- **What CI can run.** The placeholder assets pack, made by the test
  scripts; no Friday Night Funkin' content.
- **Size.** To be measured.

## The versions (2026-12-09)

The engine is pinned at its latest release, v1.1.0-rc4 (commit 2dd7d81,
2026-11-01), so that the assets of that release are the ones the core
expects. Codename Engine's own build script installs its libraries at the
head of their branches; each is pinned here at the last commit before that
release (2026-11-01 01:48 UTC): cne-hxcpp 68faa52, cne-openfl c557a2c,
cne-lime 2f6e147 (with the C libraries it carries as its own submodules),
cne-flixel 98cfa22, cne-flixel-addons 3b35866, cne-flixel-animate 829938a,
hscript-improved 2fe769a, foxlite 4618355. The libraries taken from haxelib
are pinned by version in `waterbox/haxelibs.txt`. Haxe is 4.3.7, the
version the engine asks for.

## How it is built (2026-12-09)

- **Haxe to C++, once.** `generate-cpp.sh` runs Lime's tool (`lime update
  linux -Dchimera -Dstatic_link -Dforce-synchronous`, without its native
  library: `-nocffi`) to write the program's start and the build settings
  from the engine's project.xml, then Haxe writes the C++ (3427 files) into
  `build/cpp`. The same C++ is compiled for both flavours.
- **hxcpp's build tool, with wrapper compilers.** `build-lime.sh` and
  `build-engine.sh` run hxcpp on Lime's Build.xml and on the generated
  Build.xml with `CXX` set to a wrapper (`toolchain.sh`) that adds each
  flavour's flags; the guest's are miniBox's (musl, the large code model, no
  PIC, no red zone, no stack protector, no CET). Both make static libraries
  (`static_link`): Lime's native functions are registered by name
  (`lime_register_prims`) and the program runs as a library
  (`hxRunLibrary`).
- **SDL 3 on its own** (`build-sdl.sh`, SDL's CMake): the dummy video driver
  only, no sound driver but the dummy, nothing of a desktop. Lime's
  Build.xml leaves out its own SDL list for the core (patch lime/0001).
- **Mesa and LLVM** are the Godot cores' scripts, unchanged
  (`build-llvm.sh`, `setup-mesa.sh`, `mesa-patches/`), and so is the native
  reference's maths (`make-native-libm.sh`: the sandbox's own musl maths in
  both builds).
- **What Lime's tool puts beside the program** - the manifest of the
  program's own asset library and foxlite's shaders - and the DejaVu fonts
  go into one zip the core carries in its read-only data
  (`make-program-files.sh`, `core/program-files.S`).

## The machine (2026-12-09)

- **The program on a coroutine.** Init starts hxcpp's library on a stack of
  its own (64 MiB, `core/coro.c`), which runs Codename Engine's main until
  Lime's loop is about to run its first frame; Lime's loop gives control back
  before each pass (patch lime/0002), so a frame is one pass: SDL's events,
  the update, the drawing. A frame's time is always 1000/fps ms
  (`chimera_lime_frame_ms`), and nothing waits.
- **The garbage collector's stack is in the state.** hxcpp's collector reads
  the stack between the top it was given and where it is, and keeps
  anything that looks like a pointer to an object. On the coroutine, that
  stack is guest memory, saved and loaded with everything else, so a state
  loaded anywhere has the same bytes there, stale ones included; the main
  stack, which no state carries, holds none of the program's frames.
- **The window.** SDL's dummy video driver, with its OpenGL calls handed to
  the core (patch lime/0005): OSMesa contexts of the profile and version Lime
  asks for (OpenGL 4.1 core), drawing into a buffer in the core's memory; a
  swap of the window is the frame's picture (BGRA, made opaque). The display
  is 1920x1080, the window 1280x720 unless a mod changes it.
- **The sound.** Lime opens OpenAL's loopback device instead of a sound card
  (patch lime/0003); after each frame the core mixes exactly that frame's
  samples (44100 / fps, the remainder carried) with
  `alcRenderSamplesSOFT`. Lime's streamed sounds (the songs) are refilled
  once a frame by the application's update instead of a thread. OpenAL
  starts no event thread and mixes with SSE2 only, the same on every
  computer (patch lime/0004).
- **The disk** (`core/cne-files.c`, from chimera-core-thextech's): `/cne`
  is the engine's folder and its working folder; `/cne/assets` the assets
  zip (found inside the zip as the folder holding both `data/` and
  `images/`), inflated a file at a time from sealed memory; `/cne/mods` the
  mods' zips, read in place; the program's own files under `/cne`; anything
  the engine writes (its options, its saves under `/cne/save`, SDL's
  "preferences" folder) in guest memory, in every state. Listings are
  sorted. The C library's file calls and SDL's folder queries are wrapped in
  both builds.
- **The computer.** No other program is ever run: `fork`, `system`, `exec`
  and `posix_spawn` fail (Codename Engine asks `cat /etc/os-release` and
  `/proc/cpuinfo` for its debug overlay, and OpenFL asks `fc-match` for
  fonts); patch CodenameEngine/0002 stops the overlay asking, and OpenFL's
  default fonts are the core's DejaVu (patch openfl/0001). `uname` says
  Linux on x86-64, one processor; the environment is empty; the time zone
  is UTC.
- **The command line** is the core's: `CodenameEngine`, then `-mod <name>`
  and `-song <song> <difficulty>` from the Mod and Start Song settings, so
  hxcpp never reads `/proc/<pid>/cmdline`.
- **Properties** (patch CodenameEngine/0003): after every frame the engine
  gives the core the song's position, beat and step, and the score, health,
  misses, combo and accuracy of the song being played; the core keeps them
  in its "Game State" memory domain, named by its property table
  (`GetGameProperties`). They are read only.
- **Lag**: Lime takes the window's events on every pass of its loop; no
  frame is a lag frame.

## The placeholder assets (2026-12-09)

`tests/make-placeholder-assets.py` makes, from nothing, what the engine reads
to start, show its title screen and play a song: an alphabet (letters drawn
with DejaVu Sans Mono), the title screen's data and pictures, the menu music
(a tone of beeps at 102 beats a minute), a stage, three characters (boxes
with their animations' names on them), the notes and their splashes, the
countdown, the ratings and their sounds, and one song, `test`: 120 beats a
minute, 40 beats, the player's notes on the even beats from 4 (left and up
in turn), the opponent's between them, an instrumental of beeps and a
voice track of a tone (ffmpeg, libvorbis). The names of animations and
files the engine looks for (`arrowLEFT`, `left confirm`, `note impact 1
purple`...) are the engine's, as its code and data name them; nothing of
Friday Night Funkin's art, music or charts is in it.

## Measured (2026-12-09, jaffanator01)

- **The title screen**, 240 frames: native = sandbox in the sound, the
  steps, the clock and every picture but the memory counter; saved and
  loaded before every frame = not; saved at frame 60 and loaded in a new
  host = not; 0.2 s of the computer's time before every frame changes
  nothing. A state is 59 MB.
- **A song** (`startSong` "test normal"), 900 frames: the song's position
  is -2483.33 ms on frame 0 and moves exactly 1000/60 ms every frame through
  the countdown; the countdown reaches 0 on frame 149 and the song starts,
  at 0, on frame 150, and moves 1000/60 ms a frame from there. The 11 notes
  pressed on their frames (269, 329, ... 869) are all hit ("Sick": score
  3300, combo 11, accuracy 1); with no keys all 11 are missed (score -110,
  health 0.4775). Native = sandbox in the sound, the steps, every picture
  but the memory counter and every property every frame (since
  2026-12-10, below); a state saved at frame 450 and loaded in a new host
  ends the song where the straight run does.
- **Size**: core.wbx 223 MB, the package 69 MB.
- **Speed**: about 6 frames a second natively and 5 in the sandbox at
  1280x720 (llvmpipe at the baseline x86-64, one processor): 300 frames of
  the title screen in 50 s natively, 60 s in the sandbox. The time is in
  llvmpipe's rasterizing, by samples of the stack.

## The frontend test, and CI from a fresh clone (2026-12-10)

- `tests/run-frontend.sh` (from the Godot cores'): the package through
  chimera-run, from a project chimera-run makes of the assets and a movie
  and from one written by `tests/make-project.py`, and through Chimera's
  window run headless (Lua's `emu.getcorename()`, since Chimera no longer
  has system ids in Lua); 300 frames of the song with its first note hit,
  the last picture and the Game State compared with the sandbox
  reference's; and the package's 107 bindings as the window's. 5 ok.
- The CI workflow's steps, run by hand in chimera-dev from a fresh clone
  of commit 0952ad0 with nothing cached (no runner for `act` here): the
  clone 4 min, LLVM 16, Mesa 2, `run-gate.sh -b` (every build, then the
  tests) 32: 14 passed; the package; Chimera's test-packages 0 failed;
  56 minutes in all. docs/BUILDING.md was followed as written.
- The first nightly on GitHub (run 48581389466) stopped in the native
  Lime build: Lime's OpenAL Soft compiles `core/rtkit.cpp` against
  `dbus/dbus.h`, which chimera-dev has and GitHub's image has not. Every
  compile of both Lime builds run again with `-M -MG` reads system
  headers from build-essential's packages and `libdbus-1-dev` only (none
  of the pipewire, spa, libdrm, Wayland, udev or X11 paths Lime's build
  files name), and nothing of D-Bus is linked. The workflow installs
  `libdbus-1-dev`, and bison and flex for Mesa (GitHub's image has those
  two; a bare Ubuntu does not). Proved in a bare `ubuntu:24.04` container
  with the workflow's apt line and its steps in order (2026-12-10).

## The release's assets (2026-12-10)

Tested with Codename Engine's own release, `Codename.Engine-Linux.zip` of
v1.1.0-rc4 (220,351,148 bytes, SHA-256
5f3d81544159cf2cfad1bc7fe2c07c40a514fc6d2b28405ccb23e5b28672e471), put as
it is in the Assets slot, as a user would. It is not in this repository and
no test here needs it. Only the sandboxed core ran with it: the release's
own program and scripts were never run, and the native reference was not
run on it either, since it would run the release's HScript outside the
sandbox (owner's rule, 2026-12-10). So native against sandbox is proved on
the placeholder assets only.

- **Boot and menus**: the intro, the title screen, the main menu, the story
  menu (Tutorial, then Week 1 with its three songs) and Bopeebo's stage, by
  their screenshots. Enter, Enter, Enter, Down, Enter from power-on starts
  Week 1; its first countdown is on frame 901.
- **The whole zip or only its assets folder**: a zip of only the release's
  `assets` folder (176 MB) gives the same pictures, sound, steps and clock
  over 600 frames as the whole release zip.
- **Playing the songs**: the harness plays a chart by the game's own song
  position (`--autoplay`, the notes read from the zip by
  `tests/chart-notes.py`, which reads both chart formats: Codename Engine's
  and the older one Fresh's charts use), and writes the keys it held as a
  movie (`--movie-out`) that plays back the same run.
- **Savestates**: Bopeebo (Start Song "bopeebo normal"), 1500 frames with
  its notes played: saved at frame 1000 and loaded in a new host = the
  straight run, in the sound, the steps, every picture and every property
  every frame (16 notes hit, score 4800). A state is 200.7 MB (59.7 MB on
  the placeholder assets).
- **Chimera**: a project with the zip in its Assets slot and the keys the
  sandbox held, 900 frames of Bopeebo: chimera-run and the window (run
  headless) show the sandbox's last picture, every pixel, and its
  properties (score 1800, combo 6, the same random state).
- **Speed** (the processor's time, one core): 0.13 s a frame on Bopeebo in
  the sandbox (201 s for 1500 frames), 0.10 s in chimera-run (90 s for 900).
- **Week 1 in story mode**, 17,400 frames in the sandbox from power-on
  (the menus by a movie, the notes by `--autoplay` on Normal): Bopeebo from
  frame 901, all 59 notes hit (score 17,700, no misses); Fresh from frame
  5,689, all 119 (35,700); Dadbattle from frame 10,763, all 138 (41,400);
  back in the story menu from frame 16,104. Each song starts on the frame
  after the one before it ends; no frame is a lag frame. The sound is 290 s
  for 290 s of frames, silent (RMS under 50) only in the second each of
  Fresh and Dadbattle ends. 39.5 minutes of the processor's time, 0.136 s
  a frame.
- **The week in Chimera**: a project of the zip and the keys the sandbox
  held (321 presses), 17,400 frames: in chimera-run (2,288 s of the
  processor, 1.4 GB of memory) and in the window run headless (2,935 s,
  9.2 GB at most, the window keeping its states) the last picture is the
  sandbox's, every pixel, and in chimera-run so are the properties, the
  random numbers' state among them.
- **Nothing differed from the placeholder assets** in what the core does:
  no file was missing, nothing crashed, no lag frame. The engine's one
  warning ("Failed to add attributes to ./.temp/") is on the placeholder
  assets too.

## Native and sandbox (2026-12-09)

One thing differs between the native reference and the sandbox, and it is
not in the machine's state; a second was found and fixed:

- **The memory counter** in the engine's overlay (top left) shows hxcpp's
  count of bytes in use: 7.57 MB natively and 7.58 MB in the sandbox on the
  title screen. The two builds are compiled differently (glibc and musl,
  the large code model), and a garbage collector that reads its stack for
  pointers keeps a slightly different set of garbage. The tests leave that
  corner (320x64) out of the pictures they compare across the builds; the
  sandbox's own tests compare every picture whole.
- **The random numbers (found and fixed 2026-12-10).** After the first
  note was hit, the pictures differed in what the engine places at random
  (a splash's animation, where a rating flies), while the game's properties
  and the sound agreed. FlxG.random's state, made a property ("Random.Seed",
  patch CodenameEngine/0003), differed from frame 0. The cause: hxcpp seeds
  the C library's numbers at start with `srand(time ^ getpid())`; the
  process id was the native reference's own (a new one every run) and 1 in
  the sandbox. That seeding also replaced the core's Random Seed setting,
  which so had no effect. Now `getpid` answers 1 in both builds, and the
  program's own seed is mixed into the setting's rather than replacing it.
  Measured: 400 frames of the song with three notes hit, native = sandbox in
  every picture but the memory counter and in every property every frame;
  the Random Seed setting at 0 and at 1 starts FlxG.random at two different
  places. The random seed test was seen to fail with the program's seed
  replacing the setting's again (`CNE_BREAK_SEED`, a test build).

## Seen to fail (2026-12-09)

- The session test, with the frame count kept in memory no state carries
  (`CNE_BREAK_CLOCK_INVISIBLE`, a build for this test only): the run loaded
  at frame 300 of 400 ends at clock 100, with other pictures. Failed, as it
  must.
- The same test with the program's stack in memory no state carries
  (`CNE_BREAK_STACK_INVISIBLE`) passed on the title screen: the new host's
  own start leaves the same live frames on that stack, and the garbage
  collector did not keep anything differently in 120 frames. So this
  content does not show the risk the coroutine's stack removes; the stack
  stays in guest memory by design.
- The teeth test is the comparison seeing a change: Enter on frame 30 and
  on frame 31 are two runs.
- The autoplay tests (2026-12-10): a throwaway harness pressing each note
  10 steps late misses all 11 (score 550), so "hits all 11 notes" fails;
  the autoplay's movie with its first held step removed is another run, so
  "replayed as a movie = the autoplay's run" fails.

## The frame rate (user-decided, 2026-12-10)

Codename Engine's own default is 120 frames a second (Options.hx). The core's
Frame Rate setting defaults to 60: every frame is drawn on the processor and
costs the same at any rate, so 60 halves the time a movie takes to make and
to play; a 60 Hz screen shows every frame; and the song's position moves in
steps of 16.7 ms, well inside the engine's narrowest hit window (45 ms for
"Sick"), so every note can still be hit on a frame of its own. 120 and the
others are offered. Proposed on 2026-12-09; the owner chose 60.

## Publishing, the licences and the names (user-decided, 2026-12-10)

- Codename Engine's README asks, under "Usage Info", "Please do not":
  "Release the entirety of Codename Engine on platforms (mods that use
  Codename Engine as source are fine)". The package is the whole engine.
  The owner decided to publish it anyway, crediting CodenameCrew clearly in
  this repository's README and documents (user-decided, 2026-12-10).
- flixel-animate's "MIT NON-AI License" (MIT, plus a ban on using the
  software to train machine-learning models) is accepted as it is, and
  recorded in the package's licences (user-decided, 2026-12-10).
- The core's id is `codenameengine` and its system id `CodenameEngine`
  (user-decided, 2026-12-10).

## The picture is in no state (Chimera's turbo states check, 2026-12-11)

Chimera's Turbo seek runs frames without drawing them
(`SetRenderingEnabled(0)`) and stores states on the way; each must be the
same bytes as a state stored after the same frames drawn, or TAStudio's
state history check reports them as bad (the owner decided on 2026-12-10
that every core's test script checks this). The engine draws every frame
either way (Mesa's llvmpipe, into OSMesa's buffer); only the copy into the
picture handed out was skipped. But that picture, its size and the drawing
switch were in memory a state holds, so Chimera's check named `g_render`,
`g + 0x2abe0` (the picture, 3,690,496 bytes of it at 1280x720) and
`g + 0x814465` (5 bytes: the picture's size, set only on frames drawn).

Every frame drawn copies the whole window into the picture and nothing
reads it back, so the picture and the switch are now `ECL_INVISIBLE`, and
the size is set at every swap, drawn or not. A state of the placeholder project at frame 250, every frame
drawn, went from 104,088,066 to 99,361,278 bytes.

`tests/run-frontend.sh` runs the check as `engine:turbo-states`
(`chimera-run --check-turbo-states 100,200,300` on the placeholder assets'
project, the song playing), and CI asks for it by name. It runs on Mesa's
llvmpipe, as everything in this core does. With the picture put back in
ordinary memory, broken on purpose, it failed and named `g_picture`.

## Next

- A mod, from boot to play; the release's other weeks; the Windows and
  macOS release zips (only the Linux one was tried).
- The scenario on Windows.
- Speed: a Drawing Size setting (a smaller window), the GPU bridge.
- Writable properties, and a property for the song being played.
- The save data slot (a project's own options and saves at power-on).
