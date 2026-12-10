#!/usr/bin/env bash
# Links the core from what the build scripts made:
#
#   native  build/native/run-native: the native reference, the core's calls
#           driven by run-native.c, with the sandbox's math (make-native-libm.sh);
#   guest   build/guest/core.wbx: the core, checked by miniBox's check-wbx.sh,
#           and build/guest/run-wbx, which drives it in the sandbox.
#
# The C library's file, clock, random and environment calls are wrapped in
# both builds (core/cne-files.c, core/cne-seams.c): the machine's disk, clock
# and numbers are the core's.
#
# Usage: waterbox/link-core.sh native|guest -m <miniBox checkout>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
flavour="${1:-}"; shift || true
minibox="${MINIBOX_DIR:-}"
while getopts "m:" opt; do case "$opt" in m) minibox="$OPTARG" ;; *) exit 2 ;; esac; done
[ -n "$minibox" ] || { echo "link-core: pass -m <miniBox checkout>" >&2; exit 2; }
minibox="$(cd "$minibox" && pwd)"
tools="$(bash "$here/toolchain.sh" "$flavour" -m "$minibox")"
bash "$here/fetch-miniz.sh"
bash "$here/make-program-files.sh"

lime="$root/build/src/lime/project"
out="$root/build/$flavour${CNE_CORE_OUT_SUFFIX:-}"
mkdir -p "$out"
inc=(-I"$here/core" -I"$root/build/deps/miniz" -I"$lime/lib/sdl/include" -I"$root/build/mesa/include"
	-I"$lime/lib/openal/include" -I"$minibox/source/guest/include" -I"$minibox/extern/jsmn")
if [ "$flavour" = guest ]; then
	inc=(-I"$minibox/extern/emulibc" "${inc[@]}")
else
	inc=(-I"$here/native-shim" "${inc[@]}")
fi
cflags=(-O2 -g "${inc[@]}" ${CNE_CORE_CFLAGS:-})

objs=()
for f in "$here/core/cne-files.c" "$here/core/cne-seams.c" "$here/core/coro.c" "$root/build/deps/miniz/miniz.c" "$here/jit-symbols.c"; do
	o="$out/$(basename "$f").o"
	"$tools/gcc" "${cflags[@]}" -std=gnu11 -c -o "$o" "$f"
	objs+=("$o")
done
o="$out/program-files.o"
"$tools/gcc" -c -o "$o" -DPROGRAM_FILES_ZIP="\"$root/build/program-files.zip\"" "$here/core/program-files.S"
objs+=("$o")
o="$out/cne-core.cpp.o"
"$tools/g++" "${cflags[@]}" -std=gnu++17 -c -o "$o" "$here/core/cne-core.cpp"
objs+=("$o")

mesa_parts() {
	local dir="$root/build/mesa/$1"
	local target
	target="$(find "$dir/src/gallium/targets/osmesa" -name target.c.o | head -1)"
	[ -n "$target" ] || { echo "link-core: no Mesa in $dir (run setup-mesa.sh)" >&2; exit 1; }
	echo "$target"
	find "$dir" -name '*.a' | sort
}
llvm_libs() { ls "$root/build/llvm-$1"/lib/libLLVM*.a | sort; }

wraps=""
for w in fopen fopen64 open open64 opendir readdir readdir64 closedir mkdir rmdir unlink remove rename \
	access stat lstat stat64 lstat64 getcwd chdir realpath getpwuid \
	clock_gettime gettimeofday time localtime localtime_r mktime rand random srand srandom \
	getenv secure_getenv dlopen dlsym dlclose SDL_GetBasePath SDL_GetPrefPath SDL_GetUserFolder \
	fork vfork system popen posix_spawn posix_spawnp execv execvp execve uname sysconf get_nprocs get_nprocs_conf times clock getpid; do
	wraps="$wraps -Wl,--wrap=$w"
done

engine="$root/build/engine-$flavour/libApplicationMain.a"
case "$flavour" in
	native)
		[ -f "$root/build/native-libm/libchimera-m.a" ] || bash "$here/make-native-libm.sh" "$minibox"
		gcc -O2 -g -c -o "$out/run-native.o" "$here/run-native.c" -I"$here"
		# shellcheck disable=SC2046,SC2086
		g++ -no-pie -o "$out/run-native" "$out/run-native.o" "${objs[@]}" \
			-Wl,--start-group "$engine" "$root/build/lime-native/liblime.a" "$root/build/sdl-native/libSDL3.a" \
			$(mesa_parts build-native) $(llvm_libs native) "$root/build/native-libm/libchimera-m.a" -Wl,--end-group \
			$(cat "$root/build/native-libm/wrap-flags") $wraps -lpthread -ldl -lm
		echo "link-core: $out/run-native"
		;;
	guest)
		mb_cpp="$minibox/build/meson-cpp"
		sr="$mb_cpp/guest-sysroot"
		# shellcheck disable=SC2046,SC2086
		g++ -specs "$sr/lib/musl-gcc.specs" -static -no-pie \
			-Wl,--eh-frame-hdr -Wl,-O2 -Wl,--no-relax -Wl,--strip-debug -Wl,-z,stack-size=8388608 \
			-T "$minibox/source/guest/linkscript.T" \
			-Wl,-u,pthread_mutexattr_init -Wl,-u,pthread_mutexattr_settype -Wl,-u,pthread_mutexattr_destroy \
			-Wl,-u,pthread_once -Wl,-u,pthread_cond_wait -Wl,-u,pthread_cond_broadcast -Wl,-u,pthread_key_create \
			-o "$out/core.wbx.tmp" "${objs[@]}" \
			-Wl,--start-group "$engine" "$root/build/lime-guest/liblime.a" "$root/build/sdl-guest/libSDL3.a" \
			$(mesa_parts build-guest2) $(llvm_libs guest) -Wl,--end-group \
			"$mb_cpp/source/guest/cxxglue.c.o" "$mb_cpp/source/guest/emulibc.c.o" \
			$wraps -L"$sr/lib" -lstdc++ -lm -lgcc -lgcc_eh -lc
		python3 "$minibox/source/guest/wbx-tp-rewrite.py" "$out/core.wbx.tmp"
		sh "$minibox/source/guest/check-wbx.sh" "$out/core.wbx.tmp"
		mv "$out/core.wbx.tmp" "$out/core.wbx"
		mbhost="$minibox/build/meson-linux/source/host"
		gcc -O2 -g -Wall -o "$out/run-wbx" "$here/run-wbx.c" -I"$here" -I"$minibox/source/host" \
			"$mbhost/libminiboxhost.so" -Wl,-rpath,"$mbhost"
		echo "link-core: $out/core.wbx ($(du -h "$out/core.wbx" | cut -f1)), $out/run-wbx"
		;;
	*) echo "usage: $0 native|guest -m <miniBox checkout>" >&2; exit 2 ;;
esac
