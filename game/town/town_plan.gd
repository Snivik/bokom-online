class_name TownPlan
extends RefCounted
## The town as numbers: roads, squares, junctions, lanes and puddles. It has no
## scene, so tests, traffic, rivals and later a game server can all use it.
##
## Everything drivable is baked into one map of the distance to the road edge:
## below 0 is road, above 0 is snowbank. Physics and the ground shader share it.

enum {AVENUE, STREET, LANE, FOREST, ALLEY}
## Half width up to the snowbank, by kind of road. The ground shader has the same numbers.
const HALF := [8.6, 4.85, 3.4, 4.4, 3.7]
const LANES := [[2.1, 5.8], [2.05], [1.5], [1.95], [1.7]]
const GRIP := [0.82, 0.80, 0.77, 0.77, 0.76]
const SIDE := 2048 # metres, and pixels: one per metre
const FAR := 30.0 # the map does not look further than this from a road
const CORNER := 9.0 # how generously junction corners are rounded
const PUDDLE_CELL := 16.0

## Name, kind, points it runs through (x, z), closed. Roads that are run into come first.
const ROADS := [
	["Объездная дорога", FOREST, [-860, 60, -905, -150, -850, -380, -700, -560, -480, -690, -250, -760, 0, -730, 230, -800, 480, -760, 570, -812, 655, -745, 645, -655, 735, -605, 818, -550, 760, -450, 845, -385, 832, -295, 922, -232, 855, -150, 860, -60, 932, 12, 880, 95, 932, 178, 845, 232, 800, 330, 880, 405, 828, 490, 888, 572, 800, 640, 715, 590, 680, 690, 585, 680, 560, 765, 480, 740, 260, 830, 20, 770, -230, 840, -470, 770, -640, 830, -820, 690, -770, 480, -900, 300], true],
	["проспект Космонавтов", AVENUE, [-860, 60, -600, 20, -300, -30, 0, -10, 300, 30, 600, 10, 860, -60], false],
	["улица Гагарина", STREET, [-480, -690, -450, -500, -420, -280, -400, -15, -430, 250, -420, 480, -470, 770], false],
	["улица Победы", STREET, [0, -730, 10, -500, -20, -260, 0, -10, 30, 230, 0, 480, 20, 770], false],
	["Школьная улица", STREET, [480, -760, 440, -520, 410, -260, 400, 25, 430, 260, 400, 500, 480, 740], false],
	["Северная улица", STREET, [-450, -500, -220, -530, 10, -500, 220, -470, 440, -520, 600, -500, 760, -450], false],
	["Молодёжная улица", STREET, [-850, -380, -640, -300, -420, -280, -220, -250, -20, -260, 200, -285, 410, -260], false],
	["Южная улица", STREET, [-430, 250, -200, 270, 30, 230, 230, 250, 430, 260, 620, 300, 800, 330], false],
	["Заводская улица", STREET, [-420, 480, -200, 500, 0, 480, 200, 470, 400, 500], false],
	["Берёзовая улица", LANE, [-425, 350, -560, 360, -690, 400, -775, 470], false],
	["Садовая улица", LANE, [-560, 360, -575, 480, -540, 620, -565, 800], false],
	["Вишнёвая улица", LANE, [-690, 400, -675, 510, -570, 545], false],
	["Ягодная улица", LANE, [-440, 640, -540, 620, -680, 640, -795, 610], false],
	["Гаражный проезд", ALLEY, [150, 240, 160, 320, 155, 400, 160, 470], false],
	["1-й ряд", ALLEY, [160, 315, 250, 312, 340, 318], false],
	["2-й ряд", ALLEY, [157, 365, 250, 362, 340, 368, 418, 362], false],
	["3-й ряд", ALLEY, [155, 415, 250, 412, 340, 418], false],
	["Дальний ряд", ALLEY, [340, 318, 343, 368, 340, 418], false],
	["въезд", LANE, [-200, -30, -205, 40, -200, 100], false],
	["въезд", LANE, [-150, 160, -145, 220, -150, 268], false],
	["въезд", LANE, [215, 470, 220, 530, 220, 590], false],
	["въезд", LANE, [260, 620, 350, 615, 435, 610], false],
]
## Open ground: middle, half size, corner radius.
const LOTS := [
	[Vector2(-200, 128), Vector2(88, 50), 8.0], # the supermarket car park
	[Vector2(68, -58), Vector2(56, 40), 8.0], # the square with the New Year tree
	[Vector2(220, 612), Vector2(62, 36), 6.0], # the boiler house yard
]
## Round snowy islands left standing in open ground.
const ISLANDS := [
	[Vector2(78, -66), 9.5], [Vector2(-250, 128), 1.7], [Vector2(-200, 128), 1.7], [Vector2(-150, 128), 1.7], [Vector2(200, 612), 1.6]]


