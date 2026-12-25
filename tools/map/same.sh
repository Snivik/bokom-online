#!/bin/sh
# Do the made files of each map still come out of its data and recipe? If not, somebody changed one by
# hand, or changed the recipe without running the import.   tools/map/same.sh [map]
cd "$(dirname "$0")/../.." || exit 1
bad=0
for data in tools/maps/*.osm.json.gz; do
	map=$(basename "$data" .osm.json.gz)
	[ -z "$1" ] || [ "$1" = "$map" ] || continue
	to=$(mktemp -d)
	python3 -I tools/import_osm.py "$data" "tools/maps/$map.json" "$to" >/dev/null && python3 -I tools/import_paint.py "$data" "tools/maps/$map.json" "$to/paint.json" >/dev/null
	for file in streets buildings paint; do
		if cmp -s "$to/$file.json" "game/maps/$map/$file.json"; then echo "PASS  $map: $file.json is what the recipe gives"; else echo "FAIL  $map: $file.json is not what the recipe gives"; bad=1; fi
	done
	rm -r "$to"
done
exit $bad
