#!/bin/sh
# Runs every test, side by side but no more than AT_ONCE (14) of them: each is a whole game, and all at once they fill the memory and
# fail for lack of time. Set GODOT if it is not in the usual place.
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
command -v "$GODOT" >/dev/null || GODOT=godot
errors=$("$GODOT" --headless --path game --import 2>&1 | grep -E 'SCRIPT ERROR|Parse Error|SHADER ERROR')
if [ -n "$errors" ]; then echo "$errors"; exit 1; fi

# A pipe with one line in it for each place: a test takes one before it starts and puts it back when it is done.
places=$(mktemp -d)/places
mkfifo "$places" && exec 3<>"$places" && rm -r "${places%/*}" || exit 1
free=${AT_ONCE:-14}
while [ "$free" -gt 0 ]; do echo >&3; free=$((free - 1)); done

run() { # name, then the command
	name=$1; shift
	read -r _ <&3
	out=$("$@" 2>&1 3>&-); code=$?
	echo >&3
	echo "$out" | grep -E 'PASS|FAIL|ERROR|(pass|fail) [0-9]' | sed "s/^/[$name] /"
	# Godot also ends with code 0 when a test script cannot be loaded.
	echo "$out" | grep -qE 'SCRIPT ERROR|Failed to load script' && code=1
	echo "$out" | grep -qE 'PASS|pass [1-9]' || code=1
	[ "$code" -eq 0 ] || { echo "[$name] FAILED"; return 1; }
}
pids=""
if tools/own_cars.sh; then echo "[own-cars] PASS  every car is ours"; bad_cars=0; else echo "[own-cars] FAILED"; bad_cars=1; fi
# The longest first, or a few of them are left over at the end.
for car in ore ore9 ore9fir tvaa tvaa2 tvaafir tvaaled; do
	for how in good average; do
		run "chases-$car-$how" "$GODOT" --headless --path game -s res://tests/racers_test.gd -- chases "$car" "$how" & pids="$pids $!"
	done
done
run bokom node --test reference/bokom/car-model.test.mjs & pids="$pids $!"
for car in ore ore9 ore9fir tvaa tvaa2 tvaafir tvaaled; do
	run "model-$car" "$GODOT" --headless --path game -s res://tests/car_model_test.gd -- "$car" & pids="$pids $!"
	run "apart-$car" "$GODOT" --headless --path game -s res://tests/apart_test.gd -- "$car" & pids="$pids $!"
done
run whip "$GODOT" --headless --path game -s res://tests/whip_test.gd & pids="$pids $!"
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
( # one after the other: they write to the same file
	run controls "$GODOT" --headless --fixed-fps 60 --path game -s res://tests/controls_test.gd; one=$?
	run controls-ore "$GODOT" --headless --fixed-fps 60 --path game -s res://tests/controls_test.gd -- --car=ore && exit "$one"
) & pids="$pids $!"
for car in ore ore9 ore9fir tvaa tvaa2 tvaafir tvaaled; do
	run "cabin-$car" "$GODOT" --headless --fixed-fps 60 --path game -s res://tests/cabin_test.gd -- "$car" & pids="$pids $!"
done
for part in roads slides keen crashes rivals; do
	run "$part" "$GODOT" --headless --path game -s res://tests/drive_test.gd -- "$part" & pids="$pids $!"
done
for part in nose drag tail others seen; do
	run "bank-$part" "$GODOT" --headless --path game -s res://tests/snowbank_test.gd -- "$part" & pids="$pids $!"
	[ "$part" = seen ] || run "bank-$part-ore" "$GODOT" --headless --path game -s res://tests/snowbank_test.gd -- "$part" ore & pids="$pids $!"
done
for part in maps drive; do
	run "snow-$part" "$GODOT" --headless --path game -s res://tests/snow_test.gd -- "$part" & pids="$pids $!"
