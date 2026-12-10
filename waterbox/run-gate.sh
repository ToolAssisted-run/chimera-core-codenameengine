#!/bin/bash
# run-gate.sh - the Codename Engine core's tests: the native reference
# (run-native) and the sandbox (core.wbx through run-wbx) are the same
# machine, on this repository's placeholder assets (tests/make-placeholder-
# assets.py), which hold none of Friday Night Funkin's content.
#
# Every test says what it compared. The tests:
#   equivalence  run-native and run-wbx: the sound, each step's length and
#                lag, the clock, and every frame's picture but for the
#                engine's memory counter (docs/PLAN.md, "Native and sandbox")
#   rerecord     the sandbox saved and loaded before every frame = without,
#                every picture whole
#   session      saved at a frame, a new host, loaded, finished = without
#   stall        the computer waiting 0.2 s before every frame changes nothing
#   teeth        the comparison sees Enter pressed one frame later
#   save data    Export Save Data is what the engine wrote in its save folder
#                (its options), the same bytes in both builds
#   frame rate   at 30 frames a second the core reports 30 frames a second
#   random seed  the Random Seed setting changes where FlxG.random starts
#   song         the placeholder song "test", started by the Start Song
#                setting: native = sandbox in the sound, the steps, the
#                pictures (but the memory counter) and the game's properties
#                (the random numbers' state among them) every frame; the
#                song's position moves exactly one frame's time (1000/60 ms)
#                a frame, in the countdown and in the song; the notes pressed
#                on their frames are all hit ("Sick"), and with no keys they
#                are all missed; a state saved in the song and loaded in a
#                new host ends the song where the straight run does
#   autoplay     the harness playing the song's chart by the game's own song
#                position (--autoplay, read by tests/chart-notes.py) hits
#                every note, and the keys it held (--movie-out), replayed as
#                a movie, are the same run: how the release's own songs are
#                played in docs/PLAN.md ("The release's assets")
#
# usage: run-gate.sh -m <miniBox checkout> [-b]   (-b: build first)
set -u
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
mb="${MINIBOX_DIR:-}"
build=0
while getopts "m:b" opt; do
	case "$opt" in
		m) mb="$OPTARG" ;;
		b) build=1 ;;
		*) exit 2 ;;
	esac
done
[ -n "$mb" ] && [ -d "$mb" ] || { echo "pass -m <miniBox checkout>" >&2; exit 2; }
mb="$(cd "$mb" && pwd)"

step() { # step <what> <log> <command...>
	local what="$1" log="$2"; shift 2
	if ! "$@" > "$log" 2>&1; then
		grep -a "error:" "$log" | head -10; tail -15 "$log"; echo "$what failed ($log)"; exit 1
	fi
}
mkdir -p "$root/build"
if [ "$build" = 1 ]; then
	echo "== build (miniBox $mb)"
	step "the LLVM, Mesa and maths builds" "$root/build/gate-deps.log" bash "$here/build-deps.sh" -m "$mb"
	step "the C++ from Haxe" "$root/build/gate-cpp.log" bash "$here/generate-cpp.sh"
	for f in native guest; do
		step "the $f SDL" "$root/build/gate-sdl-$f.log" bash "$here/build-sdl.sh" "$f" -m "$mb"
		step "the $f Lime" "$root/build/gate-lime-$f.log" bash "$here/build-lime.sh" "$f" -m "$mb"
		step "the $f engine" "$root/build/gate-engine-$f.log" bash "$here/build-engine.sh" "$f" -m "$mb"
		step "the $f link" "$root/build/gate-link-$f.log" bash "$here/link-core.sh" "$f" -m "$mb"
	done
fi
native="$root/build/native/run-native"
wbx="$root/build/guest/run-wbx"
core="$root/build/guest/core.wbx"
[ -x "$native" ] && [ -x "$wbx" ] && [ -f "$core" ] || { echo "the core is not built (run with -b)"; exit 1; }

work="$root/build/gate"
rm -rf "$work"
mkdir -p "$work"
passed=0
fails=0
pass() { echo "PASS $*"; passed=$((passed + 1)); }
fail() { echo "FAIL $*"; fails=$((fails + 1)); }

