#!/usr/bin/env bash
# Runs the headless tests (assets/_reference/tests/test_*.gd) and prints a short summary.
#
# Usage (from the project folder, Git Bash):
#   bash assets/_reference/run_tests.sh                    # all tests, several at once
#   bash assets/_reference/run_tests.sh test_floor_layout  # tests whose name contains this
#   bash assets/_reference/run_tests.sh shop bag           # several filters
# Options:  -v    show the full output of failed tests
#           -j N  run N tests at the same time (default: half the CPU cores; -j 1 = one after another)
#
# Each test is its own Godot process with its own user://, so tests can run side by side.
# Results are printed in a fixed order once a test is done.
#
# Before the tests a compile check loads every script (tests/check_scripts.gd).
# Every test gets its own empty user:// (.godot/test_logs/userdata/<test>/, via APPDATA) with German
# as language, so tests never touch the real settings. Godot runs with --fixed-fps 60.
# Logs: .godot/test_logs/ (not in git).

set -u
shopt -s nullglob
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 2
REF="assets/_reference"
LOGS="$ROOT/.godot/test_logs"
APP="Smithy Dungeon 2"
VERBOSE=0
FILTER=()
CORES="$(nproc 2>/dev/null || echo 2)"
JOBS=$(( CORES / 2 ))
[ "$JOBS" -lt 1 ] && JOBS=1
NEXT_IS_JOBS=0
for arg in "$@"; do
	if [ $NEXT_IS_JOBS -eq 1 ]; then JOBS="$arg"; NEXT_IS_JOBS=0; continue; fi
	case "$arg" in
		-v) VERBOSE=1 ;;
		-j) NEXT_IS_JOBS=1 ;;
		-j*) JOBS="${arg#-j}" ;;
		*) FILTER+=("$arg") ;;
	esac
done
case "$JOBS" in ''|*[!0-9]*|0) echo "-j needs a number >= 1"; exit 2 ;; esac

# With nullglob an unmatched pattern vanishes (a bare `ls` would list the project folder).
EXES=("$ROOT"/../Godot_v*_console.exe)
if [ ${#EXES[@]} -gt 0 ]; then
	GODOT="${GODOT:-$(ls -1 "${EXES[@]}" | sort -V | tail -n 1)}"
fi
# Linux (e.g. the cloud): the godot on the PATH.
GODOT="${GODOT:-$(command -v godot 2>/dev/null)}"
if [ -z "$GODOT" ]; then
	echo "Godot console exe not found (next to the project folder, or set GODOT=...)."
	exit 2
fi
mkdir -p "$LOGS"

run_one() {
	local test="$1" name key data log code began=$SECONDS
	name="$(basename "$test" .gd)"
	key="$name"
	data="$LOGS/userdata/$key"
	log="$LOGS/$key.log"
	rm -rf "$data"
	mkdir -p "$data/Godot/app_userdata/$APP"
	# Linux keeps user:// under XDG_DATA_HOME/godot (lowercase), Windows under APPDATA/Godot.
	mkdir -p "$data/godot/app_userdata/$APP"
	{ echo '[language]'; echo; echo 'locale="de"'; } >"$data/Godot/app_userdata/$APP/settings.cfg"
	# On Windows both folders are the same (names ignore case), then there is nothing to copy.
	[ -f "$data/godot/app_userdata/$APP/settings.cfg" ] || cp "$data/Godot/app_userdata/$APP/settings.cfg" "$data/godot/app_userdata/$APP/settings.cfg"
	XDG_DATA_HOME="$data" APPDATA="$(cygpath -w "$data" 2>/dev/null || echo "$data")" timeout 180 "$GODOT" --headless --fixed-fps 60 --path "$ROOT" -s "res://$test" >"$log" 2>&1
	code=$?
	if [ $code -eq 0 ] && grep -qE '^\s*FAIL|SCRIPT ERROR|Parse Error|Failed to load script' "$log"; then
		code=1
	fi
	echo $(( SECONDS - began )) >"$TIMES/$name"
	if [ $code -eq 0 ]; then
		echo "  ok    $name ($(( SECONDS - began )) s)"
	else
		echo "  FAIL  $name (exit $code, log: .godot/test_logs/$key.log)"
		if [ $VERBOSE -eq 1 ]; then sed 's/^/        /' "$log"; else grep -E 'FAIL|ERROR' "$log" | head -n 15 | sed 's/^/        /'; fi
	fi
	return $code
}

TESTS=()
for file in "$REF"/tests/test_*.gd; do
	name="$(basename "$file" .gd)"
	if [ ${#FILTER[@]} -eq 0 ]; then
		TESTS+=("$file")
	else
		for f in "${FILTER[@]}"; do
			case "$name" in *"$f"*) TESTS+=("$file"); break ;; esac
		done
	fi
done

# Slowest tests first (durations of the last run, TIMES/<test>): a long test then runs beside
# the short ones instead of being the last one left. New tests (no time yet) count as slow.
TIMES="$LOGS/times"
mkdir -p "$TIMES"
SORTED=()
while IFS= read -r line; do
	SORTED+=("${line#* }")
done < <(for t in "${TESTS[@]}"; do
	secs="$(cat "$TIMES/$(basename "$t" .gd)" 2>/dev/null || echo 999)"
	echo "$secs $t"
done | sort -rn)
TESTS=("${SORTED[@]}")

START=$SECONDS
FAILS=0
echo "Tests ($(( ${#TESTS[@]} + 1 )), $JOBS at once):"
# The compile check runs first and alone: if a script does not compile, every test would fail.
run_one "$REF/tests/check_scripts.gd" || FAILS=$((FAILS + 1))

# Every test writes its result line(s) to RESULTS/<n>.out and its exit code to RESULTS/<n>.code.
RESULTS="$LOGS/results"
rm -rf "$RESULTS"
mkdir -p "$RESULTS"
running=0
for i in "${!TESTS[@]}"; do
	if [ $running -ge "$JOBS" ]; then
		wait -n
		running=$((running - 1))
	fi
	( run_one "${TESTS[$i]}" >"$RESULTS/$i.out"; echo $? >"$RESULTS/$i.code" ) &
	running=$((running + 1))
done
wait

for i in "${!TESTS[@]}"; do
	cat "$RESULTS/$i.out" 2>/dev/null
	if [ "$(cat "$RESULTS/$i.code" 2>/dev/null)" != "0" ]; then FAILS=$((FAILS + 1)); fi
done
echo "Time: $(( SECONDS - START )) s"
if [ $FAILS -eq 0 ]; then
	echo "ALL OK"
else
	echo "$FAILS failed"
	exit 1
fi
