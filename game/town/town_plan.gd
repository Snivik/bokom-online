class_name TownPlan
extends RefCounted
## A map as numbers: roads, squares, junctions, lanes and puddles. It is made from
## a GameMap and has no scene, so tests, traffic, rivals and later a game server
## can all use it.
##
## Everything drivable is baked into one map of the distance to the road edge:
## below 0 is road, above 0 is snowbank. Physics and the ground shader share it.

const FAR := 30.0 # the map does not look further than this from a road
const CORNER := 9.0 # how generously junction corners are rounded
const RIDGE := 1.3 # half the width of a ridge of snow between two halves of a road
const PUDDLE_CELL := 16.0
const PAGE_BITS := 6
const PAGE := 1 << PAGE_BITS # big maps keep the ground in squares of this many metres, and only those near a road
const BIG := 12000000 # square metres from which on a map does that


class Road:
	var name: String
	var kind: RoadKind
	var half: float
	var track: Track
	var stops := [] # [metres along, junction], sorted
	var trim := Vector2.ZERO # metres left out at either end, where it runs into another road
	var wires := false # trolley wires above it
	var has_sign := true
	var gaps := Vector2.ZERO # in a ready-made network: metres its lanes stop before either end
	var paving := false # only ground to drive on, no lanes
	var low := Vector2(-1, -1) # from and to where it runs under other roads
	var called := [] # stretches with a name of their own: [from, to, name]

	func is_low(u: float) -> bool:
		return u > low.x and u < low.y

	func name_at(u: float) -> String:
		for part: Array in called:
			if u >= part[0] and u <= part[1]:
				return part[2]
		return name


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
	var lanes := [[], []] # for each way: the lanes as tracks, from the left one to the right one
	var box: Rect2
	var gaps := Vector2.ZERO # metres that its lanes stop before either junction
	var flows := [true, true] # for each way: does it lead somewhere, so that traffic can use it?

	func length() -> float:
		return to - from


var map: GameMap
var kinds: Array[RoadKind] = []
var size := Vector2i(2048, 2048) # metres, and pixels: one per metre. The middle is (0, 0).
var lots := [] # open ground: middle, half size, corner radius
var islands := [] # snowy islands left standing in open ground: middle, radius and, for long ones, the other end
var helped: Array[Transform3D] = [] # where RoadHelp stands, once it has found its places
var standing := {} # 8 m cell -> what stands where a car can hit it; RealCity puts it there
var ridges := [] # lines of snow with a crash barrier in them, between the halves of wide roads
var network := false # the map brings its own junctions, with roads cut at each of them
var cover: Cover # what houses hide
var zones := [] # [what kind of place, Rect2], the first that fits counts
var roads: Array[Road] = []
var junctions: Array[Junction] = []
var edges: Array[Edge] = []
var puddles: Array[Dictionary] = [] # at, along (unit vector), long, wide (half sizes), deep (0 to 1), hole
var lower: Array[TownPlan] = [] # stretches that run under other roads, each a small plan of its own
var centre := Vector2.ZERO # of a small plan
var mouths := [] # of a small plan, where its road comes out from under the others: middle, direction out, half width, metres that it is drawn beyond
var words := {} # what the map says about a small plan
var lost := PackedStringArray() # stops of a map file that no road joins, for whoever makes the map
var picture: Image # distance to: any edge, nearest road, second road; and what kinds those are
var pages: Image # of a big map: which square of `picture` shows each page, or -1 where no road is near

var _field: PackedFloat32Array
var _kinds: PackedByteArray
var _second: PackedFloat32Array # metres to the second nearest road
var _page_of: PackedInt32Array # empty when the map is not big
var _pages_wide := 0
var _puddle_in := {} # cell -> puddle
var _segments := [] # [a, b, road index, half]
var _ridges_in := {} # 16 m cell -> pieces of ridges
var _near := {} # 64 m cell -> segment indices
var _snow: SnowUsual
var _turns := {} # joined lanes, made when first needed


static var _made := {}


## The plan of a map, worked out once.
static func of(which: String) -> TownPlan:
	if not _made.has(which):
		_made[which] = TownPlan.new(GameMap.open(which))
	return _made[which]


static func is_there(which: String) -> bool:
	return _made.has(which)


static func forget() -> void:
	_made.clear()


func _init(from: GameMap, part := {}) -> void:
	map = from
	network = map.data.has("junctions")
	for line: Array in map.data.get("dividers", []):
		ridges.append(GameMap.line(line))
	if part:
		_lay_under(part)
		return
	for one: Dictionary in map.data.get("under", []):
		lower.append(TownPlan.new(map, one))
	size = Vector2i(map.data.size[0], map.data.size[1])
	for lot: Dictionary in map.data.get("lots", []):
		lots.append([GameMap.spot(lot.at), GameMap.spot(lot.half), float(lot.round)])
	for island: Dictionary in map.data.get("islands", []):
		islands.append([GameMap.spot(island.at), float(island.radius), GameMap.spot(island.get("to", island.at))])
	for one: Dictionary in map.data.get("zones", []):
		zones.append([one.kind, _box(one.box)])
	_lay_roads()
	_find_junctions()
	_make_edges()
	_open_ridges()
	_bake()
	_lay_relief(map.data.get("ground", []), map.data.get("hills", {}))
	for road in roads:
		if road.low.y > 0.0:
			trace(road.track)
	_place_puddles()
	cover = Cover.new(size)
	for house: Dictionary in map.data.get("buildings", []):
		if str(house.style) != "canopy" and int(house.floors) > 1:
			cover.add(GameMap.line(house.at))


## Only the piece of a road that runs under others, and a little of it before and after.
func _lay_under(part: Dictionary) -> void:
	words = part
	size = Vector2i(part.size[0], part.size[1])
	centre = GameMap.spot(part.at)
	for one: Dictionary in part.mouths:
		mouths.append([GameMap.spot(one.at), GameMap.spot(one.out), float(one.wide), float(one.band)])
	for row: Array in part.low:
		var road := _road(map.data.roads[row[0]])
		road.trim = Vector2(maxf(float(row[1]) - 60.0, 0.0), maxf(road.track.length - float(row[2]) - 60.0, 0.0))
		roads.append(road)
	_lay_relief([{"line": part.line, "wide": float(part.wide) + 8.0, "slope": part.slope, "leans": true}])
	_bake()


static func _box(corners: Array) -> Rect2:
	return Rect2(corners[0], corners[1], float(corners[2]) - float(corners[0]), float(corners[3]) - float(corners[1]))


## What kind of place this is: blocks, forest, dacha, garages, works or city.
func zone(p: Vector2) -> String:
	for one: Array in zones:
		if (one[1] as Rect2).has_point(p):
			return one[0]
	return map.data.get("zone", "blocks")


func _kind(called: String) -> RoadKind:
	for kind in kinds:
		if kind.name == called:
			return kind
	kinds.append(RoadKind.new(called, kinds.size(), map.data.get("kinds", {}).get(called, {})))
	return kinds[-1]


func _lay_roads() -> void:
	for row: Dictionary in map.data.roads:
		var road := _road(row)
		if network:
			roads.append(road)
			continue
		var closed: bool = row.get("closed", false)
		var knots := GameMap.line(row.points)
		if not closed:
			# An end close to another road runs right up to its middle.
			for end: int in [0, knots.size() - 1]:
				for other in roads:
					var spot := other.track.locate(knots[end])
					if other.track.at(spot.x).distance_to(knots[end]) < 32.0:
						knots[end] = other.track.at(spot.x)
						road.trim[0 if end == 0 else 1] = other.half + 1.0
						break
		road.track = Track.through(knots, closed)
		roads.append(road)
	for one: Dictionary in map.data.get("under", []):
		for row: Array in one.low:
			roads[row[0]].low = Vector2(row[1], row[2])


