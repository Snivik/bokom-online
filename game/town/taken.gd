class_name Taken
extends RefCounted
## The ground that is taken. Every solid thing that is put into a town notes its outline
## here, and whoever wants to put the next one asks first: houses and walls come first,
## then what stands on a post, then cars and small things. tests/places_test.gd goes
## through the finished list and finds what stands in something else or on the road.

const CELL := 16.0
const LOW := 2.2 # metres; whatever is lower than this can be run into
const CLEAR := 4.3 # and nothing hangs lower than this over a road
const TOUCH := 0.012 # square metres that two outlines may share
## Never mind each other: a fence starts at a house or another fence, snow lies against anything
## thin, branches reach over whatever is low.
const FRIENDS := {"wall": ["wall"], "house": ["house", "deck", "porch"], "deck": ["deck"], "roof": ["house", "wall", "roof", "deck", "porch"], "rail": ["rail", "deck", "roof", "wall", "lamp", "post"],
	"snow": ["wall", "lamp", "post", "tree", "snow", "deck", "roof", "rail"], "tree": ["snow", "tree"], "crown": ["crown", "tree", "wall", "lamp", "post", "prop", "car", "snow", "rail"]}


class Thing:
	var what: String # house, porch, wall, deck, roof, rail, lamp, post, prop, tree, crown, car or snow
	var name: String
	var ring: PackedVector2Array
	var box: Rect2
	var low: float # metres above the ground, from and to
	var high: float
	var whole: int # what it is a part of: parts of one thing never mind each other
	var level: int # 0 up here, above that a road that runs under others

	func middle() -> Vector2:
		var sum := Vector2.ZERO
		for p in ring:
			sum += p
		return sum / ring.size()


var things: Array[Thing] = []
var left_out: Array[String] = [] # what the lists of a map ask for and found no free ground
var thin: Array[String] = [] # long rows of which less than half did, and rows that lost to a landmark
var unbuilt: Array[String] = [] # houses of the data that stand right across a road
var _in := {} # cell -> numbers of things
var _wholes := 0


## A number for a new thing of several parts.
func whole() -> int:
	_wholes += 1
	return _wholes


func note(what: String, name: String, ring: PackedVector2Array, low := 0.0, high := 3.0, part_of := -1, level := 0) -> void:
	var one := _thing(what, name, ring, low, high, whole() if part_of < 0 else part_of, level)
	for cell in _cells(one.box):
		_in.get_or_add(cell, PackedInt32Array()).append(things.size())
	things.append(one)


## The first thing that is in the way of an outline, or null.
func in_the_way(what: String, ring: PackedVector2Array, low := 0.0, high := 3.0, part_of := -1, level := 0) -> Thing:
	var one := _thing(what, "", ring, low, high, part_of, level)
	for i in _near(one.box):
		if clash(one, things[i]):
			return things[i]
	return null


## Whatever might touch an outline.
func around(ring: PackedVector2Array) -> Array:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	return _near(box).map(func(i: int) -> Thing: return things[i]).filter(func(one: Thing) -> bool: return one.box.intersects(box))


## Everything that stands in something else, as pairs.
func clashes() -> Array:
	var found := []
	for i in things.size():
		for k in _near(things[i].box):
			if k > i and clash(things[i], things[k]):
				found.append([things[i], things[k]])
	return found


static func clash(a: Thing, b: Thing) -> bool:
	if a.whole == b.whole or a.level != b.level or minf(a.high, b.high) - maxf(a.low, b.low) < 0.05 or not a.box.intersects(b.box) or b.what in FRIENDS.get(a.what, []) or a.what in FRIENDS.get(b.what, []):
		return false
	if "trench_wall" in [a.name, b.name] and "deck" in [a.name, b.name]:
		return false # a ramp that comes down between such walls
	for pair: Array in [[a, b], [b, a]]:
		if pair[0].what == "wall" and pair[1].what == "house": # it may end at the house, but not run through it
			return Geometry2D.is_point_in_polygon(pair[0].middle(), pair[1].ring)
	var both := 0.0
	for ring: PackedVector2Array in Geometry2D.intersect_polygons(a.ring, b.ring):
		both += absf(area(ring))
	return both > TOUCH


## How far a thing reaches into a road, metres; below 0 it stands clear of all of them.
static func on_road(plan: TownPlan, ring: PackedVector2Array, level := 0) -> float:
	var worst := -INF
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var steps := ceili(a.distance_to(b))
		for k in maxi(steps, 1):
			worst = maxf(worst, depth(plan, a.lerp(b, float(k) / maxi(steps, 1)), level))
	return worst


## The same for one spot. Up here the open ends of the roads that run under others count too.
static func depth(plan: TownPlan, p: Vector2, level := 0) -> float:
	var worst := -plan.edge(p, level)
	if level == 0:
		for under in plan.lower:
			if under.open_at(p):
				worst = maxf(worst, -under.edge(p))
	return worst


## Something round.
static func disc(at: Vector2, radius: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for k in 8:
		ring.append(at + Vector2.from_angle(k * TAU / 8.0) * radius)
	return ring


## An outline in the ground plane of a place: `rect` is x and z there.
static func patch(place: Transform3D, rect: Rect2) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var p := place * Vector3(corner.x, 0, corner.y)
		ring.append(Vector2(p.x, p.z))
	return ring


## A straight piece of wall.
static func strip(a: Vector2, b: Vector2, half: float) -> PackedVector2Array:
	var out := (b - a).normalized().orthogonal() * half
	return PackedVector2Array([a + out, b + out, b - out, a - out])


## Counted from its first corner: far from the middle of a map the products of the positions
## themselves are so large that half a square metre gets lost in them.
static func area(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, ring.size() - 1):
		sum += (ring[i] - ring[0]).cross(ring[i + 1] - ring[0])
	return sum * 0.5


static func _thing(what: String, name: String, ring: PackedVector2Array, low: float, high: float, part_of: int, level: int) -> Thing:
	var one := Thing.new()
	one.what = what
	one.name = name
	one.ring = ring
	one.low = low
	one.high = high
	one.whole = part_of
	one.level = level
	one.box = Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		one.box = one.box.expand(p)
	return one


static func _cells(box: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			found.append(Vector2i(x, y))
	return found


func _near(box: Rect2) -> Array:
	var found := {}
	for cell in _cells(box):
		for i: int in _in.get(cell, PackedInt32Array()):
			found[i] = true
	return found.keys()
