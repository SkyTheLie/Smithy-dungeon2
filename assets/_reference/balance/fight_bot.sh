#!/usr/bin/env bash
# Lets the fight bot (fight_bot.gd) play every dungeon: the rooms, then the bosses, ten games at a
# time, without a window and with an own empty user:// (no save is touched). Takes a few minutes.
#   bash assets/_reference/balance/fight_bot.sh [seed] [dungeon…]
# BOT_DODGE=0 = the bot never dodges; BOT_OUT=<folder> = own folder for the logs (to compare two runs).
# Then the table: py assets/_reference/balance/fight_report.py  (reads .godot/fight_bot/*.log)
cd "$(dirname "$0")/../../.." || exit 1
SEED="${1:-1}"
shift
DUNGEONS=("$@")
[ ${#DUNGEONS[@]} -eq 0 ] && DUNGEONS=(glut moor wiese frost vulkan)
GODOT_BIN="${GODOT:-$(ls ../Godot_v4*_console.exe 2>/dev/null | head -1)}"
[ -z "$GODOT_BIN" ] && { echo "Godot not found: set GODOT=<path>"; exit 1; }
OUT="${BOT_OUT:-.godot/fight_bot}"
mkdir -p "$OUT"
for kind in rooms bosses; do
	for dungeon in "${DUNGEONS[@]}"; do for floors in 0,3,4 1,2,5; do
		data="$PWD/$OUT/user_${dungeon}_${floors%%,*}"
		mkdir -p "$data"
		command -v cygpath >/dev/null && data="$(cygpath -w "$data")"
		APPDATA="$data" XDG_DATA_HOME="$data" timeout 400 "$GODOT_BIN" --headless --fixed-fps 60 --audio-driver Dummy --path . \
			-s assets/_reference/balance/fight_bot.gd -- "$dungeon" "$kind" "$SEED" "$floors" >"$OUT/${dungeon}_${kind}_${floors%%,*}_$SEED.log" 2>&1 &
	done; done
	wait
done
grep -h "SCRIPT ERROR" -A2 "$OUT"/*_"$SEED".log | sort | uniq -c | head
