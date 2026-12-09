#!/usr/bin/env bash
# Compiles the C++ that generate-cpp.sh wrote - Codename Engine, HaxeFlixel,
# OpenFL, Lime's Haxe side, hscript and the rest, with hxcpp's runtime and
# garbage collector - as a static library for one flavour, with hxcpp's build
# tool, into build/engine-<flavour>/libApplicationMain.a.
#
# Usage: waterbox/build-engine.sh native|guest [-m <miniBox checkout>] [-j N]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
flavour="${1:-}"; shift || true
minibox="${MINIBOX_DIR:-}"; jobs=16
while getopts "m:j:" opt; do case "$opt" in m) minibox="$OPTARG" ;; j) jobs="$OPTARG" ;; *) exit 2 ;; esac; done
tools="$(bash "$here/toolchain.sh" "$flavour" ${minibox:+-m "$minibox"})"
# shellcheck disable=SC1091
. "$root/build/haxe-env.sh"
src="$root/build/cpp"
[ -f "$src/Build.xml" ] || { echo "build-engine: run generate-cpp.sh first" >&2; exit 1; }
work="$root/build/engine-$flavour"
if [ ! -f "$work/.chimera-source" ] || [ "$(cat "$work/.chimera-source")" != "$(cat "$src/.chimera-source")" ]; then
	rm -rf "$work"
	cp -al "$src" "$work"
fi
cd "$work"
# a cache of objects by their sources and flags, so a C++ file Haxe wrote the
# same again is not compiled again
export HXCPP_COMPILE_CACHE="$root/build/hxcpp-cache-$flavour"
mkdir -p "$HXCPP_COMPILE_CACHE"
export CXX="$tools/g++" HXCPP_AR=ar HXCPP_RANLIB=ranlib HXCPP_COMPILE_THREADS="$jobs"
haxelib run hxcpp Build.xml -Dlinux -DHXCPP_M64 -Dstatic_link -DHXCPP_NO_COLOR
ls -la "$work"/*.a
