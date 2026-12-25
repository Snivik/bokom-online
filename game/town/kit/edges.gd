class_name KitEdges
extends RefCounted
## Everything that runs along the edge of a street: fences, walls, parapets, rails,
## noise screens, kerbs. run() lays one of them along a line, finish() writes the
## collected pieces out. The side seen from the road lies to the LEFT of the line.
##
## A piece is built round x = 0 with its front towards +Z and its foot at y = 0;
## it goes some way into the ground, so that no gap shows on a slope.

## What a surface is made of, as numbered in kit_edge.gdshader.
const MINERAL := 0.0
const PAINTED := 1.0
const STEEL := 2.0
const SNOW := 3.0
const STONE := 4.0
const GRANITE := 5.0
const ZINC := 6.0
const ICE := 7.0
const CHIPPED := 8.0
const ENAMEL := 9.0
const HALF_MORE := 0.5 # patches of other paint, joints in granite, snow that melts away where it is not open

const WHITE := Color(0.83, 0.84, 0.86) # snow
const GREY_SNOW := Color(0.60, 0.59, 0.58)
const BLACK := Color(0.19, 0.19, 0.20)
const CONCRETE := Color(0.62, 0.62, 0.60)
const GREEN := Color(0.10, 0.50, 0.24)
const TURQUOISE := Color(0.13, 0.58, 0.56)
const CREAM := Color(0.80, 0.73, 0.57)
const TERRACOTTA := Color(0.62, 0.30, 0.20)
const LIMESTONE := Color(0.78, 0.76, 0.71)

const BEND := 0.30 # radians; at a sharper bend a new row of pieces begins
const CORNER := 0.60 # and at a corner like this the row gets its end piece

## long: metres covered by one piece. tall: its height, if run() is not told another.
## steps: stands in level steps on a slope; the others lean with it.
## piece, post, end: what is built for each piece, between the pieces, at both ends of a row.
## foot: how far in front of the line the snow blown against it begins.
## looks: how many different pieces there are. seen: from how far. wonky: how far pieces lean, in radians.
const KINDS := {
	"green_sheet": {"long": 2.5, "tall": 2.1, "foot": 0.02, "steps": true, "piece": ["sheet"], "post": ["sheet_post"], "looks": 2, "seen": 220.0, "wonky": 0.006},
	"green_sheet_plinth": {"long": 2.5, "tall": 2.3, "foot": 0.15, "steps": true, "piece": ["sheet_on_plinth"], "post": ["sheet_post"], "looks": 2, "seen": 220.0},
	"green_mesh": {"long": 2.5, "tall": 2.0, "piece": ["wires"], "post": ["wire_post"], "seen": 130.0},
	"turquoise_mesh": {"long": 2.4, "tall": 2.5, "piece": ["striped_block", "wires_high"], "post": ["wire_post_high"], "seen": 180.0},
	"bars_black": {"long": 2.5, "tall": 1.6, "piece": ["bars_black"], "post": ["bars_black_post"], "seen": 130.0},
	"bars_pink": {"long": 2.5, "tall": 1.4, "piece": ["bars_pink"], "post": ["bars_pink_post"], "seen": 130.0},
	"bars_low": {"long": 2.0, "tall": 0.5, "piece": ["bars_low"], "looks": 2, "rhythm": [0, 1], "seen": 80.0, "wonky": 0.03},
	"posts_grille": {"long": 3.0, "tall": 2.1, "foot": 0.17, "steps": true, "piece": ["plinth_grille"], "post": ["painted_post"], "seen": 220.0},
	"cemetery": {"long": 3.0, "tall": 2.4, "foot": 0.21, "steps": true, "piece": ["low_wall_grille"], "post": ["pillar"], "seen": 240.0},
	"slab_wall": {"long": 4.0, "tall": 2.35, "foot": 0.0, "steps": true, "piece": ["slab"], "looks": 2, "seen": 260.0, "wonky": 0.010},
	"waffle_wall": {"long": 4.0, "tall": 2.2, "foot": 0.0, "steps": true, "piece": ["waffle"], "looks": 2, "seen": 260.0, "wonky": 0.010},
	"stone_wall": {"long": 2.4, "tall": 1.1, "piece": ["stones"], "end": ["stone_pier"], "looks": 3, "seen": 140.0},
	"granite_parapet": {"long": 2.4, "tall": 0.9, "piece": ["granite"], "end": ["granite_pier"], "seen": 200.0},
	"balustrade": {"long": 2.4, "tall": 0.9, "piece": ["balusters"], "post": ["ball_post"], "seen": 160.0},
	"steel_rail": {"long": 2.0, "tall": 0.75, "piece": ["box_rail"], "post": ["box_rail_post"], "looks": 3, "seen": 200.0, "marks": 0.56},
	"wave_rail": {"long": 2.0, "tall": 0.75, "piece": ["wave_rail"], "post": ["wave_rail_post"], "seen": 200.0, "marks": 0.60},
	"bridge_rail": {"long": 2.0, "tall": 1.1, "piece": ["bridge_rail"], "post": ["bridge_rail_post"], "seen": 160.0},
	"station_rail": {"long": 5.0, "tall": 1.2, "piece": ["station_rail"], "post": ["station_post"], "seen": 220.0},
	"glass_screen": {"long": 2.5, "tall": 2.4, "piece": ["screen_foot", "panes"], "post": ["screen_post"], "seen": 260.0},
	"screen_on_wall": {"long": 2.5, "tall": 2.0, "piece": ["screen_frame", "panes_low"], "post": ["screen_post"], "seen": 300.0},
	"hoarding": {"long": 2.0, "tall": 2.4, "foot": 0.03, "steps": true, "piece": ["hoarding"], "post": ["hoarding_post"], "looks": 3, "rhythm": [0, 1, 2], "seen": 220.0, "wonky": 0.008},
	"kerb": {"long": 4.0, "tall": 0.17, "piece": ["kerb"], "bends": ["kerb_short"], "seen": 90.0, "solid": false},
	"trench_wall": {"long": 2.0, "tall": 4.0, "whole": true, "seen": 420.0},
	"tunnel_side": {"long": 1.6, "tall": 5.0, "whole": true, "seen": 420.0}}
## Parts that wear something else than the common material.
const OTHER := {"wires": "wires", "wires_high": "wires", "panes": "glass", "panes_low": "glass", "mark_red": "red", "mark_white": "white", "lamp": "lamp"}
const SHADOWLESS := ["wires", "wires_high", "panes", "panes_low", "mark_red", "mark_white", "lamp", "kerb", "kerb_short", "bars_low", "snow_foot"]

var town: Town
var _stuff := {} # name -> material
var _parts := {} # part, height and look -> {mesh, material, places, ...}
var _rough := FastNoiseLite.new()


func _init(on: Town) -> void:
	town = on
	_rough.seed = 5
	_rough.frequency = 1.0
	_stuff = {"edge": town.shader("kit_edge", {"noise": town.noise}),
		"wires": town.shader("kit_edge_wires", {"noise": town.noise}),
		"glass": town.shader("kit_edge_glass", {"noise": town.noise}),
		"red": town.shader("reflective", {"colour": Color(0.85, 0.06, 0.03)}),
		"white": town.shader("reflective", {"colour": Color(0.85, 0.87, 0.90)}),
		"lamp": Town.glowing(Color(1.0, 0.10, 0.04), 9.0)}


## Lays one kind of edge along `path`, the foot of the thing on the ground.
## options: gaps [[from, to], ...] in metres along the path; seed; tall, metres;
## stone_wall, granite_parapet: fence, a low one on top; steel_rail: bars (2 or 3); trench_wall, tunnel_side: top, the upper edge,
## one point for each point of the path; trench_wall: screen (true, or its height in metres).
func run(kind: String, path: PackedVector3Array, options := {}) -> void:
	assert(KINDS.has(kind), "no such edge: " + kind)
	if path.size() < 2:
		return
	var spec: Dictionary = KINDS[kind]
	var line := Line.new(path)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([kind, options.get("seed", 1)])
	var tall: float = options.get("tall", 1.05 if options.get("bars", 2) == 3 else spec.tall)
	var ended := -1.0
	if spec.get("solid", true):
		_note(kind, line, options, tall)
	for stretch: Vector2 in line.stretches(options.get("gaps", [])):
		var joined := stretch.x == ended # the row before has put its last post here
		ended = stretch.y
		if spec.get("whole", false):
			_whole(kind, line, stretch, tall, options, dice)
		else:
			_row(spec, line, stretch, tall, dice, joined)
			if options.get("fence", false) and kind in ["stone_wall", "granite_parapet"]:
				_row({"long": spec.long, "piece": ["low_bars"], "post": ["low_bars_post"], "seen": 100.0}, line, stretch, tall, dice, joined)


## Tells the list of taken ground where it runs.
func _note(kind: String, line: Line, options: Dictionary, tall: float) -> void:
	var whole := town.taken.whole()
	for stretch: Vector2 in line.stretches(options.get("gaps", [])):
		var joints := Line.joints(stretch, 2.0)
		for i in joints.size() - 1:
			var a := line.spot(joints[i])
			var b := line.spot(joints[i + 1])
			town.taken.note("wall", kind, Taken.strip(Vector2(a.x, a.z), Vector2(b.x, b.z), 0.12), 0.0, tall, whole, options.get("level", 0))


func finish() -> void:
	for part: Dictionary in _parts.values():
		if part.places:
			town.scatter(part.mesh, part.material, part.places, part.shadows, part.seen)
			if part.material == _stuff.lamp:
				town.halo(part.places, Color(1.0, 0.10, 0.04), 0.9, 0.7)
		part.places = []


# --- Laying -------------------------------------------------------------------

## The path, measured in metres along it.
class Line:
	var points: PackedVector3Array
	var at := PackedFloat32Array([0.0])
	var mild := PackedFloat32Array() # bends that part two rows but are no real corners

	func _init(path: PackedVector3Array) -> void:
		points = path
		for i in range(1, path.size()):
			at.append(at[-1] + path[i].distance_to(path[i - 1]))

	func spot(u: float, row := points) -> Vector3:
		var i := clampi(at.bsearch(u), 1, points.size() - 1)
		return row[i - 1].lerp(row[i], clampf((u - at[i - 1]) / maxf(at[i] - at[i - 1], 1e-4), 0.0, 1.0))

	## The parts between gaps and sharp corners, as (from, to).
	func stretches(gaps: Array) -> Array[Vector2]:
		var ends := PackedFloat32Array([0.0])
		for i in range(1, points.size() - 1):
			var a := points[i] - points[i - 1]
			var b := points[i + 1] - points[i]
			var turn := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))
			if turn > BEND:
				ends.append(at[i])
				if turn < CORNER:
					mild.append(at[i])
		ends.append(at[-1])
		var found: Array[Vector2] = []
		for i in ends.size() - 1:
			var left := [Vector2(ends[i], ends[i + 1])]
			for gap: Array in gaps:
				var cut := []
				for piece: Vector2 in left:
					cut.append(Vector2(piece.x, minf(piece.y, gap[0])))
					cut.append(Vector2(maxf(piece.x, gap[1]), piece.y))
				left = cut
			for piece: Vector2 in left:
				if piece.y - piece.x > 0.2:
					found.append(piece)
		return found

	## Where the joints are if whole pieces of about `long` metres fill the stretch.
	static func joints(stretch: Vector2, long: float) -> PackedFloat32Array:
		var count := maxi(1, roundi((stretch.y - stretch.x) / long))
		var found := PackedFloat32Array()
		for i in count + 1:
			found.append(lerpf(stretch.x, stretch.y, float(i) / count))
		return found


