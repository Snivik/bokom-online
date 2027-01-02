#!/bin/sh
# Says which folders with cars are not known to be ours, and fails then. Every car in the game is built for it, so a downloaded model
# cannot slip into a build: tools/build.sh and tools/test.sh ask here first. A new car of our own gets its name in the list, with the place it was made.
cd "$(dirname "$0")/.." || exit 1
bad=0
for folder in game/car/models/*/ game/car/street/*/; do
	name=${folder#game/car/}; name=${name%/}
	case $name in
		models/ore|models/ore9|models/fir) ;; # tools/car/models/2101
		models/tvaa|models/tvaa2|models/fir_estate|models/diodes) ;; # tools/car/models/2102
		models/people|models/things) ;; # tools/car/people, tools/car/things
		street/saiga_van|street/saiga_bed|street/saiga_tent|street/saiga_box|street/saiga_tow) ;; # tools/car/street/saiga.py
		street/tsap|street/kabluk|street/chereshnya) ;; # tools/car/street
		street/saloon|street/crossover|street/minivan|street/taxi|street/van) ;; # tools/car/street
		street/truck|street/skip_lorry|street/tipper|street/flatbed|street/mixer) ;; # tools/car/street/truck.py
		street/bus) ;; # tools/car/street/bus.py
		street/limousine|street/guard|street/patrol|street/patrol_suv|street/chief|street/manor) ;; # the motorcade, tools/car/street with escort.py
		street/square|street/box|street/long_car) ;; # the same without anything of the police
		*) echo "$folder is not known as ours: see tools/own_cars.sh"; bad=1 ;;
	esac
	# Somebody else's model comes with their licence.
	found=$(find "$folder" -iname '*licen[cs]e*')
	[ -z "$found" ] || { echo "$found: a licence of somebody else beside a car"; bad=1; }
done
# Nor may one lie anywhere else.
found=$(find game -path game/.godot -prune -o \( -name '*.glb' -o -name '*.fbx' -o -name '*.blend' -o -name '*.obj' \) -print)
[ -z "$found" ] || { echo "$found: a model in a format that we do not use"; bad=1; }
exit $bad