done
for map in game/maps/*/; do
	map=$(basename "$map")
	for part in rounds streets "gaps rivals"; do
		run "ploughs-$map-${part%% *}" "$GODOT" --headless --path game -s res://tests/plough_test.gd -- "$map" $part & pids="$pids $!"
	done
	for part in map exits; do
		run "world-$map-$part" "$GODOT" --headless --path game -s res://tests/world_test.gd -- "$part" "$map" & pids="$pids $!"
	done
	run "meets-$map" "$GODOT" --headless --path game -s res://tests/meets_test.gd -- places "$map" & pids="$pids $!"
	run "traffic-$map" "$GODOT" --headless --path game -s res://tests/traffic_test.gd -- "$map" & pids="$pids $!"
	run "civil-$map" "$GODOT" --headless --path game -s res://tests/civil_test.gd -- "$map" & pids="$pids $!"
	run "highways-$map" "$GODOT" --headless --path game -s res://tests/traffic_test.gd -- "$map" highways & pids="$pids $!"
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
done
for part in nerves two wins traffic; do
	run "motorcade-$part" "$GODOT" --headless --path game -s res://tests/motorcade_test.gd -- "$part" & pids="$pids $!"
done
for part in heart stuck ridge missed ploughs; do
	run "race-bots-$part" "$GODOT" --headless --path game -s res://tests/race_bots_test.gd -- "$part" & pids="$pids $!"
done
for part in stops folk shared rally serves-cats serves-estate serves-rublevka route-cats route-estate route-rublevka round-cats round-estate round-rublevka clear-cats clear-estate clear-rublevka; do
	run "bus-$part" "$GODOT" --headless --path game -s res://tests/bus_test.gd -- "$part" & pids="$pids $!"
done
run traffic-knocked "$GODOT" --headless --path game -s res://tests/traffic_test.gd -- knocked & pids="$pids $!"
run field "$GODOT" --headless --path game -s res://tests/field_test.gd -- estate tower average & pids="$pids $!"
for part in rally drift errand car menu; do
	run "$part" "$GODOT" --headless --path game -s res://tests/events_test.gd -- "$part" & pids="$pids $!"
done
for part in rules meet game; do
	run "racers-$part" "$GODOT" --headless --path game -s res://tests/racers_test.gd -- "$part" & pids="$pids $!"
done
for part in waits race crossing trials; do
	run "meets-$part" "$GODOT" --headless --path game -s res://tests/meets_test.gd -- "$part" & pids="$pids $!"
done
run world-layout "$GODOT" --headless --path game -s res://tests/world_test.gd -- layout & pids="$pids $!"
run lobby node --test lobby/lobby.test.mjs & pids="$pids $!"
run car-tools node --test tools/car/car.test.mjs & pids="$pids $!"
if command -v ffmpeg >/dev/null; then run film-tools node --test tools/film/film.test.mjs & pids="$pids $!"; fi
run maps tools/map/same.sh & pids="$pids $!"
for part in wire guess hits; do
	run "net-$part" "$GODOT" --headless --path game -s res://tests/net_test.gd -- "$part" & pids="$pids $!"
done
bad=$bad_cars
for pid in $pids; do wait "$pid" || bad=1; done
# These go by the real clock, so they wait until the computer has time for them.
pids=""
for part in traffic long; do
	run "$part" "$GODOT" --headless --path game -s res://tests/drive_test.gd -- "$part" & pids="$pids $!"
done
run snow-state "$GODOT" --headless --path game -s res://tests/snow_test.gd -- state & pids="$pids $!"
for part in host travel snow game web names; do
	run "net-$part" "$GODOT" --headless --path game -s res://tests/net_test.gd -- "$part" & pids="$pids $!"
done
run meets-game "$GODOT" --headless --path game -s res://tests/meets_test.gd -- game & pids="$pids $!"
for part in flight server "arrive cats rublevka" "arrive estate cats"; do
	run "world-${part%% *}" "$GODOT" --headless --path game -s res://tests/world_test.gd -- $part & pids="$pids $!"
done
run racers-net "$GODOT" --headless --path game -s res://tests/racers_test.gd -- net & pids="$pids $!"
for part in game radio stereo; do
	run "music-$part" "$GODOT" --headless --path game -s res://tests/music_test.gd -- "$part" & pids="$pids $!"
done
for pid in $pids; do wait "$pid" || bad=1; done
[ "$bad" -eq 0 ] && echo "All tests passed" || echo "Some tests failed"
exit "$bad"
