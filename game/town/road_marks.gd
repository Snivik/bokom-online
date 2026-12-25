class_name RoadMarks
extends RefCounted
## What is on the asphalt of a map: paint, seams of tar, patches and iron covers.
## Shapes and sizes of the paint are those of ГОСТ Р 51256-2018, where it goes follows
## ГОСТ Р 52289. All of it is worked out from the plan, so every map gets it.
##
## Nothing is drawn here. The ground shader looks up what lies near a spot and works out
## each line there (shaders/road.gdshaderinc), so paint stays sharp close up, fades softly
## far away, needs no meshes and can lie under snow.

## Kinds of things; the shader has the same numbers. Up to ZEBRA they are lines of paint.
enum {SOLID, BROKEN, BROKEN_LONG, APPROACH, ZEBRA, TAR = 10, PATCH, FRESH, SIGN = 20}
## Pictures of textures/road_signs.png, counted from SIGN.
enum {AHEAD, RIGHT, LEFT, AHEAD_RIGHT, AHEAD_LEFT, LEFT_RIGHT, BUS, FIFTY, SIXTY, FORTY, COVER = 14, GRATE}

const NUMBERS := 8 # to a thing: from x, z, to x, z (or middle and direction), half width, metres along (or half length), kind, luck
const CELL := 4.0 # metres; things are listed by these
const MOST := 31 # to a cell, more are left out
const LONGEST := {BROKEN: 4.0, BROKEN_LONG: 12.0, APPROACH: 4.0, ZEBRA: 1.0} # metres after which a line repeats
const ROW := 1024 # pixels in a row of the list, two to a thing

const THIN := 0.05 # half the width of a line, metres
const THICK := 0.075
const VERGE := 0.75 # from the snowbank to the line along the edge
const LONG_BEFORE := 20.0 # metres of solid line before one has to stop
const SOON_BEFORE := 36.0 # and of long dashes before that
const PLAIN := ["lane", "alley", "yard", "court"] # nobody paints lines here

## Where a stretch of road ends: at a junction, a crossing for pedestrians or the end of the map.
class End:
	var u := 0.0 # where its lines stop
	var halts := false # does whoever arrives have to be ready to stop?
	var signs := [] # arrows for each lane that arrives here
	var others := [] # roads that lie across or beside it here: [track, half, about, slanting]

## One stretch between two of those.
class Stretch:
	var road: TownPlan.Road
	var edge: TownPlan.Edge
	var line: Rail
	var ends: Array[End] = [End.new(), End.new()]
	var bus := [] # [from, to] metres with a bus lane

## The middle of a road, one point to a metre, to find places beside it quickly.
class Rail:
	var at := PackedVector2Array()
	var right := PackedVector2Array()
	var under := -1 # which lower plan it dips into
	var low := Vector2(-1, -1)
	var kind: RoadKind

	func _init(road: TownPlan.Road) -> void:
		kind = road.kind
		low = road.low
		for u in int(road.track.length) + 2:
			at.append(road.track.at(u))
			right.append(Track.right_of(road.track.heading(u)))

	func beside(u: float, d: float) -> Vector2:
		u = clampf(u, 0.0, at.size() - 1.001)
		var i := int(u)
		return at[i].lerp(at[i + 1], u - i) + right[i].lerp(right[i + 1], u - i) * d

	func forward(u: float) -> Vector2:
		var r := right[clampi(int(u + 0.5), 0, right.size() - 1)]
		return Vector2(r.y, -r.x)

	## Does a line this far to the right run on here? On the inside of a sharp bend it folds back on itself.
	func runs_on(u: float, d: float) -> bool:
		return absf(d) < 1.0 or (beside(u + 0.5, d) - beside(u - 0.5, d)).dot(forward(u)) > 0.3 * minf(1.0, minf(u, at.size() - 1.0 - u) + 0.5)

	## Radians it turns within a few metres.
	func bend(u: float) -> float:
		return absf(forward(u - 4.0).angle_to(forward(u + 4.0))) / 8.0


var plan: TownPlan
var sheets: Array[PackedFloat32Array] = [] # things on the map itself, then those of each lower plan
var _rails := {} # road -> Rail
var _second: PackedByteArray # the plan's picture, to ask how near the second road is


