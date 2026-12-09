# AGENTS.md - chimera-core-codenameengine

Codename Engine (a Friday Night Funkin' mod engine in Haxe) as a Chimera
game core: the engine compiled to C++ with hxcpp, its window, sound and
files answered by the core, built for miniBox's sandbox. The user brings the
assets of a Codename Engine release and the mods. Read Chimera's
`docs/new-core.md` and this repository's `docs/PLAN.md` first.

## Layout

- `extern/` - Codename Engine and its libraries (hxcpp, Lime, OpenFL,
  HaxeFlixel and the rest), submodules at pinned commits. Never built in and
  never edited: `waterbox/prepare-src.sh` copies them to `build/src` and
  applies `patches/<name>/` there.
- `patches/<name>/` - numbered patches to each; every one is a build option
  or a hook, keyed on `chimera` (Haxe, project files) or `CHIMERA_CORE`
  (C, C++).
- `waterbox/core/` - the core's own code: `cne-core.cpp` (Chimera's calls,
  the coroutine the program runs on, the window's OpenGL, the controls, the
  sound), `cne-files.c` (the disk in memory), `cne-seams.c` (the clock,
  random numbers, the computer), `coro.c`, `program-files.S`.
- `waterbox/` - the build scripts, the package's declarations
  (`waterbox.config`, `file_slots.json`, `default_keybinds.json`,
  `package-licenses.json`, `languages/`), the test harness (`gate-harness.h`,
  `run-native.c`, `run-wbx.c`, `input-names.h`), `run-gate.sh`.
- `tests/make-placeholder-assets.py` - the assets the tests run on.
- `build/` - every output. Ignored by git.

## Commands, in order

    mb=<chimera>/extern/chimera-common-minibox
    waterbox/run-gate.sh -m $mb -b            # builds everything, then the tests
    waterbox/build-package.sh -r <chimera>    # the package, installed

docs/BUILDING.md has each step on its own.

## Rules

- Everything the program can observe comes from the core: no host clock,
  file, environment, process or processor count. A new question the engine
  asks the C library gets an answer in `cne-seams.c` or `cne-files.c`, the
  same in both builds, wrapped in `link-core.sh`.
- The program runs on the coroutine's stack, which is guest memory: hxcpp's
  garbage collector reads that stack, so it must be in every state.
- A change to the controls changes `waterbox/core/cne-inputs.h` and
  `waterbox.config` together, in the same order.
- Never put Friday Night Funkin's assets (Codename Engine's `assets/` or
  `art/`) into the build, the tests, the package or CI.
- Every new test is broken on purpose once and seen to fail.
- Write in plain language; prose is ASCII. Commits: `type(scope): what
  changed`, a body with how it was tested.
