#!/usr/bin/env python3
"""Turn an OpenStreetMap extract into a map for the game.

    python3 -I tools/import_osm.py extract.json tools/maps/cats.json game/maps/cats [picture.svg]

The extract is what overpass-api.de answers to a query with [out:json] and all
ways and nodes of an area. The recipe says which part to take, which ways to
leave out, and everything the open data does not know (heights, tunnels, what a
building looks like). Writes streets.json and buildings.json; map.json beside
them is written by hand. The data is (c) OpenStreetMap contributors, ODbL.
"""
import collections, gzip, heapq, json, math, os, sys

data = json.load((gzip.open if sys.argv[1].endswith(".gz") else open)(sys.argv[1], "rt", encoding="utf-8"))
recipe = json.load(open(sys.argv[2]))
LAT0, LON0 = recipe["middle"]
W, H = recipe["size"]
AREA = recipe.get("area", [[-W / 2 + 120, -H / 2 + 120], [W / 2 - 120, -H / 2 + 120], [W / 2 - 120, H / 2 - 120], [-W / 2 + 120, H / 2 - 120]])
NODES, TAGS = {}, {}
for e in data["elements"]:
    if e["type"] == "node":
        NODES[e["id"]] = ((e["lon"] - LON0) * math.cos(math.radians(LAT0)) * 111320, -(e["lat"] - LAT0) * 111195)
        if e.get("tags"):
            TAGS[e["id"]] = e["tags"]
WAYS = [e for e in data["elements"] if e["type"] == "way" and all(n in NODES for n in e["nodes"])]
say = lambda *a: print(*a)


def tail_in(way, tails):
    return any(str(way["id"]).endswith(t) for t in tails)


def inside(p, polygon):
    hit = False
    for (ax, ay), (bx, by) in zip(polygon, polygon[1:] + polygon[:1]):
        if (ay > p[1]) != (by > p[1]) and p[0] < (bx - ax) * (p[1] - ay) / (by - ay) + ax:
            hit = not hit
    return hit


def length(line):
    return sum(math.dist(a, b) for a, b in zip(line, line[1:]))


def to_line(p, line):
    """Distance from a point to a line, and how far along it that is."""
    best, at, run = 1e9, 0, 0
    for a, b in zip(line, line[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        l2 = dx * dx + dy * dy
        t = max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l2)) if l2 else 0
        d = math.hypot(a[0] + t * dx - p[0], a[1] + t * dy - p[1])
        if d < best:
            best, at = d, run + t * math.sqrt(l2)
        run += math.sqrt(l2)
    return best, at


def point_at(line, u):
    for a, b in zip(line, line[1:]):
        l = math.dist(a, b)
        if u <= l and l:
            return (a[0] + (b[0] - a[0]) * u / l, a[1] + (b[1] - a[1]) * u / l)
        u -= l
    return line[-1]


# --- Roads ------------------------------------------------------------------------

HALF = {"boulevard": 10.4, "main": 7.4, "street": 4.85, "one_way_5": 8.9, "one_way_4": 7.3, "one_way_3": 5.7, "one_way_2": 4.3, "one_way_1": 2.9, "narrow": 3.4, "yard": 3.1, "court": 2.7}
WANTED = {"primary", "secondary", "tertiary", "unclassified", "residential", "primary_link", "secondary_link", "tertiary_link"}


def kind_of(way):
    t = way["tags"]
    try:
        lanes = int(t.get("lanes", 0))
    except ValueError:
        lanes = 0
    if t["highway"] == "service":
        return "yard"
    if t.get("oneway") == "yes" or t.get("junction") == "roundabout":
        return "one_way_%d" % max(1, min(5, lanes or (1 if "link" in t["highway"] else 2)))
    return "boulevard" if lanes >= 6 else "main" if lanes >= 4 else "street"


def crossing(a, b, polygon):
    """The points where a step from a to b passes the edge of a polygon, in order."""
    found = []
    for c, d in zip(polygon, polygon[1:] + polygon[:1]):
        den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
        if den:
            t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den
            u = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / den
            if 0 < t < 1 and 0 <= u < 1:
                found.append((t, (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))))
    return [at for _, at in sorted(found)]


def clip(runs, polygon, keep_inside):
    """Cut runs of nodes at a polygon and keep what lies on one side of it."""
    out = []
    for run in runs:
        fine = [run[0]]
        for a, b in zip(run, run[1:]):
            for at in crossing(NODES[a], NODES[b], polygon):
                key = ("cut", round(at[0], 1), round(at[1], 1))
                NODES[key] = at
                fine.append(key)
            fine.append(b)
        part = []
        for a, b in zip(fine, fine[1:]):
            middle = ((NODES[a][0] + NODES[b][0]) / 2, (NODES[a][1] + NODES[b][1]) / 2)
            if inside(middle, polygon) == keep_inside:
                part = part or [a]
                part.append(b)
            elif part:
                out.append(part)
                part = []
        if part:
            out.append(part)
    return out


picked = {}
for way in WAYS:
    t = way.get("tags", {})
    if "highway" not in t or tail_in(way, recipe.get("leave_out", [])) or t.get("area") == "yes":
        continue
    if t["highway"] in WANTED or tail_in(way, recipe.get("also", [])):
        kinds = recipe.get("kinds", {}) # by the end of a way's number, or for a whole street by its name
        kind = next((kinds[k] for k in kinds if k.isdigit() and str(way["id"]).endswith(k)), kinds.get(t.get("name", ""), kind_of(way)))
        runs = clip([way["nodes"]], AREA, True)
        for hole in recipe.get("holes", []): # places where only some of the ways are wanted
            if (tail_in(way, hole["only"]) if "only" in hole else not tail_in(way, hole["but"])):
                runs = clip(runs, hole["area"], False)
        for run in runs:
            picked[(way["id"], run[0])] = {"nodes": list(run), "kind": kind, "name": recipe.get("names", {}).get(t.get("name", ""), t.get("name", "")), "one": kind.startswith("one"), "way": way["id"]}
