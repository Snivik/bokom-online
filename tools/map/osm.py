#!/usr/bin/env python3
"""Looks at the open street data a map is made from, before and beside tools/import_osm.py.

    osm.py query  south,west,north,east                  prints the question to ask overpass-api.de
    osm.py keep   extract.json tools/maps/x.osm.json.gz  keeps what maps need: no addresses, no phone numbers
    osm.py draw   data recipe out.svg [x0,z0,x1,z1]      every road in a box: end of its number / lanes, one-way arrows,
                                                         B bridge, T tunnel, L layer; dashed lies below, thick lies above
    osm.py trace  data recipe stop stop ...              the drive through these stops, street by street, with its length
    osm.py start  data x "Name" stop stop ...            the first files of map x around that drive: data, recipe, map, event, an
                                                         empty list of what stands along each street, and notes to fill in

Run it with python3 -I. A recipe needs only "middle" and "size" for this. Places are x,z in metres on the
map (x east, z south). A stop is x,z, or the last digits of a way's number, which steers the drive along
that way, or @lat,lon as in a shared link. The data is (c) OpenStreetMap contributors, ODbL.
"""
import collections, gzip, heapq, json, math, os, sys

ROADS = "motorway trunk primary secondary tertiary unclassified residential living_street service".split()
PACE = dict(zip(ROADS, (70, 60, 50, 45, 38, 30, 25, 12, 9)))  # km/h, only to choose between ways
TAKEN = {"primary", "secondary", "tertiary", "unclassified", "residential", "primary_link", "secondary_link", "tertiary_link"} # by the importer unasked
INK = dict(zip(ROADS, ("#c33", "#c33", "#d33", "#e80", "#ba0", "#48c", "#48c", "#8ac", "#999")))
QUERY = """[out:json][timeout:50][bbox:%s];
(
  way[highway~"^(%s)(_link)?$"];
  way[building]; relation[building]; way["building:part"];
  way[railway~"^(tram|rail)$"];
  way[leisure~"^(park|garden|pitch|stadium)$"];
  way[landuse~"^(grass|cemetery|forest|industrial|railway)$"];
  way[natural~"^(wood|water|tree_row)$"];
  way[barrier~"^(fence|wall|retaining_wall)$"];
  node[natural=tree];
  node[highway~"^(traffic_signals|bus_stop|crossing)$"];
  node[railway~"^(subway_entrance|tram_stop)$"];
);
out body;
>;
out skel qt;"""
# Everything the importers read, and what helps to understand a road.
KEEP = {"highway", "name", "lanes", "lanes:forward", "lanes:backward", "turn:lanes", "psv:lanes", "lanes:psv", "oneway", "junction", "area",
        "layer", "bridge", "tunnel", "width", "maxspeed", "surface", "access", "incline", "crossing", "building", "building:part",
        "building:levels", "building:material", "building:colour", "height", "min_height", "building:min_level", "roof:shape", "roof:colour",
        "roof:levels", "location", "natural", "landuse", "leisure", "waterway", "power", "barrier", "fence_type", "railway", "type", "amenity", "shop"}


def read(path):
    with (gzip.open if path.endswith(".gz") else open)(path, "rt", encoding="utf-8") as file:
        return json.load(file)


def keep(source, target):
    data = read(source)
    for one in data["elements"]:
        if "tags" in one:
            one["tags"] = {k: v for k, v in one["tags"].items() if k in KEEP}
            if not one["tags"]:
                del one["tags"]
        for bulk in ("timestamp", "version", "changeset", "user", "uid"):
            one.pop(bulk, None)
    data["about"] = "Part of OpenStreetMap, (c) OpenStreetMap contributors, ODbL 1.0. Slimmed by tools/map/osm.py."
    with open(target, "wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", mtime=0, filename="") as file:
        file.write(json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode())


