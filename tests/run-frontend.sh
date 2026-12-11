#!/bin/bash
# The frontend half of the tests: the package, as Chimera loads it, playing
# the placeholder song of tests/make-placeholder-assets.py - so it needs no
# game of anyone's and runs anywhere.
#
# - chimera-run (the engine, no window): a project made by chimera-run from
#   the assets zip and a movie, and a project written here (the assets in
#   their slot, the Start Song setting, the movie). Both play 300 frames,
#   pressing Left on the song's first note (frame 269): the last picture is
#   the sandbox reference's (run-wbx) at that frame, and the game's
#   properties (the Game State memory domain) are the reference's.
# - Chimera's window, run headless (no display needed): the same project
#   opened and played through Lua, its last picture compared with the
#   reference's; and the package's bindings becoming Chimera's defaults.
#
# Nothing is written under the Chimera checkout: the window's settings, its
# cache and recovery files, the Base path and the sandbox's log are all in
# build/frontend.
#
# Usage: tests/run-frontend.sh --chimera-root <chimera checkout> [-m <miniBox dir>]
# Needs: the guest built (waterbox/run-gate.sh -b, or the build scripts), and
# Chimera built (its window and chimera-run).
set -u

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
wb="$root/waterbox"
chimera_root=""
mb="${MINIBOX_DIR:-}"
while [ $# -gt 0 ]; do
	case "$1" in
		--chimera-root) chimera_root="$2"; shift ;;
		-m) mb="$2"; shift ;;
		*) echo "unknown option: $1" >&2; exit 2 ;;
	esac
	shift
done
[ -n "$chimera_root" ] && [ -d "$chimera_root" ] || { echo "say where Chimera is: --chimera-root <chimera checkout>" >&2; exit 2; }
chimera_root="$(cd "$chimera_root" && pwd)"
[ -n "$mb" ] || mb="$chimera_root/extern/chimera-common-minibox"

chimera_exe="$chimera_root/build/meson-linux/source/ui/chimera"
crun="$chimera_root/build/meson-linux/chimera-run"
wbx="$root/build/guest/run-wbx"
core="$root/build/guest/core.wbx"
work="$root/build/frontend"
rm -rf "$work"
mkdir -p "$work/ref"

ok=0
failed=0
skipped=0
report() {
	printf "%-22s %-6s %s\n" "$1" "$2" "$3"
	case "$2" in PASS) ok=$((ok+1)) ;; SKIP) skipped=$((skipped+1)) ;; *) failed=$((failed+1)) ;; esac
}
printf "%-22s %-6s %s\n" "Check" "Result" "Detail"
printf "%-22s %-6s %s\n" "-----" "------" "------"

[ -x "$wbx" ] && [ -f "$core" ] || { echo "the guest is not built: $core (waterbox/link-core.sh guest)" >&2; exit 1; }

# ---------------------------------------------------------------- the package
if bash "$wb/build-package.sh" -m "$mb" -o "$work/pkg" > "$work/package.log" 2>&1; then
	report "package" PASS "$(grep 'package sha1' "$work/package.log")"
else
	report "package" FAIL "see build/frontend/package.log"; echo; echo "$ok ok, $failed failed"; exit 1
fi
pkg="$work/pkg/codenameengine.chimeraCore"
python3 "$here/make-placeholder-assets.py" "$work/assets.zip" > /dev/null

# The movie: the song "test" from the Start Song setting, Left pressed for
# two frames on the first note (frame 269); the last frame is 299, while the
# rating of that note is on the screen.
frames=300
cp "$work/assets.zip" "$work/ref/"
printf '{"assets":["assets.zip"]}' > "$work/ref/slots"
printf '{"startSong":"test normal"}' > "$work/ref/settings"
"$wbx" "$core" "$work/ref" --frames "$frames" --press 269:Left:2 --state-out "$work/ref.state" \
	--screenshot "$((frames - 1)):$work/ref.last.tga" > "$work/ref.txt" 2> "$work/ref.err"