## For a plan that is not a lower one.
func _init(on: TownPlan) -> void:
	plan = on
	_second = plan.picture.get_data()
	for i in plan.lower.size() + 1:
		sheets.append(PackedFloat32Array())
	var stretches := _stretches()
	var done := []
	done.resize(stretches.size() + plan.roads.size() + 1)
	# Reading the plan is safe from many threads at once; each writes its own sheets.
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var out := _Sheets.new(self)
		if i < stretches.size():
			_paint(out, stretches[i])
		elif i < stretches.size() + plan.roads.size():
			_wear(out, plan.roads[i - stretches.size()], i)
		else:
			_wedges(out)
		done[i] = out.sheets, done.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	for one: Array in done:
		for i in sheets.size():
			sheets[i].append_array(one[i])


# --- What goes where ------------------------------------------------------------------

func _rail(road: TownPlan.Road) -> Rail:
	if not _rails.has(road):
		var rail := Rail.new(road)
		for i in plan.lower.size():
			var index := plan.roads.find(road)
			if plan.lower[i].words.low.any(func(row: Array) -> bool: return int(row[0]) == index):
				rail.under = i
		_rails[road] = rail
	return _rails[road]


## Does whoever comes to this junction find traffic lights there?
func _has_lights(at: Vector2) -> bool:
	return plan.map.data.get("lights", []).any(func(pair: Array) -> bool: return GameMap.spot(pair).distance_to(at) < 45.0)


func _stretches() -> Array[Stretch]:
	for road in plan.roads:
		_rail(road)
	var out: Array[Stretch] = []
	var walks := _walks()
	for e in plan.edges.size():
		var edge := plan.edges[e]
		if edge.road.kind.name in PLAIN or edge.length() < 6.0:
			continue
		var whole := Stretch.new()
		whole.road = edge.road
		whole.edge = edge
		whole.line = _rail(edge.road)
		for k in 2:
			_end(whole, e, k)
		# Crossings for pedestrians between junctions cut it further.
		var cuts: Array = walks.get(e, [])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for cut: Array in cuts:
			if cut[0] < whole.ends[0].u + 12.0 or cut[0] > whole.ends[1].u - 12.0:
				continue
			var before := Stretch.new()
			before.road = whole.road
			before.edge = edge
			before.line = whole.line
			before.ends[0] = whole.ends[0]
			before.ends[1].u = cut[0] - 2.0
			before.ends[1].halts = true
			before.ends[1].others = whole.ends[1].others
			out.append(before)
			whole.ends[0] = End.new()
			whole.ends[0].u = cut[0] + 2.0
			whole.ends[0].halts = true
			_zebra(whole.line, cut[0])
			if cut[1]:
				_stop_lines(before, 1)
				_stop_lines(whole, 0)
		out.append(whole)
	_find_bus_lanes(out)
	return out


## Crossings for pedestrians away from junctions: edge -> [metres along the road, has lights].
func _walks() -> Dictionary:
	var out := {}
	var put := func(p: Vector2, further: float, lights: bool) -> void:
		for e in plan.edges.size():
			var edge := plan.edges[e]
			if not edge.box.grow(12.0).has_point(p) or edge.road.kind.name in PLAIN:
				continue
			var spot := edge.road.track.locate(p, (edge.from + edge.to) * 0.5, edge.length() * 0.5)
			if absf(spot.y) > edge.road.half or edge.road.is_low(spot.x) or edge.road.track.at(spot.x).distance_to(p) > edge.road.half:
				continue
			var u := spot.x + further
			if u < edge.from + edge.gaps.x + 14.0 or u > edge.to - edge.gaps.y - 14.0 or out.get(e, []).any(func(one: Array) -> bool: return absf(one[0] - u) < 30.0):
				continue
			out.get_or_add(e, []).append([u, lights])
	for pair: Array in plan.map.data.get("lights", []):
		put.call(GameMap.spot(pair), 3.0, true)
	for pair: Array in plan.map.data.get("crossings", []):
		put.call(GameMap.spot(pair), 0.0, false)
	for street: Dictionary in plan.map.data.get("dress", []):
		var rows: Array = street.rows.filter(func(row: Dictionary) -> bool: return row.get("put", "") == "zebra_pair")
		if rows:
			var way := plan.route(street.way.map(GameMap.spot))
			for row: Dictionary in rows:
				for u: float in (row.at if row.at is Array else [row.at]):
					put.call(way.at(u), 0.0, false)
	return out