class Road:
	var name: String
	var kind: int
	var half: float
	var track: Track
	var stops := [] # [metres along, junction], sorted
	var trim := Vector2.ZERO # metres left out at either end, where it runs into another road


class Junction:
	var at: Vector2
	var gap := 0.0 # lanes stop this far from the middle
	var arms := [] # [edge, 0 if it starts here or 1 if it ends here]


class Edge:
	var road: Road
	var from: float
	var to: float
	var a: int # junctions, or -1 at a dead end
	var b: int
	var lanes := [[], []] # for each way: the lanes as tracks, from the middle outwards

	func length() -> float:
		return to - from


var roads: Array[Road] = []
var junctions: Array[Junction] = []
var edges: Array[Edge] = []
var puddles: Array[Dictionary] = [] # at, along (unit vector), long, wide (half sizes), deep (0 to 1), hole
var picture: Image # distance to: any edge, nearest road, second road; and what kinds those are

var _field: PackedFloat32Array
var _kinds: PackedByteArray
var _puddle_in := {} # cell -> puddle
var _segments := [] # [a, b, road index, half]
var _near := {} # 64 m cell -> segment indices
var _turns := {} # joined lanes, made when first needed


static var shared: TownPlan


## The town, built once.
static func get_plan() -> TownPlan:
	if not shared:
		shared = TownPlan.new()
	return shared


func _init() -> void:
	_lay_roads()
	_find_junctions()
	_make_edges()
	_bake()
	_place_puddles()


func _lay_roads() -> void:
	for row: Array in ROADS:
		var road := Road.new()
		road.name = row[0]
		road.kind = row[1]
		road.half = HALF[road.kind]
		var knots := PackedVector2Array()
		for i in range(0, row[2].size(), 2):
			knots.append(Vector2(row[2][i], row[2][i + 1]))
		if not row[3]:
			# An end close to another road runs right up to its middle.
			for end: int in [0, knots.size() - 1]:
				for other in roads:
					var spot := other.track.locate(knots[end])
					if other.track.at(spot.x).distance_to(knots[end]) < 32.0:
						knots[end] = other.track.at(spot.x)
						road.trim[0 if end == 0 else 1] = other.half + 1.0
						break
		road.track = Track.through(knots, row[3])
		roads.append(road)


func _find_junctions() -> void:
	var cells := {}
	for r in roads.size():
		var track := roads[r].track
		for i in track.points.size() - 1:
			var a := track.points[i]
			var b := track.points[i + 1]
			for cell: Vector2i in [Vector2i((a / 16.0).floor()), Vector2i((b / 16.0).floor())]:
				for other: Array in cells.get(cell, []):
					if other[0] == r:
						continue
					var theirs := roads[other[0]].track
					var hit: Variant = Geometry2D.segment_intersects_segment(a, b, theirs.points[other[1]], theirs.points[other[1] + 1])
					if hit != null:
						_join(hit, r, other[0])
				cells.get_or_add(cell, []).append([r, i])
		if not track.closed:
			for end in 2:
				var tip := track.at(0.0 if end == 0 else track.length)
				for other in r:
					var spot := roads[other].track.locate(tip)
					if roads[other].track.at(spot.x).distance_to(tip) < 1.0:
						_join(tip, r, other)
	for road in roads:
		road.stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _join(at: Vector2, one: int, other: int) -> void:
	var id := -1
	for i in junctions.size():
		if junctions[i].at.distance_to(at) < 14.0:
			id = i
	if id < 0:
		id = junctions.size()
		junctions.append(Junction.new())
		junctions[id].at = at
	for r: int in [one, other]:
		if not roads[r].stops.any(func(stop: Array) -> bool: return stop[1] == id):
			roads[r].stops.append([roads[r].track.locate(junctions[id].at).x, id])
		junctions[id].gap = maxf(junctions[id].gap, roads[r].half + 6.0)


