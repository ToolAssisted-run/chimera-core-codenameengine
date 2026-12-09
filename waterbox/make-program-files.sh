#!/usr/bin/env bash
# The files the core carries beside the program, as one zip
# (build/program-files.zip, linked in by core/program-files.S and served
# under /cne by core/cne-files.c):
#   - what Lime's tool put beside the program (generate-cpp.sh): the manifest
#     of the program's own asset library and foxlite's shaders (MIT);
#   - core-fonts/: DejaVu 2.37 (its own free licence), the fonts OpenFL draws
#     its default text with here instead of the computer's (patch openfl/0001).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
[ -d "$root/build/cpp-assets" ] || { echo "make-program-files: run generate-cpp.sh first" >&2; exit 1; }
fonts="$root/build/deps/dejavu"
if [ ! -f "$fonts/.done" ]; then
	rm -rf "$fonts"; mkdir -p "$fonts"
	curl -fsSL --retry 3 -o "$fonts/dv.tar.bz2" https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_2_37/dejavu-fonts-ttf-2.37.tar.bz2
	echo "fa9ca4d13871dd122f61258a80d01751d603b4d3ee14095d65453b4e846e17d7  $fonts/dv.tar.bz2" | sha256sum -c --quiet
	tar -xjf "$fonts/dv.tar.bz2" -C "$fonts" --strip-components=1
	rm -f "$fonts/dv.tar.bz2"
	touch "$fonts/.done"
fi
tree="$root/build/program-files"
rm -rf "$tree"
cp -r "$root/build/cpp-assets" "$tree"
mkdir -p "$tree/core-fonts"
for f in DejaVuSans DejaVuSans-Bold DejaVuSans-Oblique DejaVuSans-BoldOblique DejaVuSerif DejaVuSerif-Bold \
	DejaVuSerif-Italic DejaVuSerif-BoldItalic DejaVuSansMono DejaVuSansMono-Bold DejaVuSansMono-Oblique DejaVuSansMono-BoldOblique; do
	cp "$fonts/ttf/$f.ttf" "$tree/core-fonts/"
done
cp "$fonts/LICENSE" "$tree/core-fonts/LICENSE"
python3 "$here/zip-tree.py" "$tree" "$root/build/program-files.zip.tmp"
if ! cmp -s "$root/build/program-files.zip.tmp" "$root/build/program-files.zip" 2>/dev/null; then
	mv "$root/build/program-files.zip.tmp" "$root/build/program-files.zip"
else
	rm -f "$root/build/program-files.zip.tmp"
fi
