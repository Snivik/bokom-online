#!/bin/sh
# Takes pictures of the game at night and puts them on sheets of eight.
#   tools/pictures.sh play menu:0,ring:-2,rally:15      the real game: pages, and gatherings at these seconds after the start
#   tools/pictures.sh shots 200:0:-4:14,20/-30/66:0:0:0  place:yaw:pitch:speed
#   tools/pictures.sh along ring 150 [0 9000] [yaw]     every 150 m of the way of a gathering, looking ahead (or yaw degrees right)
#   tools/pictures.sh kits [props] [bench,skip]         everything a map can be built from, `kits each` for single things only
# MAP=cats picks the map, CAR=tvaa the car. OWN=1 also shows the private pictures on a car (OWN in game/car/car_kit.gd). A place is metres along a tour of it, or x/z/heading in degrees.
# The windows are clean. Pictures go to captures/, which git ignores.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
[ -n "$2" ] || [ "$1" = kits ] || { sed -n '2,8p' "$0"; exit 1; }
mkdir -p captures
"$GODOT" --headless --path game --import >/dev/null 2>&1
look() { "$GODOT" --path game --windowed --resolution 1280x720 "$@" 2>&1 | grep -E 'ERROR|\.png|triangles|built in|pops at'; }
map="--map=${MAP:-estate}" car="--car=${CAR:-ore}"
[ "$1" = kits ] || find captures -maxdepth 1 \( -name "shot_*.png" -o -name "sheet*.png" \) -delete # those of the last time
case $1 in
	play) look -s res://tests/play_pictures.gd -- "$2" "$PWD/captures" "$map" "$car" ;;
	shots) look -- "$map" "$car" ${OWN:+--own} "--shots=$2" "--out=$PWD/captures" ;;
	along) look -- "$map" "$car" "--tour=$2" "--shots=along/${3:-150}/${4:-0}/${5:-99999}:${6:-0}:-3:0" "--out=$PWD/captures" ;;
	kits) mkdir -p captures/kits; look -s "$PWD/tools/map/stage.gd" -- "--kit=$2" "--only=$3" "--out=$PWD/captures/kits" ;;
esac