## Where a piece of `long` metres stands that reaches from a to b.
static func _between(a: Vector3, b: Vector3, long: float, steps := false) -> Transform3D:
	var x := (a - b) / long
	var middle := (a + b) * 0.5
	if steps:
		x.y = 0.0
		middle.y = maxf(a.y, b.y)
	return Transform3D(Basis(x, Vector3.UP, Vector3(x.x, 0, x.z).cross(Vector3.UP).normalized()), middle)


func _row(spec: Dictionary, line: Line, stretch: Vector2, tall: float, dice: RandomNumberGenerator, joined := false) -> void:
	var joints := Line.joints(stretch, spec.long)
	var steps: bool = spec.get("steps", false)
	var rhythm: Array = spec.get("rhythm", [])
	var last := joints.size() - 1
	var places: Array[Transform3D] = []
	for i in last:
		var a := line.spot(joints[i])
		var b := line.spot(joints[i + 1])
		var place := _between(a, b, spec.long, steps)
		places.append(place)
		if spec.has("foot"):
			var lying := _between(a, b, 1.0)
			lying.origin += lying.basis.z * spec.foot
			_put(["snow_foot"], {"seen": 130.0}, 0.0, 0, lying)
		if spec.has("bends"):
			var off := line.spot((joints[i] + joints[i + 1]) * 0.5) - place.origin
			if Vector2(off.x, off.z).length() > 0.04 or absf(off.y) > 0.03:
				var short := Line.joints(Vector2(joints[i], joints[i + 1]), 1.0)
				for k in short.size() - 1:
					_put(spec.bends, spec, tall, 0, _between(line.spot(short[k]), line.spot(short[k + 1]), 1.0))
				continue
		var look: int = rhythm[i % rhythm.size()] if rhythm else dice.randi() % int(spec.get("looks", 1))
		if spec.has("wonky"):
			place = place * Transform3D(Basis(Vector3.RIGHT, dice.randfn(0.0, spec.wonky)), Vector3(0, dice.randf_range(-0.02, 0.01), 0))
		_put(spec.piece, spec, tall, look, place)
	for i in range(int(joined), last + 1):
		var before := places[maxi(i - 1, 0)]
		var after := places[mini(i, last - 1)]
		var x := (before.basis.x.normalized() + after.basis.x.normalized())
		x.y = 0.0
		x = x.normalized()
		var foot := line.spot(joints[i])
		if steps:
			foot.y = maxf(before.origin.y, after.origin.y)
		var place := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), foot)
		_put(spec.get("post", []), spec, tall, 0, place)
		if (i == 0 or i == last) and not line.mild.has(joints[i]):
			_put(spec.get("end", []), spec, tall, 0, place)
		if spec.has("marks") and i % 3 == 1:
			var at := place * Transform3D(Basis.IDENTITY, Vector3(0, spec.marks, 0))
			_put(["mark_red", "mark_white"], spec, tall, 0, at)
		if spec.piece[0] == "hoarding" and i % 4 == 0:
			_put(["lamp"], spec, tall, 0, place * Transform3D(Basis.IDENTITY, Vector3(0, tall + 0.16, 0.0)))


func _put(parts: Array, spec: Dictionary, tall: float, look: int, place: Transform3D) -> void:
	for part: String in parts:
		var key := "%s %.2f %d" % [part, tall, look]
		if not _parts.has(key):
			var shape := Shape.new(look)
			call("_" + part, shape, tall, look)
			_parts[key] = {"mesh": shape.mesh(), "material": _stuff[OTHER.get(part, "edge")], "places": [], "shadows": not part in SHADOWLESS, "seen": spec.seen}
		_parts[key].places.append(place)


# --- Building meshes ------------------------------------------------------------

## Collects the triangles of one mesh. Set the brush (colour, stuff, ledge, open), then draw.
class Shape:
	enum {FRONT = 1, BACK = 2, TOP = 4, BOTTOM = 8, ENDS = 16, ALL = 31, UPRIGHT = 19}
	var colour := Color.WHITE
	var stuff := 0.0
	var ledge := 99.0 # height of the edge above, from which water runs down; for snow, how unevenly it lies
	var open := 1.0 # 0 deep in a corner, 1 out in the light
	var near := true # draw it on the mesh for close by, on the simple one for far away, or both
	var far := true
	var frame := Transform3D.IDENTITY
	var along := 0.0
	var dice := RandomNumberGenerator.new()
	var simple_from := 0.05 # the simple mesh takes over at about 900 times this many metres

	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colours := PackedColorArray()
	var _where := PackedVector2Array()
	var _what := PackedVector2Array()
	var _order := PackedInt32Array()
	var _simple := PackedInt32Array()

	func _init(look := 0) -> void:
		dice.seed = 100 + look

	func brush(paint: Color, of: float, under := 99.0) -> void:
		colour = paint
		stuff = of
		ledge = under
		open = 1.0

	func _restore(brush_before: Array) -> void:
		colour = brush_before[0]
		stuff = brush_before[1]
		ledge = brush_before[2]
		open = brush_before[3]

	func point(p: Vector3, normal: Vector3, share := open, u := p.x + p.z) -> int:
		_points.append(frame * p)
		_normals.append((frame.basis * normal).normalized())
		_colours.append(Color(colour.r, colour.g, colour.b, share))
		_where.append(Vector2(u + along, p.y))
		_what.append(Vector2(ledge if floorf(stuff) == SNOW else ledge - p.y, stuff))
		return _points.size() - 1

	func corners(a: int, b: int, c: int, d: int) -> void:
		if near:
			_order.append_array([a, b, c, a, c, d])
		if far:
			_simple.append_array([a, b, c, a, c, d])

	func triangle(a: Vector3, b: Vector3, c: Vector3, shares := Vector3.ONE) -> void:
		var normal := (c - a).cross(b - a).normalized()
		var i := point(a, normal, shares.x)
		point(b, normal, shares.y)
		point(c, normal, shares.z)
		if near:
			_order.append_array([i, i + 1, i + 2])
		if far:
			_simple.append_array([i, i + 1, i + 2])

	## Corners clockwise as seen from the front, from the lower left one. `low` and `high` say how open they are.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, low := open, high := open) -> void:
		var normal := (d - a).cross(b - a).normalized()
		var i := point(a, normal, low)
		point(b, normal, high)
		point(c, normal, high)
		point(d, normal, low)
		corners(i, i + 1, i + 2, i + 3)

	func box(a: Vector3, b: Vector3, faces := ALL) -> void:
		if faces & FRONT:
			quad(Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z))
		if faces & BACK:
			quad(Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z))
		if faces & ENDS:
			quad(Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z))
			quad(Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z))
		if faces & TOP:
			quad(Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z))
		if faces & BOTTOM:
			quad(Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z))

	## A box standing round the middle line, `size` wide, high and deep, its foot at `at`.
	func block(at: Vector3, size: Vector3, faces := ALL) -> void:
		box(at - Vector3(size.x * 0.5, 0, size.z * 0.5), at + Vector3(size.x * 0.5, size.y, size.z * 0.5), faces)

	## Four sloping sides from one rectangle up to another; the sizes are half ones.
	func taper(at: Vector3, low: Vector2, high: Vector2, rise: float) -> void:
		var turn := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
		for i in 4:
			var p: Vector2 = turn[i]
			var q: Vector2 = turn[(i + 1) % 4]
			quad(at + Vector3(p.x * low.x, 0, p.y * low.y), at + Vector3(p.x * high.x, rise, p.y * high.y),
				at + Vector3(q.x * high.x, rise, q.y * high.y), at + Vector3(q.x * low.x, 0, q.y * low.y))

	## A profile of (z, y) points, from the foot of the front up and over to the back, drawn out along x.
	## `lifts` say how unevenly snow lies at each point, `shares` how open each point is.
	func extrude(profile: PackedVector2Array, from: float, to: float, steps := 1, smooth := false, lifts := PackedFloat32Array(), shares := PackedFloat32Array()) -> void:
		var n := profile.size()
		var facing := PackedVector2Array()
		for j in n - 1:
			facing.append(Vector2(profile[j + 1].y - profile[j].y, profile[j].x - profile[j + 1].x).normalized())
		var keep := ledge
		if smooth:
			var base := _points.size()
			for i in steps + 1:
				var x := lerpf(from, to, float(i) / steps)
				for j in n:
					var way := (facing[maxi(j - 1, 0)] + facing[mini(j, n - 2)]).normalized()
					if lifts:
						ledge = lifts[j]
					point(Vector3(x, profile[j].y, profile[j].x), Vector3(0, way.y, way.x), shares[j] if shares else open, x)
			for i in steps:
				for j in n - 1:
					var k := base + i * n + j
					corners(k, k + 1, k + n + 1, k + n)
		else:
			for j in n - 1:
				var way := Vector3(0, facing[j].y, facing[j].x)
				var p := profile[j]
				var q := profile[j + 1]
				var k := point(Vector3(from, p.y, p.x), way, open, from)
				point(Vector3(from, q.y, q.x), way, open, from)
				point(Vector3(to, q.y, q.x), way, open, to)
				point(Vector3(to, p.y, p.x), way, open, to)
				corners(k, k + 1, k + 2, k + 3)
		ledge = keep

	## A loaf of snow on a ledge: `a` and `b` are corners of the ledge.
	func snow(a: Vector3, b: Vector3, high: float, steps := 1, paint := WHITE) -> void:
		var before := [colour, stuff, ledge, open]
		brush(paint, SNOW)
		var deep := b.z - a.z
		var round_off := minf(deep * 0.3, high * 0.9)
		var y := a.y - 0.004
		var lift := high * 0.42
		var profile := PackedVector2Array([Vector2(b.z, y), Vector2(b.z - round_off * 0.12, y + high * 0.55), Vector2(b.z - round_off, y + high * 0.96),
			Vector2(a.z + round_off, y + high * 0.96), Vector2(a.z + round_off * 0.12, y + high * 0.55), Vector2(a.z, y)])
		extrude(profile, a.x, b.x, steps, true, PackedFloat32Array([lift * 0.25, lift * 0.7, lift, lift, lift * 0.7, lift * 0.25]))
		# Close both ends with the points that are there already, so that nothing opens when the shader stirs them.
		var last := _points.size() - 6
		var first := last - steps * 6
		for j in 2:
			corners(last + j, last + j + 1, last + 4 - j, last + 5 - j)
			corners(first + 5 - j, first + 4 - j, first + j + 1, first + j)
		_restore(before)

	## Snow blown against the foot of a wall that stands at z.
	func drift(from: float, to: float, z: float, high: float, steps := 5, paint := WHITE) -> void:
		var before := [colour, stuff, ledge, open]
		brush(paint, SNOW)
		var wide := high * 2.4
		extrude(PackedVector2Array([Vector2(z + wide, -0.05), Vector2(z + wide * 0.55, high * 0.28), Vector2(z + wide * 0.2, high * 0.74), Vector2(z - 0.02, high)]),
			from, to, steps, true, PackedFloat32Array([0.02, high * 0.35, high * 0.45, high * 0.5]))
		_restore(before)

	## A thin bent bar.
	func rod(path: PackedVector3Array, radius: float, sides := 4) -> void:
		var base := _points.size()
		var across := Vector3.ZERO
		for i in path.size():
			var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			if i == 0:
				across = ahead.cross(Vector3.BACK if absf(ahead.z) < 0.9 else Vector3.UP)
			across = (across - ahead * across.dot(ahead)).normalized()
			var up := across.cross(ahead)
			for k in sides:
				var a := TAU * (k + 0.5) / sides
				var out := across * cos(a) + up * sin(a)
				point(path[i] + out * radius, out)
		for i in path.size() - 1:
			for k in sides:
				var a := base + i * sides + k
				var b := base + i * sides + (k + 1) % sides
				corners(a, b, b + sides, a + sides)

	## A turned thing: rows of (radius, height), from the foot up.
	func turned(at: Vector3, rows: PackedVector2Array, sides: int) -> void:
		var base := _points.size()
		for i in rows.size():
			var slope := rows[mini(i + 1, rows.size() - 1)] - rows[maxi(i - 1, 0)]
			for k in sides + 1:
				var a := TAU * k / sides
				var out := Vector3(cos(a), 0, -sin(a))
				point(at + out * rows[i].x + Vector3(0, rows[i].y, 0), out * slope.y - Vector3(0, slope.x, 0))
		for i in rows.size() - 1:
			for k in sides:
				var j := base + i * (sides + 1) + k
				corners(j, j + sides + 1, j + sides + 2, j + 1)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colours
		arrays[Mesh.ARRAY_TEX_UV] = _where
		arrays[Mesh.ARRAY_TEX_UV2] = _what
		arrays[Mesh.ARRAY_INDEX] = _order
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {simple_from: _simple} if _simple.size() < _order.size() else {})
		return made


