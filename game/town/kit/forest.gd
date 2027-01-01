class_name KitForest
extends RefCounted
## The forest beside the roads: tall pines, spruces, birches and grey broadleaf trees, what grows
## under them, and behind them whole tree lines on strips, so that no gap ever shows the plain.
##   fill(rows)          along lines, such as the edge of a road
##   woods(areas, ...)   whole areas, but only where one sees them from a road
##   put(kind, place)    single trees: pine, spruce, birch, broadleaf, young_spruce, shrub, grass,
##                       reeds, fallen_trunk
##   finish()            hands it all to the town
## Trees stand on fixed spots that lie evenly but irregularly on the ground, so belts that
## overlap never plant twice. ForestStock grows the trees themselves.

const CELL := Town.CELL
const PART := 16.0 # metres of the squares in which Taken is asked what stands near
const STEP := 8.0 # metres between the points of a line and of a tree line
const NEAR := 12.0 # so deep into the wood the finer trees stand
const KEEP := 3.5 # metres to the edge of any road
const FINE := 125.0 # finer trees are drawn up to here; measured to the middle of a cell, so 80 at the least
const HAZY := 232.0 # the cheap ones; beyond that a cell is one draw call of pictures
const LOW := 150.0 # bushes and young trees
const TUFTS := 100.0 # grass
const DARK := 104.0 # shadows of the first row: 60 m, and half a cell
const SIGHT := 72.0 # deeper in a wood nobody sees anything
const FRONT := 6.5 # metres from a road within which Taken hears of a trunk

const USUAL := {"side": 0, "from": 5.0, "deep": 36.0, "mix": {"pine": 0.4, "spruce": 0.35, "birch": 0.25}, "dense": 0.55, "tall": 1.0, "under": 0.4, "wall": true, "plain": false,
	"low": {"grass": 0.42, "shrub": 0.30, "young_spruce": 0.24, "fallen_trunk": 0.03}}

## Its first mesh, how many there are, metres its crown needs around the trunk, which shadow it throws.
const TREES := {"pine": [ForestStock.PINE, 4, 1.2, 0], "spruce": [ForestStock.SPRUCE, 3, 2.3, 1], "birch": [ForestStock.BIRCH, 3, 1.0, 2], "broadleaf": [ForestStock.LEAF, 2, 1.4, 2]}
const PLANTS := {"young_spruce": [ForestStock.YOUNG, 2, 1.0], "shrub": [ForestStock.SHRUB, 2, 1.0], "grass": [ForestStock.GRASS, 1, 0.6], "reeds": [ForestStock.REEDS, 1, 0.6], "fallen_trunk": [ForestStock.FALLEN, 1, 2.0]}
# The same by number, for the threads, which need to know the type of every value (memory/godot-threads.md)
const TREE_MESH: Array[int] = [ForestStock.PINE, ForestStock.SPRUCE, ForestStock.BIRCH, ForestStock.LEAF]
const TREE_MANY: Array[int] = [4, 3, 3, 2]
const TREE_ROOM: Array[float] = [1.2, 2.3, 1.0, 1.4]
const TREE_SHADE: Array[int] = [0, 1, 2, 2]
const TREE_HAZE: Array[float] = [0.95, 0.88, 0.78, 0.76] # how much of the height of a tree line
const PICTURES: Array[int] = [0, 1, 2, 2] # in ForestStock.lines
const PLANT_MESH: Array[int] = [ForestStock.YOUNG, ForestStock.SHRUB, ForestStock.GRASS, ForestStock.REEDS, ForestStock.FALLEN]
const PLANT_MANY: Array[int] = [2, 2, 1, 1, 1]
const PLANT_ROOM: Array[float] = [1.0, 1.0, 0.6, 0.6, 2.0]
const GROUND := {"pine": Vector3(5.0, 5.0, 22.0), "spruce": Vector3(5.6, 5.6, 18.0), "birch": Vector3(5.0, 5.0, 16.0), "broadleaf": Vector3(8.0, 8.0, 15.5), "young_spruce": Vector3(2.0, 2.0, 3.0), "shrub": Vector3(2.6, 2.6, 2.0),
	"grass": Vector3(2.6, 2.6, 1.0), "reeds": Vector3(2.4, 2.4, 2.1), "fallen_trunk": Vector3(1.6, 12.0, 0.8)}

## How much room is left around other things that stand on the ground.
const ROOM := {"house": 2.6, "roof": 2.6, "deck": 2.6, "porch": 2.6, "wall": 0.9, "lamp": 2.0, "post": 1.4, "prop": 1.4, "car": 1.6, "rail": 3.0, "tree": 1.3}

var town: Town
var plan: TownPlan
var stock := ForestStock.new()
var told := 0 # trunks that Taken has heard of

var _clumps := FastNoiseLite.new() # thicker and thinner, and which kinds keep together
var _cells := {} # CELL cell -> Grown
var _strips := {} # CELL cell -> Strip
var _all: Array[Belt] = []
var _stands := {} # PART cell -> Stand
var _asked := 0 # so many things of Taken are in there
var _roads := {} # PART cell within SIGHT of a road -> the nearest point on one, and half its width