func _make_edges() -> void:
	for road in roads:
		var marks := road.stops.duplicate()
		if road.track.closed:
			marks.append([marks[0][0] + road.track.length, marks[0][1]])
		else:
			if marks.is_empty() or marks[0][0] > 20.0:
				marks.push_front([0.0, -1])
			if marks[-1][0] < road.track.length - 20.0:
				marks.append([road.track.length, -1])
		for i in marks.size() - 1:
			var edge := Edge.new()
			edge.road = road
			edge.from = marks[i][0]
			edge.to = marks[i + 1][0]
			edge.a = marks[i][1]
			edge.b = marks[i + 1][1]
			var id := edges.size()
			edges.append(edge)
			if edge.a >= 0:
				junctions[edge.a].arms.append([id, 0])
			if edge.b >= 0:
				junctions[edge.b].arms.append([id, 1])
	for edge in edges:
		var from := edge.from + (junctions[edge.a].gap if edge.a >= 0 else 3.0)
		var to := edge.to - (junctions[edge.b].gap if edge.b >= 0 else 3.0)
		if to - from < 4.0:
			continue
		var middle := edge.road.track.cut(from, to)
		for d: float in LANES[edge.road.kind]:
			edge.lanes[0].append(middle.shifted(d))
			edge.lanes[1].append(middle.shifted(d, true))


# --- The map of road edges -------------------------------------------------

func _bake() -> void:
	for r in roads.size():
		var track := roads[r].track
		var line := PackedVector2Array()
		var u := roads[r].trim.x
		var last := track.length - roads[r].trim.y
		while u < last - 0.5:
			line.append(track.at(u))
			u += 2.0
		line.append(track.at(last) if not track.closed else track.points[0])
		# Straight stretches need few pieces.
		var from := 0
		for i in range(1, line.size()):
			var far := i == line.size() - 1
			if not far:
				for k in range(from + 1, i + 1):
					if Geometry2D.get_closest_point_to_segment(line[k], line[from], line[i + 1]).distance_to(line[k]) > 0.04:
						far = true
						break
			if far:
				_segments.append([line[from], line[i], r, roads[r].half])
				from = i
	for i in _segments.size():
		var box := Rect2(_segments[i][0], Vector2.ZERO).expand(_segments[i][1]).grow(FAR + 30.0)
		for y in range(floori(box.position.y / 64.0), floori(box.end.y / 64.0) + 1):
			for x in range(floori(box.position.x / 64.0), floori(box.end.x / 64.0) + 1):
				_near.get_or_add(Vector2i(x, y), []).append(i)
	const BAND := 32
	var bands := []
	bands.resize(SIDE / BAND)
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: bands[i] = _bake_band(i * BAND, BAND), bands.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	var all := PackedByteArray()
	for band: Array in bands:
		_field.append_array(band[0])
		_kinds.append_array(band[1])
		all.append_array(band[2])
	picture = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBAH, all)