for extra in recipe.get("roads", []): # drawn by hand
    ids = []
    for i, p in enumerate(extra["points"]):
        if p[0] in ("start", "end"): # of a way in the open data
            ids.append(next(w for w in WAYS if str(w["id"]) == p[1])["nodes"][0 if p[0] == "start" else -1])
        elif p[0] == "on": # anywhere on a way in the open data: ["on", its number, x, z]
            r = min((r for r in picked.values() if str(r["way"]) == p[1]), key=lambda r: to_line(p[2:], [NODES[n] for n in r["nodes"]])[0])
            line = [NODES[n] for n in r["nodes"]]
            u = to_line(p[2:], line)[1]
            if min(u, length(line) - u) < 0.5: # at one of its ends
                ids.append(r["nodes"][0 if u < 0.5 else -1])
                continue
            key = (extra["name"], i)
            NODES[key] = point_at(line, u)
            r["nodes"].insert(sum(1 for k in range(len(line)) if length(line[:k + 1]) <= u), key)
            ids.append(key)
        else:
            NODES[(extra["name"], i)] = tuple(p)
            ids.append((extra["name"], i))
    picked[(extra["name"], 0)] = {"nodes": ids, "kind": extra["kind"], "name": extra.get("called", ""), "one": extra["kind"].startswith("one"), "way": extra["name"]}

def spot_on(near, leaving):
    """The node of a one-way road nearest to a point, made if there is none close by, and the direction there."""
    best = None
    for r in picked.values():
        if not r["one"] or str(r["way"]).startswith("loop"):
            continue
        line = [NODES[n] for n in r["nodes"]]
        d, u = to_line(near, line)
        if u < 0.5 if leaving else u > length(line) - 0.5: # nothing comes from its start, nor goes on to its end
            continue
        if best is None or d < best[0] - 0.01:
            best = (d, u, r, line)
    d, u, r, line = best
    run = 0
    for k, (a, b) in enumerate(zip(line, line[1:])):
        step = math.dist(a, b)
        if u <= run + step + 0.01:
            break
        run += step
    f = [(b[i] - a[i]) / step for i in (0, 1)]
    for m in (k, k + 1):
        if math.dist(line[m], point_at(line, u)) < 14:
            return r["nodes"][m], f
    key = ("joint", round(near[0]), round(near[1]))
    NODES[key] = point_at(line, u)
    r["nodes"].insert(k + 1, key)
    return key, f


# Where a wide road leaves the map, its two halves are joined by a turning loop.
for i, loop in enumerate(recipe.get("loops", [])):
    start, f = spot_on(loop["from"], True)
    stop, g = spot_on(loop["to"], False)
    a, b, out_ = NODES[start], NODES[stop], loop.get("reach", 30.0)
    c, d = [a[k] + f[k] * out_ for k in (0, 1)], [b[k] - g[k] * out_ for k in (0, 1)]
    apart, wider = math.dist(a, b), loop.get("bulge", 0.0) # makes a pear of it, for a gentler turn
    c, d = [c[k] + (a[k] - b[k]) / apart * wider for k in (0, 1)], [d[k] + (b[k] - a[k]) / apart * wider for k in (0, 1)]
    ids = [start]
    for k in range(1, 12):
        t = k / 12
        NODES[("loop", i, k)] = tuple((1 - t) ** 3 * a[j] + 3 * t * (1 - t) ** 2 * c[j] + 3 * t * t * (1 - t) * d[j] + t ** 3 * b[j] for j in (0, 1))
        ids.append(("loop", i, k))
    picked[("loop", i)] = {"nodes": ids + [stop], "kind": loop["kind"], "name": "", "one": True, "way": "loop%d" % i}

# Bits that hang together with nothing, and one-way stubs that lead nowhere, go.
while True:
    touch = collections.defaultdict(set)
    for k, r in picked.items():
        for n in r["nodes"]:
            touch[n].add(k)
    left, groups = set(picked), []
    while left:
        stack, part = [left.pop()], set()
        while stack:
            k = stack.pop()
            part.add(k)
            for n in picked[k]["nodes"]:
                for m in touch[n] & left:
                    left.discard(m)
                    stack.append(m)
        groups.append(part)
    gone, before = set(picked) - max(groups, key=len), sum(len(r["nodes"]) for r in picked.values())
    for k, r in picked.items():
        while r["one"] and r["nodes"] and len(touch[r["nodes"][0]]) == 1:
            r["nodes"].pop(0)
        while r["one"] and r["nodes"] and len(touch[r["nodes"][-1]]) == 1:
            r["nodes"].pop()
        if len(r["nodes"]) < 2:
            gone.add(k)
    for k in gone:
        del picked[k]
    if before == sum(len(r["nodes"]) for r in picked.values()):
        break

# Cut at every node where something else meets, then join what simply runs on.
uses = collections.Counter(n for r in picked.values() for n in set(r["nodes"]))
pieces = []
for r in picked.values():
    run = [r["nodes"][0]]
    for n in r["nodes"][1:]:
        run.append(n)
        if uses[n] > 1 or n == r["nodes"][-1]:
            pieces.append(dict(r, nodes=run))
            run = [n]


def join_up(pieces):
    ends = collections.defaultdict(list)
    for i, p in enumerate(pieces):
        ends[p["nodes"][0]].append(i)
        ends[p["nodes"][-1]].append(i)
    for n, here in ends.items():
        if len(here) != 2 or here[0] == here[1]:
            continue
        a, b = pieces[here[0]], pieces[here[1]]
        if a["one"] != b["one"]:
            continue
        if a["one"]:
            if a["nodes"][-1] != n:
                a, b = b, a
            if a["nodes"][-1] != n or b["nodes"][0] != n:
                continue
        else:
            if a["nodes"][-1] != n:
                a = dict(a, nodes=a["nodes"][::-1])
            if b["nodes"][0] != n:
                b = dict(b, nodes=b["nodes"][::-1])
        la, lb = (length([NODES[m] for m in x["nodes"]]) for x in (a, b))
        joined = dict(a if la >= lb else b, nodes=a["nodes"] + b["nodes"][1:])
        return [p for i, p in enumerate(pieces) if i not in here] + [joined]
    return None


