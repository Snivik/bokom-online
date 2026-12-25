#!/bin/sh
# Takes pictures from the driver's seat and puts them on one sheet.
#   tools/pictures.sh play menu:0,race:-2,rally:15      the real game, at these seconds of an event
#   tools/pictures.sh shots 200:0:-4:14,20/-30/66:0:0:0  place:yaw:pitch:speed
# A place is metres along a tour of the town, or x/z/heading in degrees.
# Pictures go to captures/, which git ignores.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
[ -n "$2" ] || { sed -n '2,6p' "$0"; exit 1; }
mkdir -p captures
"$GODOT" --headless --path game --import >/dev/null 2>&1
if [ "$1" = play ]; then
	"$GODOT" --path game --windowed --resolution 1280x720 -s res://tests/play_pictures.gd -- "$2" "$PWD/captures" 2>&1 | grep ERROR
else
	"$GODOT" --path game --windowed --resolution 1280x720 -- "--shots=$2" "--out=$PWD/captures" 2>&1 | grep ERROR
fi
echo "captures/sheet.png"
