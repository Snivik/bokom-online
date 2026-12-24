#!/bin/sh
# Takes pictures from the driver's seat and puts them on one sheet.
#   tools/pictures.sh drive 3.2,5.9,12.6        a scripted drive, at these seconds
#   tools/pictures.sh shots 72:0:0:12,205:-20:0:12   distance:yaw:pitch:speed
# Pictures go to captures/, which git ignores.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
[ -n "$2" ] || { sed -n '2,5p' "$0"; exit 1; }
mkdir -p captures
"$GODOT" --headless --path game --import >/dev/null 2>&1
"$GODOT" --path game --windowed --resolution 1280x720 -- "--$1=$2" "--out=$PWD/captures" 2>&1 | grep -E '^drive|ERROR'
echo "captures/sheet.png"
