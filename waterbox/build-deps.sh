#!/usr/bin/env bash
# Builds what the core draws with, both flavours: LLVM, then Mesa's llvmpipe
# behind OSMesa (build-llvm.sh, setup-mesa.sh), and the sandbox's maths for
# the native reference (make-native-libm.sh).
# Usage: waterbox/build-deps.sh -m <miniBox checkout> [-j N]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
minibox="${MINIBOX_DIR:-}"; jobs=16
while getopts "m:j:" opt; do case "$opt" in m) minibox="$OPTARG" ;; j) jobs="$OPTARG" ;; *) exit 2 ;; esac; done
[ -n "$minibox" ] || { echo "build-deps: pass -m <miniBox checkout>" >&2; exit 2; }
bash "$here/build-llvm.sh" native -j "$jobs"
bash "$here/build-llvm.sh" guest -m "$minibox" -j "$jobs"
bash "$here/setup-mesa.sh" -n -j "$jobs"
bash "$here/setup-mesa.sh" -m "$minibox" -j "$jobs"
bash "$here/make-native-libm.sh" "$minibox"
echo "build-deps: done"