# the reference's properties after its last frame, as the Game State bytes read
ref_state="$(tail -1 "$work/ref.state" | cut -d' ' -f2-)"
state_of() { # the Game State domain chimera-run dumped, in the harness's words
	python3 - "$1" <<'PY'
import struct, sys
d = open(sys.argv[1], "rb").read()
pos, beat = struct.unpack_from("<dd", d, 0)
step, score = struct.unpack_from("<ii", d, 16)
health, = struct.unpack_from("<d", d, 24)
misses, combo = struct.unpack_from("<ii", d, 32)
acc, = struct.unpack_from("<d", d, 40)
seed, = struct.unpack_from("<i", d, 52)
print("pos=%.3f beat=%.4f step=%d score=%d health=%.4f misses=%d combo=%d acc=%.4f song=%d seed=%d" % (pos, beat, step, score, health, misses, combo, acc, d[48], seed))
PY
}
mkdir -p "$work/proj"
cp "$work/assets.zip" "$work/proj/"
python3 "$here/make-project.py" "$pkg" "$work/proj/test.chimeraProject" "$frames" \
	startSong="test normal" "press=Key Left:269:2" log="$work/test.log" \
	-- "assets=$work/proj/assets.zip"

# ---------------------------------------------------------------- chimera-run
if [ ! -x "$crun" ]; then
	report "engine" SKIP "no chimera-run at $crun"
else
	# a game runs only in a project (Chimera, 2026-10-26): the assets and the
	# movie made into one by chimera-run
	( cd "$work" && "$crun" --new-project "$work/movie.chimeraProject" "$pkg" --file "assets=$work/assets.zip" \
		--movie test.log --settings '{"startSong":"test normal"}' > "$work/movie.make.log" 2>&1 \
		&& timeout 900 "$crun" --project "$work/movie.chimeraProject" "$pkg" --files "$work" --frames "$frames" \
		--screenshot "$((frames - 1))=$work/run.last.tga" --dump "Game State=$work/run.state.bin" --meta "$work/run.meta" > "$work/run.log" 2>&1 )
	if grep -q '^status=OK' "$work/run.meta" 2>/dev/null &&
	   python3 "$here/compare-pictures.py" "$work/ref.last.tga" "$work/run.last.tga" > "$work/run.pic" 2>&1 &&
	   [ "$(state_of "$work/run.state.bin")" = "$ref_state" ]; then
		report "engine:movie" PASS "$frames frames from a movie made into a project (the song, a note hit): the last picture and the properties ($ref_state) are the reference's"
	else
		report "engine:movie" FAIL "$(grep -m1 detail= "$work/run.meta" 2>/dev/null) $(cat "$work/run.pic" 2>/dev/null) $(state_of "$work/run.state.bin" 2>/dev/null) (build/frontend/run.log)"
	fi

	( cd "$work" && timeout 900 "$crun" --project "$work/proj/test.chimeraProject" "$pkg" --files "$work/proj" --frames "$frames" \
		--screenshot "$((frames - 1))=$work/proj.last.tga" --dump "Game State=$work/proj.state.bin" --meta "$work/proj.meta" > "$work/proj.log" 2>&1 )
	if grep -q '^status=OK' "$work/proj.meta" 2>/dev/null &&
	   python3 "$here/compare-pictures.py" "$work/ref.last.tga" "$work/proj.last.tga" > "$work/proj.pic" 2>&1 &&
	   [ "$(state_of "$work/proj.state.bin")" = "$ref_state" ]; then
		report "engine:project" PASS "the same movie in a project written here, the assets in their slot: the same last picture and properties"
	else
		report "engine:project" FAIL "$(grep -m1 detail= "$work/proj.meta" 2>/dev/null) $(cat "$work/proj.pic" 2>/dev/null) $(state_of "$work/proj.state.bin" 2>/dev/null) (build/frontend/proj.log)"
	fi

	# a Turbo seek runs frames without drawing them and stores states on the
	# way: each must be the same bytes as a state stored after the same frames
	# drawn (Chimera's turbo states check; the picture handed out is in none)
	( cd "$work" && timeout 1800 "$crun" --project "$work/proj/test.chimeraProject" "$pkg" --files "$work/proj" \
		--check-turbo-states 100,200,300 > "$work/turbo.log" 2>&1 )
	turbo_rc=$?
	turbo="$(sed -n 's/^turbo-states frame \([0-9]*\): \(the same\|differs\).*/\1 \2/p' "$work/turbo.log" | paste -sd, -)"
	if [ "$turbo_rc" = 0 ] && [ "$(grep -c ': the same' "$work/turbo.log")" = 3 ]; then
		report "engine:turbo-states" PASS "states at frames 100, 200 and 300 of the project are the same bytes drawn or not ($turbo)"
	else
		report "engine:turbo-states" FAIL "${turbo:-no answer}: $(grep '^turbo-states  ' "$work/turbo.log" | head -3 | tr '\n' ' ') (build/frontend/turbo.log)"
	fi
