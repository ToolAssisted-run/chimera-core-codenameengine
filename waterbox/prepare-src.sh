#!/usr/bin/env bash
# Copies every pinned upstream (extern/<name>) into build/src/<name> and
# applies this repository's patches to the copy (patches/<name>/*.patch, in
# order). The submodules are never written to: Haxe's and hxcpp's tools
# write beside the sources they build. A copy is made again when its
# submodule's commit or its patches change.
#
# Usage: waterbox/prepare-src.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
mkdir -p "$root/build/src"
for ext in "$root"/extern/*/; do
	name="$(basename "$ext")"
	[ -e "$ext/.git" ] || { echo "prepare-src: extern/$name is not checked out (git submodule update --init)" >&2; exit 1; }
	dst="$root/build/src/$name"
	pdir="$root/patches/$name"
	stamp="$(git -C "$ext" rev-parse HEAD) $( (cat "$pdir"/*.patch 2>/dev/null || true) | sha1sum | cut -c1-40)"
	if [ -f "$dst/.chimera-source" ] && [ "$(cat "$dst/.chimera-source")" = "$stamp" ]; then
		continue
	fi
	echo "prepare-src: $name"
	rm -rf "$dst"
	mkdir -p "$dst"
	# the tree and, for Lime, the libraries it carries as submodules of its own
	if [ "$name" = CodenameEngine ]; then
		# never the game's own art and assets: they are not ours to give
		# (the user brings the assets folder), and nothing may build them in
		git -C "$ext" archive HEAD -- . ':!assets' ':!art' | tar -x -C "$dst"
	else
		git -C "$ext" archive HEAD | tar -x -C "$dst"
	fi
	git -C "$ext" submodule foreach --quiet 'echo $sm_path' 2>/dev/null | while read -r sm; do
		[ -n "$(ls -A "$ext/$sm" 2>/dev/null)" ] || continue
		mkdir -p "$dst/$sm"
		git -C "$ext/$sm" archive HEAD | tar -x -C "$dst/$sm"
	done
	for p in "$pdir"/*.patch; do
		[ -f "$p" ] || continue
		echo "prepare-src:   $(basename "$p")"
		patch -d "$dst" -p1 --quiet --no-backup-if-mismatch < "$p"
	done
	echo "$stamp" > "$dst/.chimera-source"
done