## What waits at one end of an edge: does the paint run on through the junction, is there a stop line, a zebra?
func _end(whole: Stretch, e: int, k: int) -> void:
	var edge := whole.edge
	var end := whole.ends[k]
	var into := 1.0 if k == 0 else -1.0 # which way along the road leads away from the junction
	var node := edge.from if k == 0 else edge.to
	var id := edge.a if k == 0 else edge.b
	end.u = node
	if id < 0:
		return
	var junction := plan.junctions[id]
	var gap := edge.gaps[k]
	var mate := _mate(id, e, k)
	var out_there := _leaving(edge, k)
	var crossed := 0.0 # half the width of the widest road that runs across
	for arm: Array in junction.arms:
		if arm[0] == e and arm[1] == k:
			continue
		var other := plan.edges[arm[0]]
		var turn := absf(out_there.angle_to(_leaving(other, arm[1])))
		var across := turn > 0.8 and turn < PI - 0.8
		if across and not other.road.kind.name in PLAIN:
			crossed = maxf(crossed, other.road.half)
		if other.road != edge.road and arm != mate:
			end.others.append([other.road.track, other.road.half, other.from if arm[1] == 0 else other.to, not across, other.road.half > edge.road.half or other.road.half == edge.road.half and arm[0] < e])
	var arrives: bool = not edge.lanes[1 - k].is_empty()
	var lights := _has_lights(junction.at) if plan.network else junction.arms.any(func(arm: Array) -> bool: return plan.edges[arm[0]].road.kind.town)
	if crossed > 0.0 and lights and edge.length() - edge.gaps.x - edge.gaps.y > 25.0 and edge.road.kind.town:
		# The zebra lies where both kerbs run straight again.
		var u := node + into * maxf(gap - 7.0, 3.0)
		for i in 20:
			if [-1.0, 1.0].all(func(side: float) -> bool: return plan.edge(whole.line.beside(u, side * (edge.road.half + 0.8))) > 0.1):
				break
			u += into * 0.7
		_zebra(whole.line, u + into * 2.0)
		end.u = u + into * 4.0
		end.halts = true
		if arrives:
			_stop_lines(whole, k)
	elif crossed > 0.0 and edge.road.half < crossed + 1.0:
		end.u = node + into * maxf(gap, 3.0) # a side road: its lines stop
		end.halts = true
	if arrives:
		end.signs = _arrows(e, 1 - k, mate, crossed > 0.0 and end.halts)


## The unit vector along an edge, away from the junction at that end of it.
func _leaving(edge: TownPlan.Edge, k: int) -> Vector2:
	var u := edge.from + minf(12.0, edge.length()) if k == 0 else edge.to - minf(12.0, edge.length())
	return (edge.road.track.at(edge.from if k == 0 else edge.to)).direction_to(edge.road.track.at(u))


## The arm of a junction in which a road goes on, if two agree that they are one road: [edge, end] or [].
func _mate(id: int, e: int, k: int) -> Array:
	var best := _straightest(id, e, k)
	if best and _straightest(id, best[0], best[1]) == [e, k]:
		return best
	return []


func _straightest(id: int, e: int, k: int) -> Array:
	var edge := plan.edges[e]
	var best := []
	var score := 0.75
	for arm: Array in plan.junctions[id].arms:
		if arm[0] == e and arm[1] == k:
			continue
		var other := plan.edges[arm[0]]
		if edge.road.kind.one_way and other.road.kind.one_way and arm[1] == k:
			continue # both lead in, or both out
		var fit := -_leaving(edge, k).dot(_leaving(other, arm[1])) + (0.12 if other.road.name == edge.road.name else 0.0) - 0.02 * absf(other.road.half - edge.road.half)
		if fit > score:
			score = fit
			best = [arm[0], arm[1]]
	return best


## The arrow for each lane that comes to a junction, from where it may go on.
func _arrows(e: int, way: int, mate: Array, crossing: bool) -> Array:
	var edge := plan.edges[e]
	var many: int = edge.lanes[way].size()
	if many < 2:
		return []
	var out := []
	var turns := false
	for lane in many:
		var from: Track = edge.lanes[way][lane]
		var going := from.heading(from.length)
		var straight := false
		var left := false
		var right := false
		for choice: Array in plan.onward(e, way, lane):
			var next := plan.edges[choice[0]]
			if next.lanes[choice[1]].is_empty():
				continue
			var turn := going.angle_to((next.lanes[choice[1]][choice[2]] as Track).heading(6.0))
			if mate and choice[0] == mate[0] or absf(turn) < (0.5 if crossing else 0.12):
				straight = true
			elif turn > 0.0:
				right = true
			else:
				left = true
		turns = turns or left or right
		out.append((AHEAD_RIGHT if right and not left else AHEAD_LEFT if left and not right else AHEAD) if straight else (LEFT_RIGHT if left and right else RIGHT if right else LEFT if left else -1))
	return out if turns else []


