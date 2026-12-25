#!/bin/sh
# Everything a computer can say about one map, side by side, in about two minutes:
#   tools/map/check.sh cats          without a window; can run while somebody plays
#   tools/map/check.sh cats window   what needs one: loose things on the road, pictures along each route, frame rate
# It cannot say whether the place looks like the place. For that look at the pictures, and let somebody
# drive it who knows the streets.
cd "$(dirname "$0")/../.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
map=$1
# While somebody plays, the checks take only what the game leaves over.
pgrep -f "MacOS/[B]okom Online|--play=[r]oam" >/dev/null && command -v taskpolicy >/dev/null && [ -z "$2$LOW" ] && exec taskpolicy -b env GODOT="$GODOT" LOW=1 sh tools/map/check.sh "$@"
[ -f "game/maps/$map/map.json" ] || { sed -n '3,4p' "$0"; exit 1; }
errors=$("$GODOT" --headless --path game --import 2>&1 | grep -E 'SCRIPT ERROR|Parse Error|SHADER ERROR')
[ -z "$errors" ] || { echo "$errors"; exit 1; }

run() { # name, then the command
	name=$1; shift
	out=$("$@" 2>&1)
	echo "$out" | grep -E '^ |PASS|FAIL|ERROR' | grep -vE 'at: |backtrace|^ *\[[0-9]+\]' | awk '!seen[$0]++' | sed "s/^/[$name] /"
	echo "$out" | grep -q PASS && ! echo "$out" | grep -qE 'FAIL|SCRIPT ERROR|Failed to load script'
}
bad=0; pids=""
if [ "$2" = window ]; then
	run clear "$GODOT" --path game --windowed --resolution 640x360 -s res://tests/clear_road.gd -- "$map" || bad=1
	for event in "game/maps/$map/events/"*.json; do
		grep -q '"stops"' "$event" || continue
		event=$(basename "$event" .json)
		MAP=$map tools/pictures.sh along "$event" 150
		rm -rf "captures/$map-$event"; mkdir -p "captures/$map-$event"; mv captures/s[h]*.png "captures/$map-$event/"
	done
	echo "Pictures are in captures/$map-<event>. Now the frame rate, alone:"
	"$GODOT" --path game -- "--map=$map" --bench=6 2>&1 | grep -iE 'fps|ms'
	exit $bad
fi
if [ -f "tools/maps/$map.osm.json.gz" ]; then run files tools/map/same.sh "$map" & pids="$pids $!"; fi
for test in ride places traffic; do
	[ $test = places ] && [ ! -f "game/maps/$map/streets.json" ] && continue
	run $test "$GODOT" --headless --path game -s "res://tests/${test}_test.gd" -- "$map" & pids="$pids $!"
done
for event in "game/maps/$map/events/"*.json; do
	grep -qE '"type": *"(errand|race)"' "$event" || continue
	event=$(basename "$event" .json)
	run "$event" "$GODOT" --headless --path game -s res://tests/map_test.gd -- "$map" "$event" & pids="$pids $!"
done
if grep -q '"out"' "game/maps/$map/events/"*.json; then
	run start "$GODOT" --headless --path game -s res://tests/map_test.gd -- "$map" start & pids="$pids $!"
fi
for pid in $pids; do wait "$pid" || bad=1; done
[ $bad -eq 0 ] && echo "All good on $map" || echo "Something is wrong on $map"
exit $bad