func _road(row: Dictionary) -> Road:
	var road := Road.new()
	road.name = row.get("name", "")
	road.kind = _kind(row.kind)
	road.half = road.kind.half
	road.wires = row.get("wires", false)
	road.has_sign = row.get("sign", road.name != "")
	road.called = row.get("called", [])
	if network:
		road.track = Track.through(GameMap.line(row.points))
		road.paving = row.get("paving", false)
		if row.has("gaps"):
			road.gaps = GameMap.spot(row.gaps)
	return road


func _find_junctions() -> void:
	if network:
		_take_junctions()
		return
	var cells := {}
	for r in roads.size():
		var track := roads[r].track
		for i in track.points.size() - 1:
			var a := track.points[i]
			var b := track.points[i + 1]
			for cell: Vector2i in [Vector2i((a / 16.0).floor()), Vector2i((b / 16.0).floor())]:
				for other: Array in cells.get(cell, []):
					if int(other[0]) == r:
						continue
					var theirs := roads[other[0]].track
					var hit: Variant = Geometry2D.segment_intersects_segment(a, b, theirs.points[int(other[1])], theirs.points[int(other[1]) + 1])
					if hit is Vector2:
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
		road.stops.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))


## Junctions as the map lists them, for real streets: there, lines that cross
## may be a bridge, and one big junction may be a dozen crossings.
func _take_junctions() -> void:
	for one: Dictionary in map.data.junctions:
		var junction := Junction.new()
		junction.at = GameMap.spot(one.at)
		junctions.append(junction)
	for r in roads.size():
		var meets: Array = map.data.roads[r].get("meets", [])
		for end in meets.size():
			if int(meets[end]) >= 0:
				roads[r].stops.append([0.0 if end == 0 else roads[r].track.length, int(meets[end])])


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
		if not roads[r].stops.any(func(stop: Array) -> bool: return int(stop[1]) == id):
			roads[r].stops.append([roads[r].track.locate(junctions[id].at).x, id])
		junctions[id].gap = maxf(junctions[id].gap, roads[r].half + 6.0)


func _make_edges() -> void:
	for road in roads:
		if road.paving:
			continue
		var marks := road.stops.duplicate()
		if road.track.closed:
			marks.append([float(marks[0][0]) + road.track.length, marks[0][1]])
		else:
			if marks.is_empty() or float(marks[0][0]) > 20.0:
				marks.push_front([0.0, -1])
			if float(marks[-1][0]) < road.track.length - 20.0:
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
		edge.gaps = edge.road.gaps if network else Vector2(junctions[edge.a].gap if edge.a >= 0 else 3.0, junctions[edge.b].gap if edge.b >= 0 else 3.0)
	for edge in edges:
		edge.box = Rect2(edge.road.track.at(edge.from), Vector2.ZERO)
		for k in range(0, int(edge.length()) + 8, 8):
			edge.box = edge.box.expand(edge.road.track.at(minf(edge.from + k, edge.to)))
		var from := edge.from + edge.gaps.x
		var to := edge.to - edge.gaps.y
		if to - from < 4.0:
			continue
		var middle := edge.road.track.cut(from, to)
		for way in 2:
			for d: float in edge.road.kind.ways[way]:
				edge.lanes[way].append(middle.shifted(d, way == 1).eased())
	if network:
		_find_flows()
	else: # on a highway that leads out traffic only comes in: it would have to vanish at the end
		for edge in edges:
			edge.flows = [edge.b >= 0, edge.a >= 0]


## Which ways lead somewhere? Those among the largest set of junctions where
## each can be reached from every other. Traffic keeps out of the rest.
func _find_flows() -> void:
	var on := []
	var back := []
	for j in junctions.size():
		on.append([])
		back.append([])
	for edge in edges:
		if edge.a >= 0 and edge.b >= 0 and edge.lanes[0]:
			on[edge.a].append(edge.b)
			back[edge.b].append(edge.a)
			if edge.lanes[1]:
				on[edge.b].append(edge.a)
				back[edge.a].append(edge.b)
	var best := {}
	for j in junctions.size():
		if best.has(j):
			continue
		var there := _reached(j, on)
		var here := _reached(j, back)
		var both := {}
		for k: int in there:
			if here.has(k):
				both[k] = true
		if both.size() > best.size():
			best = both
	for edge in edges:
		var good := best.has(edge.a) and best.has(edge.b)
		edge.flows = [good, good]


static func _reached(from: int, next: Array) -> Dictionary:
	var seen := {from: true}
	var open := [from]
	while open:
		for j: int in next[open.pop_back()]:
			if not seen.has(j):
				seen[j] = true
				open.append(j)
	return seen


# --- The map of road edges -------------------------------------------------

## No ridge of snow where a lane runs. The map lists them as they lie between two halves of a road; but where that road dives,
## another one may cross above it, and in a sharp bend a lane swings wide.
func _open_ridges() -> void:
	var near: Dictionary[Vector2i, Array] = {} # 16 m cell -> [which line, which piece of it]
	for r in ridges.size():
		var line: PackedVector2Array = ridges[r]
		for i: int in line.size() - 1:
			var box := Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(RIDGE)
			for y in range(floori(box.position.y / 16.0), floori(box.end.y / 16.0) + 1):
				for x in range(floori(box.position.x / 16.0), floori(box.end.x / 16.0) + 1):
					near.get_or_add(Vector2i(x, y), []).append(Vector2i(r, i))
	var gone: Dictionary[Vector2i, bool] = {}
	for edge in edges:
		if near.is_empty() or not edge.road.kind.traffic:
			continue
		for way: Array in edge.lanes:
			for lane: Track in way:
				for p in lane.points:
					for piece: Vector2i in near.get(Vector2i((p / 16.0).floor()), []):
						if gone.has(piece):
							continue
						var line: PackedVector2Array = ridges[piece.x]
						if Geometry2D.get_closest_point_to_segment(p, line[piece.y], line[piece.y + 1]).distance_to(p) < RIDGE and not edge.road.is_low(edge.road.track.locate(p).x):
							gone[piece] = true
	if gone.is_empty():
		return
	var left := []
	for r in ridges.size():
		var line: PackedVector2Array = ridges[r]
		var part := PackedVector2Array()
		var last: int = line.size() - 1
		for i: int in line.size():
			part.append(line[i])
			if i == last or gone.has(Vector2i(r, i)):
				if part.size() > 1:
					left.append(part)
				part = PackedVector2Array()
	ridges = left