## Notes on which stretches the right lane is for buses: [x, z, x, z, ...] lines in the map's data.
func _find_bus_lanes(stretches: Array[Stretch]) -> void:
	for flat: Array in plan.map.data.get("bus_lanes", []):
		var line := GameMap.line(flat)
		for one in stretches:
			var kind := one.road.kind
			if not kind.one_way or kind.lanes.size() < 3 or not one.edge.box.grow(14.0).intersects(Rect2(line[0], Vector2.ZERO).expand(line[-1])):
				continue
			var from := INF
			var to := -INF
			var u := one.ends[0].u
			while u < one.ends[1].u:
				var p := one.line.beside(u, kind.lanes[-1])
				for i in line.size() - 1:
					var near := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
					if near.distance_to(p) < 9.0 and (line[i + 1] - line[i]).normalized().dot(one.line.forward(u)) > 0.9 and near != line[0] and near != line[-1]:
						from = minf(from, u)
						to = maxf(to, u)
				u += 4.0
			if to - from > 12.0:
				if one.bus and from - one.bus[-1][1] < 24.0:
					one.bus[-1][1] = maxf(to, one.bus[-1][1])
					one.bus[-1][0] = minf(from, one.bus[-1][0])
				else:
					one.bus.append([from, to])


# --- Paint --------------------------------------------------------------------------------

var _early := [] # zebras and stop lines, found while the stretches were being made


## 1.14.1: bars of 0.4 m with 0.6 m between them, 4 m long, from kerb to kerb.
func _zebra(line: Rail, u: float) -> void:
	_early.append([line, u, 0.0, 0.0, 2.0, ZEBRA])


## 1.12: a line of 0.4 m across the lanes that arrive, a metre before the zebra.
func _stop_lines(one: Stretch, k: int) -> void:
	var kind := one.road.kind
	var u := one.ends[k].u + (1.2 if k == 0 else -1.2)
	var wide := kind.half - 0.5
	if kind.one_way:
		if k == 1:
			_early.append([one.line, u, -wide, wide, 0.2, SOLID])
	else:
		_early.append([one.line, u, 0.2 if k == 1 else -wide, wide if k == 1 else -0.2, 0.2, SOLID])
	one.ends[k].u = u


func _paint(out: _Sheets, one: Stretch) -> void:
	var kind := one.road.kind
	var from := one.ends[0].u
	var to := one.ends[1].u
	if to - from < 2.0:
		return
	var wide := kind.half > 5.0
	var thick := THICK if wide else THIN
	if not kind.one_way:
		if kind.lanes.size() > 1: # 1.3
			for side: float in [-1.0, 1.0]:
				out.line(one, from, to, side * 0.15, THICK, SOLID)
		else:
			_centre_line(out, one, from, to)
	for way in 2:
		var lanes: Array = kind.ways[way]
		var side := 1.0 if way == 0 else -1.0
		for i in lanes.size() - 1:
			var d: float = side * (lanes[i] + lanes[i + 1]) * 0.5
			var at := from
			if i == lanes.size() - 2 and way == 0:
				for bus: Array in one.bus: # 1.1 along the bus lane, and «А» in it
					_lane_line(out, one, at, bus[0], d, thick, way)
					out.line(one, bus[0], bus[1], d, thick, SOLID)
					at = bus[1]
					var u: float = bus[0] + 8.0
					while u < bus[1] - 4.0:
						if one.ends[1].signs.is_empty() or [9.0, 34.0].all(func(back: float) -> bool: return absf(to - back - u) > 6.0):
							out.sign(one, u, side * lanes[-1], Vector2(0.85, 2.1), BUS, side)
						u += 75.0
			_lane_line(out, one, at, to, d, thick, way)
		var signs := one.ends[1 - way].signs
		if signs.size() == lanes.size():
			var last := one.ends[1 - way].u
			for back: float in [9.0, 34.0]:
				if to - from > back + 12.0:
					for i in lanes.size():
						if signs[i] >= 0:
							out.sign(one, last - side * back, side * lanes[i], Vector2(0.8, 2.6), signs[i], side)
	if wide or kind.one_way or kind.name == "forest": # 1.2
		for side: float in [-1.0, 1.0]:
			out.line(one, from, to, side * (kind.half - VERGE), thick, SOLID, true)