func _bake_band(top: int, rows: int) -> Array:
	const TILE := 16
	var edge_of := PackedFloat32Array()
	var kind_of := PackedByteArray()
	var full := PackedFloat32Array()
	edge_of.resize(rows * SIDE)
	edge_of.fill(FAR)
	kind_of.resize(rows * SIDE)
	full.resize(rows * SIDE * 4)
	full.fill(FAR)
	for i in rows * SIDE:
		full[i * 4 + 3] = 0.0
	for ty in range(0, rows, TILE):
		for tx in range(0, SIDE, TILE):
			var middle := Vector2(tx + TILE * 0.5, top + ty + TILE * 0.5) - Vector2.ONE * SIDE * 0.5
			# Which pieces of road can be nearest to anything in this tile?
			var closest := {}
			var reach := {}
			for i: int in _near.get(Vector2i((middle / 64.0).floor()), []):
				var piece: Array = _segments[i]
				var away := Geometry2D.get_closest_point_to_segment(middle, piece[0], piece[1]).distance_to(middle)
				reach[i] = away
				closest[piece[2]] = minf(closest.get(piece[2], INF), away)
			var groups := {}
			for i: int in reach:
				var piece: Array = _segments[i]
				if reach[i] < closest[piece[2]] + 23.0 and reach[i] - piece[3] < FAR + 12.0:
					groups.get_or_add(piece[2], []).append(i)
			var lots := LOTS.filter(func(lot: Array) -> bool: return Rect2(lot[0] - lot[1], lot[1] * 2.0).grow(FAR + 12.0).has_point(middle))
			if groups.is_empty() and lots.is_empty():
				continue
			var a := PackedVector2Array()
			var ab := PackedVector2Array()
			var inverse := PackedFloat32Array()
			var ends := PackedInt32Array()
			var halves := PackedFloat32Array()
			var kinds := PackedInt32Array()
			for r: int in groups:
				for i: int in groups[r]:
					var from: Vector2 = _segments[i][0]
					var along: Vector2 = _segments[i][1] - from
					a.append(from)
					ab.append(along)
					inverse.append(1.0 / maxf(along.length_squared(), 1e-6))
				ends.append(a.size())
				halves.append(roads[r].half)
				kinds.append(roads[r].kind)
			for y in range(ty, ty + TILE):
				for x in range(tx, tx + TILE):
					var p := Vector2(x + 0.5 - SIDE * 0.5, top + y + 0.5 - SIDE * 0.5)
					var e1 := FAR
					var e2 := FAR
					var k1 := 0
					var k2 := 0
					var i := 0
					for g in ends.size():
						var best := 1e9
						while i < ends[g]:
							var from := p - a[i]
							best = minf(best, (from - ab[i] * clampf(from.dot(ab[i]) * inverse[i], 0.0, 1.0)).length_squared())
							i += 1
						var e := sqrt(best) - halves[g]
						if e < e1:
							e2 = e1
							k2 = k1
							e1 = e
							k1 = kinds[g]
						elif e < e2:
							e2 = e
							k2 = kinds[g]
					var edge := _blend(e1, e2, CORNER)
					for lot: Array in lots:
						var q: Vector2 = (p - lot[0]).abs() - lot[1] + Vector2.ONE * lot[2]
						edge = _blend(edge, q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - lot[2], CORNER)
					if edge < 0.0:
						for island: Array in ISLANDS:
							edge = maxf(edge, island[1] - p.distance_to(island[0]))
					var at := y * SIDE + x
					edge_of[at] = minf(edge, FAR)
					kind_of[at] = k1
					full[at * 4] = minf(edge, FAR)
					full[at * 4 + 1] = e1
					full[at * 4 + 2] = e2
					full[at * 4 + 3] = k1 + 8 * k2
	var bytes := Image.create_from_data(SIDE, rows, false, Image.FORMAT_RGBAF, full.to_byte_array())
	bytes.convert(Image.FORMAT_RGBAH)
	return [edge_of, kind_of, bytes.get_data()]


## The smaller of two distances, with the corner between them rounded off.
static func _blend(a: float, b: float, soft: float) -> float:
	var h := maxf(soft - absf(a - b), 0.0) / soft
	return minf(a, b) - h * h * soft * 0.25


## Metres to the edge of the road: below 0 on it, above 0 in the snow.
func edge(p: Vector2) -> float:
	var x := p.x + SIDE * 0.5 - 0.5
	var y := p.y + SIDE * 0.5 - 0.5
	var ix := int(x)
	var iy := int(y)
	if x < 1.0 or y < 1.0 or ix >= SIDE - 2 or iy >= SIDE - 2:
		return FAR
	var fx := x - ix
	var i := iy * SIDE + ix
	var top := _field[i] + (_field[i + 1] - _field[i]) * fx
	i += SIDE
	return top + (_field[i] + (_field[i + 1] - _field[i]) * fx - top) * (y - iy)


## Which way is out of the road from here.
func outward(p: Vector2) -> Vector2:
	return Vector2(edge(p + Vector2(0.7, 0)) - edge(p - Vector2(0.7, 0)), edge(p + Vector2(0, 0.7)) - edge(p - Vector2(0, 0.7))).normalized()