## Upright bars side by side, `half` metres to each side. From far away they lose their thin sides.
static func _bars(s: Shape, half: float, y: Vector2, z: float, gap: float, thick: float, tip := 0.0) -> void:
	var count := roundi(half * 2.0 / gap)
	for i in count:
		var x := -half + (i + 0.5) * half * 2.0 / count
		var a := Vector3(x - thick * 0.5, y.x, z - thick * 0.5)
		var b := Vector3(x + thick * 0.5, y.y, z + thick * 0.5)
		s.box(a, b, Shape.FRONT | Shape.BACK)
		s.far = false
		s.box(a, b, Shape.ENDS)
		if tip > 0.0:
			s.taper(Vector3(x, y.y, z), Vector2(thick, thick) * 0.5, Vector2(0.001, 0.001), tip)
		s.far = true


static func _ring(at: Vector3, radius: float, parts := 8) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in parts + 1:
		path.append(at + Vector3(cos(TAU * i / parts), sin(TAU * i / parts), 0) * radius)
	return path


## A metre of snow blown against the foot of a fence.
func _snow_foot(s: Shape, _tall: float, _look: int) -> void:
	s.drift(-0.5, 0.5, 0.0, 0.14, 6)


# --- Sheet and mesh fences --------------------------------------------------------

## Folded sheet between two heights: `pitch` from rib to rib, `deep` ribs.
static func _folded(s: Shape, half: float, y: Vector2, pitch: float, deep: float) -> void:
	var count := roundi(half * 2.0 / pitch)
	pitch = half * 2.0 / count
	var fold := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.40, 0.0), Vector2(0.52, 1.0), Vector2(0.88, 1.0), Vector2(1.0, 0.0)])
	s.far = false
	for i in count:
		for k in 4:
			var a := Vector2(-half + (i + fold[k].x) * pitch, fold[k].y * deep)
			var b := Vector2(-half + (i + fold[k + 1].x) * pitch, fold[k + 1].y * deep)
			s.open = 0.82 if k == 0 else 1.0
			s.quad(Vector3(a.x, y.x, a.y), Vector3(a.x, y.y, a.y), Vector3(b.x, y.y, b.y), Vector3(b.x, y.x, b.y))
	s.far = true
	s.near = false
	s.open = 0.9
	s.box(Vector3(-half, y.x, 0), Vector3(half, y.y, deep * 0.5), Shape.FRONT)
	s.near = true
	s.open = 1.0


func _sheet(s: Shape, tall: float, look: int) -> void:
	_sheet_above(s, -0.4, tall, look)


func _sheet_above(s: Shape, foot: float, tall: float, look: int) -> void:
	s.brush(GREEN.lerp(Color(0.16, 0.50, 0.30), look * 0.4), PAINTED, tall)
	_folded(s, 1.25, Vector2(foot, tall - 0.03), 0.119, 0.021)
	s.brush(BLACK, PAINTED)
	s.box(Vector3(-1.25, tall - 0.05, -0.02), Vector3(1.25, tall, 0.032), Shape.FRONT | Shape.BACK | Shape.TOP)
	s.snow(Vector3(-1.21, tall, -0.018), Vector3(1.21, tall, 0.03), 0.045, 6)


func _sheet_on_plinth(s: Shape, tall: float, look: int) -> void:
	s.brush(Color(0.76, 0.76, 0.74), CHIPPED, 0.42)
	s.box(Vector3(-1.25, -0.4, -0.17), Vector3(1.25, 0.38, 0.15), Shape.UPRIGHT)
	s.box(Vector3(-1.25, 0.38, -0.19), Vector3(1.25, 0.43, 0.17), Shape.ALL)
	s.snow(Vector3(-1.25, 0.43, 0.02), Vector3(1.25, 0.43, 0.165), 0.06, 7)
	s.snow(Vector3(-1.25, 0.43, -0.185), Vector3(1.25, 0.43, 0.0), 0.06, 4)
	_sheet_above(s, 0.42, tall, look)


## Black square post with two small iron scrolls on it.
func _sheet_post(s: Shape, tall: float, _look: int) -> void:
	var top := tall + 0.07
	s.brush(BLACK, PAINTED)
	s.box(Vector3(-0.04, -0.4, -0.04), Vector3(0.04, top, 0.045), Shape.UPRIGHT)
	s.block(Vector3(0, top, 0.002), Vector3(0.11, 0.018, 0.115))
	s.far = false
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([Vector3(side * 0.012, top + 0.015, 0), Vector3(side * 0.016, top + 0.07, 0)])
		for i in 11:
			var a := PI - i * 0.62
			var r := lerpf(0.058, 0.014, i / 10.0)
			path.append(Vector3(side * (0.078 + cos(a) * r), top + 0.115 + sin(a) * r, 0))
		s.rod(path, 0.0085)
	s.snow(Vector3(-0.05, top + 0.018, -0.05), Vector3(0.05, top + 0.018, 0.05), 0.03)
	s.far = true


func _wire_sheet(s: Shape, half: float, low: float, tall: float, paint: Color) -> void:
	s.brush(paint, PAINTED)
	var profile := PackedVector2Array([Vector2(0.034, low)])
	for bend: float in [0.15, 0.5, 0.85]:
		var y := snappedf(lerpf(low, tall, bend), 0.2)
		profile.append_array([Vector2(0.034, y - 0.05), Vector2(0.066, y), Vector2(0.034, y + 0.05)])
	profile.append(Vector2(0.034, tall))
	s.extrude(profile, -half, half)


func _wires(s: Shape, tall: float, _look: int) -> void:
	_wire_sheet(s, 1.25, 0.04, tall, Color(0.09, 0.40, 0.20))


func _wires_high(s: Shape, tall: float, _look: int) -> void:
	_wire_sheet(s, 1.2, 0.60, tall, TURQUOISE)


func _wire_post(s: Shape, tall: float, _look: int) -> void:
	_square_post(s, 0.06, tall + 0.05, Color(0.09, 0.40, 0.20))


func _wire_post_high(s: Shape, tall: float, _look: int) -> void:
	_square_post(s, 0.06, tall + 0.05, TURQUOISE)


static func _square_post(s: Shape, wide: float, tall: float, paint: Color) -> void:
	s.brush(paint, PAINTED)
	s.block(Vector3(0, -0.4, 0), Vector3(wide, tall + 0.4, wide), Shape.UPRIGHT)
	s.block(Vector3(0, tall, 0), Vector3(wide + 0.012, 0.012, wide + 0.012))
	s.snow(Vector3(-wide, tall + 0.012, -wide) * Vector3(0.5, 1, 0.5), Vector3(wide * 0.5, tall + 0.012, wide * 0.5), 0.035)


## Foundation block under the fence of the building site, striped red and white.
func _striped_block(s: Shape, _tall: float, _look: int) -> void:
	for i in 4:
		s.brush(Color(0.66, 0.15, 0.11) if i % 2 else Color(0.78, 0.78, 0.76), CHIPPED, 0.58)
		var x := -1.19 + i * 0.595
		s.box(Vector3(x, -0.4, -0.2), Vector3(x + 0.595, 0.56, 0.2), Shape.FRONT | Shape.BACK | Shape.TOP)
	s.brush(CONCRETE, MINERAL)
	s.box(Vector3(-1.19, -0.4, -0.2), Vector3(1.19, 0.56, 0.2), Shape.ENDS)
	s.snow(Vector3(-1.19, 0.56, -0.19), Vector3(1.19, 0.56, 0.19), 0.09, 6)
	s.drift(-1.2, 1.2, 0.2, 0.14)


## Folded sheets of the road builders: ochre, ochre, blue.
func _hoarding(s: Shape, tall: float, look: int) -> void:
	s.brush([Color(0.76, 0.52, 0.20), Color(0.72, 0.50, 0.22), Color(0.15, 0.30, 0.55)][look], PAINTED, tall)
	_folded(s, 1.0, Vector2(-0.4, tall), 0.2, 0.035)
	s.brush(Color(0.55, 0.56, 0.57), ZINC)
	s.box(Vector3(-1.0, tall - 0.01, -0.03), Vector3(1.0, tall + 0.03, 0.045))
	s.snow(Vector3(-0.99, tall + 0.03, -0.028), Vector3(0.99, tall + 0.03, 0.042), 0.05, 5)


func _hoarding_post(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.50, 0.51, 0.52), ZINC)
	s.block(Vector3(0, -0.4, -0.05), Vector3(0.06, tall + 0.45, 0.06), Shape.UPRIGHT | Shape.TOP)
	s.rod(PackedVector3Array([Vector3(0, 0.1, -1.0), Vector3(0, tall * 0.62, -0.08)]), 0.03)
	s.brush(CONCRETE, MINERAL)
	s.block(Vector3(0, -0.3, -0.95), Vector3(0.4, 0.55, 0.4))
	s.snow(Vector3(-0.2, 0.25, -1.15), Vector3(0.2, 0.25, -0.75), 0.08, 2)


func _lamp(s: Shape, _tall: float, _look: int) -> void:
	s.turned(Vector3(0, -0.07, 0), PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.05, 0.03), Vector2(0.05, 0.10), Vector2(0.0, 0.14)]), 7)


# --- Iron bars ----------------------------------------------------------------------

func _bars_black(s: Shape, tall: float, _look: int) -> void:
	s.brush(BLACK, PAINTED)
	_bars(s, 1.22, Vector2(0.07, tall - 0.05), 0.0, 0.125, 0.017, 0.05)
	for y: float in [0.17, tall - 0.17]:
		s.box(Vector3(-1.25, y, -0.02), Vector3(1.25, y + 0.03, 0.02), Shape.ALL - Shape.ENDS)
		s.snow(Vector3(-1.22, y + 0.03, -0.02), Vector3(1.22, y + 0.03, 0.02), 0.028, 5)


func _bars_black_post(s: Shape, tall: float, _look: int) -> void:
	_square_post(s, 0.07, tall + 0.03, BLACK)


func _bars_pink(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.74, 0.55, 0.47), PAINTED)
	_bars(s, 1.22, Vector2(0.08, tall - 0.02), 0.0, 0.122, 0.028)
	for y: float in [0.16, tall - 0.20]:
		s.box(Vector3(-1.25, y, -0.03), Vector3(1.25, y + 0.04, -0.012), Shape.ALL - Shape.ENDS)
	s.box(Vector3(-1.25, tall - 0.02, -0.022), Vector3(1.25, tall + 0.012, 0.022), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.22, tall + 0.012, -0.022), Vector3(1.22, tall + 0.012, 0.022), 0.04, 6)