## 1.5 between lanes, 1.6 when a solid line is near, 1.1 in the last metres before one may have to stop.
func _lane_line(out: _Sheets, one: Stretch, from: float, to: float, d: float, thick: float, way: int) -> void:
	if to - from < 1.0:
		return
	var broken := BROKEN_LONG if one.road.kind.half > 5.0 else BROKEN
	if not one.ends[1 - way].halts:
		out.line(one, from, to, d, thick, broken)
	elif way == 0:
		var solid := maxf(from, one.ends[1].u - LONG_BEFORE)
		var soon := maxf(from, solid - SOON_BEFORE)
		out.line(one, from, minf(soon, to), d, thick, broken)
		out.line(one, soon, minf(solid, to), d, thick, APPROACH)
		out.line(one, solid, to, d, thick, SOLID)
	else:
		var solid := minf(to, one.ends[0].u + LONG_BEFORE)
		var soon := minf(to, solid + SOON_BEFORE)
		out.line(one, maxf(soon, from), to, d, thick, broken)
		out.line(one, maxf(solid, from), soon, d, thick, APPROACH)
		out.line(one, from, solid, d, thick, SOLID)


## Down the middle of a two-lane road: broken, but solid before junctions, in sharp bends and under bridges.
func _centre_line(out: _Sheets, one: Stretch, from: float, to: float) -> void:
	var ways := [] # one to a metre: 0 broken, 1 long dashes, 2 solid
	var many := int(to - from) + 1
	var strict := PackedByteArray()
	strict.resize(many)
	for i in many:
		var u := from + i
		if one.line.bend(u) > 0.022 or one.road.is_low(u) or one.ends[0].halts and i < 15 or one.ends[1].halts and i > many - 15:
			strict[i] = 2
	var near := 99
	for order: Array in [range(many), range(many - 1, -1, -1)]:
		near = 99
		for i: int in order:
			near = 0 if strict[i] == 2 else near + 1
			if strict[i] == 0 and near < 24:
				strict[i] = 1
	for i in many:
		ways.append(strict[i])
	var start := 0
	for i in range(1, many + 1):
		if i == many or ways[i] != ways[start]:
			out.line(one, from + start, minf(from + i, to), 0.0, THIN, [BROKEN, APPROACH, SOLID][ways[start]])
			start = i


## 1.16: the bare wedge where two roads part or meet is hatched, 0.4 m stripes with 1.2 m between them.
func _wedges(out: _Sheets) -> void:
	for early: Array in _early:
		out.across(early)
	for id in plan.junctions.size():
		var arms: Array = plan.junctions[id].arms
		for one: Array in arms:
			for two: Array in arms:
				var a := plan.edges[one[0]]
				var b := plan.edges[two[0]]
				if one == two or a.road.kind.name in PLAIN or b.road.kind.name in PLAIN or not a.road.kind.one_way or not b.road.kind.one_way or one[1] != two[1]:
					continue
				var turn := _leaving(a, one[1]).angle_to(_leaving(b, two[1]))
				if turn > 0.0 and turn < 0.8: # b leaves to the right of a
					_wedge(out, a, one[1], b, two[1])


func _wedge(out: _Sheets, a: TownPlan.Edge, ka: int, b: TownPlan.Edge, kb: int) -> void:
	var left := _rail(a.road)
	var right := _rail(b.road)
	var sa := 1.0 if ka == 0 else -1.0
	var sb := 1.0 if kb == 0 else -1.0
	var ua := a.from if ka == 0 else a.to
	var ub := b.from if kb == 0 else b.to
	var rows := [] # [left line, right line], half a metre apart
	var s := 0.0
	while s < minf(300.0, minf(a.length(), b.length())):
		var p := left.beside(ua + sa * s, sa * (a.road.half - VERGE))
		var over := left.right[clampi(int(ua + sa * s), 0, left.right.size() - 1)] * sa
		# Straight across from there, where is the left line of the other one?
		var spot := b.road.track.locate(p, ub + sb * s, 30.0)
		var q := right.beside(spot.x, -sb * (b.road.half - VERGE))
		var room := (q - p).dot(over)
		s += 0.5
		if room < 0.25 or spot.x < 1.0 or spot.x > b.road.track.length - 1.0:
			if rows:
				break
			continue
		if room > 9.0 or plan.edge((p + q) * 0.5) > -0.35 or a.road.is_low(ua + sa * s):
			break
		rows.append([p, p + over * room])
	if rows.size() < 10:
		return
	# Broken in the middle, pointing at whoever comes: against the traffic where roads part and where they meet.
	var lean := 1.0 if ka == 0 else -1.0
	var k := 2
	while k < rows.size():
		var middle: Vector2 = (rows[k][0] + rows[k][1]) * 0.5
		for side in 2:
			var tip := middle
			for reach in range(1, 24): # half a metre of road at a time, at 45 degrees
				var row: int = k + int(lean * reach)
				if row < 0 or row >= rows.size():
					break
				var half: float = rows[row][0].distance_to(rows[row][1]) * 0.5
				var centre: Vector2 = (rows[row][0] + rows[row][1]) * 0.5
				tip = centre.move_toward(rows[row][side], reach * 0.5)
				if reach * 0.5 >= half:
					break
			if tip.distance_to(middle) > 0.3:
				out.put(0, [middle.x, middle.y, tip.x, tip.y, 0.2, 0.0, SOLID, 0.5])
		k += 5 # 2.3 m along the road, which is 1.6 m across the stripes