while True:
    joined = join_up(pieces)
    if joined is None:
        break
    pieces = joined
for p in pieces:
    p["line"] = [NODES[n] for n in p["nodes"]]
    p["long"] = length(p["line"])

# --- Junctions: nodes that lie close together become one -------------------------------

ends = collections.defaultdict(list)
for i, p in enumerate(pieces):
    ends[p["nodes"][0]].append(i)
    ends[p["nodes"][-1]].append(i)
group = {n: n for n in ends}


def head(n):
    while group[n] != n:
        n = group[n]
    return n


CLOSE = recipe.get("close", 30.0)
for p in sorted(pieces, key=lambda p: p["long"]):
    a, b = p["nodes"][0], p["nodes"][-1]
    if p["long"] < CLOSE + HALF[p["kind"]] and not str(p["way"]).startswith("loop") and len(ends[a]) > 1 and len(ends[b]) > 1 and not tail_in({"id": p["way"]}, recipe.get("keep", [])):
        p["inner"] = True
        group[head(a)] = head(b)
members = collections.defaultdict(list)
for n in ends:
    members[head(n)].append(n)
for p in pieces: # a piece that starts and ends in the same junction is only paving
    if head(p["nodes"][0]) == head(p["nodes"][-1]) and p["long"] < 90 and not str(p["way"]).startswith("loop"):
        p["inner"] = True
for n in list(members): # dead ends are no junctions
    if sum(1 for m in members[n] for i in ends[m] if not pieces[i].get("inner")) < 2:
        del members[n]
number = {}
junctions = []
for root, nodes in members.items():
    for n in nodes:
        number[n] = len(junctions)
    junctions.append((sum(NODES[n][0] for n in nodes) / len(nodes), sum(NODES[n][1] for n in nodes) / len(nodes)))

# How far before a junction the lanes of each road have to stop: until it is clear
# of every road that crosses it. Roads that only merge do not cut each other short.


def heading(p, end, reach=25.0):
    line = p["line"] if end == 0 else p["line"][::-1]
    a, b = line[0], point_at(line, min(reach, p["long"]))
    return math.atan2(b[1] - a[1], b[0] - a[0])


def arriving(p, end):
    return not p["one"] or end == 1


def turn(a, b):
    return abs((a - b + math.pi) % (2 * math.pi) - math.pi)


outer = [p for p in pieces if not p.get("inner")]


def direction(line, u):
    a, b = point_at(line, max(u - 1.5, 0)), point_at(line, u + 1.5)
    return math.atan2(b[1] - a[1], b[0] - a[0])


# The two halves of a wide road are drawn closer together than lanes of our width allow: move them apart.
wide_ones = [p for p in outer if p["one"] and HALF[p["kind"]] > 5]
pushed = []
for p in wide_ones:
    marks, run = set(range(0, int(p["long"]), 6)) | {p["long"]}, 0.0
    for a, b in zip(p["line"], p["line"][1:]):
        marks.add(run)
        run += math.dist(a, b)
    marks = sorted(marks)
    push = []
    for u in marks:
        at, most = point_at(p["line"], u), (0.0, 0.0)
        for q in wide_ones:
            if q is p:
                continue
            d, v = to_line(at, q["line"])
            need = HALF[p["kind"]] + HALF[q["kind"]] + 2.0
            if 0.5 < d < need and 1 < v < q["long"] - 1 and turn(direction(p["line"], u), direction(q["line"], v)) > 2.7:
                other = point_at(q["line"], v)
                by = tuple((at[k] - other[k]) / d * (need - d) / 2 for k in (0, 1))
                if math.hypot(*by) > math.hypot(*most):
                    most = by
        push.append(most)
    if max(math.hypot(*v) for v in push) > 0.15:
        line = []
        for u in marks:
            near = [(1 - abs(u - w) / 36, v) for w, v in zip(marks, push) if abs(u - w) < 36]
            total = sum(w for w, _ in near)
            ease = min(1.0, u / 14, (p["long"] - u) / 14)
            at = point_at(p["line"], u)
            line.append(tuple(at[k] + ease * 1.12 * sum(w * v[k] for w, v in near) / total for k in (0, 1)))
        pushed.append((p, line))
for p, line in pushed:
    p["line"], p["long"] = line, length(line)
say("halves moved apart", len(pushed))

arms = collections.defaultdict(list)
for p in outer:
    p["gaps"] = [3.0, 3.0]
    p["meets"] = [number.get(p["nodes"][0], -1), number.get(p["nodes"][-1], -1)]
    for end in (0, 1):
        if p["meets"][end] >= 0:
            arms[p["meets"][end]].append((p, end))
for at, here in arms.items():
    inner = [p for p in pieces if p.get("inner") and number.get(p["nodes"][0]) == at]
    for p, end in here:
        mine = heading(p, end)
        line = p["line"] if end == 0 else p["line"][::-1]
        through = any(turn(mine, heading(q, e)) > 2.6 for q, e in here if q is not p)
        cross = []
        for q, e in here:
            if q is p:
                continue
            slant = turn(mine, heading(q, e))
            if slant < 0.75 or slant > 2.6: # beside me: a merge, or the same road running on
                if slant < 0.75 and not (through and HALF[p["kind"]] >= HALF[q["kind"]]):
                    cross.append((q["line"], HALF[q["kind"]] * 0.75, 48.0))
            else:
                cross.append((q["line"], HALF[q["kind"]] + 4.0, 30.0))
        for q in inner:
            cross.append((q["line"], HALF[q["kind"]] * 0.8, 30.0))
        gap = 3.0
        for other, clear, most in cross:
            u = 0.0
            while u < min(most, p["long"] * 0.42) and to_line(point_at(line, u), other)[0] < clear + (HALF[p["kind"]] * 0.5 if most < 40 else HALF[p["kind"]]):
                u += 1.0
            gap = max(gap, u)
        p["gaps"][end] = round(gap, 1)

# --- Checks -----------------------------------------------------------------------------

graph = collections.defaultdict(list)
for i, p in enumerate(outer):
    a, b = p["meets"]
    if a >= 0 and b >= 0:
        graph[a].append((b, i))
        if not p["one"]:
            graph[b].append((a, i))