func _bars_pink_post(s: Shape, tall: float, _look: int) -> void:
	_square_post(s, 0.08, tall + 0.06, Color(0.70, 0.51, 0.44))


## Rail round a lawn, a bent tube with a few uprights; green ones and yellow ones take turns.
func _bars_low(s: Shape, tall: float, look: int) -> void:
	var paint: Color = [Color(0.12, 0.45, 0.20), Color(0.80, 0.62, 0.12)][look]
	var other: Color = [Color(0.80, 0.62, 0.12), Color(0.12, 0.45, 0.20)][look]
	s.brush(paint, PAINTED)
	var r := 0.10
	var path := PackedVector3Array([Vector3(-0.96, -0.3, 0), Vector3(-0.96, tall - r, 0), Vector3(-0.96 + r * 0.3, tall - r * 0.3, 0), Vector3(-0.96 + r, tall, 0)])
	for i in range(3, -1, -1):
		path.append(path[i] * Vector3(-1, 1, 1))
	s.rod(path, 0.021, 5)
	s.rod(PackedVector3Array([Vector3(-0.96, 0.15, 0), Vector3(0.96, 0.15, 0)]), 0.014)
	s.brush(other, PAINTED)
	for i in 7:
		var x := -0.72 + i * 0.24
		s.rod(PackedVector3Array([Vector3(x, 0.15, 0), Vector3(x, tall, 0)]), 0.010, 3)
	s.snow(Vector3(-0.85, tall + 0.014, -0.018), Vector3(0.85, tall + 0.014, 0.018), 0.035, 5)


## Low black fence on top of the stone wall.
func _low_bars(s: Shape, tall: float, _look: int) -> void:
	s.brush(BLACK, PAINTED)
	_bars(s, 1.18, Vector2(tall + 0.10, tall + 0.66), -0.18, 0.131, 0.015)
	for y: float in [tall + 0.13, tall + 0.64]:
		s.box(Vector3(-1.2, y, -0.2), Vector3(1.2, y + 0.03, -0.16), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.17, tall + 0.67, -0.2), Vector3(1.17, tall + 0.67, -0.16), 0.035, 5)


func _low_bars_post(s: Shape, tall: float, _look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.18))
	_square_post(s, 0.05, tall + 0.74, BLACK)


## Thick white and terracotta posts, red plinth, black grille.
func _plinth_grille(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.50, 0.17, 0.13), CHIPPED, 0.5)
	s.box(Vector3(-1.5, -0.4, -0.17), Vector3(1.5, 0.45, 0.17), Shape.FRONT | Shape.BACK)
	s.box(Vector3(-1.5, 0.45, -0.19), Vector3(1.5, 0.5, 0.19))
	s.snow(Vector3(-1.5, 0.5, -0.185), Vector3(1.5, 0.5, 0.185), 0.07, 7)
	s.brush(BLACK, PAINTED)
	var top := tall - 0.22
	_bars(s, 1.26, Vector2(0.5, top), 0.0, 0.14, 0.018, 0.06)
	for y: float in [0.62, top - 0.30, top - 0.12]:
		s.box(Vector3(-1.27, y, -0.018), Vector3(1.27, y + 0.03, 0.018), Shape.ALL - Shape.ENDS)
	s.far = false
	for i in 9:
		s.rod(_ring(Vector3(-1.12 + i * 0.28, top - 0.195, 0.012), 0.074), 0.007, 3)
	s.far = true
	s.snow(Vector3(-1.25, top - 0.09, -0.018), Vector3(1.25, top - 0.09, 0.018), 0.03, 6)


func _painted_post(s: Shape, tall: float, _look: int) -> void:
	var white := Color(0.77, 0.76, 0.72)
	s.brush(Color(0.50, 0.17, 0.13), CHIPPED, 0.5)
	s.block(Vector3(0, -0.4, 0), Vector3(0.56, 0.92, 0.56), Shape.UPRIGHT | Shape.TOP)
	s.brush(white, CHIPPED, tall)
	s.block(Vector3(0, 0.5, 0), Vector3(0.48, tall - 0.62, 0.48), Shape.UPRIGHT)
	# A sunk terracotta field with a white frame.
	s.brush(TERRACOTTA, CHIPPED, tall - 0.3)
	for z: float in [0.0, PI]:
		s.frame = Transform3D(Basis(Vector3.UP, z), Vector3.ZERO)
		s.box(Vector3(-0.15, 0.66, 0), Vector3(0.15, tall - 0.30, 0.2435), Shape.FRONT)
	s.frame = Transform3D.IDENTITY
	s.block(Vector3(0, tall - 0.12, 0), Vector3(0.50, 0.05, 0.50))
	s.brush(white, MINERAL)
	s.block(Vector3(0, tall - 0.07, 0), Vector3(0.60, 0.07, 0.60))
	s.snow(Vector3(-0.29, tall, -0.29), Vector3(0.29, tall, 0.29), 0.11, 3)


# --- Cemetery -------------------------------------------------------------------------

func _low_wall_grille(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.42, 0.47, 0.53), CHIPPED, 0.36)
	s.box(Vector3(-1.5, -0.4, -0.23), Vector3(1.5, 0.33, 0.21), Shape.FRONT | Shape.BACK)
	s.quad(Vector3(-1.5, 0.33, 0.21), Vector3(-1.5, 0.36, 0.17), Vector3(1.5, 0.36, 0.17), Vector3(1.5, 0.33, 0.21))
	s.brush(CREAM, MINERAL, 0.86)
	s.box(Vector3(-1.5, 0.33, -0.19), Vector3(1.5, 0.84, 0.17), Shape.FRONT | Shape.BACK)
	s.open = 0.55
	s.box(Vector3(-1.5, 0.80, -0.20), Vector3(1.5, 0.84, 0.18), Shape.FRONT)
	s.brush(Color(0.74, 0.74, 0.71), MINERAL)
	s.box(Vector3(-1.5, 0.84, -0.25), Vector3(1.5, 0.90, 0.23))
	s.snow(Vector3(-1.5, 0.90, -0.24), Vector3(1.5, 0.90, 0.22), 0.09, 8)
	s.brush(Color(0.36, 0.38, 0.40), PAINTED)
	var top := tall - 0.42
	_bars(s, 1.24, Vector2(0.88, top), -0.01, 0.138, 0.020, 0.09)
	for y: float in [1.02, top - 0.32, top - 0.10]:
		s.box(Vector3(-1.25, y, -0.032), Vector3(1.25, y + 0.035, 0.012), Shape.ALL - Shape.ENDS)
	s.far = false
	for i in 9:
		s.rod(_ring(Vector3(-1.104 + i * 0.276, top - 0.192, 0.004), 0.088, 9), 0.009, 3)
	s.far = true
	s.snow(Vector3(-1.23, top - 0.065, -0.03), Vector3(1.23, top - 0.065, 0.01), 0.035, 7)
	s.snow(Vector3(-1.23, 1.055, -0.03), Vector3(1.23, 1.055, 0.01), 0.02, 5)


## Cream pillar with a white pyramid on it.
func _pillar(s: Shape, tall: float, _look: int) -> void:
	var neck := tall - 0.36
	s.brush(Color(0.42, 0.47, 0.53), CHIPPED, 0.36)
	s.block(Vector3(0, -0.4, 0), Vector3(0.62, 0.76, 0.62), Shape.UPRIGHT)
	s.taper(Vector3(0, 0.36, 0), Vector2(0.31, 0.31), Vector2(0.27, 0.27), 0.04)
	s.brush(CREAM, MINERAL, neck)
	s.block(Vector3(0, 0.38, 0), Vector3(0.52, neck - 0.38, 0.52), Shape.UPRIGHT)
	s.block(Vector3(0, neck - 0.18, 0), Vector3(0.57, 0.05, 0.57))
	s.brush(Color(0.80, 0.80, 0.77), MINERAL)
	s.taper(Vector3(0, neck, 0), Vector2(0.27, 0.27), Vector2(0.345, 0.345), 0.05)
	s.block(Vector3(0, neck + 0.05, 0), Vector3(0.69, 0.055, 0.69), Shape.UPRIGHT)
	var brow := neck + 0.105
	s.taper(Vector3(0, brow, 0), Vector2(0.345, 0.345), Vector2(0.015, 0.015), 0.25)
	# Snow lies on the cap but has slid off its lower edge.
	s.brush(WHITE, SNOW, 0.018)
	s.taper(Vector3(0, brow + 0.035, 0), Vector2(0.325, 0.325), Vector2(0.27, 0.27), 0.065)
	s.taper(Vector3(0, brow + 0.10, 0), Vector2(0.27, 0.27), Vector2(0.05, 0.05), 0.19)
	s.taper(Vector3(0, brow + 0.29, 0), Vector2(0.05, 0.05), Vector2(0.001, 0.001), 0.015)


# --- Concrete slab fences ----------------------------------------------------------------

func _slab_body(s: Shape, tall: float, look: int) -> void:
	s.simple_from = 0.075
	s.brush(Color(0.69, 0.69, 0.66).darkened(look * 0.10), MINERAL + HALF_MORE, tall)
	s.box(Vector3(-1.985, -0.4, -0.15), Vector3(1.985, tall, -0.02), Shape.BACK | Shape.ENDS | Shape.TOP)
	s.snow(Vector3(-1.98, tall, -0.145), Vector3(1.98, tall, 0.0), 0.085, 9)


## The fence round every Soviet factory: a lattice of blunt diamonds in a flat frame.
func _slab(s: Shape, tall: float, look: int) -> void:
	_slab_body(s, tall, look)
	var low := 0.14
	var high := tall - 0.10
	var wide := 1.985
	var edge := 1.90
	# Frame round the field, and the field as one flat piece for far away.
	s.box(Vector3(-wide, -0.4, -0.02), Vector3(wide, low, 0.0), Shape.FRONT)
	s.box(Vector3(-wide, high, -0.02), Vector3(wide, tall, 0.0), Shape.FRONT)
	s.box(Vector3(-wide, low, -0.02), Vector3(-edge, high, 0.0), Shape.FRONT)
	s.box(Vector3(edge, low, -0.02), Vector3(wide, high, 0.0), Shape.FRONT)
	s.near = false
	s.open = 0.88
	s.box(Vector3(-edge, low, -0.02), Vector3(edge, high, 0.0), Shape.FRONT)
	s.near = true
	s.far = false
	var w := edge * 2.0 / 8.0
	var rows := roundi((high - low) / 0.42)
	var h := (high - low) / rows
	for j in rows * 2 + 1:
		for i in 9 - j % 2:
			var x := -edge + (i + 0.5 * (j % 2)) * w
			var y := low + j * 0.5 * h
			var tip := Vector3(x, y, 0.058)
			var left := Vector3(maxf(x - w * 0.5, -edge), y, 0)
			var right := Vector3(minf(x + w * 0.5, edge), y, 0)
			var top := Vector3(x, minf(y + h * 0.5, high), 0)
			var foot := Vector3(x, maxf(y - h * 0.5, low), 0)
			for side: Array in [[left, top], [top, right], [right, foot], [foot, left]]:
				s.triangle(tip, side[0], side[1], Vector3(1.0, 0.62, 0.62))
	s.far = true