func kind_at(p: Vector2) -> int:
	return _kinds[clampi(int(p.y + SIDE * 0.5), 0, SIDE - 1) * SIDE + clampi(int(p.x + SIDE * 0.5), 0, SIDE - 1)]


func grip(p: Vector2) -> float:
	return GRIP[kind_at(p)]


# --- Puddles ----------------------------------------------------------------

## Salted slush collects in the wheel tracks and in holes nobody has mended.
## Each keeps inside one cell of a grid, so a shader can find it with one look.
func _place_puddles() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 2105
	for road in roads:
		var u := 30.0
		while u < road.track.length - 20.0:
			var hole := dice.randf() < 0.35 # short and deep, or long and shallow
			var lane: float = LANES[road.kind][dice.randi() % LANES[road.kind].size()]
			var d := (1.0 if dice.randf() < 0.5 else -1.0) * (lane + (0.76 if dice.randf() < 0.5 else -0.76) + dice.randf_range(-0.15, 0.15))
			var puddle := {"long": dice.randf_range(0.7, 1.1) if hole else dice.randf_range(1.8, 4.2), "wide": dice.randf_range(0.42, 0.55) if hole else dice.randf_range(0.45, 0.85),
				"deep": dice.randf_range(0.8, 1.0) if hole else dice.randf_range(0.35, 0.6), "hole": hole}
			for nudge in 12:
				var at := road.track.beside(u + nudge, d)
				var cell := Vector2i((at / PUDDLE_CELL).floor())
				var room := Vector2(cell) * PUDDLE_CELL + Vector2.ONE * PUDDLE_CELL * 0.5
				if not _puddle_in.has(cell) and maxf(absf(at.x - room.x), absf(at.y - room.y)) + puddle.long * 1.3 < PUDDLE_CELL * 0.5 and edge(at) < -0.6:
					puddle.at = at
					puddle.along = road.track.heading(u + nudge)
					puddles.append(puddle)
					_puddle_in[cell] = puddle
					break
			u += dice.randf_range(18.0, 52.0)


## How deep the slush is at a spot, 0 to 1.
func puddle_at(p: Vector2) -> float:
	var puddle: Variant = _puddle_in.get(Vector2i((p / PUDDLE_CELL).floor()))
	if puddle == null:
		return 0.0
	var from: Vector2 = p - puddle.at
	var along: float = from.dot(puddle.along) / puddle.long
	var across: float = from.cross(puddle.along) / puddle.wide
	var inside := 1.0 - along * along - across * across
	return puddle.deep * minf(inside * 2.5, 1.0) if inside > 0.0 else 0.0


## The puddles as two small pictures for the ground shader, one pixel per cell.
func puddle_pictures() -> Array[Image]:
	var cells := int(SIDE / PUDDLE_CELL)
	var where := Image.create(cells, cells, false, Image.FORMAT_RGBAF)
	var how := Image.create(cells, cells, false, Image.FORMAT_RGBAF)
	for cell: Vector2i in _puddle_in:
		var puddle: Dictionary = _puddle_in[cell]
		var pixel := cell + Vector2i.ONE * (cells / 2)
		where.set_pixelv(pixel, Color(puddle.at.x, puddle.at.y, puddle.along.x, puddle.along.y))
		how.set_pixelv(pixel, Color(puddle.long, puddle.wide, puddle.deep, 1.0))
	return [where, how]


# --- Finding the way --------------------------------------------------------

func nearest_junction(p: Vector2) -> int:
	var best := 0
	for i in junctions.size():
		if junctions[i].at.distance_squared_to(p) < junctions[best].at.distance_squared_to(p):
			best = i
	return best


## The shortest way between two junctions, as [edge, way] pairs. Way 0 runs along the road, 1 against it.
## `shut` names roads that may not be used.
func way_between(from: int, to: int, shut: Array = []) -> Array:
	var far := {from: 0.0}
	var came := {}
	var open := {from: true}
	while not open.is_empty():
		var here := -1
		for id: int in open:
			if here < 0 or far[id] < far[here]:
				here = id
		if here == to:
			break
		open.erase(here)
		for arm: Array in junctions[here].arms:
			var edge_here := edges[arm[0]]
			var next: int = edge_here.b if arm[1] == 0 else edge_here.a
			if next < 0 or edge_here.road.name in shut:
				continue
			var cost: float = far[here] + edge_here.length()
			if cost < far.get(next, INF):
				far[next] = cost
				came[next] = [here, arm[0], arm[1]]
				open[next] = true
	var way := []
	while to != from:
		way.push_front([came[to][1], came[to][2]])
		to = came[to][0]
	return way