back = collections.defaultdict(list)
for a, list_ in graph.items():
    for b, i in list_:
        back[b].append((a, i))


def reach(start, edges):
    seen, stack = {start}, [start]
    while stack:
        for b, _ in edges[stack.pop()]:
            if b not in seen:
                seen.add(b)
                stack.append(b)
    return seen


best = max((reach(j, graph) & reach(j, back) for j in range(len(junctions))), key=len)
loose = [j for j in range(len(junctions)) if j not in best]
say("roads", len(outer), "paving", len(pieces) - len(outer), "junctions", len(junctions), "in the network", len(best), "length %.1f km" % (sum(p["long"] for p in outer) / 1000))
for j in loose:
    say("  cut off: junction %d at %.0f, %.0f:" % (j, *junctions[j]), ", ".join("%s %s" % (p["name"] or "-", str(p["way"])[-5:]) for p, _ in arms[j]))


def crossings():
    for i, p in enumerate(outer):
        for q in outer[i + 1:]:
            if set(p["meets"]) & set(q["meets"]) - {-1}:
                continue
            for a, b in zip(p["line"], p["line"][1:]):
                for c, d in zip(q["line"], q["line"][1:]):
                    d1 = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
                    d2 = (b[0] - a[0]) * (d[1] - a[1]) - (b[1] - a[1]) * (d[0] - a[0])
                    d3 = (d[0] - c[0]) * (a[1] - c[1]) - (d[1] - c[1]) * (a[0] - c[0])
                    d4 = (d[0] - c[0]) * (b[1] - c[1]) - (d[1] - c[1]) * (b[0] - c[0])
                    if d1 * d2 < 0 and d3 * d4 < 0:
                        yield p, q, a


for p, q, a in crossings():
    say("  crosses without meeting at %.0f, %.0f: %s %s and %s %s" % (*a, p["name"] or "-", str(p["way"])[-5:], q["name"] or "-", str(q["way"])[-5:]))

# --- What comes out ------------------------------------------------------------------------

flat = lambda line, digits=1: [round(v, digits) for p in line for v in p]
streets = {"about": "Made by tools/import_osm.py from tools/maps/%s. Data (c) OpenStreetMap contributors, ODbL 1.0." % sys.argv[2].split("/")[-1],
    "junctions": [{"at": [round(x, 1), round(y, 1)]} for x, y in junctions],
    "roads": [dict({"name": p["name"], "kind": p["kind"], "points": flat(p["line"]), "meets": p["meets"], "gaps": p["gaps"]}) for p in outer]
        + [{"name": "", "kind": p["kind"], "points": flat(p["line"]), "paving": True} for p in pieces if p.get("inner")]
        + [{"name": "", "kind": p["kind"], "points": flat(p["points"]), "paving": True} for p in recipe.get("paving", [])]} # ground to drive on that is no way of its own, such as the forecourt of a petrol station
for row in recipe.get("gaps", []): # where a distance falls right on the limit, the last digit of a cosine decides, and that is not the same on every computer
    streets["roads"][row["road"]]["gaps"][row["end"]] = row["metres"]
streets["islands"] = [{k: v for k, v in row.items() if k != "about"} for row in recipe.get("islands", [])]
for row in recipe.get("called", []): # stretches that the open data leaves without a name
    for tail in row["ways"]:
        way = next(w for w in WAYS if str(w["id"]).endswith(tail) and "highway" in w.get("tags", {}))
        i, piece = min(enumerate(outer), key=lambda f: sum(to_line(NODES[n], f[1]["line"])[0] for n in way["nodes"]))
        u = sorted(to_line(NODES[way["nodes"][k]], piece["line"])[1] for k in (0, -1))
        streets["roads"][i].setdefault("called", []).append([round(u[0], 1), round(u[1], 1), row["name"]])
out = sys.argv[3]
os.makedirs(out, exist_ok=True)

# Where the two halves of a wide road nearly touch, a barrier keeps them apart.
halves = []
for p in outer:
    if p["one"] and HALF[p["kind"]] > 5:
        line, cut = p["line"], None
        way = [math.atan2(b[1] - a[1], b[0] - a[0]) for a, b in zip(line, line[1:])]
        cut = next((k for k, w in enumerate(way) if 1.5 < turn(way[0], w) and turn(w, way[-1]) < 1.6), None)
        if cut and turn(way[0], way[-1]) > 2.7: # it doubles back, and may need a barrier against itself
            halves += [dict(p, line=line[:cut + 1], long=length(line[:cut + 1])), dict(p, line=line[cut:], long=length(line[cut:]))]
        else:
            halves.append(p)
dividers = []
for i, p in enumerate(halves):
    run = []
    for u in range(0, int(p["long"]) + 1, 5):
        at, spot = point_at(p["line"], u), None
        ahead = point_at(p["line"], min(u + 2, p["long"]))
        behind = point_at(p["line"], max(u - 2, 0))
        way = math.atan2(ahead[1] - behind[1], ahead[0] - behind[0])
        near_side_street = any(math.dist(at, junctions[j]) < 38 and any(0.6 < turn(way, heading(q, e)) < 2.5 for q, e in arms[j]) for j in range(len(junctions)))
        for q in halves[i + 1:]:
            d, v = to_line(at, q["line"])
            if d < HALF[p["kind"]] + HALF[q["kind"]] + 9.0 and 1 < v < q["long"] - 1:
                a, b = point_at(q["line"], v - 1), point_at(q["line"], v + 1)
                if turn(way, math.atan2(b[1] - a[1], b[0] - a[0])) > 2.7:
                    share = 0.5 + (HALF[p["kind"]] - HALF[q["kind"]]) / (2 * d)
                    other = point_at(q["line"], v)
                    spot = tuple(at[k] + (other[k] - at[k]) * share for k in (0, 1))
        if spot and not near_side_street:
            run.append(spot)
        else:
            if len(run) > 2:
                dividers.append(run)
            run = []
    if len(run) > 2:
        dividers.append(run)
streets["dividers"] = [flat(line) for line in dividers]