## The other common one: small sunk squares, like a waffle.
func _waffle(s: Shape, tall: float, look: int) -> void:
	_slab_body(s, tall, look)
	s.brush(Color(0.74, 0.74, 0.71).darkened(look * 0.08), MINERAL + HALF_MORE, tall)
	var low := 0.10
	var high := tall - 0.06
	s.box(Vector3(-1.985, -0.4, -0.02), Vector3(1.985, low, 0.0), Shape.FRONT)
	s.box(Vector3(-1.985, high, -0.02), Vector3(1.985, tall, 0.0), Shape.FRONT)
	s.near = false
	s.open = 0.8
	s.box(Vector3(-1.985, low, -0.02), Vector3(1.985, high, 0.0), Shape.FRONT)
	s.near = true
	s.far = false
	var rows := roundi((high - low) / 0.4)
	var size := Vector2(3.97 / 10.0, (high - low) / rows)
	for j in rows:
		for i in 10:
			var at := Vector2(-1.985 + (i + 0.5) * size.x, low + (j + 0.5) * size.y)
			var rings := [size * 0.5, size * 0.5 - Vector2.ONE * 0.045, size * 0.5 - Vector2.ONE * 0.075]
			for k in 2:
				var a: Vector2 = rings[k]
				var b: Vector2 = rings[k + 1]
				var shut := [Vector2(1.0, 1.0), Vector2(0.9, 0.5)][k] as Vector2
				var deep := -0.05 * k
				for turn: Array in [[Vector2(-1, -1), Vector2(-1, 1)], [Vector2(-1, 1), Vector2(1, 1)], [Vector2(1, 1), Vector2(1, -1)], [Vector2(1, -1), Vector2(-1, -1)]]:
					var p: Vector2 = turn[0]
					var q: Vector2 = turn[1]
					var outer := [at + p * a, at + q * a]
					var inner := [at + p * b, at + q * b]
					var normal := (Vector3(inner[0].x, inner[0].y, deep) - Vector3(outer[0].x, outer[0].y, 0)).cross(Vector3(outer[1].x - outer[0].x, outer[1].y - outer[0].y, 0)).normalized()
					var i0 := s.point(Vector3(outer[0].x, outer[0].y, 0), normal, shut.x)
					s.point(Vector3(outer[1].x, outer[1].y, 0), normal, shut.x)
					s.point(Vector3(inner[1].x, inner[1].y, deep), normal, shut.y)
					s.point(Vector3(inner[0].x, inner[0].y, deep), normal, shut.y)
					s.corners(i0, i0 + 1, i0 + 2, i0 + 3)
			var floor_size: Vector2 = rings[2]
			s.open = 0.72
			s.box(Vector3(at.x - floor_size.x, at.y - floor_size.y, -0.06), Vector3(at.x + floor_size.x, at.y + floor_size.y, -0.05), Shape.FRONT)
	s.open = 1.0
	s.far = true


# --- Stone --------------------------------------------------------------------------------

const STONES := [Color(0.60, 0.555, 0.48), Color(0.66, 0.62, 0.55), Color(0.545, 0.535, 0.515), Color(0.68, 0.61, 0.50), Color(0.51, 0.475, 0.43), Color(0.62, 0.605, 0.58), Color(0.57, 0.50, 0.42)]
const COURSES := [0.215, 0.155, 0.195, 0.135, 0.18, 0.12]
const SHIFT := [0.11, -0.10, 0.05, -0.14, 0.13, -0.04] # so the joint between two pieces does not run straight up


## Courses of split blocks from x = -half to half, over the height `y`. Every piece ends alike, so they fit together.
func _courses(s: Shape, half: float, y: Vector2, interlock: bool) -> void:
	var total := 0.0
	for share: float in COURSES:
		total += share
	var salt := s.dice.randf() * 50.0
	var bed := func(k: int, level: float, x: float) -> float:
		var calm := 1.0 - pow(absf(x) / half, 2.0) if interlock else 0.4
		return level + (_rough.get_noise_2d(x * 1.6 + salt, k * 9.0) * 0.045 * maxf(calm, 0.0) if k > 0 and k < COURSES.size() else 0.0)
	var low := y.x
	for k in COURSES.size():
		var high: float = low + COURSES[k] / total * (y.y - y.x)
		var shift: float = SHIFT[k] if interlock else 0.0
		var widths := PackedFloat32Array()
		var sum := 0.0
		while sum < half * 2.0 - 0.12:
			var w := s.dice.randf_range(0.17, 0.52) if interlock else s.dice.randf_range(0.18, 0.34)
			widths.append(w)
			sum += w
		var x := -half + shift
		for w in widths:
			var next := x + w * half * 2.0 / sum
			var a := [Vector2(x, bed.call(k, low, x)), Vector2(x, bed.call(k + 1, high, x)), Vector2(next, bed.call(k + 1, high, next)), Vector2(next, bed.call(k, low, next))]
			if high - low > 0.16 and next - x > 0.22 and s.dice.randf() < 0.22:
				# Two thin ones instead of a thick one.
				var cut := s.dice.randf_range(0.42, 0.58)
				var left: Vector2 = a[0].lerp(a[1], cut)
				var right: Vector2 = a[3].lerp(a[2], cut + s.dice.randf_range(-0.06, 0.06))
				_stone(s, a[0], left, right, a[3])
				_stone(s, left, a[1], a[2], right)
			else:
				_stone(s, a[0], a[1], a[2], a[3])
			x = next
		low = high


## One split block: its edge is sunk into the mortar, its face is broken along a few planes.
func _stone(s: Shape, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var dice := s.dice
	var wide := d.x - a.x
	var high := b.y - a.y
	var paint: Color = STONES[dice.randi() % STONES.size()] * dice.randf_range(0.72, 1.02)
	s.colour = paint
	var middle := (a + b + c + d) * 0.25
	var gap := dice.randf_range(0.006, 0.012)
	var bevel := dice.randf_range(0.009, 0.018)
	var columns := PackedFloat32Array([0.0, bevel / wide])
	var inner := clampi(roundi(wide / 0.075), 2, 6)
	for i in range(1, inner):
		columns.append(float(i) / inner + dice.randf_range(-0.05, 0.05))
	columns.append_array([1.0 - bevel / wide, 1.0])
	var rows := PackedFloat32Array([0.0, bevel / high, 0.36 + dice.randf_range(-0.05, 0.05), 0.68 + dice.randf_range(-0.05, 0.05), 1.0 - bevel / high, 1.0])
	if high < 0.11:
		rows.remove_at(3)
	var stands := dice.randf_range(0.022, 0.050)
	var tilt := Vector2(dice.randf_range(-0.12, 0.12), dice.randf_range(-0.22, 0.16))
	var breaks := []
	for i in 3:
		var way := Vector2.from_angle(dice.randf() * TAU)
		var reach := absf(way.x) * wide * 0.5 + absf(way.y) * high * 0.5
		breaks.append([way, reach * dice.randf_range(0.15, 0.8), dice.randf_range(0.25, 0.75)])
	var salt := dice.randf() * 90.0
	var n := columns.size()
	var m := rows.size()
	var points := PackedVector3Array()
	for j in m:
		for i in n:
			var p := a.lerp(d, columns[i]).lerp(b.lerp(c, columns[i]), rows[j])
			var side := i == 0 or i == n - 1
			var bed := j == 0 or j == m - 1
			var from := p - middle
			var z := stands + tilt.dot(from) + _rough.get_noise_2d(p.x * 11.0 + salt, p.y * 11.0) * 0.022
			for cut: Array in breaks:
				z = minf(z, stands - (cut[0].dot(from) - cut[1]) * cut[2])
			if side or bed:
				p -= from.sign() * gap
				z = -0.045
			else:
				z = maxf(z, -0.004)
				p += Vector2(dice.randf_range(-0.006, 0.006), dice.randf_range(-0.005, 0.005))
			if (i <= 1 or i >= n - 2) and (j <= 1 or j >= m - 2):
				p -= from.sign() * 0.008 # blunt corners
				z = minf(z, stands * 0.6)
			points.append(Vector3(p.x, p.y, z))
	var base := s.point(points[0], Vector3.BACK, 0.05)
	for k in range(1, points.size()):
		s.point(points[k], Vector3.BACK, 0.05)
	for j in m:
		for i in n:
			var k := j * n + i
			var across := points[j * n + mini(i + 1, n - 1)] - points[j * n + maxi(i - 1, 0)]
			var up := points[mini(j + 1, m - 1) * n + i] - points[maxi(j - 1, 0) * n + i]
			s._normals[base + k] = (s.frame.basis * across.cross(up)).normalized()
			var rim := i == 0 or j == 0 or i == n - 1 or j == m - 1
			s._colours[base + k].a = 0.30 if rim else (0.88 if i == 1 or i == n - 2 or j == 1 or j == m - 2 else 1.0)
	s.far = false
	for j in m - 1:
		for i in n - 1:
			var k := base + j * n + i
			s.corners(k, k + n, k + n + 1, k + 1)
	s.far = true
	s.near = false
	var few := [0, 1, n - 2, n - 1]
	var levels := [0, 1, m - 2, m - 1]
	for j in 3:
		for i in 3:
			s.corners(base + levels[j] * n + few[i], base + levels[j + 1] * n + few[i], base + levels[j + 1] * n + few[i + 1], base + levels[j] * n + few[i + 1])
	s.near = true


func _stones(s: Shape, tall: float, _look: int) -> void:
	s.simple_from = 0.030
	var under := tall - 0.075
	s.brush(Color(0.47, 0.455, 0.43), MINERAL, under)
	s.open = 0.7
	s.box(Vector3(-1.2, -0.4, -0.38), Vector3(1.2, under, -0.012), Shape.UPRIGHT)
	s.brush(STONES[0], STONE, under)
	_courses(s, 1.2, Vector2(-0.10, under), true)
	for i in 2:
		s.brush(Color(0.60, 0.60, 0.585).darkened(s.dice.randf_range(0.0, 0.10)), MINERAL, tall)
		var x := -1.197 + i * 1.2
		var z := s.dice.randf_range(0.055, 0.072)
		var y := s.dice.randf_range(-0.004, 0.004)
		s.open = 0.25
		s.box(Vector3(x, under + y, -0.40), Vector3(x + 1.194, tall, z), Shape.BOTTOM)
		s.open = 1.0
		s.extrude(PackedVector2Array([Vector2(z, under + y), Vector2(z, tall - 0.012 + y), Vector2(z - 0.012, tall + y), Vector2(-0.40, tall + y), Vector2(-0.40, under)]), x, x + 1.194)
		s.box(Vector3(x, under + y, -0.40), Vector3(x + 1.194, tall + y, z), Shape.ENDS)
	s.snow(Vector3(-1.2, tall, -0.39), Vector3(1.2, tall, 0.05), 0.10, 14)
	s.drift(-1.2, 1.2, 0.0, 0.13, 10)
	s.brush(Color(0.66, 0.72, 0.78), ICE)
	s.far = false
	for clump in 2:
		var x := s.dice.randf_range(-1.1, 0.8)
		for i in s.dice.randi_range(2, 5):
			x += s.dice.randf_range(0.03, 0.09)
			var long := s.dice.randf_range(0.03, 0.13)
			var foot := Vector3(x, under + 0.004 - long, 0.05)
			s.turned(foot, PackedVector2Array([Vector2(0.001, 0.0), Vector2(0.0045, long * 0.5), Vector2(0.011, long)]), 4)
	s.far = true


## Square pier of the same stone where a wall begins or ends.
func _stone_pier(s: Shape, tall: float, _look: int) -> void:
	var half := 0.27
	var under := tall - 0.03
	s.simple_from = 0.030
	for turn: Array in [[0.0, 0.07], [PI * 0.5, 0.09], [-PI * 0.5, 0.09]]:
		var facing := Basis(Vector3.UP, turn[0])
		s.frame = Transform3D(facing, facing * Vector3(0, 0, half) + Vector3(0, 0, turn[1] - half + (0.0 if turn[0] == 0.0 else -0.02)))
		s.brush(Color(0.47, 0.455, 0.43), MINERAL, under)
		s.open = 0.7
		s.box(Vector3(-half + 0.01, -0.4, -0.1), Vector3(half - 0.01, under, -0.012), Shape.FRONT)
		s.brush(STONES[0], STONE, under)
		_courses(s, half, Vector2(-0.10, under), false)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.07 - half))
	s.brush(Color(0.58, 0.58, 0.565), MINERAL)
	s.block(Vector3(0, under, 0), Vector3(0.68, 0.085, 0.68))
	s.snow(Vector3(-0.32, under + 0.085, -0.32), Vector3(0.32, under + 0.085, 0.32), 0.12, 4)


