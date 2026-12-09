#!/usr/bin/env bash
# Installs the Haxe toolchain the engine is built with, into build/tools,
# and a haxelib repository of its own in build/haxelib:
#   - Haxe 4.3.7 (the version Codename Engine asks for) and Neko 2.4.1,
#     which haxelib and the build tools of hxcpp and Lime run on;
#   - every library as a "dev" library pointing at build/src/<name>
#     (prepare-src.sh), so the pinned and patched copies are what is built;
#   - the libraries Codename Engine takes from haxelib, at pinned versions.
# Then it builds hxcpp's and Lime's own build tools in their copies.
# Writes build/haxe-env.sh, which the other scripts source.
#
# Usage: waterbox/setup-haxe.sh   (after prepare-src.sh)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
tools="$root/build/tools"
mkdir -p "$tools"

fetch() { # url sha256 dir
	local url=$1 sum=$2 dir=$3
	[ -f "$dir/.done" ] && return 0
	rm -rf "$dir"; mkdir -p "$dir"
	curl -sSL -o "$dir.tgz" "$url"
	echo "$sum  $dir.tgz" | sha256sum -c --quiet
	tar -xzf "$dir.tgz" -C "$dir" --strip-components=1
	rm -f "$dir.tgz"
	touch "$dir/.done"
}
fetch https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-linux64.tar.gz \
	"${HAXE_SHA256:-$(cat "$here/sums/haxe-4.3.7-linux64.sha256")}" "$tools/haxe"
fetch https://github.com/HaxeFoundation/neko/releases/download/v2-4-1/neko-2.4.1-linux64.tar.gz \
	"${NEKO_SHA256:-$(cat "$here/sums/neko-2.4.1-linux64.sha256")}" "$tools/neko"

cat > "$root/build/haxe-env.sh" <<ENV
export PATH="$tools/haxe:$tools/neko:\$PATH"
export LD_LIBRARY_PATH="$tools/neko\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export HAXE_STD_PATH="$tools/haxe/std"
export HAXELIB_PATH="$root/build/haxelib"
ENV
# shellcheck disable=SC1091
. "$root/build/haxe-env.sh"
mkdir -p "$HAXELIB_PATH"

for n in hxcpp lime openfl flixel flixel-addons flixel-animate hscript-improved foxlite; do
	haxelib dev "$n" "$root/build/src/$n" > /dev/null
done
while read -r n v; do
	[ -n "$n" ] || continue
	haxelib list "$n" 2>/dev/null | grep -q "\[$v\]" || haxelib install "$n" "$v" --always --quiet > /dev/null
	haxelib set "$n" "$v" --always > /dev/null
done < "$here/haxelibs.txt"

if [ ! -f "$root/build/src/hxcpp/hxcpp.n" ]; then
	(cd "$root/build/src/hxcpp/tools/hxcpp" && haxe compile.hxml)
fi
if [ ! -f "$root/build/src/lime/.tools-built" ]; then
	(cd "$root/build/src/lime/tools" && haxe tools.hxml)
	touch "$root/build/src/lime/.tools-built"
fi
haxe --version
haxelib list