digests() { grep -aE '^[A-Za-z]+=' "$1" | grep -v '^stateBytes=' || true; }
same() { # same <test> <a> <b> <what>
	digests "$2" > "$2.d"
	digests "$3" > "$3.d"
	if [ -s "$2.d" ] && cmp -s "$2.d" "$3.d"; then
		pass "$1: $4"
	else
		fail "$1: $4"; diff "$2.d" "$3.d" | head -20
	fi
}
differ() { # differ <test> <a> <b> <what>
	digests "$2" > "$2.d"
	digests "$3" > "$3.d"
	if [ -s "$2.d" ] && [ -s "$3.d" ] && ! cmp -s "$2.d" "$3.d"; then
		pass "$1: $4"
	else
		fail "$1: $4"
	fi
}
step "the placeholder assets" "$work/assets.log" python3 "$root/tests/make-placeholder-assets.py" "$work/assets.zip"
mkwork() { # mkwork <dir> [<settings JSON>]
	mkdir -p "$work/$1"
	cp "$work/assets.zip" "$work/$1/"
	printf '{"assets":["assets.zip"]}' > "$work/$1/slots"
	printf '%s' "${2:-{\}}" > "$work/$1/settings"
}
run_native() { local d="$1"; shift; "$native" "$work/$d" "$@" > "$work/$d.native.txt" 2> "$work/$d.native.err"; }
run_wbx() { local d="$1" out="$2"; shift 2; "$wbx" "$core" "$work/$d" "$@" > "$work/$out" 2> "$work/$out.err"; }

# the engine's memory counter, top left: the garbage collector's count of
# bytes in use, which the two builds' collectors do not keep alike
mask=(--mask 0,0,320,64)

# ---------------------------------------------------------------- the title
mkwork title
frames=240
echo "== the title screen, $frames frames"
run_native title --frames $frames "${mask[@]}"
run_wbx title title.wbx.txt --frames $frames "${mask[@]}"
same equivalence "$work/title.native.txt" "$work/title.wbx.txt" "native = sandbox: the sound, the steps, the clock and every picture but the memory counter"
run_wbx title title.plain.txt --frames 120
run_wbx title title.rerecord.txt --frames 120 --rerecord
same rerecord "$work/title.plain.txt" "$work/title.rerecord.txt" "saved and loaded before every frame = not ($(sed -n 's/^stateBytes=//p' "$work/title.rerecord.txt.err" | tail -1) bytes a state)"
run_wbx title title.session.txt --frames 120 --session-at 60
same session "$work/title.plain.txt" "$work/title.session.txt" "saved at frame 60, loaded in a new host = not"
run_wbx title title.short.txt --frames 30
GATE_STALL_US=200000 run_wbx title title.stall.txt --frames 30
same stall "$work/title.short.txt" "$work/title.stall.txt" "0.2 s of the computer's time before every frame changes nothing"

# ---------------------------------------------------------------- save data
mkdir -p "$work/sd.native" "$work/sd.wbx"
run_native title --frames 30 --savedata-out "$work/sd.native"
run_wbx title sd.wbx.txt --frames 30 --savedata-out "$work/sd.wbx"
if [ -f "$work/sd.wbx/CodenameEngine/options.sol" ] && diff -r "$work/sd.native" "$work/sd.wbx" > /dev/null; then
	pass "save data: the engine's options (CodenameEngine/options.sol, $(stat -c %s "$work/sd.wbx/CodenameEngine/options.sol") bytes), the same in both builds"
else
	fail "save data: $(cd "$work/sd.wbx" && find . -type f | tr '\n' ' ')"
fi

# ---------------------------------------------------------------- frame rate
mkwork fps30 '{"frameRate":"30"}'
run_wbx fps30 fps30.txt --frames 10
if grep -q '^vsync=30/1' "$work/fps30.txt" && [ "$(sed -n 's/^clock=//p' "$work/fps30.txt")" = 10 ]; then
	pass "frame rate: at 30 the core reports 30/1"
else
	fail "frame rate: $(grep '^vsync=' "$work/fps30.txt")"
fi

# ---------------------------------------------------------------- random seed
mkwork seed1 '{"randomSeed":1}'
run_wbx seed1 seed1.txt --frames 2 --state-out "$work/seed1.state"
run_wbx title seed0.txt --frames 2 --state-out "$work/seed0.state"
s0="$(sed -n '1s/.* seed=//p' "$work/seed0.state")"; s1="$(sed -n '1s/.* seed=//p' "$work/seed1.state")"
if [ -n "$s0" ] && [ -n "$s1" ] && [ "$s0" != "$s1" ]; then
	pass "random seed: the Random Seed setting decides where the game's random numbers start (0: $s0, 1: $s1)"
else
	fail "random seed: settings 0 and 1 give $s0 and $s1"
fi