func _bake() -> void:
	var pieces := [] # road, from, to
	for r in roads.size():
		var road := roads[r]
		if road.low.y > 0.0: # up here it stops before it goes under
			pieces.append([r, 0.0, road.low.x - road.half - 1.0])
			pieces.append([r, road.low.y + road.half + 1.0, road.track.length])
		else:
			pieces.append([r, road.trim.x, road.track.length - road.trim.y])
	for piece: Array in pieces:
		var r: int = piece[0]
		var track := roads[r].track
		var line := PackedVector2Array()
		var u: float = piece[1]
		var last: float = piece[2]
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
	for line: PackedVector2Array in ridges:
		for i in line.size() - 1:
			if mouths.is_empty() and dives(line[i], line[i + 1] - line[i]) or mouths and absf((line[i + 1] - line[i]).normalized().dot(mouths[0][1])) < 0.7:
				continue
			var box := Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(RIDGE + 1.0)
			for y in range(floori(box.position.y / 16.0), floori(box.end.y / 16.0) + 1):
				for x in range(floori(box.position.x / 16.0), floori(box.end.x / 16.0) + 1):
					_ridges_in.get_or_add(Vector2i(x, y), []).append([line[i], line[i + 1]])
	var blocks: Array[Rect2i] = []
	if size.x * size.y > BIG:
		_find_pages(blocks)
	else:
		const BAND := 32
		for i in floori(size.y / float(BAND)):
			blocks.append(Rect2i(0, i * BAND, size.x, BAND))
	var bands := []
	bands.resize(blocks.size())
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: bands[i] = _bake_block(blocks[i]), bands.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	var all := PackedByteArray()
	for band: Array in bands:
		_field.append_array(band[0])
		_kinds.append_array(band[1])
		_second.append_array(band[3])
		if _page_of.is_empty():
			all.append_array(band[2])
	if _page_of.is_empty():
		picture = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAH, all)
		return
	const WIDE := PAGE + 2
	var across := ceili(sqrt(blocks.size()))
	picture = Image.create(across * WIDE, ceili(blocks.size() / float(across)) * WIDE, false, Image.FORMAT_RGBAH)
	for i in blocks.size():
		picture.blit_rect(Image.create_from_data(WIDE, WIDE, false, Image.FORMAT_RGBAH, bands[i][2]), Rect2i(0, 0, WIDE, WIDE), Vector2i(posmod(i, across), floori(i / float(across))) * WIDE)
	pages = Image.create(_pages_wide, floori(_page_of.size() / float(_pages_wide)), false, Image.FORMAT_RGF)
	for i in _page_of.size():
		var n := _page_of[i]
		pages.set_pixel(posmod(i, _pages_wide), floori(i / float(_pages_wide)), Color(posmod(n, across), floori(n / float(across)), 0) if n >= 0 else Color(-1, -1, 0))


## The squares of a big map that come within reach of a road, each with one metre of its neighbours around it.
func _find_pages(blocks: Array[Rect2i]) -> void:
	_pages_wide = ceili(size.x / float(PAGE))
	_page_of.resize(_pages_wide * ceili(size.y / float(PAGE)))
	_page_of.fill(-1)
	var corner := centre - Vector2(size) * 0.5
	for i in _page_of.size():
		var at := Vector2i(posmod(i, _pages_wide), floori(i / float(_pages_wide))) * PAGE
		var middle := corner + Vector2(at) + Vector2.ONE * PAGE * 0.5
		var near := lots.any(func(lot: Array) -> bool: return _comes_near(lot, middle, FAR + PAGE * 0.75))
		for y in range(floori((middle.y - PAGE * 0.5) / 64.0), floori((middle.y + PAGE * 0.5) / 64.0) + 1):
			for x in range(floori((middle.x - PAGE * 0.5) / 64.0), floori((middle.x + PAGE * 0.5) / 64.0) + 1):
				for s: int in _near.get(Vector2i(x, y), []) if not near else []:
					near = near or Geometry2D.get_closest_point_to_segment(middle, _segments[s][0], _segments[s][1]).distance_to(middle) < float(_segments[s][3]) + FAR + PAGE * 0.75
		if near:
			_page_of[i] = blocks.size()
			blocks.append(Rect2i(at - Vector2i.ONE, Vector2i.ONE * (PAGE + 2)))


## Does open ground come this close to a place?
static func _comes_near(lot: Array, p: Vector2, metres: float) -> bool:
	var middle: Vector2 = lot[0]
	var half: Vector2 = lot[1]
	return Rect2(middle - half, half * 2.0).grow(metres).has_point(p)


## Where a metre of the map, counted from its corner, lies in the lists of a big map, or -1.
func _in_page(x: int, y: int) -> int:
	var page := _page_of[(y >> PAGE_BITS) * _pages_wide + (x >> PAGE_BITS)]
	return -1 if page < 0 else (page * (PAGE + 2) + (y & (PAGE - 1)) + 1) * (PAGE + 2) + (x & (PAGE - 1)) + 1


## Runs on many threads at once, so every value in it has a type: memory/godot-threads.md says why.
func _bake_block(block: Rect2i) -> Array:
	const TILE := 16
	var wide := block.size.x
	var edge_of := PackedFloat32Array()
	var kind_of := PackedByteArray()
	var full := PackedFloat32Array()
	var second_of := PackedFloat32Array()
	edge_of.resize(block.get_area())
	edge_of.fill(FAR)
	second_of.resize(block.get_area())
	second_of.fill(FAR)
	kind_of.resize(block.get_area())
	full.resize(block.get_area() * 4)
	full.fill(FAR)
	for i in block.get_area():
		full[i * 4 + 3] = 0.0
	for ty in range(0, block.size.y, TILE):
		for tx in range(0, wide, TILE):
			var middle := Vector2(block.position.x + tx + TILE * 0.5, block.position.y + ty + TILE * 0.5) - Vector2(size) * 0.5 + centre
			# Which pieces of road can be nearest to anything in this tile?
			var closest: Dictionary[int, float] = {}
			var reach: Dictionary[int, float] = {}
			for i: int in _near.get(Vector2i((middle / 64.0).floor()), []):
				var piece: Array = _segments[i]
				var away := Geometry2D.get_closest_point_to_segment(middle, piece[0], piece[1]).distance_to(middle)
				reach[i] = away
				closest[piece[2]] = minf(closest.get(piece[2], INF), away)
			var groups := {}
			for i: int in reach:
				var piece: Array = _segments[i]
				if reach[i] < closest[piece[2]] + 23.0 and reach[i] - float(piece[3]) < FAR + 12.0:
					groups.get_or_add(piece[2], []).append(i)
			var open := lots.filter(func(lot: Array) -> bool: return _comes_near(lot, middle, FAR + 12.0))
			if groups.is_empty() and open.is_empty():
				continue
			var walls: Array = _ridges_in.get(Vector2i((middle / float(TILE)).floor()), [])
			if _pages_wide and _ridges_in: # its tiles do not lie on the 16 m cells
				for step: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					for wall: Array in _ridges_in.get(Vector2i(((middle + step * TILE * 0.5) / float(TILE)).floor()), []):
						if not walls.has(wall):
							walls = walls + [wall]
			var a := PackedVector2Array()
			var ab := PackedVector2Array()
			var inverse := PackedFloat32Array()
			var ends := PackedInt32Array()
			var halves := PackedFloat32Array()
			var sorts := PackedInt32Array()
			for r: int in groups:
				for i: int in groups[r]:
					var from: Vector2 = _segments[i][0]
					var to: Vector2 = _segments[i][1]
					var along := to - from
					a.append(from)
					ab.append(along)
					inverse.append(1.0 / maxf(along.length_squared(), 1e-6))
				ends.append(a.size())
				halves.append(roads[r].half)
				sorts.append(roads[r].kind.index)
			for y in range(ty, mini(ty + TILE, block.size.y)):
				for x in range(tx, mini(tx + TILE, wide)):
					var p := Vector2(block.position.x + x + 0.5 - size.x * 0.5, block.position.y + y + 0.5 - size.y * 0.5) + centre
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
							k1 = sorts[g]
						elif e < e2:
							e2 = e
							k2 = sorts[g]
					var edge := _blend(e1, e2, CORNER)
					for lot: Array in open:
						var its_middle: Vector2 = lot[0]
						var its_half: Vector2 = lot[1]
						var its_corner: float = lot[2]
						var q := (p - its_middle).abs() - its_half + Vector2.ONE * its_corner
						edge = _blend(edge, q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - its_corner, CORNER)
					if edge < 0.0:
						for island: Array in islands:
							edge = maxf(edge, float(island[1]) - p.distance_to(Geometry2D.get_closest_point_to_segment(p, island[0], island[2])))
						for wall: Array in walls:
							edge = maxf(edge, RIDGE - Geometry2D.get_closest_point_to_segment(p, wall[0], wall[1]).distance_to(p))
					var at := y * wide + x
					edge_of[at] = minf(edge, FAR)
					second_of[at] = e2
					kind_of[at] = k1
					full[at * 4] = minf(edge, FAR)
					full[at * 4 + 1] = e1
					full[at * 4 + 2] = e2
					full[at * 4 + 3] = k1 + RoadKind.MOST * k2
	var bytes := Image.create_from_data(wide, block.size.y, false, Image.FORMAT_RGBAF, full.to_byte_array())
	bytes.convert(Image.FORMAT_RGBAH)
	return [edge_of, kind_of, bytes.get_data(), second_of]


