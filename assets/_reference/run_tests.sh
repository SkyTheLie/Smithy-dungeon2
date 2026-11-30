#!/usr/bin/env bash
# Runs the headless tests (assets/_reference/tests/test_*.gd) and prints a short summary.
#
# Usage (from the project folder, Git Bash):
#   bash assets/_reference/run_tests.sh                    # all tests (there are few, they are fast)
#   bash assets/_reference/run_tests.sh test_floor_layout  # tests whose name contains this
# Options:  -v  show the full output of failed tests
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
for arg in "$@"; do
	case "$arg" in
		-v) VERBOSE=1 ;;
		*) FILTER+=("$arg") ;;
	esac
done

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
	local test="$1" name key data log code
	name="$(basename "$test" .gd)"
	key="$name"
	data="$LOGS/userdata/$key"
	log="$LOGS/$key.log"
	rm -rf "$data"
	mkdir -p "$data/Godot/app_userdata/$APP"
	# Linux keeps user:// under XDG_DATA_HOME/godot (lowercase), Windows under APPDATA/Godot.
	mkdir -p "$data/godot/app_userdata/$APP"
	{ echo '[language]'; echo; echo 'locale="de"'; } >"$data/Godot/app_userdata/$APP/settings.cfg"
	cp "$data/Godot/app_userdata/$APP/settings.cfg" "$data/godot/app_userdata/$APP/settings.cfg"
	XDG_DATA_HOME="$data" APPDATA="$(cygpath -w "$data" 2>/dev/null || echo "$data")" timeout 180 "$GODOT" --headless --fixed-fps 60 --path "$ROOT" -s "res://$test" >"$log" 2>&1
	code=$?
	if [ $code -eq 0 ] && grep -qE '^\s*FAIL|SCRIPT ERROR|Parse Error|Failed to load script' "$log"; then
		code=1
	fi
	if [ $code -eq 0 ]; then
		echo "  ok    $name"
	else
		echo "  FAIL  $name (exit $code, log: .godot/test_logs/$key.log)"
		if [ $VERBOSE -eq 1 ]; then sed 's/^/        /' "$log"; else grep -E 'FAIL|ERROR' "$log" | head -n 15 | sed 's/^/        /'; fi
	fi
	return $code
}

TESTS=("$REF/tests/check_scripts.gd")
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

FAILS=0
echo "Tests (${#TESTS[@]}):"
for test in "${TESTS[@]}"; do
	run_one "$test" || FAILS=$((FAILS + 1))
done
if [ $FAILS -eq 0 ]; then
	echo "ALL OK"
else
	echo "$FAILS failed"
	exit 1
fi