class Belt:
	var line: PackedVector2Array
	var out: PackedVector2Array # to the right of it, smoothed
	var ring: PackedVector2Array # an area, instead of a line
	var side: float
	var from: float
	var deep: float
	var dense: float
	var tall: float
	var under: float
	var wall: bool
	var plain: bool # flat ground without roads
	var salt: float
	var pieces: PackedInt32Array # of the line, that matter to a cell
	# What grows there: numbers in TREES and in PLANTS, how much of each, and where in the noise it thrives.
	var kinds: PackedInt32Array
	var shares: PackedFloat32Array
	var waves: PackedFloat32Array
	var low_kinds: PackedInt32Array
	var low_shares: PackedFloat32Array
	var low_waves: PackedFloat32Array
	var mostly := -1 # the kind that prevails

	func copy() -> Belt:
		var made := Belt.new()
		for named: StringName in [&"side", &"from", &"deep", &"dense", &"tall", &"under", &"plain", &"mostly"]:
			made[named] = self[named]
		for named: StringName in [&"line", &"ring", &"kinds", &"shares", &"waves", &"low_kinds", &"low_shares", &"low_waves"]:
			made[named] = self[named].duplicate()
		return made


class Grown:
	var fine: Array[PackedFloat32Array] = [] # by mesh
	var deep: Array[PackedFloat32Array] = [] # the same, further from the road: always the cheap ones
	var hazy := PackedFloat32Array() # all of them once more, with which picture they show
	var low: Array[PackedFloat32Array] = [] # by mesh from YOUNG on
	var dark: Array[PackedFloat32Array] = [] # by shadow
	var trunks := PackedVector2Array()
	var used := PackedByteArray() # spots with a tree
	var used_low := PackedByteArray()
	var laid := PackedByteArray() # spots about which some row has decided: woods() leaves them alone
	var laid_low := PackedByteArray()
	var box := AABB()

	func _init(spots: int) -> void:
		fine.resize(ForestStock.CHEAP)
		deep.resize(ForestStock.CHEAP)
		low.resize(ForestStock.SHADE - ForestStock.YOUNG)
		dark.resize(3)
		for one: PackedByteArray in [used, used_low, laid, laid_low]:
			one.resize(spots)


## What stands in one PART square, as Taken knows it.
class Stand:
	var ends := PackedVector2Array() # two for every side of an outline
	var room := PackedFloat32Array() # how far to keep from each
	var inside: Array[PackedVector2Array] = [] # and what one cannot stand in either


class Strip:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()


func _init(on: Town) -> void:
	town = on
	plan = on.plan
	_clumps.seed = 5
	_clumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_clumps.frequency = 0.035
	_clumps.fractal_octaves = 2


static func ground(kind: String, options := {}) -> Vector3:
	return GROUND.get(kind, Vector3.ONE) * options.get("size", 1.0)


## A single plant. options: size, variant, shadow (false for one that stands far from the road),
## fine (false for the cheap copy only).
func put(kind: String, place: Transform3D, options := {}) -> void:
	var size: float = options.get("size", 1.0)
	place.basis = place.basis.scaled_local(Vector3.ONE * size)
	var grown := _grown(Vector2i((Vector2(place.origin.x, place.origin.z) / CELL).floor()))
	var row := _floats(place)
	if TREES.has(kind):
		var about: Array = TREES[kind]
		var mesh: int = about[0] + posmod(options.get("variant", hash(place.origin.round())), about[1])
		(grown.fine if options.get("fine", true) else grown.deep)[mesh].append_array(row)
		grown.hazy.append_array(_piece_of(TREES.keys().find(kind), Vector2(place.origin.x, place.origin.z), place.origin.y, place.basis.x / size, size))
		if options.get("shadow", true):
			grown.dark[about[3]].append_array(row)
	elif PLANTS.has(kind):
		var about: Array = PLANTS[kind]
		grown.low[about[0] + posmod(options.get("variant", hash(place.origin.round())), about[1]) - ForestStock.YOUNG].append_array(row)
	else:
		push_error("KitForest: no kind '%s'" % kind)
		return
	_reach(grown, place.origin)


## A tree in the haze: a piece of a tree line, eight of which there are.
static func _piece_of(kind: int, p: Vector2, tall: float, way: Vector3, size: float) -> PackedFloat32Array:
	var x := way.x * ForestStock.SLICE
	var z := -way.z * ForestStock.SLICE
	return PackedFloat32Array([x, 0.0, z, p.x, 0.0, ForestStock.LINE_TALL * TREE_HAZE[kind] * size, 0.0, tall, -z, 0.0, x, p.y, floorf(fposmod(p.x * 0.37 + p.y * 0.61, 1.0) * 8.0) / 8.0, PICTURES[kind], 0.9 if kind > 1 else 0.2, 1.0])


static func _floats(place: Transform3D) -> PackedFloat32Array:
	var b := place.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, place.origin.x, b.x.y, b.y.y, b.z.y, place.origin.y, b.x.z, b.y.z, b.z.z, place.origin.z])


func _grown(cell: Vector2i) -> Grown:
	if not _cells.has(cell):
		_cells[cell] = Grown.new(stock.spots.size())
	return _cells[cell]


static func _reach(grown: Grown, at: Vector3) -> void:
	var box := AABB(at - Vector3(4, 1, 4), Vector3(8, 28, 8))
	grown.box = grown.box.merge(box) if grown.box.size.y > 0.0 else box


# --- Laying out ---------------------------------------------------------------------