## The smaller of two distances, with the corner between them rounded off.
static func _blend(a: float, b: float, soft: float) -> float:
	var h := maxf(soft - absf(a - b), 0.0) / soft
	return minf(a, b) - h * h * soft * 0.25


# Where one road runs under another, `level` tells which is meant: 0 is the upper one.

## On which level is somebody at `p` who was at height `y` a moment ago?
func level_at(p: Vector2, y: float) -> int:
	for i in lower.size():
		if lower[i]._holds(p) and absf(lower[i].height(p) - y) < 1.6:
			return i + 1
	return 0


func _holds(p: Vector2) -> bool:
	var away := (p - centre).abs()
	if away.x > size.x * 0.5 - 3.0 or away.y > size.y * 0.5 - 3.0:
		return false
	for mouth: Array in mouths:
		if _past(mouth, p) > 0.0 and p.distance_to(mouth[0]) > float(mouth[2]) + 24.0:
			return false
	return edge(p) < 4.0


## Note on which level each point of a line is, if it starts on the upper one.
func trace(line: Track, begins_on := 0) -> Track:
	line.levels = trace_points(line.points, begins_on)
	return line


func trace_points(points: PackedVector2Array, begins_on := 0) -> PackedByteArray:
	var found := PackedByteArray()
	if lower.is_empty():
		return found
	var y := height(points[0], begins_on)
	for p in points:
		found.append(level_at(p, y))
		y = height(p, found[-1])
	return found


## Metres to the edge of the road: below 0 on it, above 0 in the snow.
func edge(p: Vector2, level := 0) -> float:
	if level > 0:
		return lower[level - 1].edge(p)
	var x := p.x - centre.x + size.x * 0.5 - 0.5
	var y := p.y - centre.y + size.y * 0.5 - 0.5
	var ix := int(x)
	var iy := int(y)
	if x < 1.0 or y < 1.0 or ix >= size.x - 2 or iy >= size.y - 2:
		return FAR
	var fx := x - ix
	var i := iy * size.x + ix
	var row := size.x
	if _pages_wide:
		i = _in_page(ix, iy)
		row = PAGE + 2
		if i < 0:
			return FAR
	var top := _field[i] + (_field[i + 1] - _field[i]) * fx
	i += row
	return top + (_field[i] + (_field[i + 1] - _field[i]) * fx - top) * (y - iy)


## Takes the snow away along a line, `half` metres to either side: from then on that counts as road for the eye and for all who drive.
## Towns that have been built already need Town.show_ground().
func clear_away(from: Vector2, to: Vector2, half: float) -> void:
	const SOFT := 4.0 # metres around it in which its own snowbank rises
	var corner := centre - Vector2(size) * 0.5
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(half + SOFT)
	for y in range(maxi(floori(box.position.y - corner.y), 1), mini(ceili(box.end.y - corner.y), size.y - 1)):
		for x in range(maxi(floori(box.position.x - corner.x), 1), mini(ceili(box.end.x - corner.x), size.x - 1)):
			var p := corner + Vector2(x, y) + Vector2.ONE * 0.5
			var away := p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to)) - half
			if away > SOFT:
				continue
			if not _pages_wide:
				_lower_edge(y * size.x + x, Vector2i(x, y), away)
				continue
			for py in range((y - 1) >> PAGE_BITS, ((y + 1) >> PAGE_BITS) + 1): # a metre at the rim of a square is in its neighbours too
				for px in range((x - 1) >> PAGE_BITS, ((x + 1) >> PAGE_BITS) + 1):
					var page := _page_of[py * _pages_wide + px] if px < _pages_wide and py * _pages_wide + px < _page_of.size() else -1
					if page < 0:
						continue
					var at := Vector2i(x - px * PAGE + 1, y - py * PAGE + 1)
					var across := floori(picture.get_width() / float(PAGE + 2))
					_lower_edge((page * (PAGE + 2) + at.y) * (PAGE + 2) + at.x, Vector2i(posmod(page, across), floori(page / float(across))) * (PAGE + 2) + at, away)


func _lower_edge(i: int, pixel: Vector2i, metres: float) -> void:
	if metres < _field[i]:
		_field[i] = metres
		var seen := picture.get_pixelv(pixel)
		seen.r = metres
		picture.set_pixelv(pixel, seen)


## The most that the ground shader may lift the snow at this place, in metres above height(): see rise() there.
func heaped(p: Vector2) -> float:
	var e := edge(p)
	var kind := kind_at(p)
	var d := e / maxf(kind.spread, 0.1)
	return smoothstep(0.05, 1.25, d) * (1.0 - smoothstep(1.65, 3.05, d)) * 1.39 * kind.bank + smoothstep(2.55, 3.05, d) * 0.10 + smoothstep(5.45, 7.65, e) * 0.67


## Which way is out of the road from here.
func outward(p: Vector2, level := 0) -> Vector2:
	if level > 0:
		return lower[level - 1].outward(p)
	return Vector2(edge(p + Vector2(0.7, 0)) - edge(p - Vector2(0.7, 0)), edge(p + Vector2(0, 0.7)) - edge(p - Vector2(0, 0.7))).normalized()


func kind_at(p: Vector2, level := 0) -> RoadKind:
	if level > 0:
		return lower[level - 1].kind_at(p)
	p += Vector2(size) * 0.5 - centre
	var x := clampi(int(p.x), 0, size.x - 1)
	var y := clampi(int(p.y), 0, size.y - 1)
	var i := _in_page(x, y) if _pages_wide else y * size.x + x
	return kinds[_kinds[i] if i >= 0 else 0]


## Metres to the second nearest road, to tell whether one is close. Quick and rough.
func second(p: Vector2) -> float:
	p += Vector2(size) * 0.5 - centre
	var x := clampi(int(p.x), 0, size.x - 1)
	var y := clampi(int(p.y), 0, size.y - 1)
	var i := _in_page(x, y) if _pages_wide else y * size.x + x
	return _second[i] if i >= 0 else FAR


## What snow the usual traffic leaves on its roads, worked out when first needed.
func usual_snow() -> SnowUsual:
	if not _snow:
		_snow = SnowUsual.new(self)
	return _snow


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
			var lane: float = road.kind.lanes[posmod(dice.randi(), int(road.kind.lanes.size()))]
			var d := (1.0 if dice.randf() < 0.5 else -1.0) * (lane + (0.76 if dice.randf() < 0.5 else -0.76) + dice.randf_range(-0.15, 0.15))
			var puddle := {"long": dice.randf_range(0.7, 1.1) if hole else dice.randf_range(1.8, 4.2), "wide": dice.randf_range(0.42, 0.55) if hole else dice.randf_range(0.45, 0.85),
				"deep": dice.randf_range(0.8, 1.0) if hole else dice.randf_range(0.35, 0.6), "hole": hole}
			for nudge in 12:
				var at := road.track.beside(u + nudge, d)
				var cell := Vector2i((at / PUDDLE_CELL).floor())
				var room := Vector2(cell) * PUDDLE_CELL + Vector2.ONE * PUDDLE_CELL * 0.5
				if not _puddle_in.has(cell) and not road.is_low(u + nudge) and maxf(absf(at.x - room.x), absf(at.y - room.y)) + float(puddle.long) * 1.3 < PUDDLE_CELL * 0.5 and edge(at) < -0.6:
					puddle.at = at
					puddle.along = road.track.heading(u + nudge)
					puddles.append(puddle)
					_puddle_in[cell] = puddle
					break
			u += dice.randf_range(18.0, 52.0)