# Heights and roofs are given along a road: the one nearest to a point, and metres before or after it.
def along(row):
    """A function from metres to the middle of the road there, or of both halves of it."""
    def nearest(near):
        d, u, p = min(((*to_line(near, p["line"]), p) for p in outer), key=lambda f: f[0])
        return p, u
    p, zero = nearest(row["road"])
    q = nearest(row["second"])[0] if "second" in row else None

    def at(u):
        spot = point_at(p["line"], max(0, min(p["long"], zero + u)))
        if q:
            other = point_at(q["line"], to_line(spot, q["line"])[1])
            spot = tuple((spot[k] + other[k]) / 2 for k in (0, 1))
        return spot
    return at, -zero, p["long"] - zero


def by_hand(row):
    """A line of [x, z, height] drawn by hand, on the roads if it says "snap"."""
    line, points = [], row["path"]
    whole = length(points)
    for k in range(int(whole / 6) + 1):
        spot = point_at(points, k * whole / max(int(whole / 6), 1))
        if row.get("snap"):
            near = [to_line(spot, p["line"]) + (p,) for p in pieces if row["snap"] != "between" or HALF[p["kind"]] > 5]
            d, u, p = min(near, key=lambda n: n[0])
            if row["snap"] == "between": # the middle of the two halves of a wide road
                mine = direction(p["line"], u)
                facing = [n for n in near if n[2]["one"] and 1 < n[1] < n[2]["long"] - 1 and turn(mine, direction(n[2]["line"], n[1])) > 2.7]
                if facing:
                    e, v, q = min(facing, key=lambda n: n[0])
                    here, there = point_at(p["line"], u), point_at(q["line"], v)
                    if e < 34:
                        spot = ((here[0] + there[0]) / 2, (here[1] + there[1]) / 2)
            elif d < 14:
                spot = point_at(p["line"], u)
        line.append([spot[0], spot[1]])
    if row.get("snap"): # no sudden steps from one road to the next
        line = [[sum(line[j][k] for j in range(max(i - w, 0), min(i + w, len(line) - 1) + 1)) / (min(i + w, len(line) - 1) - max(i - w, 0) + 1) for k in (0, 1)] for i in range(len(line)) for w in [min(3, i, len(line) - 1 - i)]]
    marks, run = [], 0.0
    for a, b in zip(points, points[1:] + [points[-1]]):
        marks.append((run, a[2]))
        run += math.dist(a[:2], b[:2])
    return smoothly(line, [k * whole / max(len(line) - 1, 1) for k in range(len(line))], marks, row.get("joins", True))


def on_road(row):
    """Heights given at marks [x, z, height] along the one road nearest to row["on"]."""
    p = min(outer, key=lambda p: to_line(row["on"], p["line"])[0])
    marks = sorted((to_line(m, p["line"])[1], m[2]) for m in row["marks"])
    for a, b in zip(marks, marks[1:]):
        if b[0] - a[0] < 2.0:
            say("  marks fall together:", row["about"], a, b)
    marks = [m for k, m in enumerate(marks) if k == 0 or m[0] - marks[k - 1][0] >= 2.0]
    first, last = marks[0][0], marks[-1][0]
    count = max(2, int((last - first) / 4))
    us = [first + (last - first) * k / count for k in range(count + 1)]
    return smoothly([point_at(p["line"], u) for u in us], [u - first for u in us], [(u - first, h) for u, h in marks], row.get("joins", True))


def smoothly(line, us, marks, joins):
    """Heights that run smoothly from mark to mark (metres along, height)."""
    steep = [0.0] * len(marks)
    for k in range(1, len(marks) - 1):
        a, b = [(marks[j + 1][1] - marks[j][1]) / (marks[j + 1][0] - marks[j][0]) for j in (k - 1, k)]
        steep[k] = 2 * a * b / (a + b) if a * b > 0 else 0.0
    if joins: # the ends lean as the road they leave does
        for k, j in ((0, 1), (-1, -2)):
            if marks[k][1]:
                steep[k] = (marks[j][1] - marks[k][1]) / (marks[j][0] - marks[k][0])
    done = []
    for spot, u in zip(line, us):
        j = max(i for i, m in enumerate(marks[:-1]) if m[0] <= u + 0.01)
        (ua, ha), (ub, hb) = marks[j], marks[j + 1]
        t, long = (u - ua) / (ub - ua), ub - ua
        h = ha * (1 + 2 * t) * (1 - t) ** 2 + hb * t * t * (3 - 2 * t) + long * t * (1 - t) * (steep[j] * (1 - t) - steep[j + 1] * t)
        done.append([round(spot[0], 1), round(spot[1], 1), round(h, 3)])
    return done


ground = []
for row in [r for r in recipe.get("ground", []) if not r.get("last")]:
    if "area" in row:
        ground.append({k: v for k, v in row.items() if k != "about"})
        continue
    if "path" in row or "marks" in row:
        ground.append({"line": on_road(row) if "marks" in row else by_hand(row), "wide": row["wide"], "slope": row["slope"], "leans": True, "sheer": row.get("sheer", [False, False])})
        continue
    at, first, last = along(row)
    marks = row.get("heights") or [[first, 0.0], [first + 1, row["height"]], [(first + last) / 2, row["height"] + row.get("crest", 0.0)], [last - 1, row["height"]], [last, 0.0]]
    line = []
    u, end = max(marks[0][0], first), min(marks[-1][0], last)
    while line == [] or u < end + 7.9: # the last point lies exactly on the end
        u = min(u, end)
        k = max(i for i, m in enumerate(marks) if m[0] <= u + 0.01)
        a, b = marks[k], marks[min(k + 1, len(marks) - 1)]
        t = (u - a[0]) / (b[0] - a[0]) if b[0] > a[0] else 0.0
        t = t * t * (3 - 2 * t)
        spot = at(u)
        line.append([round(spot[0], 1), round(spot[1], 1), round(a[1] + (b[1] - a[1]) * t, 2)])
        u += 8
    ground.append({"line": line, "wide": row["wide"], "slope": row["slope"]})