## Trees along lines. To be awaited: a picture may be drawn now and then. See USUAL for what a row may say and what it means if it does not.
func fill(rows: Array) -> void:
	var belts: Array[Belt] = []
	for row: Dictionary in rows:
		var belt := _belt(row)
		belt.line = _even(PackedVector2Array(row.line))
		if belt.line.size() < 2:
			continue
		for i in belt.line.size():
			var f := (belt.line[mini(i + 2, belt.line.size() - 1)] - belt.line[maxi(i - 2, 0)]).normalized()
			belt.out.append(Vector2(-f.y, f.x))
		belts.append(belt)
	var cells := {} # which belts, and which pieces of their lines, matter to a cell
	for number in belts.size():
		var belt := belts[number]
		var far := belt.from + belt.deep + 1.0
		for i in belt.line.size() - 1:
			var a := belt.line[i]
			var b := belt.line[i + 1]
			var box := Rect2(a, Vector2.ZERO).expand(b)
			for side: float in ([-1.0, 1.0] if belt.side == 0.0 else [belt.side]):
				box = box.expand(a + belt.out[i] * far * side).expand(b + belt.out[i + 1] * far * side)
			_mark(cells, box, number, i)
	await _plant(belts, cells)
	var jobs := [] # tree lines, long ones in pieces
	for belt in belts:
		if belt.wall:
			for i in range(0, belt.line.size() - 1, 40):
				for side: float in ([-1.0, 1.0] if belt.side == 0.0 else [belt.side]):
					jobs.append([belt, i, mini(i + 40, belt.line.size() - 1), side])
	await _raise(jobs, func(job: Array) -> Dictionary: return _line_up(job[0], job[1], job[2], job[3]))


## Trees all over areas, up to SIGHT from a road. options: as for a row of fill(), without its line.
func woods(areas: Array[PackedVector2Array], options := {}) -> void:
	var belts: Array[Belt] = []
	var cells := {}
	var parts := []
	for ring in areas:
		if ring.size() < 3:
			continue
		var belt := _belt(options)
		belt.ring = ring
		belt.deep = SIGHT
		belts.append(belt)
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		if not belt.plain:
			await _find_roads()
		for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			await town.rest()
			for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
				var near := belt.plain
				for k in 16:
					var part := Vector2i(x, y) * 4 + Vector2i(k % 4, k / 4)
					if _roads.has(part):
						near = true
						if belt.wall:
							parts.append([belt, part])
				if near:
					cells.get_or_add(Vector2i(x, y), {}).get_or_add(belts.size() - 1, PackedInt32Array())
	await _plant(belts, cells)
	var jobs := []
	for i in range(0, parts.size(), 64):
		jobs.append(parts.slice(i, i + 64))
	await _raise(jobs, _line_far)


## The edge of the road that runs under a line, on one side of it (-1 or 1): the `line` for a row whose
## `from` is to count from the edge.
static func beside(on: TownPlan, line: PackedVector2Array, side: float) -> PackedVector2Array:
	var points := _even(line)
	var wide := PackedFloat32Array()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var out := Vector2(-way.y, way.x) * side
		var off := 1.0
		while off < 16.0 and on.edge(points[i] + out * off) < 0.0:
			off += 0.5
		wide.append(off)
	var made := PackedVector2Array()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var some := [wide[maxi(i - 1, 0)], wide[i], wide[mini(i + 1, points.size() - 1)]]
		some.sort() # the middle one: a side road that opens for one step does not count
		made.append(points[i] + Vector2(-way.y, way.x) * side * some[1])
	return made


func _belt(row: Dictionary) -> Belt:
	var all := USUAL.merged(row, true)
	var belt := Belt.new()
	belt.side = signf(all.side)
	belt.from = all.from
	belt.deep = all.deep
	belt.dense = clampf(all.dense, 0.0, 1.0)
	belt.tall = all.tall
	belt.under = clampf(all.under, 0.0, 1.0)
	belt.wall = all.wall
	belt.plain = all.plain
	belt.salt = _all.size() * 0.37
	belt.kinds = _numbers(all.mix, TREES)
	belt.low_kinds = _numbers(all.low, PLANTS)
	for kind in belt.kinds:
		belt.shares.append(all.mix[TREES.keys()[kind]])
		belt.waves.append(belt.waves.size() * 2.4 + 0.5)
	for kind in belt.low_kinds:
		belt.low_shares.append(all.low[PLANTS.keys()[kind]])
		belt.low_waves.append(belt.low_waves.size() * 2.4 + 0.5)
	var sum := 0.0
	for share in belt.shares:
		sum += share
	for i in belt.kinds.size():
		if belt.shares[i] > sum * 0.35 and (belt.mostly < 0 or belt.shares[i] > all.mix[TREES.keys()[belt.mostly]]):
			belt.mostly = belt.kinds[i]
	_all.append(belt)
	return belt


static func _numbers(mix: Dictionary, of: Dictionary) -> PackedInt32Array:
	var made := PackedInt32Array()
	for kind: String in mix:
		if not of.has(kind):
			push_error("KitForest: no kind '%s' in a mix" % kind)
		elif mix[kind] > 0.0:
			made.append(of.keys().find(kind))
	return made


static func _even(line: PackedVector2Array) -> PackedVector2Array:
	var made := PackedVector2Array([line[0]]) if line else PackedVector2Array()
	var left := STEP
	for i in range(1, line.size()):
		var a := line[i - 1]
		var long := a.distance_to(line[i])
		var u := left
		while u < long:
			made.append(a.lerp(line[i], u / long))
			u += STEP
		left = u - long
	if line.size() > 1 and made[-1].distance_to(line[-1]) > 1.0:
		made.append(line[-1])
	return made


static func _mark(cells: Dictionary, box: Rect2, number: int, piece: int) -> void:
	for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			cells.get_or_add(Vector2i(x, y), {}).get_or_add(number, PackedInt32Array()).append(piece)


