#!/usr/bin/env bash
# Writes the compilers every part of the engine is built with, for one
# flavour, into build/tools-<flavour>/ (gcc, g++), and prints that folder.
#
#   native  the computer this runs on (glibc): the native reference;
#   guest   miniBox's sandbox: musl and the guest kit's flags (the large code
#           model, no PIC, no red zone, no stack protector, no CET).
#
# Both define CHIMERA_CORE, which every patch of this repository keys on, and
# both are built without CET, so the code llvmpipe makes is the same bytes.
# The wrappers carry the flags themselves, because the build tools of hxcpp,
# CMake and meson each pass the compiler around as one word in places.
#
# Usage: waterbox/toolchain.sh native|guest [-m <miniBox checkout>]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
flavour="${1:-}"; shift || true
minibox="${MINIBOX_DIR:-}"
while getopts "m:" opt; do case "$opt" in m) minibox="$OPTARG" ;; *) exit 2 ;; esac; done
out="$root/build/tools-$flavour"
mkdir -p "$out"
case "$flavour" in
	native)
		for c in gcc g++; do
			printf '#!/bin/sh\nexec %s "$@" -DCHIMERA_CORE -fcf-protection=none\n' "$c" > "$out/$c"
		done
		;;
	guest)
		[ -n "$minibox" ] || { echo "toolchain: the guest needs -m <miniBox checkout>" >&2; exit 2; }
		minibox="$(cd "$minibox" && pwd)"
		sr="$minibox/build/meson-cpp/guest-sysroot"
		[ -f "$sr/lib/musl-gcc.specs" ] || { echo "toolchain: no C++ guest sysroot at $sr (build miniBox's meson-cpp)" >&2; exit 1; }
		gccver="$(basename "$(ls -d "$sr"/include/c++/* | head -1)")"
		uapi="$out/uapi-include"
		mkdir -p "$uapi"
		ln -sfn /usr/include/linux "$uapi/linux"
		ln -sfn /usr/include/asm-generic "$uapi/asm-generic"
		if [ -d /usr/include/x86_64-linux-gnu/asm ]; then ln -sfn /usr/include/x86_64-linux-gnu/asm "$uapi/asm"; else ln -sfn /usr/include/asm "$uapi/asm"; fi
		flags="-specs $sr/lib/musl-gcc.specs -DCHIMERA_CORE -DCHIMERA_GUEST -mcmodel=large -mno-red-zone -mstack-protector-guard=global -fno-stack-protector -fno-pic -fno-pie -fcf-protection=none -idirafter $uapi -I$here/guest-compat"
		cxxinc="-I$sr/include/c++/$gccver -I$sr/include/c++/$gccver/x86_64-linux-musl"
		cat > "$out/gcc" <<W
#!/bin/sh
exec gcc "\$@" $flags
W
		# g++ also compiles C (hxcpp, for the C libraries): the C++ headers
		# only for a C++ source
		cat > "$out/g++" <<W
#!/bin/sh
cxx="$cxxinc"
for a in "\$@"; do case "\$a" in *.c) cxx="" ;; esac; done
prev=""
for a in "\$@"; do [ "\$prev" = "-x" ] && [ "\$a" = "c" ] && cxx=""; prev="\$a"; done
exec g++ "\$@" \$cxx $flags
W
		;;
	*) echo "usage: $0 native|guest [-m <miniBox checkout>]" >&2; exit 2 ;;
esac
chmod +x "$out/gcc" "$out/g++"
echo "$out"