func _granite(s: Shape, tall: float, _look: int) -> void:
	var grey := Color(0.76, 0.75, 0.73)
	for i in 2:
		var x := -1.194 + i * 1.2
		s.brush(grey.darkened(s.dice.randf_range(0.0, 0.10)), GRANITE, tall)
		s.box(Vector3(x, -0.4, -0.42), Vector3(x + 1.188, 0.16, 0.05), Shape.FRONT | Shape.BACK | Shape.ENDS | Shape.TOP)
		s.extrude(PackedVector2Array([Vector2(-0.01, 0.16), Vector2(0.0, 0.17), Vector2(0.0, tall - 0.14), Vector2(-0.01, tall - 0.13)]), x, x + 1.188)
		s.box(Vector3(x, 0.16, -0.36), Vector3(x + 1.188, tall - 0.13, -0.01), Shape.BACK | Shape.ENDS)
	s.brush(grey, GRANITE, tall)
	s.open = 0.0
	s.box(Vector3(-1.2, 0.1, -0.35), Vector3(1.2, tall - 0.1, -0.03), Shape.FRONT)
	s.open = 1.0
	s.extrude(PackedVector2Array([Vector2(-0.01, tall - 0.13), Vector2(0.05, tall - 0.13), Vector2(0.05, tall - 0.035), Vector2(0.025, tall), Vector2(-0.385, tall), Vector2(-0.41, tall - 0.035), Vector2(-0.41, tall - 0.13), Vector2(-0.36, tall - 0.13)]), -1.198, 1.198)
	s.snow(Vector3(-1.2, tall, -0.39), Vector3(1.2, tall, 0.03), 0.10, 8)
	s.snow(Vector3(-1.2, 0.16, 0.0), Vector3(1.2, 0.16, 0.05), 0.04, 5)
	s.drift(-1.2, 1.2, 0.05, 0.13)


func _granite_pier(s: Shape, tall: float, _look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.18))
	s.brush(Color(0.68, 0.67, 0.65), GRANITE, tall)
	s.block(Vector3(0, -0.4, 0), Vector3(0.62, 0.60, 0.62))
	s.block(Vector3(0, 0.2, 0), Vector3(0.52, tall - 0.16, 0.52), Shape.UPRIGHT)
	s.block(Vector3(0, tall + 0.04, 0), Vector3(0.62, 0.10, 0.62))
	s.snow(Vector3(-0.30, tall + 0.14, -0.30), Vector3(0.30, tall + 0.14, 0.30), 0.12, 3)


func _balusters(s: Shape, tall: float, _look: int) -> void:
	var white := Color(0.79, 0.78, 0.75)
	s.brush(white, CHIPPED, tall)
	s.box(Vector3(-1.2, -0.4, -0.15), Vector3(1.2, 0.14, 0.15), Shape.FRONT | Shape.BACK | Shape.TOP)
	s.box(Vector3(-1.2, tall - 0.13, -0.13), Vector3(1.2, tall - 0.02, 0.13), Shape.ALL - Shape.ENDS)
	s.box(Vector3(-1.2, tall - 0.04, -0.155), Vector3(1.2, tall, 0.155), Shape.ALL - Shape.ENDS)
	var high := tall - 0.13 - 0.14
	var rows := PackedVector2Array([Vector2(0.055, 0.0), Vector2(0.055, 0.10), Vector2(0.032, 0.14), Vector2(0.066, 0.36), Vector2(0.032, 0.72), Vector2(0.030, 0.86), Vector2(0.055, 0.90), Vector2(0.055, 1.0)])
	var slim := PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.055, 0.36), Vector2(0.035, 0.8), Vector2(0.05, 1.0)])
	for i in 8:
		var at := Vector3(-0.945 + i * 0.27, 0.14, 0)
		s.far = false
		s.turned(at, PackedVector2Array(Array(rows).map(func(p: Vector2) -> Vector2: return Vector2(p.x, p.y * high))), 7)
		s.far = true
		s.near = false
		s.turned(at, PackedVector2Array(Array(slim).map(func(p: Vector2) -> Vector2: return Vector2(p.x, p.y * high))), 4)
		s.near = true
	s.snow(Vector3(-1.2, tall, -0.15), Vector3(1.2, tall, 0.15), 0.085, 7)
	s.snow(Vector3(-1.2, 0.14, 0.05), Vector3(1.2, 0.14, 0.15), 0.035, 4)
	s.drift(-1.2, 1.2, 0.15, 0.12)


func _ball_post(s: Shape, tall: float, _look: int) -> void:
	var white := Color(0.80, 0.79, 0.76)
	s.brush(white, CHIPPED, tall)
	s.block(Vector3(0, -0.4, 0), Vector3(0.46, 0.58, 0.46), Shape.UPRIGHT | Shape.TOP)
	s.block(Vector3(0, 0.18, 0), Vector3(0.38, tall - 0.10, 0.38), Shape.UPRIGHT)
	s.block(Vector3(0, tall + 0.08, 0), Vector3(0.48, 0.07, 0.48))
	s.brush(white, MINERAL)
	var ball := PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.06, 0.04)])
	for i in 6:
		ball.append(Vector2(sin(0.4 + i * 0.549), 0.0) * 0.155 + Vector2(0, 0.19 - cos(0.4 + i * 0.549) * 0.155))
	s.turned(Vector3(0, tall + 0.15, 0), ball, 10)
	s.brush(WHITE, SNOW, 0.012)
	s.turned(Vector3(0, tall + 0.15, 0), PackedVector2Array([Vector2(0.140, 0.265), Vector2(0.135, 0.31), Vector2(0.085, 0.375), Vector2(0.0, 0.395)]), 10)
	s.brush(WHITE, SNOW, 0.012)
	s.taper(Vector3(0, tall + 0.15, 0), Vector2(0.235, 0.235), Vector2(0.10, 0.10), 0.06)


# --- Rails --------------------------------------------------------------------------------------

## Two or three square steel tubes, knocked about by years of traffic. The same from both sides.
func _box_rail(s: Shape, tall: float, look: int) -> void:
	var paint: Color = [Color(0.45, 0.42, 0.39), Color(0.48, 0.46, 0.44), Color(0.43, 0.38, 0.33)][look]
	var count := int((tall + 0.05) / 0.35)
	_ridge(s)
	for i in count:
		var y := tall - 0.075 - i * 0.30
		var bent := s.dice.randf_range(-0.012, 0.012)
		var sunk := s.dice.randf_range(-0.010, 0.004)
		var profile := PackedVector2Array([Vector2(-0.056, -0.068), Vector2(0.056, -0.068), Vector2(0.068, -0.056), Vector2(0.068, 0.056), Vector2(0.056, 0.068), Vector2(-0.056, 0.068), Vector2(-0.068, 0.056), Vector2(-0.068, -0.056), Vector2(-0.056, -0.068)])
		for half in 2:
			s.brush(paint, STEEL, y + 0.05)
			var from := Vector3(-1.0 + half, y + (sunk if half else 0.0), bent if half else 0.0)
			var to := Vector3(half, y + (0.0 if half else sunk), 0.0 if half else bent)
			s.frame = Transform3D(Basis(to - from, Vector3.UP, Vector3.BACK), from)
			s.along = from.x * 0.99
			s.extrude(profile, 0.0, 1.0)
			s.along = 0.0
			s.snow(Vector3(0.0, 0.068, -0.058), Vector3(1.0, 0.068, 0.058), 0.05, 4, Color(0.72, 0.71, 0.70))
			s.frame = Transform3D.IDENTITY
		if look == 0:
			# Sleeve over a joint, with its bolts.
			s.brush(paint.lightened(0.08), STEEL, y)
			s.box(Vector3(0.20, y - 0.077 + sunk * 0.8, -0.077), Vector3(0.62, y + 0.074 + sunk * 0.8, 0.077))


## What the ploughs leave under a rail.
static func _ridge(s: Shape) -> void:
	s.brush(GREY_SNOW, SNOW + HALF_MORE)
	s.extrude(PackedVector2Array([Vector2(0.46, -0.012), Vector2(0.25, 0.035), Vector2(0.07, 0.10), Vector2(-0.07, 0.10), Vector2(-0.25, 0.035), Vector2(-0.46, -0.012)]),
		-1.0, 1.0, 5, true, PackedFloat32Array([0.01, 0.04, 0.05, 0.05, 0.04, 0.01]), PackedFloat32Array([0.0, 0.8, 1.0, 1.0, 0.8, 0.0]))


func _box_rail_post(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.44, 0.41, 0.38), STEEL, tall)
	s.block(Vector3(0, -0.4, 0), Vector3(0.10, tall + 0.37, 0.115), Shape.UPRIGHT | Shape.TOP)
	s.block(Vector3(0, -0.02, 0), Vector3(0.26, 0.035, 0.26))


## Galvanised double wave on both sides of the posts.
func _wave_rail(s: Shape, tall: float, _look: int) -> void:
	var middle := tall - 0.165
	var wave := PackedVector2Array([Vector2(0.020, -0.156), Vector2(0.083, -0.118), Vector2(0.083, -0.074), Vector2(0.0, -0.022), Vector2(0.0, 0.022), Vector2(0.083, 0.074), Vector2(0.083, 0.118), Vector2(0.020, 0.156)])
	for side: float in [1.0, -1.0]:
		s.frame = Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO)
		s.brush(Color(0.66, 0.67, 0.68), ZINC, tall)
		var profile := PackedVector2Array()
		for p in wave:
			profile.append(Vector2(p.x + 0.085, p.y + middle))
		s.extrude(profile, -1.0, 1.0)
		s.snow(Vector3(-1.0, middle + 0.018, 0.075), Vector3(1.0, middle + 0.018, 0.125), 0.028, 5, Color(0.70, 0.69, 0.68))
		s.snow(Vector3(-1.0, tall - 0.012, 0.09), Vector3(1.0, tall - 0.012, 0.135), 0.022, 5, Color(0.70, 0.69, 0.68))
	s.frame = Transform3D.IDENTITY
	_ridge(s)


func _wave_rail_post(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.60, 0.61, 0.62), ZINC, tall)
	s.block(Vector3(0, -0.4, 0), Vector3(0.06, tall + 0.38, 0.11), Shape.UPRIGHT | Shape.TOP)
	s.block(Vector3(0, tall - 0.25, 0), Vector3(0.10, 0.16, 0.18))


## Reflectors on a rail: who drives along the line sees red ones, who comes against it white ones.
func _mark_red(s: Shape, _tall: float, _look: int) -> void:
	_mark(s, 0.0)


