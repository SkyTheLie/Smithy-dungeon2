#!/usr/bin/env bash
# Lets the fight bot play floors of the endless dungeon with the gear of a beginner (copper), of the
# middle (iron) and of the end (gold): how deep does each of them get? About a minute.
#   bash assets/_reference/balance/depth_bot.sh [seed]
# Then: BOT_OUT=.godot/depth_bot py assets/_reference/balance/fight_report.py
cd "$(dirname "$0")/../../.." || exit 1
SEED="${1:-1}"
GODOT_BIN="${GODOT:-$(ls ../Godot_v4*_console.exe 2>/dev/null | head -1)}"
[ -z "$GODOT_BIN" ] && { echo "Godot not found: set GODOT=<path>"; exit 1; }
OUT="${BOT_OUT:-.godot/depth_bot}"
mkdir -p "$OUT"
# Floors as the bot counts them (0 = the first).
for kind in rooms bosses; do
	for job in glut:3 glut:6 glut:9 glut:12 moor:9 moor:13 vulkan:11 vulkan:15 vulkan:19 vulkan:24; do
		gear="${job%%:*}"; floors="${job##*:}"
		data="$PWD/$OUT/user_${gear}_${floors%%,*}"
		mkdir -p "$data"
		command -v cygpath >/dev/null && data="$(cygpath -w "$data")"
		APPDATA="$data" XDG_DATA_HOME="$data" timeout 200 "$GODOT_BIN" --headless --fixed-fps 60 --audio-driver Dummy --path . \
			-s assets/_reference/balance/fight_bot.gd -- "tiefe_$gear" "$kind" "$SEED" "$floors" >"$OUT/${gear}_${kind}_${floors%%,*}_$SEED.log" 2>&1 &
	done
	wait
done
grep -h "SCRIPT ERROR" -A2 "$OUT"/*_"$SEED".log | sort | uniq -c | head