# --- Wear -----------------------------------------------------------------------------------

## Joints between the lanes, sealed cracks, patches, covers and drains.
func _wear(out: _Sheets, road: TownPlan.Road, number: int) -> void:
	var kind := road.kind
	if road.paving or kind.name in ["lane", "alley"] or road.track.length < 12.0:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 51256 + number
	var one := Stretch.new()
	one.road = road
	one.line = _rail(road)
	var long := road.track.length
	for way in 2:
		var lanes: Array = kind.ways[way]
		var side := 1.0 if way == 0 else -1.0
		for i in range(-1 if way == 0 and not kind.one_way else 0, lanes.size() - 1):
			var d: float = 0.0 if i < 0 else side * (lanes[i] + lanes[i + 1]) * 0.5
			var u := dice.randf_range(0.0, 60.0)
			while u < long:
				var to := minf(u + dice.randf_range(30.0, 150.0), long)
				out.line(one, u, to, d + 0.24, dice.randf_range(0.02, 0.04), TAR)
				u = to + dice.randf_range(15.0, 110.0)
	var u := dice.randf_range(4.0, 20.0)
	while u < long - 3.0: # frost cracks the road across, every so many metres
		var d := -kind.half + 0.3
		var to := kind.half - 0.3
		if dice.randf() < 0.55:
			d = dice.randf_range(d, 0.0)
			to = dice.randf_range(0.0, to)
		var at := u
		var before := one.line.beside(at, d)
		while d < to - 0.5:
			d = minf(d + dice.randf_range(0.9, 2.2), to)
			at += dice.randf_range(-0.4, 0.4)
			var p := one.line.beside(at, d)
			out.thing(one, at, d, [before.x, before.y, p.x, p.y, dice.randf_range(0.018, 0.04), at, TAR, dice.randf()])
			before = p
		u += dice.randf_range(9.0, 44.0)
	u = dice.randf_range(5.0, 40.0)
	while u < long - 6.0:
		var lane := _some_lane(kind, dice)
		var half := Vector2(dice.randf_range(0.5, 1.7), dice.randf_range(0.7, 4.5))
		out.sign(one, u, lane + dice.randf_range(-0.6, 0.6), half, (FRESH if dice.randf() < 0.4 else PATCH) - SIGN, 1.0, dice.randf())
		u += dice.randf_range(16.0, 70.0)
	u = dice.randf_range(5.0, 40.0)
	while u < long - 3.0:
		out.sign(one, u, _some_lane(kind, dice) + dice.randf_range(-0.9, 0.9), Vector2(0.37, 0.37), COVER, 1.0, dice.randf())
		if dice.randf() < 0.5:
			out.sign(one, u + 7.0, kind.half - 0.55, Vector2(0.24, 0.42), GRATE, 1.0, dice.randf())
		u += dice.randf_range(26.0, 75.0)


static func _some_lane(kind: RoadKind, dice: RandomNumberGenerator) -> float:
	var way := dice.randi() % (1 if kind.one_way else 2)
	return kind.ways[way][dice.randi() % kind.ways[way].size()] * (1.0 if way == 0 else -1.0)


# --- Putting things down ----------------------------------------------------------------------