## How deep the slush is at a spot, 0 to 1.
func puddle_at(p: Vector2, level := 0) -> float:
	if level > 0:
		return 0.0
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
	var cells := size / int(PUDDLE_CELL)
	var where := Image.create(cells.x, cells.y, false, Image.FORMAT_RGBAF)
	var how := Image.create(cells.x, cells.y, false, Image.FORMAT_RGBAF)
	for cell: Vector2i in _puddle_in:
		var puddle: Dictionary = _puddle_in[cell]
		var pixel := cell + cells / 2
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
			if next < 0 or edge_here.road.name in shut or (arm[1] == 1 and edge_here.road.kind.one_way):
				continue
			var cost: float = far[here] + edge_here.length()
			if cost < far.get(next, INF):
				far[next] = cost
				came[next] = [here, arm[0], arm[1]]
				open[next] = true
	var way := []
	if to != from and not came.has(to):
		var leg := "%s to %s" % [junctions[from].at.round(), junctions[to].at.round()]
		if not leg in lost:
			lost.append(leg)
			push_warning("%s: no way from %s" % [map.id, leg])
		return way
	while to != from:
		way.push_front([came[to][1], came[to][2]])
		to = came[to][0]
	return way


## Where a place lies on a road between two junctions, as [edge, metres along its road]. Empty near a junction.
func _between(p: Vector2) -> Array:
	if junctions[nearest_junction(p)].at.distance_to(p) < 12.0:
		return []
	for e in edges.size():
		if edges[e].box.grow(4.0).has_point(p):
			var u := edges[e].road.track.locate(p).x
			if edges[e].road.track.at(u).distance_to(p) < 4.0 and u >= edges[e].from and u <= edges[e].to:
				return [e, u]
	return []


## The shorter way from a place on an edge to a junction, by either end of it. `coming`: from the junction to the place.
func _way_off(place: Array, junction: int, coming: bool, shut: Array) -> Array:
	var here := edges[place[0]]
	var best := []
	var least := INF
	for way in 2:
		var end := here.b if (way == 0) != coming else here.a
		if end < 0 or (way == 1 and here.road.kind.one_way):
			continue
		var rest := way_between(junction, end, shut) if coming else way_between(end, junction, shut)
		if rest.is_empty() and end != junction:
			continue
		var far := absf((here.to if end == here.b else here.from) - float(place[1]))
		for part: Array in rest:
			far += edges[part[0]].length()
		if far < least:
			least = far
			best = rest + [[place[0], way]] if coming else [[place[0], way]] + rest
	return best


## One line down the middle of the road through all these places, for races and rides.
## Stops are junctions, but with `ends` a route may begin and end anywhere on a road.
func route(stops: Array, closed := false, shut: Array = [], ends := false) -> Track:
	var way := []
	var first := _between(stops[0]) if ends and not closed else []
	var last := _between(stops[-1]) if ends and not closed else []
	for i in stops.size() - (0 if closed else 1):
		if i == 0 and first:
			way.append_array(_way_off(first, nearest_junction(stops[1]), false, shut))
		elif i == stops.size() - 2 and last:
			way.append_array(_way_off(last, nearest_junction(stops[i]), true, shut))
		else:
			way.append_array(way_between(nearest_junction(stops[i]), nearest_junction(stops[(i + 1) % stops.size()]), shut))
	var made := line_along(way, closed)
	if not made:
		return Track.even([stops[0], stops[0] + Vector2.RIGHT]) # shorter than any road
	if first or last:
		var from := 0.0
		var to := made.length
		if first:
			from = made.locate(stops[0], absf(float(first[1]) - (edges[first[0]].from if way[0][1] == 0 else edges[first[0]].to)), 20.0).x
		if last:
			to = made.locate(stops[-1], made.length - absf(float(last[1]) - (edges[last[0]].to if way[-1][1] == 0 else edges[last[0]].from)), 20.0).x
		made = made.cut(from, to)
	return trace(made)


## The way from somewhere near a road to somewhere else near one. Null if there is none.
func way_to(from: Vector2, to: Vector2) -> Track:
	var a := _by_the_road(from)
	var b := _by_the_road(to)
	if a[0] == b[0]:
		var road := edges[a[0]].road.track
		var line := PackedVector2Array()
		for i in 21:
			line.append(road.at(lerpf(a[1], b[1], i / 20.0)))
		return trace(Track.even(line)) if absf(b[1] - a[1]) > 4.0 else null
	var best: Track = null
	for end: int in [edges[b[0]].a, edges[b[0]].b]:
		if end < 0:
			continue
		var way := route([edges[a[0]].road.track.at(a[1]), junctions[end].at, edges[b[0]].road.track.at(b[1])], false, [], true)
		if way.length > 4.0 and (not best or way.length < best.length):
			best = way
	return best


## The nearest place on a road: [edge, metres along that road].
func _by_the_road(p: Vector2) -> Array:
	var best := []
	var least := INF
	for e in edges.size():
		if not edges[e].box.grow(sqrt(least) if least < INF else 1e5).has_point(p):
			continue
		var u := clampf(edges[e].road.track.locate(p).x, edges[e].from, edges[e].to)
		var far := edges[e].road.track.at(u).distance_squared_to(p)
		if far < least:
			least = far
			best = [e, u]
	return best


## The middle of the road along a chain of [edge, way] pairs, or null if that is no way at all.
## Fills `starts` with the metres at which each of them begins.
func line_along(way: Array, closed := false, starts := []) -> Track:
	var line := PackedVector2Array()
	var long := 0.0
	for i in way.size():
		starts.append(long)
		var here := edges[way[i][0]]
		var before: Variant = way[i - 1] if i > 0 or closed else null
		var after: Variant = way[(i + 1) % way.size()] if i < way.size() - 1 or closed else null
		var turns_in: bool = before != null and edges[before[0]].road != here.road
		var turns_out: bool = after != null and edges[after[0]].road != here.road
		var ways: int = way[i][1]
		var skip_in := here.gaps[ways] + 2.0 if turns_in else 0.0
		var skip_out := here.gaps[1 - ways] + 2.0 if turns_out else 0.0
		var piece := here.road.track.cut(here.from + (skip_in if ways == 0 else skip_out), here.to - (skip_out if ways == 0 else skip_in))
		if ways == 1:
			piece = piece.shifted(0.0, true)
		line.append_array(piece.points)
		if turns_out:
			var next := edges[after[0]]
			var u := next.from + next.gaps.x + 2.0 if after[1] == 0 else next.to - next.gaps.y - 2.0
			var leaving := next.road.track.heading(u) * (1.0 if after[1] == 0 else -1.0)
			var turn := Track.turn_between(piece.points[-1], piece.heading(piece.length), next.road.track.at(u), leaving)
			line.append_array(turn.points)
			long += turn.length
		long += piece.length
	if line.size() < 2:
		return null
	if closed:
		line.append(line[0])
	return Track.even(line, closed)


## The lane that runs most nearly under a point and in its direction:
## [edge, way, lane, metres along it, metres to the right of it], or empty.
func lane_at(p: Vector2, facing: Vector2, level := 0) -> Array:
	var best := []
	var score := INF
	for e in edges.size():
		if not edges[e].box.grow(41.0).has_point(p):
			continue
		var spot := edges[e].road.track.locate(p, edges[e].from + edges[e].length() * 0.5, edges[e].length() * 0.5)
		if absf(spot.y) > 40.0 or edges[e].road.is_low(spot.x) != (level > 0 and lower[level - 1].sheltered(p)):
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