## One line down the middle of the road through all these places, for races and rides.
func route(stops: Array, closed := false, shut: Array = []) -> Track:
	var way := []
	for i in stops.size() - (0 if closed else 1):
		way.append_array(way_between(nearest_junction(stops[i]), nearest_junction(stops[(i + 1) % stops.size()]), shut))
	var line := PackedVector2Array()
	for i in way.size():
		var here := edges[way[i][0]]
		var before: Variant = way[i - 1] if i > 0 or closed else null
		var after: Variant = way[(i + 1) % way.size()] if i < way.size() - 1 or closed else null
		var turns_in: bool = before != null and edges[before[0]].road != here.road
		var turns_out: bool = after != null and edges[after[0]].road != here.road
		var ways: int = way[i][1]
		var first: int = here.a if ways == 0 else here.b
		var second: int = here.b if ways == 0 else here.a
		var skip_in := junctions[first].gap + 2.0 if turns_in else 0.0
		var skip_out := junctions[second].gap + 2.0 if turns_out else 0.0
		var piece := here.road.track.cut(here.from + (skip_in if ways == 0 else skip_out), here.to - (skip_out if ways == 0 else skip_in))
		if ways == 1:
			piece = piece.shifted(0.0, true)
		line.append_array(piece.points)
		if turns_out:
			var next := edges[after[0]]
			var u := next.from + junctions[second].gap + 2.0 if after[1] == 0 else next.to - junctions[second].gap - 2.0
			var leaving := next.road.track.heading(u) * (1.0 if after[1] == 0 else -1.0)
			line.append_array(Track.turn_between(piece.points[-1], piece.heading(piece.length), next.road.track.at(u), leaving).points)
	if closed:
		line.append(line[0])
	return Track.even(line, closed)


## The lane that runs most nearly under a point and in its direction:
## [edge, way, lane, metres along it, metres to the right of it], or empty.
func lane_at(p: Vector2, facing: Vector2) -> Array:
	var best := []
	var score := INF
	for e in edges.size():
		var spot := edges[e].road.track.locate(p, edges[e].from + edges[e].length() * 0.5, edges[e].length() * 0.5)
		if absf(spot.y) > 40.0:
			continue
		for way in 2:
			for i in edges[e].lanes[way].size():
				var lane: Track = edges[e].lanes[way][i]
				var here := lane.locate(p)
				var away := lane.at(here.x).distance_to(p) + (1.0 - lane.heading(here.x).dot(facing)) * 9.0
				if away < score:
					score = away
					best = [e, way, i, here.x, here.y]
	return best


## Where a lane may lead: [edge, way, lane, joining track] for each choice.
func onward(e: int, way: int, lane: int) -> Array:
	var key := Vector3i(e, way, lane)
	if _turns.has(key):
		return _turns[key]
	var choices := []
	var from: Track = edges[e].lanes[way][lane]
	var junction := edges[e].b if way == 0 else edges[e].a
	var going := from.heading(from.length)
	if junction >= 0:
		for arm: Array in junctions[junction].arms:
			var next := edges[arm[0]]
			if (arm[0] == e and arm[1] != way) or next.lanes[arm[1]].is_empty() or next.road.kind in [LANE, ALLEY]:
				continue
			var lanes: Array = next.lanes[arm[1]]
			var turn := going.angle_to((lanes[0] as Track).heading(0.0)) # right is positive
			var last: int = edges[e].lanes[way].size() - 1
			if (turn > 0.6 and lane != last) or (turn < -0.6 and lane != 0) or absf(turn) > 2.6:
				continue
			var into := mini(lane, lanes.size() - 1) if absf(turn) < 0.6 else (lanes.size() - 1 if turn > 0.0 else 0)
			var to: Track = lanes[into]
			choices.append([arm[0], arm[1], into, Track.turn_between(from.at(from.length), going, to.at(0.0), to.heading(0.0))])
	_turns[key] = choices
	return choices
