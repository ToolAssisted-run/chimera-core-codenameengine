#!/usr/bin/env bash
# Builds SDL 3 (the copy Lime carries, with this repository's patches) as a
# static library for one flavour, into build/sdl-<flavour>/. Lime uses SDL for
# its window and its events. Here SDL has one video driver, the dummy one,
# whose OpenGL is the core's (patch lime/0005, SDL_CHIMERA_HOOKS), no sound
# driver but the dummy one, no screen, no desktop services, no devices, and no
# hand-written processor-specific code.
#
# Usage: waterbox/build-sdl.sh native|guest [-m <miniBox checkout>] [-j N]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
flavour="${1:-}"; shift || true
minibox="${MINIBOX_DIR:-}"; jobs=16
while getopts "m:j:" opt; do case "$opt" in m) minibox="$OPTARG" ;; j) jobs="$OPTARG" ;; *) exit 2 ;; esac; done
tools="$(bash "$here/toolchain.sh" "$flavour" ${minibox:+-m "$minibox"})"
src="$root/build/src/lime/project/lib/sdl"
out="$root/build/sdl-$flavour"
[ -f "$out/libSDL3.a" ] && [ "$out/libSDL3.a" -nt "$root/build/src/lime/.chimera-source" ] && { echo "sdl: already built in $out"; exit 0; }
extra=()
if [ "$flavour" = guest ]; then
	export GUEST_TOOLS="$tools" MINIBOX_SYSROOT="$(cd "$minibox" && pwd)/build/meson-cpp/guest-sysroot"
	extra+=(-DCMAKE_TOOLCHAIN_FILE="$here/guest-wrapped.cmake")
fi
# no host library may be found by pkg-config, in either flavour
export PKG_CONFIG_LIBDIR=/nonexistent PKG_CONFIG_PATH=
rm -f "$out/CMakeCache.txt"
cmake -G Ninja -S "$src" -B "$out" "${extra[@]}" \
	-DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER="$tools/gcc" -DCMAKE_CXX_COMPILER="$tools/g++" \
	-DCMAKE_C_FLAGS="-DSDL_CHIMERA_HOOKS" -DCMAKE_POSITION_INDEPENDENT_CODE=OFF \
	-DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_INSTALL=OFF \
	-DSDL_DEPS_SHARED=OFF -DSDL_UNIX_CONSOLE_BUILD=ON -DSDL_ASSEMBLY=OFF \
	-DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_KMSDRM=OFF -DSDL_OFFSCREEN=OFF -DSDL_VULKAN=OFF -DSDL_OPENGLES=OFF -DSDL_OPENGL=ON \
	-DSDL_GPU=OFF -DSDL_CAMERA=OFF -DSDL_HIDAPI=OFF -DSDL_LIBUDEV=OFF -DSDL_DBUS=OFF -DSDL_IBUS=OFF -DSDL_LIBURING=OFF \
	-DSDL_ALSA=OFF -DSDL_PULSEAUDIO=OFF -DSDL_PIPEWIRE=OFF -DSDL_JACK=OFF -DSDL_SNDIO=OFF -DSDL_OSS=OFF -DSDL_DISKAUDIO=OFF \
	-DSDL_SYSTEM_ICONV=OFF -DSDL_RPI=OFF -DSDL_ROCKCHIP=OFF -DSDL_VIVANTE=OFF -DSDL_OPENVR=OFF -DSDL_GPU_OPENXR=OFF \
	-DSDL_DUMMYVIDEO=ON -DSDL_DUMMYAUDIO=ON -DSDL_DUMMYCAMERA=OFF -DSDL_PTHREADS=ON -DSDL_CLOCK_GETTIME=ON
ninja -C "$out" -j "$jobs"
ls -la "$out/libSDL3.a"