## Where a lane may lead: [edge, way, lane, joining track, metres along this lane
## where that begins, metres along the next where it ends] for each choice.
func onward(e: int, way: int, lane: int) -> Array:
	if network and _turns.is_empty():
		_find_turns()
	var key := Vector3i(e, way, lane)
	if not _turns.has(key):
		_turns[key] = _corners(e, way, lane)
	for choice: Array in _turns[key]:
		if choice.size() == 3:
			choice.append_array(_joined(edges[e].lanes[way][lane], edges[choice[0]].lanes[choice[1]][choice[2]]))
	return _turns[key]


func _corners(e: int, way: int, lane: int) -> Array:
	var choices := []
	var from: Track = edges[e].lanes[way][lane]
	var junction := edges[e].b if way == 0 else edges[e].a
	var going := from.heading(from.length)
	if junction >= 0:
		for arm: Array in junctions[junction].arms:
			var next := edges[arm[0]]
			if (arm[0] == e and arm[1] != way) or next.lanes[arm[1]].is_empty() or not next.road.kind.traffic or not next.flows[arm[1]]:
				continue
			var lanes: Array = next.lanes[arm[1]]
			var turn := going.angle_to((lanes[0] as Track).heading(0.0)) # right is positive
			var last: int = edges[e].lanes[way].size() - 1
			if (turn > 0.6 and lane != last) or (turn < -0.6 and lane != 0) or absf(turn) > SHARPEST:
				continue
			choices.append([arm[0], arm[1], mini(lane, lanes.size() - 1) if absf(turn) < 0.6 else (lanes.size() - 1 if turn > 0.0 else 0)])
	return choices


const SHARPEST := 2.25 # radians; nobody turns back on the spot

## All turns of real streets. Lanes that only lead to where nobody can go on
## from are left out, so that traffic never has to turn round.
func _find_turns() -> void:
	var into := {} # lane -> lanes that lead into it
	var open := []
	for e in edges.size():
		if not edges[e].road.kind.traffic:
			continue
		for way in 2:
			for lane in edges[e].lanes[way].size():
				var key := Vector3i(e, way, lane)
				_turns[key] = _fan(e, way, lane) if (edges[e].lanes[way][lane] as Track)._kinks(3.4).is_empty() else []
				for choice: Array in _turns[key]:
					into.get_or_add(Vector3i(choice[0], choice[1], choice[2]), []).append(key)
				if _turns[key].is_empty():
					open.append(key)
	while open:
		var ended: Vector3i = open.pop_back()
		for key: Vector3i in into.get(ended, []):
			var left: Array = _turns[key].filter(func(choice: Array) -> bool: return Vector3i(choice[0], choice[1], choice[2]) != ended)
			if left.is_empty() and _turns[key]:
				open.append(key)
			_turns[key] = left


## Can traffic use a lane, and go on from its end?
func is_through(e: int, way: int, lane: int) -> bool:
	if network and _turns.is_empty():
		_find_turns()
	return edges[e].road.kind.traffic and edges[e].flows[way] and (not network or not _turns[Vector3i(e, way, lane)].is_empty())


## The way from one lane into another. Where their ends are too close together or
## at too sharp an angle it leaves the one earlier and meets the other later, and
## it swings out wide where the straight way would cut across the pavement.
func _joined(from: Track, to: Track) -> Array:
	var best := []
	var least := INF
	for back: float in [0.0, 3.0, 6.0, 10.0, 15.0]:
		for fore: float in [0.0, 3.0, 6.0, 10.0, 15.0]:
			if back > from.length * 0.45 or fore > to.length * 0.45:
				continue
			for swing: float in [0.40, 0.55, 0.70]:
				var a := from.at(from.length - back)
				var b := to.at(fore)
				var going := from.heading(from.length - back)
				var leaving := to.heading(fore)
				var reach := a.distance_to(b) * swing
				var tightest := 0.0
				var over := 0.0 # metres that it leaves the road by
				var last := a
				var way := going
				for k in range(1, 9):
					var p := a.bezier_interpolate(a + going * reach, b - leaving * reach, b, k / 8.0)
					var step := p - last
					tightest = maxf(tightest, absf(way.angle_to(step)) / maxf(step.length(), 0.2))
					way = step
					last = p
					over = maxf(over, edge(p) + 1.4)
				var cost := maxf(tightest - 0.11, 0.0) * 40.0 + tightest + over * 2.0 + (back + fore) * 0.02
				if cost < least:
					least = cost
					best = [a, going, b, leaving, from.length - back, fore, swing]
				if tightest < 0.11 and over == 0.0:
					break
		if least < 0.2:
			break
	return [Track.turn_between(best[0], best[1], best[2], best[3], best[6]), best[4], best[5]]


## The same for real streets, where roads split and join at a slant: a lane goes
## on into the one it lines up with, and slip roads are reached from beside them.
func _fan(e: int, way: int, lane: int) -> Array:
	var choices := []
	var junction := edges[e].b if way == 0 else edges[e].a
	if junction < 0:
		return choices
	var lanes: Array = edges[e].lanes[way]
	var from: Track = lanes[lane]
	var going := from.heading(from.length)
	var right := Track.right_of(going)
	var here := from.at(from.length)
	var nearest := [] # the best shallow one, in case no other fits
	var least := [] # and the least sharp one, for the end of a road
	for arm: Array in junctions[junction].arms:
		var next := edges[arm[0]]
		var into: Array = next.lanes[arm[1]]
		if into.is_empty() or not next.road.kind.traffic or not next.flows[arm[1]] or arm[0] == e:
			continue
		var leaving := (into[0] as Track).heading(0.0)
		var turn := going.angle_to(leaving) # right is positive
		if absf(turn) > SHARPEST:
			continue
		if not least or absf(turn) < least[0]:
			least = [absf(turn), [arm[0], arm[1], into.size() - 1 - mini(lanes.size() - 1 - lane, into.size() - 1) if turn > 0.0 else mini(lane, into.size() - 1)]]
		if absf(turn) > 0.75:
			if lane == (lanes.size() - 1 if turn > 0.0 else 0):
				choices.append([arm[0], arm[1], into.size() - 1 if turn > 0.0 else 0])
			continue
		# How far to the side is each lane over there, seen from each lane here?
		var best := [INF, 0]
		var closest := INF
		for i in into.size():
			var start: Vector2 = into[i].at(0.0)
			var back := start - leaving * ((start - here).dot(going) / leaving.dot(going))
			var aside := (back - here).dot(right)
			if absf(aside) < best[0]:
				best = [absf(aside), i]
			for other: Track in lanes:
				closest = minf(closest, absf(aside - (other.at(other.length) - here).dot(right)))
		var way_in := [arm[0], arm[1], best[1]]
		if best[0] < 2.2 or best[0] < closest + 0.6:
			choices.append(way_in)
		elif not nearest or best[0] < nearest[0]:
			nearest = [best[0], way_in]
	if choices.is_empty() and least:
		choices.append(nearest[1] if nearest else least[1])
	return choices


# --- Ups and downs ----------------------------------------------------------------

const RELIEF_CELL := 2.0
const RELIEF_EASE := 14.0 # metres in which the end of a height line gives way to the ground around it

var relief: Image # height of the ground in metres, one pixel per 2 m; null where all is flat
var _heights := PackedFloat32Array()
var _wide := 0
var _land: Image # the hills before any road was laid; null on a map without
var _base: PackedFloat32Array # the hills with the roads on them, from which other heights count

## The lowest and the highest ground, metres.
func reaches() -> Vector2:
	var found := Vector2(-14.0, 14.0)
	for i in range(0, _heights.size(), 7):
		found = Vector2(minf(found.x, _heights[i] - 2.0), maxf(found.y, _heights[i] + 4.0))
	return found


