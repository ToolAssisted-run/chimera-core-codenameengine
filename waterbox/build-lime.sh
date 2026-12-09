#!/usr/bin/env bash
# Builds Lime's native library (its window, OpenGL, sound, images, fonts and
# the C libraries it carries: cairo, pixman, FreeType, HarfBuzz, libpng,
# libjpeg-turbo, zlib, Ogg, Vorbis, Opus, OpenAL Soft, dr_libs, Dear ImGui)
# as a static library for one flavour, with hxcpp's build tool and Lime's own
# Build.xml, into build/lime-<flavour>/liblime.a. SDL is not in it: it is
# build-sdl.sh's. The project folder is copied with hard links per flavour,
# because hxcpp writes its objects beside it.
#
# Usage: waterbox/build-lime.sh native|guest [-m <miniBox checkout>] [-j N]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
flavour="${1:-}"; shift || true
minibox="${MINIBOX_DIR:-}"; jobs=16
while getopts "m:j:" opt; do case "$opt" in m) minibox="$OPTARG" ;; j) jobs="$OPTARG" ;; *) exit 2 ;; esac; done
tools="$(bash "$here/toolchain.sh" "$flavour" ${minibox:+-m "$minibox"})"
# shellcheck disable=SC1091
. "$root/build/haxe-env.sh"
work="$root/build/lime-$flavour"
stamp="$(cat "$root/build/src/lime/.chimera-source")"
# made again when the copy it was made from was (prepare-src.sh)
if [ ! -f "$work/.chimera-source" ] || [ "$(cat "$work/.chimera-source")" != "$stamp" ] \
	|| [ "$root/build/src/lime/.chimera-source" -nt "$work/.chimera-source" ]; then
	rm -rf "$work"
	mkdir -p "$work"
	cp -al "$root/build/src/lime/project" "$work/project"
	echo "$stamp" > "$work/.chimera-source"
fi
cd "$work/project"
# a cache of objects by their sources and flags, so a C++ file Haxe wrote the
# same again is not compiled again
export HXCPP_COMPILE_CACHE="$root/build/hxcpp-cache-$flavour"
mkdir -p "$HXCPP_COMPILE_CACHE"
export CXX="$tools/g++" HXCPP_AR=ar HXCPP_RANLIB=ranlib HXCPP_COMPILE_THREADS="$jobs"
haxelib run hxcpp Build.xml -Dlinux -DHXCPP_M64 -Dstatic_link -Dchimera -Drelease \
	-DOUTPUT_DIR="$work/out" -DHXCPP_NO_COLOR -DHXCPP_VERBOSE=0
find "$work/out" -name "*.a" -exec cp {} "$work/liblime.a" \;
ls -la "$work/liblime.a"
