# Building the Codename Engine core

Everything runs on an x86-64 Linux machine (Ubuntu 24.04 is what it was made
on). The outputs all go under `build/`, which git ignores.

## What you need

- gcc and g++ 13, make, cmake, ninja, meson, python3 (with `mako` and
  `packaging` for Mesa, which `setup-mesa.sh` installs in a virtual
  environment of its own when the system has none), curl, git, unzip, bzip2,
  and bison and flex for Mesa.
- The D-Bus headers (`libdbus-1-dev`): Lime's OpenAL Soft compiles against
  them in both builds, though nothing of D-Bus is linked.
- Pillow (`python3-pil`) and ffmpeg with libvorbis, for the placeholder
  assets the tests run on; DejaVu Sans Mono (`fonts-dejavu-core`).
- A Chimera checkout with its submodules, for miniBox (the sandbox and its
  guest toolchain):

      mb=<chimera>/extern/chimera-common-minibox
      meson setup "$mb/build/meson-linux" "$mb" && meson compile -C "$mb/build/meson-linux"
      meson setup "$mb/build/meson-cpp" "$mb" -Dguest_cpp=true && meson compile -C "$mb/build/meson-cpp"

The scripts fetch the rest, each checked against its SHA-256: Haxe 4.3.7 and
Neko 2.4.1 (`setup-haxe.sh`), LLVM 18.1.8 and Mesa 24.0.9 (`build-llvm.sh`,
`setup-mesa.sh`), miniz 3.0.2, the DejaVu fonts 2.37; and the haxelib
libraries at the versions in `waterbox/haxelibs.txt`.

For the frontend test and Chimera's checks, Chimera itself must be built
(its README, "Building": Qt 6.12, then `meson setup` with `-Dqt_ui=enabled`).

## What CI does

`.github/workflows/chimera.yml` does the same from a fresh clone on Ubuntu
24.04: Chimera and miniBox, LLVM and Mesa (cached), `run-gate.sh -b` (every
test asked for by name), the package stamped with the commit, the frontend
test, Chimera's checks, and the package uploaded; a scheduled run or one
started by hand publishes a nightly through Chimera's publish workflow.
None of it needs any of Friday Night Funkin's content.

## The sources

    git clone --recurse-submodules https://github.com/ToolAssisted-run/chimera-core-codenameengine.git

`extern/` holds Codename Engine and its libraries at pinned commits (Lime with
its own C libraries as submodules of its own). They are never built in place:
`prepare-src.sh` copies each into `build/src/<name>` and applies
`patches/<name>/*.patch` to the copy. Codename Engine's `assets/` and `art/`
folders are left out of the copy: the build never reads them.

## The steps, in order

    waterbox/build-deps.sh -m $mb           # LLVM and Mesa, both flavours; the native maths (an hour)
    waterbox/generate-cpp.sh                # sources copied and patched, Haxe tools, the C++ (a minute)
    for f in native guest; do
      waterbox/build-sdl.sh $f -m $mb       # SDL 3
      waterbox/build-lime.sh $f -m $mb      # Lime's native library and its C libraries
      waterbox/build-engine.sh $f -m $mb    # the C++ from Haxe (3400 files)
      waterbox/link-core.sh $f -m $mb       # run-native, or core.wbx and run-wbx
    done
    waterbox/run-gate.sh -m $mb             # the tests (run-gate.sh -b runs all of the above first)
    waterbox/build-package.sh -r <chimera>  # the package, into <chimera>/build/Cores
    tests/run-frontend.sh --chimera-root <chimera>   # the package through chimera-run and Chimera's window
    <chimera>/build/meson-linux/source/ui/test-packages <chimera>/build/Cores   # Chimera's checks

The two flavours are:

- **native**: the computer's C library (glibc), the native reference the
  tests compare the sandbox with: `build/native/run-native`;
- **guest**: miniBox's guest toolchain (musl, the large code model, no PIC,
  no red zone): `build/guest/core.wbx`, and `build/guest/run-wbx`, which runs
  it in the sandbox as Chimera does.

Both compile with the same wrappers (`toolchain.sh`), which define
`CHIMERA_CORE`, the switch every C and C++ patch keys on; the Haxe side keys
on the `chimera` define.

hxcpp keeps a cache of the objects it compiled (`build/hxcpp-cache-<flavour>`):
after a change to one Haxe file, the rebuild compiles only what changed.

## Troubleshooting

- A change to a patch makes the copy in `build/src` again
  (`prepare-src.sh`), and the C++ again when a Haxe or project file changed.
- `run-native <workdir>` and `run-wbx core.wbx <workdir>` take the files of
  a project from the folder: `slots` (`{"assets":["assets.zip"]}`),
  `settings` (`{"startSong":"test normal"}`), and the zips. The setting
  `verboseFiles` (`1` or `2`) makes the core say what the engine looked for
  and did not find, or everything it opened.