## What one thread has found.
class _Sheets:
	var marks: RoadMarks
	var plan: TownPlan
	var sheets: Array[PackedFloat32Array] = []

	func _init(on: RoadMarks) -> void:
		marks = on
		plan = on.plan
		for i in plan.lower.size() + 1:
			sheets.append(PackedFloat32Array())

	func put(sheet: int, numbers: Array) -> void:
		sheets[sheet].append_array(numbers)

	## On which sheets does a place show? 1 for the map, 2 for the plan below it, 3 where both draw it.
	func levels(line: Rail, u: float) -> int:
		if line.under < 0 or u < line.low.x - 60.0 or u > line.low.y + 60.0:
			return 1
		var p := line.beside(u, 0.0)
		var out := 0 if u > line.low.x and u < line.low.y or plan.dives(p, line.forward(u)) else 1
		var away := (p - plan.lower[line.under].centre).abs() * 2.0
		return out | (2 if away.x < plan.lower[line.under].size.x - 8.0 and away.y < plan.lower[line.under].size.y - 8.0 else 0)

	## Metres to the edge of the road that shows there.
	func edge(line: Rail, p: Vector2, levels_here: int) -> float:
		return plan.edge(p, 0 if levels_here & 1 else line.under + 1)

	## Put one thing on every sheet it belongs to, if it is on the road.
	func thing(one: Stretch, u: float, d: float, numbers: Array, clear := 0.1) -> void:
		var here := levels(one.line, u)
		if edge(one.line, one.line.beside(u, d), here) > -clear:
			return
		if here & 1:
			put(0, numbers)
		if here & 2:
			put(one.line.under + 1, numbers)

	## A sign in a lane, a patch or a cover: `side` -1 faces those who drive against the road.
	func sign(one: Stretch, u: float, d: float, half: Vector2, which: int, side: float, luck := 0.5) -> void:
		var p := one.line.beside(u, d)
		var f := one.line.forward(u) * side
		if which < COVER and which >= 0 and not one.ends[0].others.is_empty() and _inside(p, one.ends[0].others, false) + _inside(p, one.ends[1].others, false) > 0:
			return
		thing(one, u, d, [p.x, p.y, f.x, f.y, half.x, half.y, SIGN + which, luck], half.x * 0.6)

	## Zebras and stop lines: [rail, metres along, from, to (from kerb to kerb if both are 0), half, kind].
	func across(early: Array) -> void:
		var line: Rail = early[0]
		var u: float = early[1]
		var here := levels(line, u)
		var from: float = early[2]
		var to: float = early[3]
		if from == 0.0 and to == 0.0:
			from = -line.kind.half
			to = line.kind.half
		while from < to and edge(line, line.beside(u, from), here) > -0.2:
			from += 0.1
		while from < to and edge(line, line.beside(u, to), here) > -0.2:
			to -= 0.1
		if to - from < 1.0:
			return
		var a := line.beside(u, from)
		var b := line.beside(u, to)
		var numbers := [a.x, a.y, b.x, b.y, early[4], 0.0, early[5], 0.5]
		if here & 1:
			put(0, numbers)
		if here & 2:
			put(line.under + 1, numbers)

	## A line along a road, `d` metres to the right of its middle, as straight pieces. It is left out in
	## the snow and on roads that count for more there. `rim`: the line along the edge, which gives way
	## to every other road, and where a lane splits off becomes the broad broken one (1.8).
	func line(one: Stretch, from: float, to: float, d: float, half: float, kind: int, rim := false) -> void:
		var rail := one.line
		var run := PackedVector2Array()
		var start := from
		var state := 0
		var u := from
		while true:
			var p := rail.beside(u, d)
			var here := levels(rail, u)
			var now := here
			if edge(rail, p, here) > -0.12 or not rail.runs_on(u, d):
				now = 0
			elif kind < TAR and here & 1 and marks._others_near(p):
				var found := _inside(p, one.ends[0].others, rim)
				if found == 0:
					found = _inside(p, one.ends[1].others, rim)
				if found == 1:
					now = 0
				elif found == 2:
					now = here | 4
			if now != state or u >= to:
				if state:
					run.append(p)
					_flush(rail, run, start, half, kind, state)
				run = PackedVector2Array()
				start = u
				state = now
			if u >= to:
				break
			run.append(p)
			u = minf(u + 1.0, to)

	## Does a spot lie on one of these roads? 0 no, 1 yes, 2 on a lesser one that splits off here.
	func _inside(p: Vector2, others: Array, rim: bool) -> int:
		for other: Array in others:
			var track: Track = other[0]
			var spot := track.locate(p, other[2], 90.0)
			if spot.x < 0.05 or spot.x > track.length - 0.05 or absf(spot.y) > other[1] - VERGE - 0.05:
				continue
			if rim:
				return 1 if not other[3] or other[4] else 2
			if other[4]:
				return 1
		return 0

	func _flush(rail: Rail, run: PackedVector2Array, start: float, half: float, kind: int, state: int) -> void:
		if state & 4:
			half = 0.2
			kind = BROKEN
		var from := 0
		var off := 0.0004 if kind < TAR else 0.0025 # metres, squared
		for i in range(1, run.size()):
			var ends := i == run.size() - 1 or i - from >= 60
			if not ends:
				for k in range(from + 1, i + 1):
					if Geometry2D.get_closest_point_to_segment(run[k], run[from], run[i + 1]).distance_squared_to(run[k]) > off:
						ends = true
						break
			if ends:
				var numbers := [run[from].x, run[from].y, run[i].x, run[i].y, half, start + from, kind, fposmod((start + from) * 0.137 + half * 7.0, 1.0)]
				if state & 1:
					put(0, numbers)
				if state & 2:
					put(rail.under + 1, numbers)
				from = i


