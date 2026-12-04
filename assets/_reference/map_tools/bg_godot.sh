#!/bin/sh
# Runs Godot WITH a window (needed to render pictures, e.g. shot_full.gd) but without taking the
# focus from a game or editor that is open: the project is set to fullscreen, a plain start opens a
# focused fullscreen window and minimizes everything else.
# How: a shadow project in the temp folder whose folders are junctions to this project, plus an
# override.cfg there (windowed, no focus, far off screen). The real project is not touched.
# SMITHY_BACKGROUND=1 keeps DisplaySettings from switching to the saved fullscreen mode.
# Usage (from the project root, arguments as for Godot after --path):
#   sh assets/_reference/map_tools/bg_godot.sh -s assets/_reference/map_tools/shot_full.gd -- <out> res://...tscn
# GODOT can point to another Godot exe.
set -e
GODOT="${GODOT:-/c/Users/matri/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
PROJECT="$(pwd -W 2>/dev/null || pwd)"
SHADOW="${TEMP:-/tmp}/smithy_dungeon2_bg_project"
mkdir -p "$SHADOW"
for entry in assets data docs locale scenes scripts .godot; do
	if [ ! -e "$SHADOW/$entry" ]; then
		cmd //c mklink //J "$(cygpath -w "$SHADOW/$entry")" "$(cygpath -w "$PROJECT/$entry")" > /dev/null
	fi
done
cp -f project.godot icon.svg icon.svg.import "$SHADOW/"
cat > "$SHADOW/override.cfg" <<'EOF'
[display]

window/size/mode=0
window/size/no_focus=true
window/size/initial_position_type=0
window/size/initial_position=Vector2i(-6000, -6000)
EOF
SMITHY_BACKGROUND=1 "$GODOT" --path "$SHADOW" "$@"