# Roads that run under others: the land dips up to either mouth, and below it the road goes on in a level of its own.
SHEER = 4.0 # metres before a mouth where the dip in the land above ends
streets["under"] = []
for row in recipe.get("under", []):
    line, low, ends = on_road(row) if "marks" in row else by_hand(row), [], []
    for tail in row["ways"]:
        way = next(w for w in WAYS if str(w["id"]).endswith(tail) and "highway" in w.get("tags", {}))
        i, p = min(enumerate(outer), key=lambda f: sum(to_line(NODES[n], f[1]["line"])[0] for n in way["nodes"]))
        marks = row.get("ends") or [NODES[way["nodes"][0]], NODES[way["nodes"][-1]]]
        u = sorted(to_line(m, p["line"])[1] for m in marks)
        if any(one[0] == i and abs(one[1] - u[0]) < 1 for one in low): # two ways that were joined into one road
            continue
        low.append([i, round(u[0], 1), round(u[1], 1)])
        ends.append([(point_at(p["line"], u[0]), direction(p["line"], u[0]) + math.pi, HALF[p["kind"]]), (point_at(p["line"], u[1]), direction(p["line"], u[1]), HALF[p["kind"]])])
    for pair in ends[1:]: # the same mouth first
        if math.dist(pair[0][0], ends[0][0][0]) > math.dist(pair[1][0], ends[0][0][0]):
            pair.reverse()
    mouths = []
    for k in (0, 1):
        spots = [pair[k] for pair in ends]
        out_ = [sum(f(s[1]) for s in spots) for f in (math.cos, math.sin)]
        out_ = [v / math.hypot(*out_) for v in out_]
        middle = [sum(s[0][j] for s in spots) / len(spots) for j in (0, 1)]
        aside = [(s[0][0] - middle[0]) * -out_[1] + (s[0][1] - middle[1]) * out_[0] for s in spots]
        wide = max(abs(a) + s[2] for a, s in zip(aside, spots)) + 0.6
        mouths.append({"at": [round(v, 1) for v in middle], "out": [round(v, 4) for v in out_], "wide": round(wide, 1), "band": round(max(s[2] for s in spots) + 2.5, 1)})
    flat_line = [p[:2] for p in line]
    cuts = sorted(to_line([m["at"][j] + m["out"][j] * SHEER for j in (0, 1)], flat_line)[1] for m in mouths)
    runs, run = [[], [], []], 0.0
    for k, p in enumerate(line):
        run += math.dist(line[k - 1][:2], p[:2]) if k else 0.0
        runs[0 if run < cuts[0] - 1 else 1 if run < cuts[1] + 1 else 2].append(p)
    for k, cut in enumerate(cuts): # end exactly there, at the height between its neighbours
        near = point_at(flat_line, cut)
        j = max(1, min(len(line) - 1, sum(1 for i in range(len(line)) if length(flat_line[:i + 1]) <= cut)))
        t = math.dist(near, flat_line[j - 1]) / math.dist(flat_line[j], flat_line[j - 1])
        spot = [round(near[0], 1), round(near[1], 1), round(line[j - 1][2] + (line[j][2] - line[j - 1][2]) * t, 3)]
        runs[0].append(spot) if k == 0 else runs[2].insert(0, spot)
    ground.append({"line": runs[0], "wide": row["wide"], "slope": row["slope"], "leans": True, "sheer": [False, True]})
    ground.append({"line": runs[2], "wide": row["wide"], "slope": row["slope"], "leans": True, "sheer": [True, False]})
    for m, (deep, height) in zip(mouths, row.get("lids", [])): # the land on top of it, right up to the mouth, where the road above does not reach so far
        across = (-m["out"][1], m["out"][0])
        ground.append({"area": [[round(m["at"][j] + m["out"][j] * out_by + across[j] * aside, 1) for j in (0, 1)] for out_by, aside in ((0.6, -m["wide"] - 1.6), (0.6, m["wide"] + 1.6), (-deep, m["wide"] + 1.6), (-deep, -m["wide"] - 1.6))], "height": height, "slope": 2})
    xs, ys = zip(*[m["at"] for m in mouths])
    size = [math.ceil((max(v) - min(v) + 180) / 32) * 32 for v in (xs, ys)]
    streets["under"].append(dict({k: row[k] for k in ("clear", "columns", "boards", "wide", "slope") if k in row}, at=[round((max(v) + min(v)) / 64) * 32 for v in (xs, ys)], size=size, low=low, mouths=mouths, line=line))
# Flyovers that nobody drives on, only under: ways joined into one line, with their heights at so many metres.
streets["decks"] = []
for row in recipe.get("decks", []):
    line = []
    for tail in row["ways"]:
        way = [NODES[n] for n in next(w for w in WAYS if str(w["id"]).endswith(tail) and "highway" in w.get("tags", {}))["nodes"]]
        line += way[1:] if line else way
    path, u, last = [], 0.0, min(row["heights"][-1][0], length(line))
    while u <= last:
        k = max(1, next((i for i, h in enumerate(row["heights"]) if h[0] >= u), len(row["heights"]) - 1))
        (u0, h0), (u1, h1) = row["heights"][k - 1:k + 1]
        t = min(max((u - u0) / (u1 - u0), 0), 1)
        at = point_at(line, u)
        path += [round(at[0], 1), round(at[1], 1), round(h0 + (h1 - h0) * t * t * (3 - 2 * t), 2)]
        u += 8
    streets["decks"].append({"line": path, "wide": row["wide"], "lanes": row["lanes"]})
for row in [r for r in recipe.get("ground", []) if r.get("last")]: # ramps that leave a cutting
    ground.append({"line": on_road(row), "wide": row["wide"], "slope": row["slope"], "leans": True, "sheer": row.get("sheer", [False, False])})
streets["ground"] = ground

say("dividers", len(dividers), "%.0f m" % sum(length(line) for line in dividers))


def lines(value):
    """JSON with one road, junction or building per line, so that changes can be read."""
    parts = []
    for key, v in value.items():
        if isinstance(v, list):
            parts.append('"%s": [\n%s]' % (key, ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in v)))
        else:
            parts.append('"%s": %s' % (key, json.dumps(v, ensure_ascii=False)))
    return "{\n" + ",\n".join(parts) + "}\n"