func _mark_white(s: Shape, _tall: float, _look: int) -> void:
	_mark(s, PI)


static func _mark(s: Shape, turn: float) -> void:
	s.frame = Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		s.quad(Vector3(0.056, -0.045, side * 0.098 + 0.028), Vector3(0.056, 0.045, side * 0.098 + 0.028), Vector3(0.056, 0.045, side * 0.098 - 0.028), Vector3(0.056, -0.045, side * 0.098 - 0.028))


## Black cast iron on a concrete kerb: a row of rings under the hand rail.
func _bridge_rail(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.60, 0.60, 0.58), MINERAL, 0.28)
	s.box(Vector3(-1.0, -0.4, -0.22), Vector3(1.0, 0.28, 0.22), Shape.ALL - Shape.BOTTOM)
	for side: float in [-1.0, 1.0]:
		s.snow(Vector3(-1.0, 0.28, side * 0.13 - 0.085), Vector3(1.0, 0.28, side * 0.13 + 0.085), 0.10, 6)
	s.drift(-1.0, 1.0, 0.22, 0.16, 4, GREY_SNOW)
	s.brush(BLACK, PAINTED)
	var top := 0.28 + tall
	_bars(s, 0.94, Vector2(0.37, top - 0.28), 0.0, 0.118, 0.022)
	for y: float in [0.36, top - 0.28, top - 0.10]:
		s.box(Vector3(-1.0, y, -0.022), Vector3(1.0, y + 0.035, 0.022), Shape.ALL - Shape.ENDS)
	s.box(Vector3(-1.0, top - 0.045, -0.045), Vector3(1.0, top, 0.045), Shape.ALL - Shape.ENDS)
	s.far = false
	for i in 11:
		s.rod(_ring(Vector3(-0.86 + i * 0.172, top - 0.172, 0), 0.070), 0.010, 3)
	s.far = true
	s.snow(Vector3(-0.98, top, -0.042), Vector3(0.98, top, 0.042), 0.055, 6)


func _bridge_rail_post(s: Shape, tall: float, _look: int) -> void:
	var top := 0.28 + tall
	s.brush(BLACK, PAINTED)
	s.block(Vector3(0, 0.2, 0), Vector3(0.18, 0.24, 0.18))
	s.block(Vector3(0, 0.44, 0), Vector3(0.12, tall - 0.12, 0.12), Shape.UPRIGHT)
	s.block(Vector3(0, top + 0.04, 0), Vector3(0.17, 0.04, 0.17))
	s.taper(Vector3(0, top + 0.08, 0), Vector2(0.07, 0.07), Vector2(0.01, 0.01), 0.06)
	s.snow(Vector3(-0.08, top + 0.08, -0.08), Vector3(0.08, top + 0.08, 0.08), 0.075, 1)


## Iron between massive stones: slim bars, and a cross with a ring in the middle of every field.
func _station_rail(s: Shape, tall: float, _look: int) -> void:
	s.brush(LIMESTONE, MINERAL, 0.36)
	s.box(Vector3(-2.5, -0.4, -0.24), Vector3(2.5, 0.34, 0.24), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-2.2, 0.34, -0.23), Vector3(2.2, 0.34, 0.23), 0.09, 10)
	s.drift(-2.2, 2.2, 0.24, 0.13, 8)
	s.brush(BLACK, PAINTED)
	for field in 3:
		var x := (field - 1) * 1.42
		s.frame = Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))
		_bars(s, 0.68, Vector2(0.44, tall - 0.03), 0.0, 0.113, 0.018)
		s.block(Vector3(-0.71, 0.3, 0), Vector3(0.045, tall - 0.27, 0.045), Shape.UPRIGHT)
		s.far = false
		var middle := (0.44 + tall) * 0.5
		s.rod(_ring(Vector3(0, middle, 0.012), 0.19, 14), 0.013, 4)
		s.rod(_ring(Vector3(0, middle, 0.012), 0.08, 8), 0.011, 3)
		for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			s.rod(PackedVector3Array([Vector3(way.x * 0.12, middle + way.y * 0.14, 0.012), Vector3(way.x * 0.68, middle + way.y * (tall - 0.50) * 0.5, 0.012)]), 0.011, 3)
		s.far = true
	s.frame = Transform3D.IDENTITY
	for y: float in [0.42, tall - 0.06]:
		s.box(Vector3(-2.2, y, -0.028), Vector3(2.2, y + 0.045, 0.028), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-2.15, tall - 0.015, -0.027), Vector3(2.15, tall - 0.015, 0.027), 0.045, 10)


func _station_post(s: Shape, tall: float, _look: int) -> void:
	s.brush(LIMESTONE, MINERAL, tall + 0.22)
	s.block(Vector3(0, -0.4, 0), Vector3(0.96, 0.84, 0.86), Shape.UPRIGHT)
	s.taper(Vector3(0, 0.44, 0), Vector2(0.48, 0.43), Vector2(0.40, 0.35), 0.06)
	s.block(Vector3(0, 0.48, 0), Vector3(0.80, tall - 0.33, 0.70), Shape.UPRIGHT)
	s.taper(Vector3(0, tall + 0.11, 0), Vector2(0.40, 0.35), Vector2(0.47, 0.42), 0.05)
	s.block(Vector3(0, tall + 0.16, 0), Vector3(0.96, 0.10, 0.86), Shape.UPRIGHT)
	s.taper(Vector3(0, tall + 0.26, 0), Vector2(0.48, 0.43), Vector2(0.30, 0.25), 0.07)
	s.snow(Vector3(-0.40, tall + 0.28, -0.35), Vector3(0.40, tall + 0.28, 0.35), 0.13, 3)


# --- Noise screens -----------------------------------------------------------------------------------

func _screen_foot(s: Shape, tall: float, _look: int) -> void:
	s.brush(CONCRETE, MINERAL, 0.4)
	s.box(Vector3(-1.25, -0.4, -0.18), Vector3(1.25, 0.4, 0.18), Shape.ALL - Shape.BOTTOM)
	s.snow(Vector3(-1.25, 0.4, 0.03), Vector3(1.25, 0.4, 0.175), 0.08, 7)
	s.snow(Vector3(-1.25, 0.4, -0.175), Vector3(1.25, 0.4, -0.03), 0.08, 5)
	s.drift(-1.25, 1.25, 0.18, 0.14, 5, GREY_SNOW)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	_screen_frame(s, tall - 0.4, 0)


func _screen_frame(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.56, 0.58, 0.59), ZINC)
	for y: float in [0.03, tall * 0.5, tall - 0.05]:
		s.box(Vector3(-1.25, y, -0.03), Vector3(1.25, y + 0.05, 0.03), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.22, tall, -0.028), Vector3(1.22, tall, 0.028), 0.05, 6)


