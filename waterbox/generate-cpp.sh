#!/usr/bin/env bash
# Turns Codename Engine's Haxe into C++, once for both flavours: Lime's tool
# writes the program's start (ApplicationMain) and the build's settings from
# project.xml with this repository's defines, and Haxe 4.3.7 writes the C++
# (hxcpp) into build/cpp. Nothing is compiled here (build-engine.sh does).
#
#   -Dchimera             this repository's switches (patches/*/0001):
#                         no Discord, no update checks, no videos, no GitHub,
#                         no threads, no mods' own native libraries, and
#                         nothing of the game's art or assets built in
#   -Dstatic_link         the program as a static library, Lime's native
#                         functions registered by name (STATIC_LINK)
#   -Dforce-synchronous   Lime's work queues run on the one thread
#
# Usage: waterbox/generate-cpp.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
bash "$here/prepare-src.sh"
bash "$here/setup-haxe.sh" > /dev/null
# shellcheck disable=SC1091
. "$root/build/haxe-env.sh"
cne="$root/build/src/CodenameEngine"
# what the C++ is made from: the Haxe sources and the project files (a change
# to Lime's native code alone does not make the C++ again)
stamp="$(cd "$root/build/src" && find . \( -name '*.hx' -o -name '*.xml' -o -name '*.hxml' \) -not -path './lime/project/*' -print0 \
	| sort -z | xargs -0 sha1sum | sha1sum | cut -c1-40)"
out="$root/build/cpp"
if [ -f "$out/.chimera-source" ] && [ "$(cat "$out/.chimera-source")" = "$stamp" ]; then
	echo "generate-cpp: up to date in $out"
	exit 0
fi
cd "$cne"
rm -rf export
haxelib run lime update linux -64 -release -Dchimera -Dstatic_link -Dforce-synchronous -nocffi
haxe export/release/linux/haxe/release.hxml
rm -rf "$out"
mv export/release/linux/obj "$out"
# the files Lime's tool puts beside the program, which the core carries
# (make-program-files.sh)
rm -rf "$root/build/cpp-assets"
mv export/release/linux/bin "$root/build/cpp-assets"
echo "$stamp" > "$out/.chimera-source"
echo "generate-cpp: $(find "$out/src" -name '*.cpp' | wc -l) C++ files in $out"