func _plant(belts: Array[Belt], cells: Dictionary) -> void:
	var keys := cells.keys()
	var grown: Array[Grown] = []
	for key: Vector2i in keys:
		grown.append(_grown(key))
	if keys.is_empty():
		return
	_look_around()
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: _strew(keys[i], grown[i], belts, cells[keys[i]]), keys.size(), -1, true)
	await town.rest_until_done(work)
	for one in grown:
		await town.rest()
		for p in one.trunks:
			town.taken.note("tree", "tree", PackedVector2Array([p + Vector2(-0.2, -0.2), p + Vector2(0.2, -0.2), p + Vector2(0.2, 0.2), p + Vector2(-0.2, 0.2)]), 0.0, 2.2)
		told += one.trunks.size()
		one.trunks.clear()
	_asked = town.taken.things.size() # its own trunks keep apart by themselves


## Sorts what is new in Taken into squares, once and before the threads start.
func _look_around() -> void:
	for number in range(_asked, town.taken.things.size()):
		var one := town.taken.things[number]
		if one.level != 0 or not ROOM.has(one.what):
			continue
		var room: float = ROOM[one.what]
		var solid := one.what in ["house", "roof", "deck", "porch"]
		var box := one.box.grow(room + 1.1)
		for y in range(floori(box.position.y / PART), floori(box.end.y / PART) + 1):
			for x in range(floori(box.position.x / PART), floori(box.end.x / PART) + 1):
				var stand: Stand = _stands.get_or_add(Vector2i(x, y), null)
				if stand == null:
					stand = Stand.new()
					_stands[Vector2i(x, y)] = stand
				for i in one.ring.size():
					stand.ends.append(one.ring[i])
					stand.ends.append(one.ring[(i + 1) % one.ring.size()])
					stand.room.append(room)
				if solid:
					stand.inside.append(one.ring)
	_asked = town.taken.things.size()


## Metres from a belt's line, or from a road for an area, to every spot of a cell; INF where the belt does not reach.
func _depths(belt: Belt, pieces: PackedInt32Array, corner: Vector2, spots: PackedVector2Array) -> PackedFloat32Array:
	var made := PackedFloat32Array()
	made.resize(spots.size())
	made.fill(INF)
	var far := belt.from + belt.deep
	const HALF := PART * 0.7072
	if belt.ring:
		var ring := belt.ring.duplicate()
		var near := PackedVector3Array()
		var first := Vector2i((corner / PART).floor())
		for k in 16:
			near.append(_roads.get(first + Vector2i(k & 3, k >> 2), Vector3.INF))
		for i in spots.size():
			var spot := spots[i]
			var road := near[int(spot.x / PART) + int(spot.y / PART) * 4]
			var p := corner + spot
			if (belt.plain or road != Vector3.INF) and Geometry2D.is_point_in_polygon(p, ring):
				var d := belt.from
				if not belt.plain:
					d = plan.edge(p)
					if d > TownPlan.FAR - 0.5:
						d = maxf(p.distance_to(Vector2(road.x, road.y)) - road.z, TownPlan.FAR - 0.5)
				if d <= far:
					made[i] = d
		return made
	var line := belt.line
	var side := belt.side
	var last := line.size() - 2
	var from := PackedVector2Array()
	var along := PackedVector2Array()
	var long := PackedFloat32Array()
	for i in pieces:
		from.append(line[i] - corner)
		along.append(line[i + 1] - line[i])
		long.append(along[-1].length_squared())
	var close: Array[PackedInt32Array] = [] # the pieces that may be the nearest one for a square of the cell
	for k in 16:
		var middle := Vector2((k & 3) + 0.5, (k >> 2) + 0.5) * PART
		var away := PackedFloat32Array()
		var least := far + HALF
		for n in from.size():
			away.append(middle.distance_to(from[n] + along[n] * clampf((middle - from[n]).dot(along[n]) / long[n], 0.0, 1.0)))
			least = minf(least, away[n])
		var some := PackedInt32Array()
		if least < far + HALF:
			for n in from.size():
				if away[n] <= least + 2.0 * HALF:
					some.append(n)
		close.append(some)
	for i in spots.size():
		var p := spots[i]
		var best := INF
		var on := 0.0
		for n in close[int(p.x / PART) + int(p.y / PART) * 4]:
			var to := p - from[n]
			var way := along[n]
			var t := to.dot(way) / long[n]
			var d := to.length_squared() if t <= 0.0 else (to - way).length_squared() if t >= 1.0 else to.length_squared() - t * t * long[n]
			if d < best:
				best = d
				on = way.cross(to)
				if (t < 0.0 and pieces[n] == 0) or (t > 1.0 and pieces[n] == last):
					on = INF # before its beginning or beyond its end
		if best < far * far and on != INF and on * side >= 0.0:
			made[i] = sqrt(best)
	return made