## The map lists what lies higher or lower than the rest, later ones on top:
## {"line": [[x, z, height], ...], "wide": metres, "slope": metres} or
## {"area": [[x, z], ...], "height": metres, "slope": metres}.
## On hills such a height counts from the ground that is there. With "before" the roads do not follow it.
func _lay_relief(ground: Array, hills := {}) -> void:
	if ground.is_empty() and hills.is_empty():
		return
	_wide = int(size.x / RELIEF_CELL)
	var rows := int(size.y / RELIEF_CELL)
	if hills:
		_lay_hills(hills, rows)
		_raise(ground.filter(func(one: Dictionary) -> bool: return one.get("before", false)), rows)
		_level_roads(rows)
		_base = _heights
		for under in lower: # it knows only its own heights, which count from the same ground
			under._lay_relief([under.words.merged({"line": under.words.line.map(func(p: Array) -> Array: return [p[0], p[1], float(p[2]) + _soft(_base, Vector2(p[0], p[1]))]), "wide": float(under.words.wide) + 8.0, "leans": true}, true)])
		ground = ground.filter(func(one: Dictionary) -> bool: return not bool(one.get("before", false)))
	_raise(ground, rows)
	_base = PackedFloat32Array()
	if mouths.is_empty() and hills:
		relief = Image.create_from_data(_wide, rows, false, Image.FORMAT_RF, _heights.to_byte_array())
		return
	var pairs := PackedFloat32Array()
	pairs.resize(_heights.size() * 2)
	for i in _heights.size():
		pairs[i * 2] = _heights[i]
	for z in rows:
		for x in _wide:
			if sheltered(Vector2(x + 0.5, z + 0.5) * RELIEF_CELL - Vector2(size) * 0.5 + centre):
				pairs[(z * _wide + x) * 2 + 1] = 1.0
	relief = Image.create_from_data(_wide, rows, false, Image.FORMAT_RGF, pairs.to_byte_array())


## The lie of the land, from tools/import_heights.py: whole centimetres, each row as differences.
func _lay_hills(hills: Dictionary, rows: int) -> void:
	var raw := Marshalls.base64_to_raw(hills.data).decompress(int(hills.bytes), FileAccess.COMPRESSION_DEFLATE)
	var land := PackedFloat32Array()
	land.resize(int(hills.wide) * int(hills.tall))
	var run := 0
	for i in land.size():
		run = raw.decode_s16(i * 2) + (run if posmod(i, int(hills.wide)) else 0)
		land[i] = run * 0.01
	_land = Image.create_from_data(int(hills.wide), int(hills.tall), false, Image.FORMAT_RF, land.to_byte_array())
	_land.resize(_wide, rows, Image.INTERPOLATE_CUBIC)
	_heights = _land.get_data().to_float32_array()


