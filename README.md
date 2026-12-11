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

Published: the nightly releases of this repository have
`codenameengine.chimeraCore` (the first, nightly-2026-12-10, from
1ecb1933). What has been tried (Chimera issue 785):

- The engine starts, shows its title screen and plays a song, on a
  placeholder assets pack this repository makes; the sandbox and a plain
  native build agree on the sound, the steps and every picture but the
  engine's memory counter; savestates land where the straight run does, in
  the same process and in another.
- With Codename Engine v1.1.0-rc4's own release zip in the Assets slot it
  goes from power-on through the menus to Week 1 in story mode and plays
  its three songs with every note hit; savestates load in another process
  where the straight run is; Chimera's window and chimera-run play a movie
  of it as the sandbox does.
- Not tried: any mod, and the release's other weeks.
- Slow: the picture is drawn on the processor (Mesa's llvmpipe): on
  Bopeebo's stage a frame takes about a tenth of a second of one core.

## What you bring

- **The assets**: download `Codename.Engine-Linux.zip` from Codename
  Engine's [v1.1.0-rc4 release](https://github.com/CodenameCrew/CodenameEngine/releases/tag/v1.1.0-rc4)
  (the version this core is built from) and put it, as it is, in the
  project's Assets slot. The core reads only the zip's `assets` folder: it
  never runs the program in it. A zip of just that `assets` folder works
  the same and is smaller. The core carries none of Friday Night Funkin's
  art, music or charts.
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