# ---------------------------------------------------------------- teeth
run_wbx title enter30.txt --frames 90 --press 30:Enter:1
run_wbx title enter31.txt --frames 90 --press 31:Enter:1
differ teeth "$work/enter30.txt" "$work/enter31.txt" "Enter on frame 30 and on frame 31 are two runs"

# ---------------------------------------------------------------- a song
mkwork song '{"startSong":"test normal"}'
sframes=900
# the player's notes of tests/make-placeholder-assets.py's "test" chart: on
# the even beats from 4, at 120 beats a minute, left on 4, 8... and up on 6,
# 10...; the song is at -2483.3 ms on frame 0, and a frame is 16.67 ms
press=()
for b in 4 6 8 10 12 14 16 18 20 22 24; do
	f=$(( (b * 500 * 60 + 2483 * 60 + 999) / 1000 ))
	if [ $((b % 4)) = 0 ]; then k=Left; else k=Up; fi
	press+=(--press "$f:$k:2")
done
echo "== the song, $sframes frames"
run_native song --frames $sframes "${mask[@]}" "${press[@]}" --state-out "$work/song.native.state"
run_wbx song song.wbx.txt --frames $sframes "${mask[@]}" "${press[@]}" --state-out "$work/song.wbx.state"
same song "$work/song.native.txt" "$work/song.wbx.txt" "native = sandbox: the sound, the steps, the clock and every picture but the memory counter"
if cmp -s "$work/song.native.state" "$work/song.wbx.state"; then pass "song: native = sandbox: the game's properties every frame"; else fail "song: the game's properties differ"; diff "$work/song.native.state" "$work/song.wbx.state" | head -5; fi
# the countdown counts to 0 at frame 149 and the song starts, at 0, on
# frame 150: before, the position is -2483.33 + 16.667 f; after, 16.667 (f - 150)
if awk '{ split($2, a, "="); p = a[2] + 0; f = $1 + 0
	want = f < 150 ? -2483.3333 + f * 1000 / 60 : (f - 150) * 1000 / 60
	if (p - want > 0.001 || want - p > 0.001) { print "frame " f ": " p " for " want; bad = 1 } } END { exit bad }' "$work/song.wbx.state" | head -3 | grep -q .; then
	fail "song: the song's position is not one frame's time a frame"
else
	pass "song: the song's position moves 1000/60 ms a frame, in the countdown and in the song"
fi
last="$(tail -1 "$work/song.wbx.state")"
case "$last" in
	*" score=3300 "*" misses=0 combo=11 "*) pass "song: the 11 notes pressed on their frames are hit ($last)" ;;
	*) fail "song: the notes pressed on their frames ($last)" ;;
esac
run_wbx song song.idle.txt --frames $sframes --state-out "$work/song.idle.state"
last="$(tail -1 "$work/song.idle.state")"
case "$last" in
	*" score=-110 "*" misses=11 "*) pass "song: with no keys the 11 notes are missed ($last)" ;;
	*) fail "song: with no keys ($last)" ;;
esac
run_wbx song song.session.txt --frames $sframes "${press[@]}" --session-at 450 --state-out "$work/song.session.state"
run_wbx song song.plain.txt --frames $sframes "${press[@]}" --state-out "$work/song.plain.state"
same song "$work/song.plain.txt" "$work/song.session.txt" "saved at frame 450 of the song, loaded in a new host = not"
if cmp -s "$work/song.plain.state" "$work/song.session.state"; then pass "song: the properties after the load are the straight run's"; else fail "song: the properties after the load differ"; fi

# ---------------------------------------------------------------- autoplay
python3 -I "$root/tests/chart-notes.py" "$work/assets.zip" normal test > "$work/test.notes" 2> "$work/test.notes.err"
run_wbx song song.auto.txt --frames $sframes --autoplay "$work/test.notes" --movie-out "$work/song.auto.movie" --state-out "$work/song.auto.state"
last="$(tail -1 "$work/song.auto.state")"
case "$last" in
	*" score=3300 "*" misses=0 combo=11 "*) pass "autoplay: the chart played by the song's position hits all 11 notes ($last)" ;;
	*) fail "autoplay: the chart played by the song's position ($last)" ;;
esac
run_wbx song song.replay.txt --frames $sframes --movie "$work/song.auto.movie" --state-out "$work/song.replay.state"
same autoplay "$work/song.auto.txt" "$work/song.replay.txt" "the keys the autoplay held, replayed as a movie = the autoplay's run"

echo "== $passed passed, $fails failed"
[ "$fails" = 0 ]