fi

# ---------------------------------------------------------------- Chimera itself
if [ ! -x "$chimera_exe" ]; then
	report "window" SKIP "Chimera's window is not built ($chimera_exe)"
	echo; echo "$ok ok, $failed failed, $skipped skipped"; [ "$failed" -eq 0 ]; exit
fi
# the window run headless: the cores installed in the checkout, its settings,
# cache and recovery files the run's own, and nothing carried over from a
# Chimera installed on this machine
export ALSOFT_DRIVERS=null CHIMERA_CORES_DIR="$chimera_root/build/Cores" CHIMERA_QT_CACHE="$work/qt-cache" CHIMERA_QT_RECOVERY="$work/qt-recovery" \
	CHIMERA_QT_HASHES="$work/qt-file-hashes.txt" CHIMERA_QT_CHIMERA_SETTINGS="$work/no-chimera-config.ini"
export MINIBOX_LOG="$work/minibox.log"

# settings of its own, with the Base path (and so every folder Chimera
# writes by default) in the work dir
config="$work/settings.json"
python3 -c 'import json, sys; json.dump({"paths.base": sys.argv[2]}, open(sys.argv[1], "w"), indent=2)' "$config" "$work"

gui() {
	# gui <tag> <config> <project> <frames>
	local tag="$1" cfg="$2" project="$3" nframes="$4"
	mkdir -p "$work/$tag"
	printf 'frames=%s\nmeta=%s\nshot=%s\n' "$nframes" "$work/$tag/meta.txt" "$work/$tag/last.png" > "$work/$tag/job.txt"
	( cd "$work" && MINIHAWK_JOB="$work/$tag/job.txt" timeout 1800 "$chimera_exe" --headless "--config=$cfg" \
		"--core=$pkg" "--project=$project" "--lua=$here/frontend.lua" ) > "$work/$tag.log" 2>&1
}
meta() { sed -n "s/^$2=//p" "$work/$1/meta.txt" 2>/dev/null; }

# the movie's last frame is shown after frame 299 has run: the window has
# advanced 300 frames
gui gui "$config" "$work/proj/test.chimeraProject" "$frames"
if [ "$(meta gui status)" = "OK" ] && python3 "$here/compare-pictures.py" "$work/ref.last.tga" "$work/gui/last.png" > "$work/gui.pic" 2>&1; then
	report "window:project" PASS "the project opened in Chimera: after $(meta gui frames) frames, $(meta gui width)x$(meta gui height), the picture is the reference's"
else
	report "window:project" FAIL "status $(meta gui status) $(meta gui detail); $(cat "$work/gui.pic" 2>/dev/null) (build/frontend/gui.log)"
fi

# the bindings the package ships are the machine's when nobody changed them
# (the window keeps only the keys a person changed; fresh settings have none)
mkdir -p "$work/keys"
printf 'out=%s/keys/controls.json\nmeta=%s/keys/meta.txt\n' "$work" "$work" > "$work/keys/job.txt"
( cd "$work" && MINIHAWK_JOB="$work/keys/job.txt" timeout 900 "$chimera_exe" --headless "--config=$work/settings.keys.json" \
	"--core=$pkg" "--project=$work/proj/test.chimeraProject" "--lua=$here/dump-controls.lua" ) > "$work/keys.log" 2>&1
if grep -q "^status=OK" "$work/keys/meta.txt" 2>/dev/null && python3 "$here/check-keybinds.py" "$work/keys/controls.json" "$wb/default_keybinds.json" "Codename Engine Keyboard and Mouse" "Key Enter" > "$work/keys.txt" 2>&1; then
	report "window:keybinds" PASS "$(cat "$work/keys.txt")"
else
	report "window:keybinds" FAIL "$(head -1 "$work/keys.txt" 2>/dev/null) (build/frontend/keys.log)"
fi

echo
echo "$ok ok, $failed failed, $skipped skipped"
[ "$failed" -eq 0 ]