func _panes(s: Shape, tall: float, _look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	_panes_low(s, tall - 0.4, 0)


func _panes_low(s: Shape, tall: float, _look: int) -> void:
	s.extrude(PackedVector2Array([Vector2(0, 0.05), Vector2(0, tall)]), -1.22, 1.22)


func _screen_post(s: Shape, tall: float, _look: int) -> void:
	s.brush(Color(0.50, 0.52, 0.53), ZINC)
	s.block(Vector3(0, -0.05, 0.05), Vector3(0.12, tall + 0.11, 0.014))
	s.block(Vector3(0, -0.05, -0.05), Vector3(0.12, tall + 0.11, 0.014))
	s.block(Vector3(0, -0.05, 0), Vector3(0.014, tall + 0.10, 0.10), Shape.ENDS | Shape.TOP)
	s.snow(Vector3(-0.06, tall + 0.06, -0.057), Vector3(0.06, tall + 0.06, 0.057), 0.04)


# --- Kerb --------------------------------------------------------------------------------------------------

func _kerb(s: Shape, tall: float, _look: int) -> void:
	_kerb_of(s, tall, 2.0, 10)


func _kerb_short(s: Shape, tall: float, _look: int) -> void:
	_kerb_of(s, tall, 0.5, 2)


## Pale granite, snow behind it, brown slush pushed against its foot.
static func _kerb_of(s: Shape, tall: float, half: float, steps: int) -> void:
	s.brush(Color(0.70, 0.69, 0.67), GRANITE + HALF_MORE)
	s.extrude(PackedVector2Array([Vector2(0.0, -0.2), Vector2(0.0, tall - 0.025), Vector2(-0.025, tall), Vector2(-0.30, tall), Vector2(-0.30, -0.2)]), -half, half)
	s.brush(Color(0.74, 0.74, 0.75), SNOW)
	s.extrude(PackedVector2Array([Vector2(-0.10, tall - 0.012), Vector2(-0.16, tall + 0.035), Vector2(-0.34, tall + 0.05), Vector2(-0.60, tall - 0.06)]), -half, half, steps, true, PackedFloat32Array([0.03, 0.03, 0.03, 0.02]))
	s.brush(Color(0.43, 0.40, 0.37), SNOW + HALF_MORE)
	s.extrude(PackedVector2Array([Vector2(0.45, -0.01), Vector2(0.18, 0.018), Vector2(-0.01, 0.06)]), -half, half, steps, true, PackedFloat32Array([0.008, 0.02, 0.05]), PackedFloat32Array([0.0, 0.7, 1.0]))


# --- Walls of changing height --------------------------------------------------------------------------------

## Concrete walls of a trench and the lining of a tunnel: every panel has its own shape,
## so a stretch of them is one mesh.
func _whole(kind: String, line: Line, stretch: Vector2, tall: float, options: Dictionary, dice: RandomNumberGenerator) -> void:
	var tunnel := kind == "tunnel_side"
	var spec: Dictionary = KINDS[kind]
	var top: PackedVector3Array = options.get("top", PackedVector3Array())
	if top.size() != line.points.size():
		top = PackedVector3Array(Array(line.points).map(func(p: Vector3) -> Vector3: return p + Vector3(0, tall, 0)))
	var joints := Line.joints(stretch, spec.long)
	var crest := PackedVector3Array()
	for first in range(0, joints.size() - 1, 20):
		var s := Shape.new()
		var last := mini(first + 20, joints.size() - 1)
		var origin := line.spot(joints[(first + last) / 2])
		for i in range(first, last):
			var a := line.spot(joints[i])
			var b := line.spot(joints[i + 1])
			var ta := line.spot(joints[i], top)
			var tb := line.spot(joints[i + 1], top)
			var place := _between(a, b, a.distance_to(b), true)
			var back := place.basis.z * -1.0
			if tunnel and Vector2(ta.x - a.x, ta.z - a.z).length() < 0.01:
				ta += back * (ta.y - a.y) * 0.055
				tb += back * (tb.y - b.y) * 0.055
			if i == first and crest.is_empty():
				crest.append(ta + back * 0.18)
			crest.append(tb + back * 0.18)
			place.origin -= origin
			s.along = -(joints[i] + joints[i + 1]) * 0.5
			if tunnel:
				_lining(s, place, a - origin, b - origin, ta - origin, tb - origin, dice)
			else:
				_panel(s, place, a - origin, b - origin, ta - origin, tb - origin, dice)
		var node := MeshKit.add(town.home(origin), s.mesh(), _stuff.edge, Transform3D(Basis.IDENTITY, origin))
		node.visibility_range_end = spec.seen
	if options.get("screen", false) and not tunnel:
		var high: float = 2.0 if options.screen is bool else options.screen
		var above := Line.new(crest)
		_row(KINDS.screen_on_wall, above, Vector2(0, above.at[-1]), high, dice)


## Corner points of a panel's front in its own frame, `up` 0 at the foot and 1 at the top.
static func _face(place: Transform3D, a: Vector3, b: Vector3, ta: Vector3, tb: Vector3) -> Array:
	var into := place.affine_inverse()
	return [into * b, into * tb, into * ta, into * a]


func _panel(s: Shape, place: Transform3D, a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, dice: RandomNumberGenerator) -> void:
	var c := _face(place, a, b, ta, tb)
	var half: float = c[3].x
	var sunk := Vector3(0, -0.5, 0)
	var under := Vector3(0, -0.16, 0)
	var high: float = (c[1].y - c[0].y + c[2].y - c[3].y) * 0.5
	if high < 0.03:
		return
	s.frame = place
	var paint := Color(0.66, 0.66, 0.635) * dice.randf_range(0.90, 1.05)
	var groove := Vector3(0.022, 0, 0)
	var deep := Vector3(0, 0, -0.03)
	s.brush(paint, MINERAL, maxf(c[1].y, c[2].y) - 0.12)
	s.quad(c[0] + sunk + groove, c[1] + under + groove, c[2] + under - groove, c[3] + sunk - groove)
	s.quad(c[0] + sunk + deep, c[1] + under + deep, c[1] + under + groove, c[0] + sunk + groove, 0.25, 0.25)
	s.quad(c[3] + sunk - groove, c[2] + under - groove, c[2] + under + deep, c[3] + sunk + deep, 0.25, 0.25)
	# The dark band: a low wash of tar and road dirt.
	s.brush(Color(0.30, 0.295, 0.29), MINERAL, 0.55)
	var out := Vector3(0, 0, 0.03)
	var left: Vector3 = c[0] + Vector3(0, minf(0.5, (c[1].y - c[0].y) * 0.5), 0)
	var right: Vector3 = c[3] + Vector3(0, minf(0.5, (c[2].y - c[3].y) * 0.5), 0)
	s.quad(c[0] + sunk + out, left + out, right + out, c[3] + sunk + out)
	s.quad(left + out, left + Vector3(0, 0.03, 0), right + Vector3(0, 0.03, 0), right + out)
	var rear := Vector3(0, 0, -0.4)
	s.quad(c[3] + sunk + rear, c[2] + under + rear, c[1] + under + rear, c[0] + sunk + rear)
	s.quad(c[0] + sunk + rear, c[1] + under + rear, c[1] + under + deep, c[0] + sunk + deep)
	s.quad(c[3] + sunk + deep, c[2] + under + deep, c[2] + under + rear, c[3] + sunk + rear)
	s.frame = _between(ta, tb, half * 2.0)
	s.brush(Color(0.63, 0.63, 0.61), MINERAL, 0.0)
	s.open = 0.35
	s.box(Vector3(-half, -0.17, -0.42), Vector3(half, 0.0, 0.07), Shape.BOTTOM)
	s.open = 1.0
	s.box(Vector3(-half, -0.17, -0.42), Vector3(half, 0.0, 0.07), Shape.FRONT | Shape.BACK | Shape.TOP | Shape.ENDS)
	s.snow(Vector3(-half, 0.0, -0.41), Vector3(half, 0.0, 0.055), 0.13, 5)
	s.frame = _between(a, b, half * 2.0)
	s.drift(-half, half, 0.02, minf(0.17, high * 0.5), 4, GREY_SNOW)
	s.frame = Transform3D.IDENTITY


func _lining(s: Shape, place: Transform3D, a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, dice: RandomNumberGenerator) -> void:
	var c := _face(place, a, b, ta, tb)
	var high: float = (c[1].y - c[0].y + c[2].y - c[3].y) * 0.5
	if high < 0.03:
		return
	s.frame = place
	var sunk := Vector3(0, -0.5, 0)
	var gap := Vector3(0.008, 0, 0)
	var band := minf(0.95, high * 0.5)
	# Rows of smooth plates over a dark plinth.
	var levels := [band / high]
	while (1.0 - levels[-1]) * high > 2.6:
		levels.append(levels[-1] + 1.8 / high)
	levels.append(1.0)
	var paint := Color(0.86, 0.76, 0.57)
	s.brush(Color(0.20, 0.19, 0.18), MINERAL)
	s.quad(c[0] + sunk + Vector3(0, 0, -0.025), c[1] + Vector3(0, 0, -0.025), c[2] + Vector3(0, 0, -0.025), c[3] + sunk + Vector3(0, 0, -0.025))
	for k in levels.size() - 1:
		s.brush(paint * dice.randf_range(0.93, 1.03), ENAMEL, high)
		var low: float = levels[k]
		var up: float = levels[k + 1]
		var lift := Vector3(0, 0.008, 0)
		s.quad(c[0].lerp(c[1], low) + gap + lift, c[0].lerp(c[1], up) + gap - lift, c[3].lerp(c[2], up) - gap - lift, c[3].lerp(c[2], low) - gap + lift)
	s.brush(Color(0.27, 0.25, 0.23), ENAMEL, band)
	var out := Vector3(0, 0, 0.07)
	var left: Vector3 = c[0].lerp(c[1], levels[0])
	var right: Vector3 = c[3].lerp(c[2], levels[0])
	s.quad(c[0] + sunk + out, left + out, right + out, c[3] + sunk + out)
	s.quad(left + out, left + Vector3(0, 0.02, -0.01), right + Vector3(0, 0.02, -0.01), right + out)
	s.frame = Transform3D.IDENTITY


# --- Demo ----------------------------------------------------------------------------------------------------------

## A straight piece of edge beside the test street, from z = `from` on, seen from the street.
func _demo(kind: String, x: float, from: float, long: float, options := {}, climb := 0.0) -> void:
	var path := PackedVector3Array()
	var count := 6
	for i in count + 1:
		var t := float(i) / count
		var z := from - long * (t if x > 0.0 else 1.0 - t)
		path.append(Vector3(x, climb * (from - z), z))
	run(kind, path, options)
	if climb:
		var middle := Vector3(x, climb * long * 0.5 - 0.02, from - long * 0.5)
		var ramp := PlaneMesh.new()
		ramp.size = Vector2(3.4, long)
		MeshKit.add(town, ramp, Town.paint(Color(0.62, 0.64, 0.69), 0.92), Transform3D(Basis(Vector3.RIGHT, atan(climb)), middle))


func demo() -> Array:
	_demo("kerb", 4.0, 60.0, 460.0)
	_demo("kerb", -4.0, 60.0, 460.0)
	_demo("green_sheet", 6.4, 30.0, 40.0, {"gaps": [[15.0, 18.0]]})
	_demo("green_mesh", -6.0, 30.0, 25.0)
	_demo("bars_low", -5.0, 2.0, 14.0)
	_demo("green_sheet_plinth", 6.4, -14.0, 30.0, {}, 0.05)
	_demo("bars_black", -6.0, -14.0, 14.0)
	_demo("bars_pink", -6.0, -30.0, 14.0)
	_demo("turquoise_mesh", 6.0, -50.0, 26.0)
	_demo("posts_grille", -6.2, -50.0, 26.0)
	_demo("cemetery", 6.6, -122.0, 42.0)
	_demo("waffle_wall", -6.4, -82.0, 36.0, {}, 0.03)
	_demo("slab_wall", 6.4, -82.0, 32.0)
	_demo("hoarding", -5.6, -124.0, 32.0)
	_demo("stone_wall", 3.2, -170.0, 14.0)
	run("stone_wall", PackedVector3Array([Vector3(3.2, 0, -184), Vector3(3.2, 0, -193), Vector3(3.5, 0, -195.5), Vector3(4.6, 0, -197.6), Vector3(6.6, 0, -198.8), Vector3(14, 0, -199.4)]), {"fence": true, "seed": 2})
	_demo("granite_parapet", -5.6, -162.0, 16.0)
	_demo("balustrade", -5.6, -180.0, 17.0)
	_demo("steel_rail", 0.0, -204.0, 44.0)
	_demo("wave_rail", 4.6, -204.0, 28.0)
	_demo("steel_rail", -4.6, -204.0, 28.0, {"bars": 3})
	_demo("bridge_rail", 5.2, -240.0, 24.0)
	_demo("station_rail", -5.4, -240.0, 26.0)
	var foot := PackedVector3Array()
	var top := PackedVector3Array()
	for i in 13:
		foot.append(Vector3(4.6 + 0.0025 * i * i, 0, -300.0 - i * 6.0))
		top.append(foot[-1] + Vector3(0, 6.4 * minf(1.0, 0.16 * i), 0))
	run("trench_wall", foot, {"top": top, "screen": true})
	_demo("glass_screen", -5.6, -276.0, 30.0)
	_demo("tunnel_side", -4.6, -326.0, 44.0)
	return [["green_sheet", Vector3(1.8, 1.15, 34), Vector3(6.0, 1.1, 16)],
		["mesh_and_lawn", Vector3(-1.4, 1.15, 28), Vector3(-6.0, 0.9, 14)],
		["plinth_climbing", Vector3(1.2, 1.15, -12), Vector3(6.4, 1.6, -28)],
		["bars", Vector3(-1.0, 1.15, -16), Vector3(-6.0, 0.8, -29)],
		["turquoise", Vector3(1.0, 1.15, -48), Vector3(6.0, 1.2, -60)],
		["posts_grille", Vector3(-1.0, 1.15, -47), Vector3(-6.2, 1.2, -60)],
		["cemetery", Vector3(1.8, 1.15, -120), Vector3(6.4, 1.3, -138)],
		["cemetery_near", Vector3(1.4, 1.15, -128), Vector3(6.6, 1.3, -137)],
		["waffle", Vector3(-1.6, 1.15, -82), Vector3(-6.4, 1.6, -98)],
		["slab", Vector3(1.8, 1.15, -80), Vector3(6.4, 1.2, -94)],
		["hoarding", Vector3(-1.6, 1.15, -122), Vector3(-5.6, 1.3, -138)],
		["stone_near", Vector3(1.2, 1.15, -175), Vector3(3.2, 0.62, -178.2)],
		["stone", Vector3(0.6, 1.15, -168), Vector3(3.4, 0.6, -182)],
		["stone_fence", Vector3(0.4, 1.15, -185), Vector3(3.2, 0.9, -190)],
		["granite", Vector3(-1.6, 1.15, -162), Vector3(-5.6, 0.7, -172)],
		["balustrade", Vector3(-1.6, 1.15, -179), Vector3(-5.6, 0.7, -188)],
		["steel_rail", Vector3(1.8, 1.15, -202), Vector3(0.6, 0.6, -216)],
		["wave_rail", Vector3(2.2, 1.15, -204), Vector3(4.6, 0.6, -212)],
		["three_bars", Vector3(-2.0, 1.15, -204), Vector3(-4.6, 0.6, -212)],
		["bridge_rail", Vector3(1.8, 1.15, -240), Vector3(5.2, 0.8, -249)],
		["station_rail", Vector3(-1.4, 1.15, -239), Vector3(-5.4, 0.9, -250)],
		["trench", Vector3(-1.0, 1.15, -296), Vector3(4.4, 3.0, -330)],
		["trench_near", Vector3(1.6, 1.15, -336), Vector3(5.2, 3.0, -352)],
		["glass", Vector3(-1.4, 1.15, -274), Vector3(-5.6, 1.4, -286)],
		["tunnel", Vector3(1.0, 1.15, -324), Vector3(-3.6, 2.2, -346)],
		["whole_street", Vector3(1.8, 1.15, 20), Vector3(1.5, 1.4, -40)],
		["stone_corner", Vector3(0.6, 1.15, -188), Vector3(3.8, 0.7, -196)]]