open(out + "/streets.json", "w").write(lines(streets))

# --- Buildings, trees, fences, rails -----------------------------------------------------------


def road_distance(p, most=1e9):
    best = 1e9
    for r in pieces:
        x0, y0, x1, y1 = r["box"]
        if max(x0 - p[0], p[0] - x1, y0 - p[1], p[1] - y1) < min(best + 12, most):
            best = min(best, to_line(p, r["line"])[0] - HALF[r["kind"]])
    return best


for r in pieces:
    xs, ys = [v[0] for v in r["line"]], [v[1] for v in r["line"]]
    r["box"] = (min(xs), min(ys), max(xs), max(ys))


def simple(line, give=0.35):
    """Drop points that hardly bend the line."""
    if len(line) < 3:
        return line
    a, b = line[0], line[-1]
    far, at = max((to_line(q, [a, b])[0] if a != b else math.dist(a, q), i) for i, q in enumerate(line[1:-1], 1))
    if far < give:
        return [a, b]
    return simple(line[:at + 1], give)[:-1] + simple(line[at:], give)


def area(ring):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:] + ring[:1])) / 2


def number(text, otherwise=0.0):
    try:
        return float(str(text).replace(",", ".").split(";")[0].split()[0])
    except (ValueError, IndexError):
        return otherwise


PAINT = {"beige": [0.60, 0.52, 0.38], "white": [0.66, 0.65, 0.62], "yellow": [0.62, 0.48, 0.22], "lightyellow": [0.66, 0.57, 0.36], "lightgrey": [0.52, 0.53, 0.54],
    "grey": [0.38, 0.39, 0.41], "gray": [0.38, 0.39, 0.41], "red": [0.42, 0.15, 0.10], "orange": [0.55, 0.30, 0.13], "pink": [0.60, 0.42, 0.38], "brown": [0.33, 0.21, 0.14],
    "blue": [0.24, 0.32, 0.44], "green": [0.28, 0.38, 0.28], "khaki": [0.46, 0.42, 0.28], "indianred": [0.45, 0.22, 0.18], "black": [0.12, 0.12, 0.13]}
MIX = {"panel": ["white", "lightgrey", "beige", "lightgrey"], "plaster": ["lightyellow", "beige", "yellow", "beige", "pink"], "brick": ["orange", "red", "beige", "brown"],
    "church": ["white", "lightyellow", "red"], "canopy": ["white"],
    "glass": ["lightgrey", "blue", "grey"], "shed": ["lightgrey", "grey", "beige", "indianred"]}


def style_of(t, floors, size):
    kind, stuff = t.get("building", "yes"), t.get("building:material", "")
    if kind in ("church", "cathedral", "chapel") or t.get("name", "").startswith(("Храм", "Церковь", "Часовня")):
        return "church"
    if kind == "roof":
        return "canopy"
    if kind in ("garage", "garages", "industrial", "warehouse", "roof", "service", "shed", "hangar") or (floors <= 1 and size > 250):
        return "shed"
    if "glass" in stuff or stuff == "mirror" or (kind in ("office", "commercial") and floors >= 9):
        return "glass"
    if stuff == "brick":
        return "brick"
    if stuff == "plaster" or floors <= 4:
        return "plaster"
    if 5 < floors < 10 and size > 700:
        return "plaster" # the big yellow houses along the avenues
    if floors == 5:
        return "brick" if hash(size) % 3 else "panel" # the last digit of `size` is not the same on every computer: same.sh tells which houses need their "style" in the recipe
    return "panel"


buildings = []
parts = {} # ways that belong to a house stored as a relation
wholes = []
by_id = {way["id"]: way for way in WAYS}
for e in data["elements"]:
    if e["type"] == "relation" and ("building" in e.get("tags", {}) or "building:part" in e.get("tags", {})):
        open_ = []
        for m in e.get("members", []):
            if m["type"] == "way" and m["ref"] in by_id:
                if "building" in e["tags"]:
                    parts[m["ref"]] = True
                if m.get("role") != "inner": # courtyards are filled in
                    open_.append(list(by_id[m["ref"]]["nodes"]))
        while open_: # an outline may come in several pieces, in any order and direction
            ring = open_.pop()
            while ring[0] != ring[-1]:
                for piece in open_:
                    if piece[0] == ring[-1] or piece[-1] == ring[-1]:
                        ring += (piece if piece[0] == ring[-1] else piece[::-1])[1:]
                        open_.remove(piece)
                        break
                else:
                    break
            if ring[0] == ring[-1]:
                wholes.append({"id": e["id"], "nodes": ring, "tags": e["tags"]})
for way in wholes + [w for w in WAYS if w["id"] not in parts and w["nodes"][0] == w["nodes"][-1]]:
    t = way.get("tags", {})
    if "building:part" in t and "building" not in t and number(t.get("building:levels")) >= 10: # towers on top of a wider house
        t = dict(t, building=t["building:part"] if t["building:part"] != "yes" else "office")
    if "building" not in t or t["building"] == "no" or len(way["nodes"]) < 4 or t.get("location") == "underground":
        continue
    ring = [NODES[n] for n in way["nodes"]]
    if ring[0] == ring[-1]:
        ring = ring[:-1]
    size = abs(area(ring))
    middle = (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))
    if size < 30 or abs(middle[0]) > W / 2 - 20 or abs(middle[1]) > H / 2 - 20:
        continue
    floors = number(t.get("building:levels"))
    tall = number(t.get("height"))
    if not floors:
        floors = round(tall / 3.1) if tall else (1 if size < 160 else 2 if size < 420 else 4)
    floors = max(1, int(floors))
    away = min(road_distance(p, 330) for p in ring)
    if away > (130 if floors < 9 else 330) or away < -1.0:
        if away < -1.0:
            say("  on the road, left out: %s at %.0f, %.0f" % (t.get("name", t["building"]), *middle))
        continue
    style = style_of(t, floors, size)
    fix = next((f for f in recipe.get("buildings", []) if str(way["id"]).endswith(f["way"])), {})
    if fix.get("gone"):
        continue
    colour = t.get("building:colour", "").replace(":", ";").split(";")[0]
    pick = MIX.get(style, ["white"])
    paint = PAINT.get(colour) or PAINT[pick[way["id"] % len(pick)]]
    if area(ring) < 0:
        ring = ring[::-1]
    ring = simple(ring + ring[:1])[:-1]
    if len(ring) < 3:
        continue
    one = {"at": flat(ring), "floors": floors, "style": style, "paint": paint}
    if tall:
        one["tall"] = tall
    one.update({k: v for k, v in fix.items() if k not in ("way", "about")})
    buildings.append((middle, one))
