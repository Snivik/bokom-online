#!/bin/sh
# Runs every test, side by side. Set GODOT if it is not in the usual place.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
errors=$("$GODOT" --headless --path game --import 2>&1 | grep -E 'SCRIPT ERROR|Parse Error|SHADER ERROR')
if [ -n "$errors" ]; then echo "$errors"; exit 1; fi

run() { # name, then the command
	name=$1; shift
	out=$("$@" 2>&1); code=$?
	echo "$out" | grep -E 'PASS|FAIL|ERROR|(pass|fail) [0-9]' | sed "s/^/[$name] /"
	# Godot also ends with code 0 when a test script cannot be loaded.
	echo "$out" | grep -qE 'SCRIPT ERROR|Failed to load script' && code=1
	echo "$out" | grep -qE 'PASS|pass [1-9]' || code=1
	[ "$code" -eq 0 ] || { echo "[$name] FAILED"; return 1; }
}
pids=""
run bokom node --test reference/bokom/car-model.test.mjs & pids="$pids $!"
run model "$GODOT" --headless --path game -s res://tests/car_model_test.gd & pids="$pids $!"
run glass "$GODOT" --headless --path game -s res://tests/glass_test.gd & pids="$pids $!"
run marks "$GODOT" --headless --path game -s res://tests/road_marks_test.gd & pids="$pids $!"
run threads "$GODOT" --headless --path game -s res://tests/threads_test.gd & pids="$pids $!"
run wake "$GODOT" --headless --path game -s res://tests/wake_test.gd & pids="$pids $!"
for part in shake hiss; do
	run "$part" "$GODOT" --headless --fixed-fps 60 --path game -s res://tests/comfort_test.gd -- "$part" & pids="$pids $!"
done
for part in pace eyes lamps recorder; do
	run "even-$part" "$GODOT" --headless --path game -s res://tests/even_test.gd -- "$part" & pids="$pids $!"
done
run music-text "$GODOT" --headless --path game -s res://tests/music_test.gd -- text & pids="$pids $!"
run controls "$GODOT" --headless --fixed-fps 60 --path game -s res://tests/controls_test.gd & pids="$pids $!"
for part in roads slides keen crashes rivals; do
	run "$part" "$GODOT" --headless --path game -s res://tests/drive_test.gd -- "$part" & pids="$pids $!"
done
for part in nose drag tail others seen; do
	run "bank-$part" "$GODOT" --headless --path game -s res://tests/snowbank_test.gd -- "$part" & pids="$pids $!"
done
for part in maps drive; do
	run "snow-$part" "$GODOT" --headless --path game -s res://tests/snow_test.gd -- "$part" & pids="$pids $!"
done
for map in game/maps/*/; do
	map=$(basename "$map")
	for part in rounds streets "gaps rivals"; do
		run "ploughs-$map-${part%% *}" "$GODOT" --headless --path game -s res://tests/plough_test.gd -- "$map" $part & pids="$pids $!"
	done
	run "traffic-$map" "$GODOT" --headless --path game -s res://tests/traffic_test.gd -- "$map" & pids="$pids $!"
	run "racers-$map" "$GODOT" --headless --path game -s res://tests/racers_test.gd -- roam "$map" & pids="$pids $!"
	run "ride-$map" "$GODOT" --headless --path game -s res://tests/ride_test.gd -- "$map" & pids="$pids $!"
	if [ -f "game/maps/$map/streets.json" ]; then # real streets
		run "places-$map" "$GODOT" --headless --path game -s res://tests/places_test.gd -- "$map" & pids="$pids $!"
	fi
	if grep -q '"convoys"' "game/maps/$map/map.json"; then # motorcades
		for part in halfway lowest narrowest; do
			run "convoy-$map-$part" "$GODOT" --headless --path game -s res://tests/convoy_test.gd -- "$map" "$part" & pids="$pids $!"
		done
	fi
	if grep -q '"out"' "game/maps/$map/events/"*.json; then # a race that starts in a yard
		run "start-$map" "$GODOT" --headless --path game -s res://tests/map_test.gd -- "$map" start & pids="$pids $!"
	fi
done
for part in race rally drift menu; do
	run "$part" "$GODOT" --headless --path game -s res://tests/events_test.gd -- "$part" & pids="$pids $!"
done
for part in rules chases meet game; do
	run "racers-$part" "$GODOT" --headless --path game -s res://tests/racers_test.gd -- "$part" & pids="$pids $!"
done
run lobby node --test lobby/lobby.test.mjs & pids="$pids $!"
run maps tools/map/same.sh & pids="$pids $!"
for part in wire guess hits; do
	run "net-$part" "$GODOT" --headless --path game -s res://tests/net_test.gd -- "$part" & pids="$pids $!"
done
bad=0
for pid in $pids; do wait "$pid" || bad=1; done
# These go by the real clock, so they wait until the computer has time for them.
pids=""
for part in traffic long; do
	run "$part" "$GODOT" --headless --path game -s res://tests/drive_test.gd -- "$part" & pids="$pids $!"
done
run snow-state "$GODOT" --headless --path game -s res://tests/snow_test.gd -- state & pids="$pids $!"
for part in host snow game web; do
	run "net-$part" "$GODOT" --headless --path game -s res://tests/net_test.gd -- "$part" & pids="$pids $!"
done
run racers-net "$GODOT" --headless --path game -s res://tests/racers_test.gd -- net & pids="$pids $!"
for part in game radio stereo; do
	run "music-$part" "$GODOT" --headless --path game -s res://tests/music_test.gd -- "$part" & pids="$pids $!"
done
for pid in $pids; do wait "$pid" || bad=1; done
[ "$bad" -eq 0 ] && echo "All tests passed" || echo "Some tests failed"
exit "$bad"