## All trees of one cell. Runs on many threads at once: it reads the plan and changes only its own things.
## Threads that so much as read the same array or object count its users and wait for each other over that,
## which once made fifteen of them slower than one. So this takes its own copy of everything first.
func _strew(cell: Vector2i, grown: Grown, belts: Array[Belt], wanted: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	var corner := Vector2(cell) * CELL
	var land := plan
	var clumps := _clumps
	var salt := hash(cell)
	var own: Array[Belt] = []
	var most := 0.0
	var most_low := 0.0
	for number: int in wanted:
		var belt := belts[number].copy()
		belt.pieces = wanted[number]
		own.append(belt)
		most = maxf(most, belt.dense if belt.kinds else 0.0)
		most_low = maxf(most_low, belt.under if belt.low_kinds else 0.0)
	var stands: Array[Stand] = []
	var first := Vector2i((corner / PART).floor())
	for k in 16:
		var stand: Stand = _stands.get(first + Vector2i(k & 3, k >> 2))
		var mine: Stand = null
		if stand:
			mine = Stand.new()
			mine.ends = stand.ends.duplicate()
			mine.room = stand.room.duplicate()
			for ring in stand.inside:
				mine.inside.append(ring.duplicate())
		stands.append(mine)
	var low := Vector3.INF
	var high := -Vector3.INF
	# Two shapes of the kinds that prevail and one of the others are enough for a cell, and cost less.
	dice.seed = salt
	var shape := PackedInt32Array()
	var other := PackedInt32Array()
	for kind in TREE_MANY.size():
		shape.append(TREE_MESH[kind] + posmod(dice.randi(), TREE_MANY[kind]))
		other.append(TREE_MESH[kind] + posmod(shape[kind] - TREE_MESH[kind] + 1 + posmod(dice.randi(), TREE_MANY[kind] - 1), TREE_MANY[kind]))

	var spots := stock.spots.duplicate()
	var many := spots.size()
	var depth: Array[PackedFloat32Array] = []
	for belt in own:
		depth.append(_depths(belt, belt.pieces, corner, spots))
	for i in many if most > 0.0 else 0:
		if grown.used[i]:
			continue
		var p := corner + spots[i]
		var clump := INF
		var edge := INF
		for n in own.size():
			var d := depth[n][i]
			var belt := own[n]
			if d == INF or d < belt.from or not belt.kinds or belt.ring and grown.laid[i]:
				continue
			if clump == INF:
				clump = clumps.get_noise_2dv(p)
				dice.seed = salt + i * 7919
			if i > many * belt.dense * (1.0 + 1.3 * clump) * (1.0 + 0.9 * smoothstep(4.5, 2.0, d - belt.from)):
				continue
			if edge == INF and not belt.plain:
				edge = land.edge(p)
			if edge < KEEP:
				break
			var kind := _pick(belt.kinds, belt.shares, belt.waves, clumps.get_noise_2d(p.x * 0.6 + 900.0, p.y * 0.6), dice)
			var size := belt.tall * dice.randf_range(0.80, 1.14) * (dice.randf_range(0.5, 0.75) if dice.randf() < 0.13 else 1.0)
			var room := TREE_ROOM[kind] * size
			if edge < 1.9 + room:
				continue
			var stand := stands[int(spots[i].x / PART) + int(spots[i].y / PART) * 4]
			if stand and not belt.plain and not _is_free(p, room, stand):
				break
			grown.used[i] = 1
			var turn := dice.randf() * TAU
			var x := cos(turn) * size
			var z := sin(turn) * size
			var tall := 0.0 if belt.plain else land.height(p)
			var row := PackedFloat32Array([x, dice.randfn(0.0, 0.016) * size, z, p.x, 0.0, size, 0.0, tall, -z, dice.randfn(0.0, 0.016) * size, x, p.y])
			var mesh := other[kind] if dice.randf() < 0.45 and belt.mostly == kind else shape[kind]
			grown.hazy.append_array(_piece_of(kind, p, tall, Vector3(cos(turn), 0, -sin(turn)), size))
			low = low.min(Vector3(p.x, tall, p.y))
			high = high.max(Vector3(p.x, tall, p.y))
			if d - belt.from < NEAR or edge < NEAR + KEEP:
				grown.fine[mesh].append_array(row)
				if d - belt.from < 5.0 or edge < 9.0:
					grown.dark[TREE_SHADE[kind]].append_array(row)
				if edge < FRONT:
					grown.trunks.append(p)
			else:
				grown.deep[mesh].append_array(row)
			break
	for n in own.size():
		if own[n].ring.is_empty():
			for i in many:
				if depth[n][i] != INF:
					grown.laid[i] = 1

	for i in many: # the same spots, turned round
		spots[i] = Vector2(spots[i].y, CELL - 0.001 - spots[i].x)
	for n in own.size():
		depth[n] = _depths(own[n], own[n].pieces, corner, spots)
	for i in many if most_low > 0.0 else 0:
		if grown.used_low[i]:
			continue
		var p := corner + spots[i]
		var clump := INF
		var edge := INF
		for n in own.size():
			var d := depth[n][i]
			var belt := own[n]
			if d == INF or d < belt.from - 1.5 or d > belt.from + 17.0 or not belt.low_kinds or belt.ring and grown.laid_low[i]:
				continue
			if clump == INF:
				clump = clumps.get_noise_2d(p.x * 1.7 - 300.0, p.y * 1.7)
				dice.seed = salt + i * 104729 + 1
			if dice.randf() > belt.under * (0.9 + 1.6 * clump) * lerpf(1.15, 0.35, clampf((d - belt.from) / 15.0, 0.0, 1.0)):
				continue
			if edge == INF and not belt.plain:
				edge = land.edge(p)
			if edge < KEEP:
				break
			var kind := _pick(belt.low_kinds, belt.low_shares, belt.low_waves, clump, dice)
			var room := PLANT_ROOM[kind]
			if edge < 2.6 + room:
				continue
			var stand := stands[int(spots[i].x / PART) + int(spots[i].y / PART) * 4]
			if stand and not belt.plain and not _is_free(p, room * 0.6, stand):
				break
			grown.used_low[i] = 1
			var size := dice.randf_range(0.65, 1.3)
			var turn := dice.randf() * TAU
			var tall := 0.0 if belt.plain else land.height(p)
			low = low.min(Vector3(p.x, tall, p.y))
			high = high.max(Vector3(p.x, tall, p.y))
			var mesh := PLANT_MESH[kind] + posmod(dice.randi(), PLANT_MANY[kind])
			if mesh == ForestStock.FALLEN:
				if d < belt.from + 3.0: # not on the shoulder
					break
				var f := Vector2(sin(turn), cos(turn)) # it lies along its Z, on the ground at both ends
				var rise := 0.0
				if not belt.plain:
					if minf(land.edge(p + f * 6.0), land.edge(p - f * 6.0)) < KEEP:
						break
					rise = (land.height(p + f * 5.0) - land.height(p - f * 5.0)) / 10.0
				grown.low[mesh - ForestStock.YOUNG].append_array(_floats(Transform3D(Basis.looking_at(Vector3(-f.x, -rise, -f.y)).scaled_local(Vector3.ONE * lerpf(0.8, 1.1, dice.randf())), Vector3(p.x, tall + 0.15, p.y))))
				break
			if mesh >= ForestStock.SHRUB:
				tall += 0.08 + 0.22 * smoothstep(5.0, 8.0, edge) if not belt.plain else 0.0 # on top of the snow
			var x := cos(turn) * size
			var z := sin(turn) * size
			grown.low[mesh - ForestStock.YOUNG].append_array(PackedFloat32Array([x, 0.0, z, p.x, 0.0, size, 0.0, tall, -z, 0.0, x, p.y]))
			break
	for n in own.size():
		if own[n].ring.is_empty():
			for i in many:
				if depth[n][i] != INF:
					grown.laid_low[i] = 1
	if low != Vector3.INF:
		_reach(grown, low)
		_reach(grown, high)


## One of a mix, those of a kind close together.
static func _pick(kinds: PackedInt32Array, shares: PackedFloat32Array, waves: PackedFloat32Array, noise: float, dice: RandomNumberGenerator) -> int:
	var sums := PackedFloat32Array()
	var sum := 0.0
	for i in kinds.size():
		sum += shares[i] * exp(1.7 * sin(noise * 9.0 + waves[i]))
		sums.append(sum)
	var at := dice.randf() * sum
	for i in kinds.size():
		if at <= sums[i]:
			return kinds[i]
	return kinds[-1]


## Is there room for a trunk with a crown so wide?
static func _is_free(p: Vector2, crown: float, stand: Stand) -> bool:
	for i in stand.room.size():
		var a := stand.ends[i * 2]
		var way := stand.ends[i * 2 + 1] - a
		var least := stand.room[i] + crown * 0.45
		if (a + way * clampf((p - a).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)).distance_squared_to(p) < least * least:
			return false
	for ring in stand.inside:
		if Geometry2D.is_point_in_polygon(p, ring):
			return false
	return true


# --- Tree lines ---------------------------------------------------------------------------

func _raise(jobs: Array, how: Callable) -> void:
	if jobs.is_empty():
		return
	var made := []
	made.resize(jobs.size())
	var work := WorkerThreadPool.add_group_task(func(i: int) -> void: made[i] = how.call(jobs[i]), jobs.size(), -1, true)
	await town.rest_until_done(work)
	for some: Dictionary in made:
		for cell: Vector2i in some:
			var from: Strip = some[cell]
			if not _strips.has(cell):
				_strips[cell] = from
				continue
			var to: Strip = _strips[cell]
			var first := to.points.size()
			to.points.append_array(from.points)
			to.normals.append_array(from.normals)
			to.colours.append_array(from.colours)
			to.uvs.append_array(from.uvs)
			for i in from.order:
				to.order.append(first + i)


## Two strips of far trees along a part of a belt.
func _line_up(belt: Belt, from: int, to: int, side: float) -> Dictionary:
	var made := {}
	var looks := _line_looks(belt)
	var first := clampf(belt.deep * 0.62, 15.0, 27.0) if belt.deep >= 20.0 else belt.deep + 1.0
	var second := maxf(belt.deep + 2.0, first + 8.0)
	for layer in 2:
		var off := belt.from + (first if layer == 0 else second)
		var keep := minf(off - 3.0, 13.0)
		var before := Vector2.INF
		var before_top := 0.0
		for i in range(from, to + 1):
			var p := belt.line[i] + belt.out[i] * side * (off + 2.5 * sin(i * 0.9 + layer * 2.0 + belt.salt))
			var end := minf(i, belt.line.size() - 1 - i) * STEP
			var top := ForestStock.LINE_TALL * belt.tall * (0.90 + 0.13 * sin(i * 0.71 + layer * 1.7 + belt.salt * 5.0)) * lerpf(0.62, 1.0, smoothstep(0.0, 20.0, end)) * (1.0 if layer == 0 else 1.05)
			var fits := belt.plain or plan.edge(p) > keep and _is_open(p)
			if fits and before != Vector2.INF and (p - before).dot(belt.line[i] - belt.line[i - 1]) > 0.0:
				_piece(made, belt, before, p, before_top, top, ((i - 1) * STEP + layer * 13.0) / ForestStock.LINE_WIDE + belt.salt + side * 0.3, looks[layer], belt.out[i] * -side, layer)
			before = p if fits else Vector2.INF
			before_top = top
	return made


## Which pictures its tree lines show: the kind that prevails, and the next one behind it.
func _line_looks(belt: Belt) -> Array:
	if belt.kinds.is_empty():
		return [1, 1]
	var order := range(belt.kinds.size())
	order.sort_custom(func(a: int, b: int) -> bool: return belt.shares[a] > belt.shares[b])
	var one := PICTURES[belt.kinds[order[0]]]
	var other := PICTURES[belt.kinds[order[1]]] if order.size() > 1 and belt.shares[order[1]] > belt.shares[order[0]] * 0.3 else one
	return [one, other if other < 2 else 1] # bare trees alone would not close the view


## No tree line through a house.
func _is_open(p: Vector2) -> bool:
	for one: Taken.Thing in town.taken.around(Taken.disc(p, 5.0)):
		if one.level == 0 and one.what in ["house", "roof", "deck", "porch"]:
			return false
	return true


func _piece(made: Dictionary, belt: Belt, a: Vector2, b: Vector2, top_a: float, top_b: float, u: float, look: int, face: Vector2, layer: int) -> void:
	var cell := Vector2i(((a + b) * 0.5 / CELL).floor())
	var strip: Strip = made.get_or_add(cell, Strip.new())
	var first := strip.points.size()
	var wide := a.distance_to(b) / ForestStock.LINE_WIDE
	for k in 4:
		var p := b if k & 1 else a
		var foot := (0.0 if belt.plain else plan.height(p)) - 0.8
		strip.points.append(Vector3(p.x, foot + ((top_b if k & 1 else top_a) + 0.8 if k > 1 else 0.0), p.y))
		strip.normals.append(Vector3(face.x, 0.35, face.y).normalized())
		strip.colours.append(Color(0.9 if look == 2 else 0.2, layer, 0.0))
		strip.uvs.append(Vector2(u + (wide if k & 1 else 0.0), (look + (0.004 if k > 1 else 0.996)) / ForestStock.LINES))
	for k: int in [0, 1, 2, 1, 3, 2]:
		strip.order.append(first + k)


## Tree lines on the far side of areas: across the way to the road, where sight ends or the wood does.
func _line_far(parts: Array) -> Dictionary:
	var made := {}
	for pair: Array in parts:
		var belt: Belt = pair[0]
		var p := (Vector2(pair[1]) + Vector2.ONE * 0.5) * PART
		var near: Vector3 = _roads[pair[1]]
		var way := p - Vector2(near.x, near.y)
		var far := way.length() - near.z
		if far < 20.0 or not Geometry2D.is_point_in_polygon(p, belt.ring):
			continue
		way = way.normalized()
		var ends := not Geometry2D.is_point_in_polygon(p + way * PART, belt.ring)
		if not ends and (far < 36.0 or far > 60.0) or plan.edge(p) < 13.0 or not _is_open(p):
			continue
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(pair[1])
		p += Vector2(dice.randf_range(-3, 3), dice.randf_range(-3, 3))
		var along := way.orthogonal() * dice.randf_range(12.0, 15.0)
		if plan.edge(p + along) < 11.0 or plan.edge(p - along) < 11.0:
			continue
		var top := ForestStock.LINE_TALL * belt.tall * dice.randf_range(0.82, 1.05)
		var looks := _line_looks(belt)
		var u := dice.randf()
		var middle := top * dice.randf_range(0.95, 1.05)
		_piece(made, belt, p - along, p, top * 0.9, middle, u, looks[dice.randi() & 1], -way, 0)
		_piece(made, belt, p, p + along, middle, top * 0.9, u + along.length() / ForestStock.LINE_WIDE, looks[0], -way, 0)
	return made


## Every PART cell within SIGHT of a road, and the point of a road that is nearest to it.
func _find_roads() -> void:
	if _roads:
		return
	var now := []
	for road in plan.roads:
		var u := 0.0
		while u <= road.track.length:
			var p := road.track.at(u)
			var cell := Vector2i((p / PART).floor())
			if not _roads.has(cell):
				_roads[cell] = Vector3(p.x, p.y, road.half)
				now.append(cell)
			u += PART * 0.5
	for ring in ceili(SIGHT / PART) + 1:
		var next := {}
		for cell: Vector2i in now:
			await town.rest()
			var near: Vector3 = _roads[cell]
			for k in 9:
				var other := cell + Vector2i(k % 3 - 1, k / 3 - 1)
				var middle := (Vector2(other) + Vector2.ONE * 0.5) * PART
				var far := middle.distance_to(Vector2(near.x, near.y)) - near.z
				if far > SIGHT:
					continue
				var had: Vector3 = _roads.get(other, Vector3.INF)
				if had == Vector3.INF or far < middle.distance_to(Vector2(had.x, had.y)) - had.z - 0.01:
					_roads[other] = near
					next[other] = true
		now = next.keys()


# --- Handing over ---------------------------------------------------------------------------

func finish() -> void:
	stock.ready()
	var skin := town.shader("kit_forest", {"picture": stock.picture, "noise": town.noise})
	var far := town.shader("kit_forest_line", {"picture": stock.lines, "noise": town.noise})
	var none := Town.paint(Color.BLACK)
	var end := town.reach + CELL * 0.75 # beyond the haze, so nothing is seen to vanish
	for cell: Vector2i in _cells:
		var grown: Grown = _cells[cell]
		if grown.box.size.y <= 0.0:
			continue
		var home := town.home(Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL))
		for i in ForestStock.CHEAP:
			var cheap := i + ForestStock.CHEAP
			_scatter(home, grown, stock.meshes[i], skin, grown.fine[i], 0.0, FINE)
			_scatter(home, grown, stock.meshes[cheap], skin, grown.deep[i], 0.0, FINE + 1.0)
			_scatter(home, grown, stock.meshes[cheap], skin, grown.fine[i] + grown.deep[i], FINE, HAZY)
		_scatter(home, grown, stock.meshes[ForestStock.FAR], far, grown.hazy, HAZY, end)
		for i in grown.low.size():
			var mesh := ForestStock.YOUNG + i
			var tuft := mesh == ForestStock.GRASS or mesh == ForestStock.REEDS
			_scatter(home, grown, stock.meshes[mesh], skin, grown.low[i], 0.0, TUFTS if tuft else LOW)
		for i in 3:
			var node := _scatter(home, grown, stock.meshes[ForestStock.SHADE + i], none, grown.dark[i], 0.0, DARK)
			if node:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for cell: Vector2i in _strips:
		var strip: Strip = _strips[cell]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = strip.points
		arrays[Mesh.ARRAY_NORMAL] = strip.normals
		arrays[Mesh.ARRAY_COLOR] = strip.colours
		arrays[Mesh.ARRAY_TEX_UV] = strip.uvs
		arrays[Mesh.ARRAY_INDEX] = strip.order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshKit.add(town.home(Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)), mesh, far, Transform3D.IDENTITY, 1, false)
		node.visibility_range_end = end
		node.visibility_range_end_margin = 0.01 # the veil leaves it alone
	_cells.clear()
	_strips.clear()