## Is a second road close to this spot? Quick, from the plan's picture.
func _others_near(p: Vector2) -> bool:
	var x := clampi(int(p.x - plan.centre.x + plan.size.x * 0.5), 0, plan.size.x - 1)
	var y := clampi(int(p.y - plan.centre.y + plan.size.y * 0.5), 0, plan.size.y - 1)
	return _second.decode_half((y * plan.size.x + x) * 8 + 4) < 1.5


# --- For the shader ------------------------------------------------------------------------------

## Two pictures. For each cell of a plan where its list starts, times 32, plus how many things it has.
## And the lists: a thing is a strip as seen from the middle of the cell, so that half precision will
## do. Its direction, how far to the side it runs, half its width | from, to along it, kind, and at how
## many metres of its dashes the middle of the cell lies (its luck, if it is no line).
func pictures(sheet: int) -> Array[Image]:
	var on := plan if sheet == 0 else plan.lower[sheet - 1]
	var things := sheets[sheet]
	var wide := ceili(on.size.x / CELL)
	var tall := ceili(on.size.y / CELL)
	var corner := on.centre - Vector2(on.size) * 0.5
	var parts := []
	parts.resize(maxi(things.size() / NUMBERS / 1500, 1))
	var each := ceili(things.size() / NUMBERS / float(parts.size())) * NUMBERS
	var work := WorkerThreadPool.add_group_task(func(k: int) -> void:
		parts[k] = _in_cells(things, k * each, mini((k + 1) * each, things.size()), corner, wide, tall), parts.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	var lists: Dictionary = parts[0]
	for k in range(1, parts.size()):
		for cell: int in parts[k]:
			if lists.has(cell):
				lists[cell].append_array(parts[k][cell])
			else:
				lists[cell] = parts[k][cell]
	var cells := PackedFloat32Array()
	cells.resize(wide * tall)
	var all := PackedFloat32Array()
	for cell: int in lists:
		var list: Array = lists[cell]
		if list.size() > MOST: # rather a crack less than a line
			list.sort()
			list.resize(MOST)
		cells[cell] = all.size() / NUMBERS * 32.0 + list.size()
		for one: Array in list:
			all.append_array(one[2])
	var rows := maxi(ceili(all.size() / 4.0 / ROW), 1)
	all.resize(rows * ROW * 4)
	var out: Array[Image] = [Image.create_from_data(wide, tall, false, Image.FORMAT_RF, cells.to_byte_array()), Image.create_from_data(ROW, rows, false, Image.FORMAT_RGBAF, all.to_byte_array())]
	out[1].convert(Image.FORMAT_RGBAH)
	return out


## Cell -> [is it tar, its number, its eight numbers there] for some of the things.
static func _in_cells(things: PackedFloat32Array, first: int, last: int, corner: Vector2, wide: int, tall: int) -> Dictionary:
	var lists := {}
	for i in range(first, last, NUMBERS):
		var kind := int(things[i + 6])
		var a := Vector2(things[i], things[i + 1])
		var b := Vector2(things[i + 2], things[i + 3])
		var half := things[i + 4]
		var is_line := kind <= TAR
		if not is_line:
			var long := b * things[i + 5]
			b = a + long
			a -= long
		var t := (b - a).normalized()
		var long := a.distance_to(b)
		var whole: float = LONGEST.get(kind, 1.0)
		var near := half + 0.35 # so that its soft rim is not cut off
		var reach := near + CELL * 0.5 * (absf(t.x) + absf(t.y))
		var box := Rect2(a - corner, Vector2.ZERO).expand(b - corner).grow(near)
		for y in range(maxi(int(box.position.y / CELL), 0), mini(int(box.end.y / CELL), tall - 1) + 1):
			for x in range(maxi(int(box.position.x / CELL), 0), mini(int(box.end.x / CELL), wide - 1) + 1):
				var from := a - corner - Vector2(x + 0.5, y + 0.5) * CELL
				var aside := from.x * t.y - from.y * t.x
				var along := -from.dot(t) # of the middle of the cell, from the start
				if absf(aside) > reach or along < -reach or along > long + reach:
					continue
				var extra := fposmod(things[i + 5] + along, whole) if is_line else things[i + 7]
				lists.get_or_add(y * wide + x, []).append([kind == TAR, i, PackedFloat32Array([t.x, t.y, aside, half, maxf(-along, -200.0), minf(long - along, 200.0), kind, extra])])
	return lists
