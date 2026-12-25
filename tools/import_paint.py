#!/usr/bin/env python3
"""What OpenStreetMap knows about paint on the road that lines and junctions do not tell.

    python3 -I tools/import_paint.py extract.json tools/maps/cats.json game/maps/cats/paint.json

Reads the same extract and recipe as import_osm.py and writes where the right lane is for
buses, as lines of x, z in the direction of traffic. The data is (c) OpenStreetMap
contributors, ODbL. All other paint is worked out in the game (town/road_marks.gd).
"""
import gzip, json, math, sys

data = json.load((gzip.open if sys.argv[1].endswith(".gz") else open)(sys.argv[1], "rt", encoding="utf-8"))
recipe = json.load(open(sys.argv[2]))
LAT0, LON0 = recipe["middle"]
W, H = recipe["size"]
nodes = {e["id"]: (round((e["lon"] - LON0) * math.cos(math.radians(LAT0)) * 111320, 1), round(-(e["lat"] - LAT0) * 111195, 1))
         for e in data["elements"] if e["type"] == "node"}
lines = []
for way in data["elements"]:
    tags = way.get("tags", {})
    if way["type"] != "way" or tags.get("highway") in (None, "service") or tags.get("oneway") != "yes":
        continue
    lanes = tags.get("psv:lanes", "").split("|")
    if tags.get("lanes:psv", "0") == "0" and "designated" not in lanes:
        continue
    if len(lanes) > 1 and "designated" not in lanes[-2:]:
        continue
    line = [nodes[n] for n in way["nodes"] if n in nodes]
    if len(line) > 1 and any(abs(x) < W / 2 and abs(z) < H / 2 for x, z in line):
        lines.append([v for p in line for v in p])
with open(sys.argv[3], "w") as out:
    out.write('{"about": "Made by tools/import_paint.py. Data (c) OpenStreetMap contributors, ODbL 1.0.",\n"bus_lanes": [\n')
    out.write(",\n".join(json.dumps(line) for line in lines) + "\n]}\n")
print(len(lines), "bus lanes")
