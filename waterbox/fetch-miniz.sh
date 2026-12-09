#!/usr/bin/env bash
# miniz 3.0.2 (MIT), the zip reader of the core's disk (core/cne-files.c),
# into build/deps/miniz, checked against its SHA-256.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
dir="$root/build/deps/miniz"
[ -f "$dir/miniz.c" ] && exit 0
mkdir -p "$dir"
curl -fsSL --retry 3 -o "$dir/miniz.zip" https://github.com/richgel999/miniz/releases/download/3.0.2/miniz-3.0.2.zip
echo "ada38db0b703a56d3dd6d57bf84a9c5d664921d870d8fea4db153979fb5332c5  $dir/miniz.zip" | sha256sum -c --quiet
(cd "$dir" && unzip -q -o miniz.zip miniz.c miniz.h LICENSE 2>/dev/null || unzip -q -o miniz.zip miniz.c miniz.h)
rm -f "$dir/miniz.zip"