## town.scatter() for copies that are already sorted and ready for the graphics card. All of a cell
## share one box: distances are measured to its middle, and finer and cheaper trees must swap at once.
func _scatter(home: Node3D, grown: Grown, mesh: Mesh, material: Material, places: PackedFloat32Array, beyond: float, seen_from: float) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.use_custom_data = mesh == stock.meshes[ForestStock.FAR]
	many.instance_count = places.size() / (16 if many.use_custom_data else 12)
	many.buffer = places
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = grown.box
	node.visibility_range_begin = beyond
	node.visibility_range_end = seen_from
	node.visibility_range_end_margin = 0.01
	home.add_child(node)
	return node


# --- To look at -----------------------------------------------------------------------------

func demo() -> Array:
	var left := func(from: float, to: float) -> PackedVector2Array: return PackedVector2Array([Vector2(-4, from), Vector2(-4, to)])
	var right := func(from: float, to: float) -> PackedVector2Array: return PackedVector2Array([Vector2(4, from), Vector2(4, to)])
	var avenue := {"from": 5.0, "deep": 38.0, "mix": {"pine": 1.0, "birch": 0.07}, "dense": 0.5, "under": 0.22, "plain": true}
	var slot := {"from": 4.6, "deep": 36.0, "mix": {"spruce": 0.75, "birch": 0.15, "pine": 0.12}, "dense": 0.8, "under": 0.35, "plain": true}
	var mixed := {"from": 6.0, "deep": 30.0, "mix": {"birch": 0.45, "broadleaf": 0.35, "spruce": 0.25, "pine": 0.1}, "dense": 0.55, "under": 0.8, "plain": true}
	var hedge := {"from": 6.0, "deep": 9.0, "mix": {"birch": 0.6, "broadleaf": 0.4}, "dense": 0.35, "under": 1.0, "wall": false, "plain": true, "low": {"shrub": 0.35, "grass": 0.35, "reeds": 0.3}}
	fill([avenue.merged({"line": left.call(0.0, -130.0), "side": -1}), avenue.merged({"line": right.call(0.0, -130.0), "side": 1}),
		slot.merged({"line": left.call(-130.0, -270.0), "side": -1}), slot.merged({"line": right.call(-130.0, -270.0), "side": 1}),
		mixed.merged({"line": left.call(-270.0, -400.0), "side": -1}), hedge.merged({"line": right.call(-270.0, -400.0), "side": 1})])
	# One of each on the open ground behind the start
	var x := -26.0
	for kind: String in ["pine", "pine", "pine", "pine", "spruce", "spruce", "spruce", "birch", "birch", "birch", "broadleaf", "broadleaf"]:
		put(kind, Transform3D(Basis.IDENTITY, Vector3(x, 0, 40)), {"variant": int(x + 26.0) / 6})
		put(kind, Transform3D(Basis.IDENTITY, Vector3(x, 0, 78)), {"variant": int(x + 26.0) / 6, "fine": false})
		x += 6.0
	x = 6.5
	for kind: String in ["young_spruce", "young_spruce", "shrub", "shrub", "grass", "reeds"]:
		put(kind, Transform3D(Basis.IDENTITY, Vector3(x, 0, 20)), {"variant": int(x / 3.0) % 2})
		x += 2.8
	put("fallen_trunk", Transform3D(Basis(Vector3.UP, 1.3), Vector3(14, 0.1, 15.5)))
	var trunk := Vector3.INF # the pine that stands best in the light of a lamp
	for grown: Grown in _cells.values():
		for mesh in 4:
			for i in range(0, grown.fine[mesh].size(), 12):
				var at := Vector3(grown.fine[mesh][i + 3], 0, grown.fine[mesh][i + 11])
				if at.z < -20.0 and at.distance_squared_to(Vector3(9.5, 0, -66)) < trunk.distance_squared_to(Vector3(9.5, 0, -66)):
					trunk = at
	return [["avenue", Vector3(1.9, 1.15, -4), Vector3(0.6, 1.9, -60)],
		["avenue_up", Vector3(1.9, 1.15, -30), Vector3(-2.0, 13.0, -62)],
		["avenue_side", Vector3(1.9, 1.15, -40), Vector3(12.0, 2.6, -54)],
		["trunk", trunk + Vector3(-2.2, 1.15, 2.0), trunk + Vector3(0, 1.7, 0)],
		["slot", Vector3(1.9, 1.15, -128), Vector3(0.6, 2.4, -190)],
		["slot_side", Vector3(1.9, 1.15, -170), Vector3(12.0, 3.0, -186)],
		["edge", Vector3(1.9, 1.15, -268), Vector3(1.6, 2.2, -330)],
		["edge_field", Vector3(1.9, 1.15, -300), Vector3(14.0, 2.4, -318)],
		["above", Vector3(-8.0, 25.0, -96), Vector3(6.0, 6.0, -170)],
		["kinds", Vector3(6.0, 5.0, 4), Vector3(6.0, 8.5, 40)],
		["cheap", Vector3(6.0, 5.0, 42.5), Vector3(6.0, 8.5, 78)],
		["low", Vector3(12.0, 1.15, 28), Vector3(13.2, 0.8, 20)]]