## Roads lie level from side to side, on a shelf in the hillside: across a road the ground has
## the height of its middle, and beside it that gives way to the land. On a bridge the shelf is narrow.
func _level_roads(rows: int) -> void:
	const BLOCK := 32 # cells
	const SHELF := 13.0 # metres beside a road that lean on it
	const BRINK := 2.6 # the same on a bridge
	var before := _land.get_data().to_float32_array()
	var bridges := []
	for one: Array in map.data.get("bridges", []):
		bridges.append([Vector2(one[0], one[1]), float(one[2])])
	var across := ceili(_wide / float(BLOCK))
	var made := []
	made.resize(across * ceili(rows / float(BLOCK)))
	var corner := centre - Vector2(size) * 0.5
	var level := func(which: int) -> void:
		var first := Vector2i(posmod(which, across), floori(which / float(across))) * BLOCK
		var middle := corner + (Vector2(first) + Vector2.ONE * BLOCK * 0.5) * RELIEF_CELL
		var groups := {}
		for i: int in _near.get(Vector2i((middle / 64.0).floor()), []):
			var piece: Array = _segments[i]
			if Geometry2D.get_closest_point_to_segment(middle, piece[0], piece[1]).distance_to(middle) < float(piece[3]) + SHELF + BLOCK * RELIEF_CELL * 0.75:
				groups.get_or_add(piece[2], []).append(piece)
		var out := {}
		var gaps := bridges.filter(func(one: Array) -> bool: return middle.distance_to(one[0]) < float(one[1]) + 60.0)
		for y: int in range(first.y, mini(first.y + BLOCK, rows)) if groups else []:
			for x in range(first.x, mini(first.x + BLOCK, _wide)):
				var p := corner + Vector2(x + 0.5, y + 0.5) * RELIEF_CELL
				var shelf := SHELF
				for gap: Array in gaps:
					var long: float = gap[1]
					shelf = minf(shelf, lerpf(BRINK, SHELF, smoothstep(long, long + 14.0, p.distance_to(gap[0]))))
				var most := 0.0
				var sum := 0.0
				var weights := 0.0
				for r: int in groups:
					var least := INF
					var on := Vector2.ZERO
					for piece: Array in groups[r]:
						var q := Geometry2D.get_closest_point_to_segment(p, piece[0], piece[1])
						var d := q.distance_squared_to(p)
						if d < least:
							least = d
							on = q
					var beside := sqrt(least) - roads[r].half
					if beside > shelf:
						continue
					var share := 1.0 - smoothstep(minf(3.0, shelf * 0.6), shelf, beside)
					var weight := share / maxf(least, 0.25) ** 1.5
					sum += weight * _soft(before, on)
					weights += weight
					most = maxf(most, share)
				if weights > 0.0:
					out[y * _wide + x] = lerpf(_heights[y * _wide + x], sum / weights, most)
		made[which] = out
	var work := WorkerThreadPool.add_group_task(level, made.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	for out: Dictionary in made:
		for i: int in out:
			_heights[i] = out[i]
	# Where roads of different heights come together that leaves kinks; a wheel would feel them.
	var bell := PackedFloat32Array()
	for y in range(-3, 4):
		for x in range(-3, 4):
			bell.append(exp(-(x * x + y * y) * RELIEF_CELL * RELIEF_CELL / 18.0))
	var whole := 0.0
	for share in bell:
		whole += share
	var rough := _heights
	var smooth := func(which: int) -> void:
		var out: Dictionary = made[which]
		for i: int in out:
			if i < _wide * 3 or i >= _wide * (rows - 3):
				continue
			var sum := 0.0
			for y in 7:
				for x in 7:
					sum += bell[y * 7 + x] * rough[i + (y - 3) * _wide + x - 3]
			out[i] = sum / whole
	work = WorkerThreadPool.add_group_task(smooth, made.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	for out: Dictionary in made:
		for i: int in out:
			_heights[i] = out[i]


func _raise(ground: Array, rows: int) -> void:
	if ground.is_empty() and _heights:
		return
	var shapes := []
	for one: Dictionary in ground:
		var points := PackedVector2Array()
		var tall := PackedFloat32Array()
		for p: Array in one.get("line", one.get("area", [])):
			points.append(Vector2(p[0], p[1]))
			tall.append(p[2] if p.size() > 2 else one.get("height", 0.0))
		var wide: float = one.get("wide", 0.0)
		var slope: float = maxf(one.get("slope", 4.0), RELIEF_CELL)
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		shapes.append([points, tall, wide, slope, box.grow(maxf(wide + slope, RELIEF_EASE)), one.has("area"), _rounded(points, tall, one.get("leans", false)),
			one.get("sheer", [false, false]).map(func(sheer: bool) -> float: return RELIEF_CELL if sheer else RELIEF_EASE)])
	var bands := []
	bands.resize(rows)
	var work := WorkerThreadPool.add_group_task(func(row: int) -> void: bands[row] = _relief_row(row, shapes), rows, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	_heights.clear()
	for band: PackedFloat32Array in bands:
		_heights.append_array(band)


## How steep a height line is at each of its points, so that it runs through them all as
## one smooth curve without waves in between. It starts and ends level unless it `leans`.
static func _rounded(points: PackedVector2Array, tall: PackedFloat32Array, leans := false) -> PackedFloat32Array:
	var steep := PackedFloat32Array()
	steep.resize(points.size())
	for i in range(1, points.size() - 1):
		var here := points[i].distance_to(points[i - 1])
		var next := points[i + 1].distance_to(points[i])
		var a := (tall[i] - tall[i - 1]) / maxf(here, 0.01)
		var b := (tall[i + 1] - tall[i]) / maxf(next, 0.01)
		if a * b > 0.0:
			var w := 2.0 * next + here
			var v := next + 2.0 * here
			steep[i] = (w + v) / (w / a + v / b)
	if leans and points.size() > 1:
		var n := points.size() - 1
		if tall[0] != 0.0:
			steep[0] = (tall[1] - tall[0]) / maxf(points[1].distance_to(points[0]), 0.01)
		if tall[n] != 0.0:
			steep[n] = (tall[n] - tall[n - 1]) / maxf(points[n].distance_to(points[n - 1]), 0.01)
	return steep


func _relief_row(row: int, shapes: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var base: PackedFloat32Array
	if _land:
		out = _heights.slice(row * _wide, (row + 1) * _wide)
		base = _base if _base else _heights
	else:
		out.resize(_wide)
	var z := (row + 0.5) * RELIEF_CELL - size.y * 0.5 + centre.y
	var west := size.x * 0.5 - centre.x
	for shape: Array in shapes:
		var box: Rect2 = shape[4]
		if z < box.position.y or z > box.end.y:
			continue
		var points: PackedVector2Array = shape[0]
		var tall: PackedFloat32Array = shape[1]
		var wide: float = shape[2]
		var slope: float = shape[3]
		var is_area: bool = shape[5]
		var steep: PackedFloat32Array = shape[6]
		var ease_at: Array = shape[7]
		for x in range(maxi(int((box.position.x + west) / RELIEF_CELL), 0), mini(int((box.end.x + west) / RELIEF_CELL) + 1, _wide)):
			var p := Vector2((x + 0.5) * RELIEF_CELL - west, z)
			var away := INF
			var height := tall[0]
			var count := points.size()
			# Past a square end only the last piece counts, or the pieces before it would round it off.
			var before := false
			var past := false
			if not is_area:
				var near := wide + slope + RELIEF_EASE
				before = (p - points[0]).dot(points[1] - points[0]) < 0.0 and p.distance_to(points[0]) < near
				past = (p - points[-1]).dot(points[-1] - points[-2]) > 0.0 and p.distance_to(points[-1]) < near
			for i in (count if is_area else count - 1):
				if before and i > 0 and points[i].distance_to(points[0]) < wide * 1.5:
					continue
				if past and i < count - 2 and points[i + 1].distance_to(points[-1]) < wide * 1.5:
					continue
				var a := points[i]
				var ab := points[posmod(i + 1, count)] - a
				var raw := (p - a).dot(ab) / maxf(ab.length_squared(), 0.001)
				var t := clampf(raw, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				if not is_area and (i == 0 and raw < 0.0 or i == count - 2 and raw > 1.0):
					# It ends square, and eases into what comes next.
					var over := (absf(raw - t)) * ab.length()
					d = maxf(p.distance_to(a + ab * raw), wide + over * slope / float(ease_at[0 if raw < 0.0 else 1]))
				if d < away:
					away = d
					if is_area:
						height = lerpf(tall[i], tall[posmod(i + 1, count)], t)
					else:
						var long := ab.length()
						height = tall[i] * (1.0 + 2.0 * t) * (1.0 - t) * (1.0 - t) + tall[i + 1] * t * t * (3.0 - 2.0 * t) + long * t * (1.0 - t) * (steep[i] * (1.0 - t) - steep[i + 1] * t)
			if is_area:
				if Geometry2D.is_point_in_polygon(p, points):
					away = 0.0
			away -= wide
			if away < slope:
				out[x] = lerpf(height + (base[row * _wide + x] if _land else 0.0), out[x], smoothstep(0.0, slope, away))
	return out


## How far a place lies outside of a mouth, along the road, and how far to its side. A mouth is [where, which way out, half width].
static func _past(mouth: Array, p: Vector2) -> float:
	var at: Vector2 = mouth[0]
	var out: Vector2 = mouth[1]
	return (p - at).dot(out)


static func _beside(mouth: Array, p: Vector2) -> float:
	var at: Vector2 = mouth[0]
	var out: Vector2 = mouth[1]
	return (p - at).cross(out)


## Is this under another road, where no snow falls?
func sheltered(p: Vector2, level := 0) -> bool:
	if level > 0:
		return lower[level - 1].sheltered(p)
	return not mouths.is_empty() and mouths.all(func(mouth: Array) -> bool: return _past(mouth, p) < 0.0 and absf(_beside(mouth, p)) < float(mouth[2]) + 6.0)


## Is this the open end of a road that runs under others, where the lower ground shows?
func open_at(p: Vector2) -> bool:
	for mouth: Array in mouths:
		var out := (p - (mouth[0] as Vector2)).dot(mouth[1])
		if out > 0.0 and out < mouth[3] and absf((p - (mouth[0] as Vector2)).cross(mouth[1])) < mouth[2]:
			return true
	return false


## Does something that runs this way go under the others here, or into the cutting right before?
func dives(p: Vector2, along: Vector2) -> bool:
	for under in lower:
		if absf(along.normalized().dot(under.mouths[0][1])) > 0.7 and under.mouths.all(func(mouth: Array) -> bool: return (p - (mouth[0] as Vector2)).dot(mouth[1]) < float(mouth[3]) and absf((p - (mouth[0] as Vector2)).cross(mouth[1])) < float(mouth[2]) + 2.0):
			return true
	return false


## Height of the ground, metres. A soft curve through the cells, so no wheel feels where one ends.
func height(p: Vector2, level := 0) -> float:
	if level > 0:
		return lower[level - 1].height(p)
	return _soft(_heights, p) if relief else 0.0


func _soft(from: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf((p.x - centre.x + size.x * 0.5) / RELIEF_CELL, 1.0, _wide - 1.001)
	var y := clampf((p.y - centre.y + size.y * 0.5) / RELIEF_CELL, 1.0, size.y / RELIEF_CELL - 1.001)
	var i := (int(y) - 1) * _wide + int(x) - 1
	var fx := x - int(x)
	var fy := y - int(y)
	var a := 0.5 * (1.0 - fx) * (1.0 - fx)
	var c := 0.5 * fx * fx
	var b := 1.0 - a - c
	var top := from[i] * a + from[i + 1] * b + from[i + 2] * c
	i += _wide
	var middle := from[i] * a + from[i + 1] * b + from[i + 2] * c
	i += _wide
	var low := from[i] * a + from[i + 1] * b + from[i + 2] * c
	return top * 0.5 * (1.0 - fy) * (1.0 - fy) + middle * (0.5 + fy - fy * fy) + low * 0.5 * fy * fy


## Which way is up, and how steeply: metres of climb for each metre east and south.
func climb(p: Vector2, level := 0) -> Vector2:
	if level > 0:
		return lower[level - 1].climb(p)
	if not relief:
		return Vector2.ZERO
	return Vector2(height(p + Vector2(1.4, 0)) - height(p - Vector2(1.4, 0)), height(p + Vector2(0, 1.4)) - height(p - Vector2(0, 1.4))) / 2.8


## Put something that stands on flat ground onto the real one, tilted as it lies.
func settle(place: Transform3D, level := 0) -> Transform3D:
	if level > 0:
		return lower[level - 1].settle(place)
	if not relief:
		return place
	var p := Vector2(place.origin.x, place.origin.z)
	var up := climb(p)
	var tilt := Basis(Quaternion(Vector3.UP, Vector3(-up.x, 1.0, -up.y).normalized()))
	return Transform3D(tilt * place.basis, place.origin + Vector3(0, height(p), 0))