buildings.sort(key=lambda b: (round(b[0][1] / 100), b[0][0]))
trees = [NODES[n] for n, t in TAGS.items() if t.get("natural") == "tree"]
for way in WAYS:
    if way.get("tags", {}).get("natural") == "tree_row":
        line = [NODES[n] for n in way["nodes"]]
        trees += [point_at(line, u) for u in range(0, int(length(line)), 7)]
trees = [p for p in trees if abs(p[0]) < W / 2 and abs(p[1]) < H / 2 and 1.6 < road_distance(p, 120) < 90]
woods = []
for way in WAYS:
    t = way.get("tags", {})
    if (t.get("natural") == "wood" or t.get("landuse") in ("cemetery", "forest") or t.get("leisure") == "park") and len(way["nodes"]) > 3:
        ring = [NODES[n] for n in way["nodes"][:-1]]
        if any(road_distance(p, 90) < 70 for p in ring):
            woods.append(simple(ring, 1.5))
fences = []
for way in WAYS:
    t = way.get("tags", {})
    if t.get("barrier") in ("fence", "wall", "retaining_wall"):
        run = []
        for p in simple([NODES[n] for n in way["nodes"]], 0.5) + [None]:
            if p and abs(p[0]) < W / 2 and abs(p[1]) < H / 2 and 1.8 < road_distance(p, 60) < 45:
                run.append(p)
            else:
                if len(run) > 1:
                    fences.append({"kind": "wall" if t["barrier"] != "fence" else t.get("fence_type", ""), "at": flat(run)})
                run = []
rails = []
for way in WAYS:
    if way.get("tags", {}).get("railway") == "rail" and way["tags"].get("tunnel") != "yes":
        for run in clip([way["nodes"]], [[-W / 2 + 4, -H / 2 + 4], [W / 2 - 4, -H / 2 + 4], [W / 2 - 4, H / 2 - 4], [-W / 2 + 4, H / 2 - 4]], True):
            rails.append(flat(simple([NODES[n] for n in run], 0.2)))
stops = [NODES[n] for n, t in TAGS.items() if t.get("highway") == "bus_stop" and road_distance(NODES[n], 40) < 9]
lights = [NODES[n] for n, t in TAGS.items() if t.get("highway") == "traffic_signals" and road_distance(NODES[n], 20) < 2]
say("buildings", len(buildings), collections.Counter(b["style"] for _, b in buildings), "trees", len(trees), "woods", len(woods), "fences", len(fences), "rails", len(rails), "stops", len(stops), "signals", len(lights))
open(out + "/buildings.json", "w").write(lines({"about": streets["about"], "buildings": [b for _, b in buildings], "trees": [flat([p]) for p in trees], "woods": [flat(w, 0) for w in woods],
    "fences": fences, "rails": rails, "stops": [flat([p]) for p in stops], "lights": [flat([p]) for p in lights]}))

# --- Picture --------------------------------------------------------------------------------

if len(sys.argv) > 4:
    s = float(sys.argv[5]) if len(sys.argv) > 5 else 0.7
    box = [float(v) for v in sys.argv[6].split(",")] if len(sys.argv) > 6 else [-W / 2, -H / 2, W / 2, H / 2]
    side = max(box[2] - box[0], box[3] - box[1]) * s
    q = lambda p: "%.1f,%.1f" % ((p[0] - box[0]) * s, (p[1] - box[1]) * s)
    o = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect width="100%%" height="100%%" fill="#fff"/>' % (side, side)]
    for way in WAYS:
        t = way.get("tags", {})
        if "building" in t:
            o.append('<polygon points="%s" fill="#eee"/>' % " ".join(q(NODES[n]) for n in way["nodes"]))
        elif "railway" in t:
            o.append('<polyline points="%s" fill="none" stroke="#ddd"/>' % " ".join(q(NODES[n]) for n in way["nodes"]))
    o.append('<polygon points="%s" fill="none" stroke="#f0f"/>' % " ".join(q(p) for p in AREA))
    for p in pieces:
        colour = "#999" if p.get("inner") else "#d62" if "one" in p["kind"] else "#28c"
        o.append('<polyline points="%s" fill="none" stroke="%s" stroke-opacity="0.35" stroke-width="%.1f"/>' % (" ".join(q(v) for v in p["line"]), colour, HALF[p["kind"]] * 2 * s))
        if not p.get("inner"):
            a, b = p["gaps"][0], p["long"] - p["gaps"][1]
            o.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="1.4"/>' % (" ".join(q(point_at(p["line"], a + (b - a) * k / 24)) for k in range(25)), colour))
            m = q(point_at(p["line"], p["long"] / 2)).split(",")
            o.append('<text x="%s" y="%s" font-size="9">%s %s</text>' % (*m, str(p["way"])[-5:], p["kind"].replace("one_way_", "→")))
    for j, at in enumerate(junctions):
        x, y = q(at).split(",")
        o.append('<circle cx="%s" cy="%s" r="4" fill="%s"/><text x="%s" y="%s" font-size="10" fill="#070">%d</text>' % (x, y, "#0a0" if j in best else "#f00", x, y, j))
    ring = recipe.get("ring", [])
    o.append('<polyline points="%s" fill="none" stroke="#000" stroke-dasharray="3 5"/>' % " ".join(q(p) for p in ring))
    o.append("</svg>")
    open(sys.argv[4], "w").write("\n".join(o))