class Streets:
    def __init__(self, data, recipe):
        data, recipe = read(data), recipe if isinstance(recipe, dict) else read(recipe)
        self.lat, self.lon = recipe["middle"]
        self.size = recipe["size"]
        self.at, self.lights = {}, set()
        for one in data["elements"]:
            if one["type"] == "node":
                self.at[one["id"]] = self.place(one["lat"], one["lon"])
                if one.get("tags", {}).get("highway") == "traffic_signals":
                    self.lights.add(one["id"])
        self.ways = [w for w in data["elements"] if w["type"] == "way" and all(n in self.at for n in w["nodes"]) and len(w["nodes"]) > 1]
        self.roads = [w for w in self.ways if self.rank(w) in PACE and w["tags"].get("area") != "yes"]

    def place(self, lat, lon):
        return (lon - self.lon) * math.cos(math.radians(self.lat)) * 111320, -(lat - self.lat) * 111195

    @staticmethod
    def rank(way):
        return way.get("tags", {}).get("highway", "").replace("_link", "")

    def draw(self, target, box=None):
        w, h = self.size
        x0, z0, x1, z1 = box or (-w / 2, -h / 2, w / 2, h / 2)
        scale = 1600 / max(x1 - x0, z1 - z0)
        wide, tall = (x1 - x0) * scale, (z1 - z0) * scale
        close = max(x1 - x0, z1 - z0) < 1300  # service roads and numbers only where there is room
        dot = lambda p: ((p[0] - x0) * scale, (p[1] - z0) * scale)
        out = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" font-family="Arial"><rect width="100%%" height="100%%" fill="white"/>' % (wide, tall)]
        words = []
        step = 50 if close else 250
        for g in range(math.ceil(x0 / step) * step, int(x1) + 1, step):
            out.append('<path d="M%d,0V%d" stroke="#dde"/><text x="%d" y="12" font-size="11" fill="#88a">%d</text>' % (dot((g, 0))[0], tall, dot((g, 0))[0] + 2, g))
        for g in range(math.ceil(z0 / step) * step, int(z1) + 1, step):
            out.append('<path d="M0,%dH%d" stroke="#dde"/><text x="2" y="%d" font-size="11" fill="#88a">%d</text>' % (dot((0, g))[1], wide, dot((0, g))[1] - 2, g))
        for way in sorted(self.ways, key=lambda w: self.rank(w) in PACE):
            line = [self.at[n] for n in way["nodes"]]
            if not any(x0 - 60 < x < x1 + 60 and z0 - 60 < z < z1 + 60 for x, z in line):
                continue
            tags, path = way.get("tags", {}), [dot(p) for p in line]
            text = " ".join("%.1f,%.1f" % p for p in path)
            if "building" in tags:
                out.append('<polygon points="%s" fill="#eee" stroke="#ccc"/>' % text)
            elif "railway" in tags:
                out.append('<polyline points="%s" fill="none" stroke="#bbb" stroke-dasharray="4"/>' % text)
            elif self.rank(way) in PACE and (close or self.rank(way) != "service"):
                layer = int(tags.get("layer", 0) or 0) if tags.get("layer", "0").lstrip("-").isdigit() else 0
                out.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="%d" opacity="0.8"%s/>' % (text, INK[self.rank(way)], 6 if layer > 0 else 3, ' stroke-dasharray="8 6"' if layer < 0 or "tunnel" in tags else ""))
                (ax, ay), (bx, by) = path[len(path) // 2 - 1], path[len(path) // 2]
                mx, my = (ax + bx) / 2, (ay + by) / 2
                if tags.get("oneway") == "yes":
                    out.append('<path d="M-6,-5L8,0L-6,5z" transform="translate(%.0f,%.0f) rotate(%.0f)"/>' % (mx, my, math.degrees(math.atan2(by - ay, bx - ax))))
                if close and 0 < mx < wide and 0 < my < tall:
                    words.append('<text x="%.0f" y="%.0f" font-size="12">%s/%s%s%s%s</text>' % (mx + 6, my - 4, str(way["id"])[-5:], tags.get("lanes", "-"), " L%d" % layer if layer else "", " B" if "bridge" in tags else "", " T" if "tunnel" in tags else ""))
        with open(target, "w") as file:
            file.write("\n".join(out + words) + "</svg>")

    def trace(self, stops):
        links = collections.defaultdict(list)
        for way in self.roads:
            tags, nodes = way["tags"], way["nodes"]
            shut = tags.get("access") in ("no", "private")
            if shut and self.rank(way) != "service":
                continue
            pace, one = PACE[self.rank(way)] / 3.6 * (0.6 if shut else 1.0), tags.get("oneway")
            for a, b in zip(nodes, nodes[1:]):
                far = math.dist(self.at[a], self.at[b])
                if one != "-1":
                    links[a].append((b, far / pace, far, way))
                if one == "-1" or one not in ("yes", "1", "true") and tags.get("junction") != "roundabout":
                    links[b].append((a, far / pace, far, way))
        path, here, before = [], None, [] # before: other places near the first stop
        for stop in stops:
            if "," in stop:
                x, z = map(float, stop.lstrip("@").split(","))
                goal = self.place(x, z) if stop.startswith("@") else (x, z)
                near = sorted(links, key=lambda n: math.dist(self.at[n], goal) + 15 * all(self.rank(l[3]) == "service" for l in links[n]))[:40]
                near = near[:1] + [n for n in near[1:] if math.dist(self.at[n], goal) < 60]
                # The nearest may lie on the wrong side of a divided road or in a yard without a way out.
                pairs = [(a, b) for b in near[:12] for a in ([here] if path or not before else before[:12])] if here else []
                good = next((p for p in pairs if p[0] == p[1] or self._way(links, *p) is not None), None)
                if here is None:
                    before = near
                elif good:
                    here = good[0]
                    near = [good[1]]
                else:
                    sys.exit("no way from %.0f,%.0f to %s. Against a one-way street? Look at osm.py draw" % (*self.at[here], stop))
                goals = [near[0]]
            else:
                found = [w for w in self.roads if str(w["id"]).endswith(stop)]
                if len(found) != 1:
                    sys.exit("%d ways end in %s" % (len(found), stop))
                ends = found[0]["nodes"][:: -1 if found[0]["tags"].get("oneway") == "-1" else 1]
                if here is not None and found[0]["tags"].get("oneway") is None and math.dist(self.at[here], self.at[ends[-1]]) < math.dist(self.at[here], self.at[ends[0]]):
                    ends = ends[::-1]
                goals = [ends[0], ends[-1]]
            for goal in goals:
                if here is not None and goal != here:
                    way = self._way(links, here, goal)
                    if way is None:
                        sys.exit("no way from %.0f,%.0f to %.0f,%.0f, which steers towards %s" % (*self.at[here], *self.at[goal], stop))
                    path += way
                here = goal
        return path

    def _way(self, links, start, goal):
        best, came, queue = {start: 0.0}, {}, [(0.0, start)]
        while queue:
            cost, here = heapq.heappop(queue)
            if here == goal:
                break
            if cost > best[here]:
                continue
            for there, time, far, way in links[here]:
                total = cost + time + (9 if there in self.lights else 0)
                if total < best.get(there, math.inf):
                    best[there], came[there] = total, (here, far, way)
                    heapq.heappush(queue, (total, there))
        if goal not in came:
            return None
        steps = []
        while goal != start:
            here, far, way = came[goal]
            steps.append((goal, far, way))
            goal = here
        return steps[::-1]

    def streets_of(self, path):
        """[name, metres from the start, places to steer by] for each street, in driving order."""
        found, run = [], 0.0
        for node, far, way in path:
            name = way["tags"].get("name") or (found[-1][0] if found and way["tags"]["highway"].endswith("_link") else "-")
            if not found or found[-1][0] != name:
                found.append([name, run, []])
            run += far
            found[-1][2].append((run, self.at[node]))
        return [[name, u, places] for name, u, places in found if places[-1][0] - u > 25]

    def tell(self, path):
        run, whole, first = 0.0, 0.0, None
        label = lambda way: (way["tags"].get("name") or "-", way["tags"]["highway"], way["tags"].get("lanes", "?"), "one way" if way["tags"].get("oneway") == "yes" else "both ways",
                             "bridge" if "bridge" in way["tags"] else "tunnel" if "tunnel" in way["tags"] else "")
        print("   from   metres  street, kind, lanes                                       ends at x,z      ways")
        ways = []
        for i, (node, far, way) in enumerate(path):
            first = first or label(way)
            if str(way["id"])[-5:] not in ways:
                ways.append(str(way["id"])[-5:])
            run += far
            whole += far
            if i + 1 == len(path) or label(path[i + 1][2]) != first:
                print("%7.0f  %6.0f   %-58s %6.0f,%6.0f   %s" % (whole - run, run, ", ".join(w for w in first if w), *self.at[node], " ".join(ways)))
                run, first, ways = 0.0, None, []
        print("whole: %.0f m" % whole)
        for (here, _, _), (_, _, one), (there, _, two) in zip(path, path[1:], path[2:]):
            if here == there and one is two:
                print("turns on the spot near %.0f,%.0f: is that stop on the right road?" % self.at[here])


def start(source, name, title, stops):
    if os.path.exists("game/maps/" + name) or not name.isidentifier() or not os.path.isdir("game/maps"):
        sys.exit("run it from the project's folder, with a new name of plain letters")
    first = tuple(map(float, stops[0].lstrip("@").split(",")))
    Streets(source, {"middle": first, "size": [1024, 1024]}).trace(stops) # stops here if there is no way
    write = lambda path, what: (os.makedirs(os.path.dirname(path), exist_ok=True), open(path, "w").write(what if isinstance(what, str) else json.dumps(what, ensure_ascii=False, indent="\t") + "\n"))
    kept, recipe = "tools/maps/%s.osm.json.gz" % name, "tools/maps/%s.json" % name
    keep(source, kept)
    write(recipe, {"middle": first, "size": [1024, 1024]})
    path = Streets(kept, recipe).trace(stops) # once to see how far it reaches, then again with the middle in the middle
    streets = Streets(kept, recipe)
    spots = [streets.at[node] for node, _, _ in path]
    low, high = [[f(p[i] for p in spots) for i in (0, 1)] for f in (min, max)]
    middle = [round(first[0] - (low[1] + high[1]) / 2 / 111195, 5), round(first[1] + (low[0] + high[0]) / 2 / 111320 / math.cos(math.radians(first[0])), 5)]
    size = [max(1024, math.ceil((high[i] - low[i] + 2 * 370) / 256) * 256) for i in (0, 1)]
    write(recipe, {"middle": middle, "size": size})
    streets = Streets(kept, recipe)
    path = streets.trace(stops)
    small = sorted({str(way["id"])[-6:] for _, _, way in path if way["tags"]["highway"] not in TAKEN})
    write(recipe, {"about": "What tools/import_osm.py takes for the map '%s'. Ways are named by the last digits of their number in OpenStreetMap." % name, "middle": middle, "size": size, "also": small, "leave_out": [], "kinds": {}, "loops": [], "ground": [], "buildings": []})
    closed = math.dist(streets.at[path[0][0]], streets.at[path[-1][0]]) < 60
    there = streets.streets_of(path)
    round_ = lambda p: [round(v) for v in p]
    along = lambda places, part: round_(min(places, key=lambda p: abs(p[0] - (places[0][0] + (places[-1][0] - places[0][0]) * part)))[1])
    ends = lambda drive: [along(places, 1.0) for _, _, places in streets.streets_of(drive)] # where one street turns into the next
    turns = ends(path)
    begin, end = round_(streets.at[path[0][0]]), round_(streets.at[path[-1][0]])
    metres = round(sum(far for _, far, _ in path))
    if closed:
        if len(there) > 1 and there[0][0] == there[-1][0]: # it starts in the middle of a street, where nothing meets
            turns.pop()
            last = there.pop()
            there[0] = [last[0], last[1], last[2] + [(last[2][-1][0] + u, p) for u, p in there[0][2]]]
        event = {"order": 1, "type": "race", "name": title, "about": "", "metres": metres, "stops": turns, "closed": True, "start": 20, "laps": 1, "traffic": 10,
                 "rivals": [{"name": n, "car": c, "skill": s} for n, c, s in (("Михалыч", "uaz469", 0.74), ("Лёха", "2101", 0.8), ("Толян", "2108", 0.9))]}
    else:
        home = streets.trace(["%d,%d" % tuple(end), "%d,%d" % tuple(begin)])
        back, metres = ends(home), metres + round(sum(far for _, far, _ in home))
        event = {"order": 1, "type": "errand", "name": title, "about": "", "metres": metres, "stops": [begin] + turns + back, "traffic": 12,
                 "place": {"name": "THERE", "at": end, "side": 3.5, "seconds": 5, "doing": "", "done": ""}}
    folder = "game/maps/%s/" % name
    write(folder + "map.json", {"format": 1, "name": title, "about": "", "size": size, "credit": "© OpenStreetMap contributors", "kinds": LOW_BANKS, "start": {"at": begin, "facing": [b - a for a, b in zip(begin, round_(spots_ahead(streets, path)))]},
          "streets": "streets.json", "scenery": "buildings.json", "dressing": "dress.json", "paint": "paint.json", "zone": "city", "view": 420, "mist": 0.8,
          "traffic": ["2105", "taxi", "crossover", "2108", "sedan", "van", "hatch", "2101", "suv", "uaz452"], "tour": event["stops"] + ([event["stops"][0]] if closed else []), "bench": {"start": 40},
          "landmarks": [], "labels": [{"text": n, "at": p} for n, p in {n: along(places, 0.5) for n, _, places in there if n != "-"}.items()]})
    write(folder + "events/route.json", event)
    write(folder + "dress.json", {"about": "What stands along the real streets, written down by somebody who looked. Metres count from the start of each way, L and R as you drive it, off is from the edge of the road.",
          "dress": [{"name": n, "way": [along(places, 0.0), along(places, 1.0)], "rows": []} for n, _, places in there]})
    notes = "# The walk along %s\n\nIn our own words. L and R are the driver's, metres count from the start of each street.\n" % title
    write("docs/maps/%s/walk.md" % name, notes + "".join("\n## %s, %.0f to %.0f m of the route\n" % (n, u, places[-1][0]) for n, u, places in there))
    streets.tell(path)
    print("a ring" if closed else "there and back by the shortest way; correct the way back in events/route.json if it differs")
    print("wrote tools/maps/%s.*, %s and docs/maps/%s/walk.md. Next: import_osm.py and import_paint.py" % (name, folder, name))


# Snow that a town has cleared. The standard banks, a metre high and three wide, are those of the invented suburb.
LOW_BANKS = {kind: {"bank": 0.75, "spread": 0.7} for kind in ("street", "narrow", "main", "boulevard", "one_way_1", "one_way_2", "one_way_3", "one_way_4", "one_way_5")}


def spots_ahead(streets, path):
    run = 0.0
    for node, far, _ in path[1:]: # the first is where the car stands
        run += far
        if run > 15:
            break
    return streets.at[node]


if __name__ == "__main__":
    job, args = (sys.argv[1:2] or ["help"])[0], sys.argv[2:]
    if job == "query" and len(args) == 1:
        print(QUERY % (args[0], "|".join(ROADS)))
    elif job == "keep" and len(args) == 2:
        keep(*args)
    elif job == "draw" and len(args) in (3, 4):
        Streets(*args[:2]).draw(args[2], tuple(map(float, args[3].split(","))) if len(args) > 3 else None)
    elif job == "trace" and len(args) > 3:
        streets = Streets(*args[:2])
        streets.tell(streets.trace(args[2:]))
    elif job == "start" and len(args) > 4 and args[3].startswith("@"):
        start(args[0], args[1], args[2], args[3:])
    else:
        sys.exit(__doc__)
