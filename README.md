# chimera-core-codenameengine

A core for [Chimera](https://github.com/ToolAssisted-run/chimera), the
frontend for tool-assisted speedruns, that plays **[Codename
Engine](https://github.com/CodenameCrew/CodenameEngine)**, a Friday Night
Funkin' mod engine, and the mods made for it. It is the engine itself
(v1.1.0-rc4, written in Haxe on HaxeFlixel, OpenFL and Lime) built for
Chimera's sandbox, and produces one file, `codenameengine.chimeraCore`. In
Chimera it is the **Codename Engine** game core.

## Credits

**Codename Engine is CodenameCrew's work**
([github.com/CodenameCrew/CodenameEngine](https://github.com/CodenameCrew/CodenameEngine),
[codename-engine.com](https://codename-engine.com)), made by its main
developers and [its contributors](https://github.com/CodenameCrew/CodenameEngine/graphs/contributors),
under the Apache-2.0 licence. This repository only builds it for Chimera,
with the changes in `patches/`; everything the engine does is theirs. It
also builds CodenameCrew's versions of HaxeFlixel, OpenFL, Lime and hxcpp,
and flixel-animate by MaybeMaru, foxlite, hscript-improved and the libraries
the package lists with their licences. Friday Night Funkin' is by
ninjamuffin99, PhantomArcade, evilsk8r, kawaisprite and their team; none of
its art, music or charts is in this repository or the package.

## Status

Not published. Work in progress (Chimera issue 785):

- The engine starts, shows its title screen and plays a song, on a
  placeholder assets pack this repository makes; the sandbox and a plain
  native build agree on the sound, the steps and every picture but the
  engine's memory counter; savestates land where the straight run does, in
  the same process and in another.
- Not tried: Friday Night Funkin's own assets, and any mod.
- Slow: the picture is drawn on the processor (Mesa's llvmpipe); at
  1280x720 a frame takes about a sixth of a second.

## What you bring

- **The assets**: the `assets` folder of a Codename Engine v1.1.0-rc4
  release, as a zip (a zip of the release's whole folder works too). The
  core carries none of Friday Night Funkin's art, music or charts.
- **Mods** (optional): each as the zip the engine reads, in the project's
  Mods slot. The Mod setting says which one the engine starts in.

## Buttons and settings

- **The keyboard**: every key of a US keyboard, under its name. The notes
  are the arrow keys (or D, F, J, K) by default, Enter accepts and Escape
  goes back, as the engine's own options say.
- **The mouse**: Mouse X and Mouse Y say where it is in the window (0 to
  65535 from edge to edge), with its buttons and its wheel.
- **Settings**: Frame Rate (frames in a second of the game's time; 60 by
  default), Random Seed, Start Time (the date the game reads), Mod (the mod
  to start in) and Start Song (a song to start at, as `name difficulty`).
  All of them are part of the machine: a movie needs the same values.

## Building

[docs/BUILDING.md](docs/BUILDING.md); the design log is
[docs/PLAN.md](docs/PLAN.md).
