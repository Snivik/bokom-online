class_name KitFences
extends RefCounted
## What runs along the roads of Рублёвка, and the railway crossing. run() lays one kind of edge along a
## line exactly as KitEdges.run() does, put() sets the single things of FenceThings, finish() writes
## everything out. The side seen from the road lies to the LEFT of the line.
##
## A piece is built round x = 0 with its front towards +Z and its foot at y = 0, and goes 0.9 m into the
## ground: these roads climb up to 13 in 100.

const Shape := KitEdges.Shape
const Line := KitEdges.Line

## The finishes, see FenceStuff.
const MINERAL := FenceStuff.MINERAL
const PAINTED := FenceStuff.PAINTED
const STEEL := FenceStuff.STEEL
const SNOW := FenceStuff.SNOW
const ZINC := FenceStuff.ZINC
const ICE := FenceStuff.ICE
const BRICK := FenceStuff.BRICK
const TIMBER := FenceStuff.TIMBER
const PLASTER := FenceStuff.PLASTER
const RUBBLE := FenceStuff.RUBBLE
const GROUND := FenceStuff.GROUND
const RUSTY := FenceStuff.RUSTY
const CLOTH := FenceStuff.CLOTH
const HALF_MORE := FenceStuff.HALF_MORE

const SINK := -0.9 # how far everything goes into the ground
const WHITE := FenceStuff.WHITE
const GREY_SNOW := FenceStuff.GREY_SNOW
const CONCRETE := Color(0.60, 0.60, 0.58)
const DARK := Color(0.19, 0.19, 0.20)
const SCREEN_GREEN := Color(0.10, 0.41, 0.25)
const RED_BRICK := Color(0.60, 0.31, 0.22)
const BROWN_BRICK := Color(0.49, 0.36, 0.27)
const SHEETS := {"brown": Color(0.30, 0.235, 0.195), "green": Color(0.10, 0.34, 0.21), "black": Color(0.17, 0.17, 0.18), "grey": Color(0.50, 0.52, 0.54), "dark": Color(0.23, 0.21, 0.195)}
const HEIGHTS := {"brown": 3.0, "green": 3.5, "black": 4.0}

## long: metres covered by one piece. tall: its height, if run() is not told another.
## steps: stands in level steps where the ground climbs; the others lean with it.
## piece, post, end: what is built for each piece, between the pieces, at both ends of a row.
## foot: how far in front of the line the snow blown against it begins.
## rhythm: the looks of the pieces in turn; looks: how many there are, picked by chance. seen: from how far.
const KINDS := {
	"sound_screen": {"long": 3.0, "tall": 4.5, "piece": ["cassettes", "strip"], "post": ["screen_post"], "rhythm": [0, 0, 1, 2, 2, 2, 2, 0, 1, 0, 0, 2, 2, 2], "seen": 420.0},
	"sound_glass": {"long": 3.0, "tall": 4.0, "piece": ["glass_frame", "glass"], "post": ["screen_post"], "seen": 420.0},
	"brown_sheet": {"long": 2.5, "tall": 3.0, "foot": 0.03, "steps": true, "piece": ["sheet"], "post": ["sheet_post"], "looks": 3, "seen": 300.0, "wonky": 0.006},
	"black_sheet": {"long": 2.5, "tall": 4.0, "foot": 0.03, "steps": true, "piece": ["sheet"], "post": ["sheet_post"], "looks": 3, "seen": 300.0, "wonky": 0.004},
	"brick_sheet": {"long": 3.5, "tall": 2.5, "foot": 0.20, "steps": true, "piece": ["brick_field"], "post": ["brick_post"], "looks": 2, "seen": 320.0},
	"creeper_wall": {"long": 3.0, "tall": 3.0, "piece": ["plaster", "twigs"], "looks": 3, "seen": 300.0},
	"pink_stone": {"long": 3.0, "tall": 4.0, "foot": 0.02, "steps": true, "piece": ["pink_base", "pink_top"], "post": ["pink_post"], "looks": 3, "seen": 320.0},
	"field_fence": {"long": 2.5, "tall": 2.0, "piece": ["wires"], "post": ["wire_post"], "seen": 130.0},
	"retaining_wall": {"long": 2.5, "tall": 5.0, "whole": true, "seen": 420.0},
	"bar_rail": {"long": 2.0, "tall": 1.0, "piece": ["bridge_kerb"], "post": ["bridge_post"], "looks": 2, "seen": 200.0},
	"ped_rail": {"long": 2.0, "tall": 1.0, "piece": ["thin_rail"], "seen": 120.0},
	"wire_line": {"long": 40.0, "tall": 9.0, "whole": true, "seen": 260.0, "solid": false}}
## Parts that wear something else than the common material.
const OTHER := {"wires": "wires", "strip": "glass", "glass": "glass", "twigs": "twigs"}
const SHADOWLESS := ["wires", "strip", "glass", "twigs", "thin_rail", "snow_foot"]

var town: Town
var things: FenceThings
var _stuff := {} # name -> material
var _parts := {} # part, look and options -> {mesh, material, places, ...}
var _rough := FastNoiseLite.new()


func _init(on: Town) -> void:
	town = on
	_rough.seed = 11
	_rough.frequency = 1.0
	_stuff = {"fence": town.shader("kit_fence", {"noise": town.noise}),
		"wires": town.shader("kit_edge_wires", {"noise": town.noise}),
		"glass": town.shader("kit_fence_glass", {"noise": town.noise}),
		"twigs": town.shader("kit_fence_twigs", {"noise": town.noise}),
		"cable": town.shader("kit_fence_cable")}
	things = FenceThings.new(town, _stuff.fence)


## Lays one kind of edge along `path`, the foot of the thing on the ground.
## options: gaps [[from, to], ...] in metres along the path; seed; tall, metres; level, see Taken;
## brown_sheet: colour (brown, green, black, grey), mesh (true or metres of wire on top);
## brick_sheet: fill (sheet, timber, iron), colour of the sheet; pink_stone: fill (sheet, cloth);
## retaining_wall: top, the upper edge, one point for each of the path; back, metres the cap goes behind it;
## wire_line: pole (wood, concrete), every, metres; reach, how far the poles stand to the right of the line.
func run(kind: String, path: PackedVector3Array, options := {}) -> void:
	assert(KINDS.has(kind), "no such fence: " + kind)
	if path.size() < 2:
		return
	var spec: Dictionary = KINDS[kind]
	var how := _how(kind, options)
	var line := Line.new(path)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([kind, options.get("seed", 1)])
	var ended := -1.0
	if spec.get("solid", true):
		_note(kind, line, options, how.tall + how.get("mesh", 0.0))
	for stretch: Vector2 in line.stretches(options.get("gaps", [])):
		var joined := stretch.x == ended # the row before has put its last post here
		ended = stretch.y
		match kind:
			"retaining_wall":
				_retain(line, stretch, how.tall, options, dice)
			"wire_line":
				_wire(line, stretch, how.tall, options, dice, joined)
			_:
				_row(spec, line, stretch, how, dice, joined)


## What the parts of a kind have to know. Pieces with the same answers share their meshes.
static func _how(kind: String, options: Dictionary) -> Dictionary:
	var how := {"tall": float(options.get("tall", KINDS[kind].tall))}
	match kind:
		"brown_sheet", "black_sheet":
			how.colour = options.get("colour", "black" if kind == "black_sheet" else "brown")
			how.tall = float(options.get("tall", HEIGHTS.get(how.colour, 3.0)))
			var mesh: Variant = options.get("mesh", 0.0)
			how.mesh = (0.6 if mesh else 0.0) if mesh is bool else float(mesh)
		"brick_sheet":
			how.fill = options.get("fill", "sheet")
			how.colour = options.get("colour", "dark")
		"pink_stone":
			how.fill = options.get("fill", "sheet")
	return how


## Width along X, depth along Z and height of a piece of an edge or of a single thing.
static func ground(kind: String, options := {}) -> Vector3:
	if not KINDS.has(kind):
		return FenceThings.ground(kind, options)
	var how := _how(kind, options)
	var deep: float = {"sound_screen": 0.4, "sound_glass": 0.4, "brick_sheet": 0.62, "creeper_wall": 0.75, "pink_stone": 0.5, "retaining_wall": 0.4 + options.get("back", 4.0), "bar_rail": 0.5, "wire_line": 2.0}.get(kind, 0.12)
	return Vector3(KINDS[kind].long, deep, how.tall + how.get("mesh", 0.0) + (0.3 if kind == "bar_rail" else 0.0))


## Sets a single thing; the place stands on the ground and the front of the thing looks along its +Z.
func put(kind: String, place: Transform3D, options := {}) -> void:
	things.put(kind, place, options)


## Tells the list of taken ground where it runs.
func _note(kind: String, line: Line, options: Dictionary, tall: float) -> void:
	var whole := town.taken.whole()
	var half := 0.3 if kind == "retaining_wall" else 0.12
	for stretch: Vector2 in line.stretches(options.get("gaps", [])):
		var joints := Line.joints(stretch, 2.0)
		for i in joints.size() - 1:
			var a := line.spot(joints[i])
			var b := line.spot(joints[i + 1])
			town.taken.note("wall", kind, Taken.strip(Vector2(a.x, a.z), Vector2(b.x, b.z), half), 0.0, tall, whole, options.get("level", 0))


func finish() -> void:
	for part: Dictionary in _parts.values():
		if part.places and part.mesh:
			town.scatter(part.mesh, part.material, part.places, part.shadows, part.seen, 0.0, not part.dense)
		part.places = []
	things.finish()


# --- Laying -------------------------------------------------------------------

func _row(spec: Dictionary, line: Line, stretch: Vector2, how: Dictionary, dice: RandomNumberGenerator, joined := false) -> void:
	var joints := Line.joints(stretch, spec.long)
	var rhythm: Array = spec.get("rhythm", [])
	var shift := dice.randi() % maxi(rhythm.size(), 1)
	var last := joints.size() - 1
	var places: Array[Transform3D] = []
	var ends: Array[Vector2] = [] # how high each piece stands at its two ends
	for i in last:
		var a := line.spot(joints[i])
		var b := line.spot(joints[i + 1])
		# Nobody cuts a step of a few centimetres: on gentle ground even sheets lean with it.
		var steps: bool = spec.get("steps", false) and absf(a.y - b.y) > 0.07
		var place := KitEdges._between(a, b, spec.long, steps)
		places.append(place)
		ends.append(Vector2(place.origin.y, place.origin.y) if steps else Vector2(a.y, b.y))
		if spec.has("foot"):
			var lying := KitEdges._between(a, b, 1.0)
			lying.origin += lying.basis.z * spec.foot
			_put(["snow_foot"], {"seen": 130.0}, {}, dice.randi() % 2, lying)
		var look: int = rhythm[(i + shift) % rhythm.size()] if rhythm else dice.randi() % int(spec.get("looks", 1))
		if spec.has("wonky"):
			place = place * Transform3D(Basis(Vector3.RIGHT, dice.randfn(0.0, spec.wonky)), Vector3(0, dice.randf_range(-0.02, 0.01), 0))
		_put(spec.piece, spec, how, look, place)
	for i in range(int(joined), last + 1):
		var before := places[maxi(i - 1, 0)]
		var after := places[mini(i, last - 1)]
		var x := (before.basis.x.normalized() + after.basis.x.normalized())
		x.y = 0.0
		x = x.normalized()
		var foot := line.spot(joints[i])
		foot.y = maxf(ends[maxi(i - 1, 0)].y if i > 0 else -INF, ends[mini(i, last - 1)].x if i < last else -INF)
		var place := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), foot)
		_put(spec.get("post", []), spec, how, 0, place)
		if (i == 0 or i == last) and not line.mild.has(joints[i]):
			_put(spec.get("end", []), spec, how, 0, place)


func _put(parts: Array, spec: Dictionary, how: Dictionary, look: int, place: Transform3D) -> void:
	for part: String in parts:
		var key := "%s %d %s" % [part, look, how]
		if not _parts.has(key):
			var shape := Shape.new(look)
			call("_" + part, shape, how, look)
			_parts[key] = {"mesh": shape.mesh() if shape._order else null, "material": _stuff[OTHER.get(part, "fence")], "places": [], "shadows": not part in SHADOWLESS, "seen": spec.seen, "dense": part in ["cassettes", "brick_field"]}
			if how.get("mesh", 0.0) and part == "sheet":
				_parts[key + " wires"] = {"mesh": _wires_above(how), "material": _stuff.wires, "places": [], "shadows": false, "seen": 160.0, "dense": false}
		_parts[key].places.append(place)
		if _parts.has(key + " wires"):
			_parts[key + " wires"].places.append(place)


## A metre of snow blown against the foot of a fence.
func _snow_foot(s: Shape, _how_: Dictionary, _look: int) -> void:
	s.drift(-0.5, 0.5, 0.0, 0.20, 5) # all as high, or there would be a step between two of them


## A deeper one, for walls: long low waves instead of the small ones of a drift.
static func _bank(s: Shape, half: float, z: float, high: float, steps: int) -> void:
	s.brush(WHITE, SNOW)
	s.extrude(PackedVector2Array([Vector2(z + high * 2.9, -0.06), Vector2(z + high * 1.9, high * 0.20), Vector2(z + high * 1.0, high * 0.52), Vector2(z + high * 0.35, high * 0.86), Vector2(z - 0.03, high)]),
		-half, half, steps, true, PackedFloat32Array([0.01, 0.05, 0.07, 0.07, 0.06]))


# --- Noise screens ---------------------------------------------------------------

const FOOT := 0.4 # the concrete under a noise screen


static func _concrete_foot(s: Shape, half: float, high: float, thick: float) -> void:
	s.brush(CONCRETE, MINERAL, high)
	s.box(Vector3(-half, SINK, -thick), Vector3(half, high, thick), Shape.UPRIGHT)
	s.box(Vector3(-half, high - 0.001, -thick), Vector3(half, high, thick), Shape.TOP)
	for side: float in [-1.0, 1.0]:
		s.snow(Vector3(-half, high, minf(side * thick, side * 0.075)), Vector3(half, high, maxf(side * thick, side * 0.075)), 0.07, 6)
	s.drift(-half, half, thick, 0.20, 6, GREY_SNOW)


## Which of the rows of cassettes is a pane instead, counted from below.
static func _pane_row(how: Dictionary, look: int) -> int:
	return _rows(how) - 4 if look == 2 else -9


static func _rows(how: Dictionary) -> int:
	return maxi(roundi((how.tall - FOOT) / 0.5), 2)


## Flat steel boxes as long as the bay, laid into the posts from above, each with four ribs along it.
func _cassettes(s: Shape, how: Dictionary, look: int) -> void:
	s.simple_from = 0.06
	_concrete_foot(s, 1.5, FOOT, 0.17)
	var rows := _rows(how)
	var high: float = (how.tall - FOOT) / rows
	var pane := _pane_row(how, look)
	for i in rows:
		var y := FOOT + i * high
		if i == pane or i == pane + 1:
			continue
		var paint := SCREEN_GREEN.lightened(s.dice.randf_range(0.0, 0.05))
		if look == 1 and i == 3:
			paint = Color(0.20, 0.42, 0.27) # a new one among the old
		s.brush(paint, PAINTED, how.tall)
		var out := s.dice.randf_range(-0.004, 0.004)
		s.far = false
		var profile := PackedVector2Array([Vector2(0.0, y), Vector2(0.0, y + 0.012), Vector2(0.035 + out, y + 0.014)])
		var pitch := (high - 0.03) / 4.0
		for k in 4:
			var from := y + 0.02 + k * pitch
			profile.append_array([Vector2(0.035 + out, from + pitch * 0.18), Vector2(0.060 + out, from + pitch * 0.34), Vector2(0.060 + out, from + pitch * 0.72), Vector2(0.035 + out, from + pitch * 0.88)])
		profile.append(Vector2(0.035 + out, y + high))
		s.extrude(profile, -1.5, 1.5)
		s.far = true
		s.near = false
		s.open = 0.35
		s.box(Vector3(-1.5, y, 0.0), Vector3(1.5, y + 0.03, 0.03), Shape.FRONT)
		s.open = 0.92
		s.box(Vector3(-1.5, y + 0.03, 0.0), Vector3(1.5, y + high, 0.045), Shape.FRONT)
		s.near = true
		s.open = 1.0
		s.box(Vector3(-1.5, y + 0.01, -0.07), Vector3(1.5, y + high, -0.03), Shape.BACK)
	if pane >= 0:
		var low := FOOT + pane * high
		s.brush(Color(0.42, 0.45, 0.45), ZINC)
		for y: float in [low, low + high * 2.0 - 0.05]:
			s.box(Vector3(-1.5, y, -0.06), Vector3(1.5, y + 0.05, 0.062), Shape.ALL - Shape.ENDS)
		s.snow(Vector3(-1.4, low + 0.05, 0.005), Vector3(1.4, low + 0.05, 0.06), 0.035, 4)
	s.brush(SCREEN_GREEN.darkened(0.15), PAINTED)
	s.box(Vector3(-1.5, how.tall - 0.02, -0.09), Vector3(1.5, how.tall + 0.035, 0.085), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.44, how.tall + 0.035, -0.088), Vector3(1.44, how.tall + 0.035, 0.083), 0.085, 6)


## The pale strip that some of the panels have at the height of a lorry's cab.
func _strip(s: Shape, how: Dictionary, look: int) -> void:
	var pane := _pane_row(how, look)
	if pane < 0:
		return
	var high: float = (how.tall - FOOT) / _rows(how)
	var low := FOOT + pane * high
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, low, 0))
	s.brush(Color(0.60, 0.68, 0.64), 0.0)
	s.open = 0.55
	s.box(Vector3(-1.44, 0.05, -0.02), Vector3(1.44, high * 2.0 - 0.05, 0.02), Shape.FRONT)


## A steel H, its broad side to the road, that holds the panels in its grooves.
func _screen_post(s: Shape, how: Dictionary, _look: int) -> void:
	var top: float = how.tall + 0.10
	s.brush(Color(0.40, 0.42, 0.42), ZINC, top)
	for z: float in [0.082, -0.096]:
		s.box(Vector3(-0.09, SINK, z), Vector3(0.09, top, z + 0.014), Shape.UPRIGHT | Shape.TOP)
	s.box(Vector3(-0.006, FOOT, -0.09), Vector3(0.006, top, 0.09), Shape.ENDS | Shape.TOP)
	# Its foot plate on the concrete, with bolts.
	s.box(Vector3(-0.15, FOOT - 0.01, -0.165), Vector3(0.15, FOOT + 0.022, 0.165), Shape.ALL - Shape.BOTTOM)
	s.far = false
	for x: float in [-0.12, 0.12]:
		s.block(Vector3(x, FOOT + 0.02, 0.135), Vector3(0.03, 0.05, 0.03), Shape.UPRIGHT | Shape.TOP)
	s.far = true
	s.snow(Vector3(-0.09, top, -0.09), Vector3(0.09, top, 0.09), 0.07, 1)


func _glass_frame(s: Shape, how: Dictionary, _look: int) -> void:
	_concrete_foot(s, 1.5, FOOT, 0.17)
	s.brush(Color(0.27, 0.36, 0.32), PAINTED)
	for y: float in [FOOT, (FOOT + how.tall) * 0.5 - 0.03, how.tall - 0.07]:
		s.box(Vector3(-1.5, y, -0.035), Vector3(1.5, y + 0.07, 0.035), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.42, how.tall, -0.034), Vector3(1.42, how.tall, 0.034), 0.06, 6)
	s.snow(Vector3(-1.40, (FOOT + how.tall) * 0.5 + 0.04, -0.034), Vector3(1.40, (FOOT + how.tall) * 0.5 + 0.04, 0.034), 0.03, 5)


func _glass(s: Shape, how: Dictionary, _look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, FOOT + 0.07, 0))
	s.brush(Color(0.16, 0.60, 0.42), 0.0)
	s.open = 0.42
	s.box(Vector3(-1.42, 0.0, -0.01), Vector3(1.42, how.tall - FOOT - 0.14, 0.01), Shape.FRONT)
	s.brush(Color(0.40, 0.85, 0.62), 0.0) # the cut edges
	s.open = 0.75
	for x: float in [-1.42, 1.405]:
		s.box(Vector3(x, 0.0, -0.01), Vector3(x + 0.015, how.tall - FOOT - 0.14, 0.012), Shape.FRONT)


# --- Sheet fences -----------------------------------------------------------------------

func _sheet(s: Shape, how: Dictionary, look: int) -> void:
	var paint: Color = SHEETS[how.colour]
	s.brush([paint, paint.lightened(0.025), paint.darkened(0.08)][look], PAINTED, how.tall)
	if how.tall > 3.2: # the sheets come 3 m long: a second row laps over the first
		var lap := 2.3
		KitEdges._folded(s, 1.25, Vector2(SINK, lap), 0.137, 0.022)
		s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.010))
		KitEdges._folded(s, 1.25, Vector2(lap - 0.06, how.tall - 0.02), 0.137, 0.022)
		s.brush(paint.darkened(0.5), PAINTED)
		s.open = 0.3
		s.box(Vector3(-1.25, lap - 0.075, -0.012), Vector3(1.25, lap - 0.06, 0.012), Shape.FRONT)
		s.frame = Transform3D.IDENTITY
	else:
		KitEdges._folded(s, 1.25, Vector2(SINK, how.tall - 0.02), 0.137, 0.022)
	s.brush(paint.darkened(0.12), PAINTED)
	s.box(Vector3(-1.25, how.tall - 0.055, -0.03), Vector3(1.25, how.tall, 0.036), Shape.FRONT | Shape.BACK | Shape.TOP)
	s.snow(Vector3(-1.24, how.tall, -0.028), Vector3(1.24, how.tall, 0.034), 0.06, 6)
	for y: float in [0.45, how.tall - 0.5]: # the rails behind it
		s.box(Vector3(-1.25, y, -0.045), Vector3(1.25, y + 0.04, -0.004), Shape.BACK | Shape.TOP)
	if how.mesh:
		var top: float = how.tall + how.mesh
		s.brush(DARK, PAINTED)
		s.box(Vector3(-1.25, top - 0.02, -0.015), Vector3(1.25, top + 0.01, 0.015), Shape.ALL - Shape.ENDS)
		s.snow(Vector3(-1.24, top + 0.01, -0.015), Vector3(1.24, top + 0.01, 0.015), 0.030, 5)


## Welded wire above the sheet.
func _wires_above(how: Dictionary) -> ArrayMesh:
	var s := Shape.new()
	s.brush(Color(0.20, 0.20, 0.21), PAINTED)
	s.box(Vector3(-1.25, how.tall + 0.02, -0.001), Vector3(1.25, how.tall + how.mesh, 0.0), Shape.FRONT)
	return s.mesh()


func _sheet_post(s: Shape, how: Dictionary, _look: int) -> void:
	var paint: Color = SHEETS[how.colour]
	var top: float = how.tall + (how.mesh + 0.04 if how.mesh else 0.05)
	s.brush(paint.darkened(0.25), PAINTED)
	s.box(Vector3(-0.035, SINK, -0.07), Vector3(0.035, top, 0.034), Shape.UPRIGHT)
	s.block(Vector3(0, top, -0.018), Vector3(0.09, 0.014, 0.125))
	s.snow(Vector3(-0.045, top + 0.014, -0.08), Vector3(0.045, top + 0.014, 0.044), 0.05)


# --- Brick posts --------------------------------------------------------------------------

func _brick_field(s: Shape, how: Dictionary, look: int) -> void:
	var low := 0.62 if how.fill == "iron" else 0.36
	s.brush(RED_BRICK, BRICK, low)
	s.box(Vector3(-1.52, SINK, -0.16), Vector3(1.52, low, 0.16), Shape.FRONT | Shape.BACK)
	s.brush(Color(0.55, 0.54, 0.52), MINERAL)
	s.box(Vector3(-1.52, low, -0.20), Vector3(1.52, low + 0.06, 0.20), Shape.ALL - Shape.ENDS)
	low += 0.06
	s.snow(Vector3(-1.5, low, 0.03), Vector3(1.5, low, 0.195), 0.085, 8)
	s.snow(Vector3(-1.5, low, -0.195), Vector3(1.5, low, -0.03), 0.085, 4)
	var top: float = how.tall - 0.12
	match how.fill:
		"timber":
			var boards := floori((top - low - 0.05) / 0.16)
			var pitch := (top - low - 0.05) / boards
			for i in boards:
				s.brush(Color(0.80, 0.665, 0.49).lerp(Color(0.68, 0.53, 0.37), s.dice.randf()), TIMBER, top - low)
				var y := low + 0.05 + i * pitch
				var bow := s.dice.randf_range(-0.004, 0.006)
				s.box(Vector3(-1.5, y, -0.012 + bow), Vector3(1.5, y + pitch - 0.022, 0.016 + bow), Shape.FRONT | Shape.BACK | Shape.TOP)
			s.brush(DARK, PAINTED)
			for x: float in [-0.75, 0.75]:
				s.box(Vector3(x - 0.02, low, -0.05), Vector3(x + 0.02, top, -0.014), Shape.UPRIGHT)
			s.snow(Vector3(-1.5, top - 0.018, -0.012), Vector3(1.5, top - 0.018, 0.018), 0.04, 6)
		"iron":
			top = how.tall - 0.05
			s.brush(DARK, PAINTED)
			KitEdges._bars(s, 1.48, Vector2(low + 0.04, top), 0.0, 0.135, 0.018, 0.10)
			for y: float in [low + 0.10, top - 0.42, top - 0.14]:
				s.box(Vector3(-1.5, y, -0.018), Vector3(1.5, y + 0.035, 0.018), Shape.ALL - Shape.ENDS)
				s.snow(Vector3(-1.48, y + 0.035, -0.018), Vector3(1.48, y + 0.035, 0.018), 0.026, 5)
			s.far = false
			for i in 11:
				s.rod(KitEdges._ring(Vector3(-1.35 + i * 0.27, top - 0.263, 0.012), 0.10), 0.007, 3)
			s.far = true
		_:
			var paint: Color = SHEETS.get(how.colour, SHEETS.dark)
			s.brush(paint.lightened(look * 0.03), PAINTED, top)
			KitEdges._folded(s, 1.5, Vector2(low - 0.02, top - 0.03), 0.15, 0.022)
			s.brush(paint.darkened(0.2), PAINTED)
			s.box(Vector3(-1.5, top - 0.05, -0.03), Vector3(1.5, top, 0.036), Shape.FRONT | Shape.BACK | Shape.TOP)
			s.snow(Vector3(-1.48, top, -0.028), Vector3(1.48, top, 0.034), 0.06, 6)


func _brick_post(s: Shape, how: Dictionary, _look: int) -> void:
	var top: float = how.tall + 0.05
	s.brush(RED_BRICK, BRICK, top)
	s.block(Vector3(0, SINK, 0), Vector3(0.50, top - SINK, 0.50), Shape.UPRIGHT)
	s.block(Vector3(0, top - 0.24, 0), Vector3(0.55, 0.075, 0.55)) # a course that stands out
	s.brush(Color(0.63, 0.62, 0.59), MINERAL)
	s.block(Vector3(0, top, 0), Vector3(0.64, 0.07, 0.64))
	s.taper(Vector3(0, top + 0.07, 0), Vector2(0.32, 0.32), Vector2(0.05, 0.05), 0.12)
	s.snow(Vector3(-0.31, top + 0.07, -0.31), Vector3(0.31, top + 0.07, 0.31), 0.21, 4)
	s.brush(Color(0.66, 0.72, 0.78), ICE)
	s.far = false
	for i in 3:
		FenceStuff.icicle(s, Vector3(s.dice.randf_range(-0.28, 0.28), top, 0.315), s.dice.randf_range(0.05, 0.16))
	s.far = true


# --- The overgrown wall ----------------------------------------------------------------------

func _plaster(s: Shape, how: Dictionary, look: int) -> void:
	s.brush(Color(0.60, 0.48, 0.37), PLASTER + HALF_MORE, how.tall)
	s.box(Vector3(-1.5, SINK, -0.38), Vector3(1.5, how.tall, 0.0), Shape.FRONT | Shape.BACK)
	s.brush(Color(0.50, 0.41, 0.33), PLASTER, 0.5)
	s.box(Vector3(-1.5, SINK, 0.0), Vector3(1.5, 0.45, 0.06), Shape.FRONT | Shape.TOP)
	s.brush(Color(0.50, 0.46, 0.42), MINERAL)
	s.box(Vector3(-1.5, how.tall, -0.46), Vector3(1.5, how.tall + 0.07, 0.08), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-1.5, how.tall + 0.07, -0.45), Vector3(1.5, how.tall + 0.07, 0.07), 0.16, 9)
	_bank(s, 1.5, 0.05, 0.27, 8)
	# Stems as thick as an arm, up from the ground and forking on the way.
	s.brush(Color(0.27, 0.21, 0.17), TIMBER + HALF_MORE)
	for i in 2 + look % 2:
		var x := -1.0 + i * 0.95 + s.dice.randf_range(-0.3, 0.3)
		_stem(s, Vector3(x, -0.1, 0.10), how.tall * s.dice.randf_range(0.85, 1.05), s.dice.randf_range(0.016, 0.030), 2)
	# And shoots that found nothing more to hold on to.
	s.far = false
	for i in 9:
		var from := Vector3(s.dice.randf_range(-1.45, 1.45), how.tall + s.dice.randf_range(-0.25, 0.15), s.dice.randf_range(0.05, 0.16))
		var way := Vector3(s.dice.randf_range(-0.5, 0.5), s.dice.randf_range(-0.2, 0.9), s.dice.randf_range(0.2, 0.7)).normalized()
		var path := PackedVector3Array([from])
		for k in 4:
			way = (way + Vector3(s.dice.randf_range(-0.2, 0.2), -0.42, 0.0)).normalized()
			path.append(path[-1] + way * s.dice.randf_range(0.09, 0.20))
		s.rod(path, 0.0045, 3)
	s.far = true


func _stem(s: Shape, from: Vector3, rise: float, thick: float, forks: int) -> void:
	var path := PackedVector3Array([from])
	var lean := s.dice.randf_range(-0.35, 0.35)
	var steps := maxi(ceili(rise / 0.32), 2)
	for k in steps:
		lean = clampf(lean + s.dice.randf_range(-0.35, 0.35), -0.8, 0.8)
		var p := path[-1] + Vector3(lean * 0.22, rise / steps, 0)
		p.x = clampf(p.x, -1.45, 1.45)
		p.z = 0.05 + s.dice.randf_range(-0.01, 0.05)
		path.append(p)
		if forks and k in [2, 5]:
			_stem(s, p, (rise - p.y + from.y) * 0.9, thick * 0.6, forks - 1)
	s.rod(path, thick, 5 if forks == 2 else 3)


## Two loose layers of thin shoots; the upper edge hangs over the top of the wall.
func _twigs(s: Shape, how: Dictionary, _look: int) -> void:
	var steps := 6
	for layer in 2:
		var base := -1
		var out: float = [0.07, 0.17][layer]
		var profile := [Vector3(out * 0.5, 0.1, 0.0), Vector3(out, 0.8, 0.45), Vector3(out * 1.1, how.tall * 0.62, 0.8), Vector3(out * 1.7, how.tall - 0.15, 1.0), Vector3(out * 1.1 - 0.02, how.tall + 0.20 + layer * 0.07, 1.0), Vector3(-0.25, how.tall + 0.24 + layer * 0.07, 0.75), Vector3(-0.52, how.tall - 0.1, 0.5)]
		s.ledge = 0.0
		for i in steps + 1:
			var x := lerpf(-1.5, 1.5, float(i) / steps)
			var bulge := 0.0 if i == 0 or i == steps else s.dice.randf_range(-0.03, 0.07)
			for p: Vector3 in profile:
				var k := s.point(Vector3(x, p.y + bulge * 0.6 * p.z, p.x + bulge * p.z), Vector3(0, 0.15, 1), p.z * (0.8 if layer else 1.0), x)
				s._what[k] = Vector2(layer * 7.3, 0.0)
				if base < 0:
					base = k
		for i in steps:
			for j in profile.size() - 1:
				var k := base + i * profile.size() + j
				s.corners(k, k + 1, k + profile.size() + 1, k + profile.size())


# --- Pink stone ---------------------------------------------------------------------------------

func _pink_base(s: Shape, _how_: Dictionary, look: int) -> void:
	s.brush(Color(0.80, 0.665, 0.62).darkened(look * 0.04), RUBBLE, 1.2)
	s.box(Vector3(-1.5, SINK, -0.36), Vector3(1.5, 1.14, 0.0), Shape.UPRIGHT)
	s.brush(Color(0.58, 0.56, 0.54), MINERAL)
	s.box(Vector3(-1.5, 1.14, -0.41), Vector3(1.5, 1.21, 0.05), Shape.ALL)
	s.snow(Vector3(-1.5, 1.21, -0.16), Vector3(1.5, 1.21, 0.045), 0.11, 9)
	s.snow(Vector3(-1.5, 1.21, -0.40), Vector3(1.5, 1.21, -0.24), 0.08, 5)
	s.brush(Color(0.66, 0.72, 0.78), ICE)
	s.far = false
	for i in 4:
		FenceStuff.icicle(s, Vector3(s.dice.randf_range(-1.4, 1.4), 1.14, 0.045), s.dice.randf_range(0.04, 0.18))
	s.far = true


## Grey sheet, or the cloth that builders tie to a frame.
func _pink_top(s: Shape, how: Dictionary, look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.20))
	if how.fill == "cloth":
		_cloth(s, how, look)
		return
	s.brush(SHEETS.grey.darkened(look * 0.05), PAINTED, how.tall)
	KitEdges._folded(s, 1.5, Vector2(1.18, how.tall - 0.02), 0.20, 0.036)
	s.brush(SHEETS.grey.darkened(0.2), PAINTED)
	s.box(Vector3(-1.5, how.tall - 0.05, -0.03), Vector3(1.5, how.tall, 0.05), Shape.FRONT | Shape.BACK | Shape.TOP)
	s.snow(Vector3(-1.49, how.tall, -0.028), Vector3(1.49, how.tall, 0.048), 0.065, 6)


## It bellies between the posts and hangs in folds from its eyes.
func _cloth(s: Shape, how: Dictionary, look: int) -> void:
	s.brush(Color(0.40, 0.45, 0.44).darkened(look * 0.06), CLOTH, how.tall)
	const N := 16
	const M := 9
	var salt := look * 17.0
	var spot := func(i: int, j: int) -> Vector3:
		var u := float(i) / N
		var v := float(j) / M
		var free := sin(u * PI) * sin(clampf(v * 0.94 + 0.06, 0.0, 1.0) * PI)
		var hang := 0.05 * absf(sin(u * PI * 5.0)) * pow(v, 6.0) # between two eyes the hem sags
		var fold := _rough.get_noise_2d(u * 5.0 + salt, v * 1.3) * 0.10 * sin(u * PI)
		return Vector3(-1.5 + u * 3.0, lerpf(1.24, how.tall - 0.02, v) - hang, 0.02 + free * (0.13 - 0.10 * (look % 2)) + fold)
	var base := -1
	for i in N + 1:
		for j in M + 1:
			var p: Vector3 = spot.call(i, j)
			var across: Vector3 = spot.call(mini(i + 1, N), j) - spot.call(maxi(i - 1, 0), j)
			var up: Vector3 = spot.call(i, mini(j + 1, M)) - spot.call(i, maxi(j - 1, 0))
			var k := s.point(p, across.cross(up), 1.0, p.x)
			if base < 0:
				base = k
	for i in N:
		for j in M:
			var k := base + i * (M + 1) + j
			s.corners(k, k + 1, k + M + 2, k + M + 1)
	s.brush(Color(0.42, 0.40, 0.38), STEEL)
	for y: float in [1.35, (how.tall + 1.2) * 0.5, how.tall - 0.02]:
		s.rod(PackedVector3Array([Vector3(-1.5, y, -0.05), Vector3(1.5, y, -0.05)]), 0.022)
	s.snow(Vector3(-1.49, how.tall, -0.07), Vector3(1.49, how.tall, -0.03), 0.04, 6)


func _pink_post(s: Shape, how: Dictionary, _look: int) -> void:
	s.brush(Color(0.40, 0.41, 0.42), STEEL)
	s.box(Vector3(-0.04, 1.0, -0.29), Vector3(0.04, how.tall + 0.06, -0.20 if how.fill == "cloth" else -0.145), Shape.UPRIGHT | Shape.TOP)
	s.snow(Vector3(-0.04, how.tall + 0.06, -0.29), Vector3(0.04, how.tall + 0.06, -0.15), 0.05)


# --- Thin things ------------------------------------------------------------------------------------

func _wires(s: Shape, how: Dictionary, _look: int) -> void:
	s.brush(Color(0.33, 0.37, 0.35), PAINTED)
	var profile := PackedVector2Array([Vector2(0.03, 0.03)])
	for bend: float in [0.15, 0.5, 0.85]:
		var y := snappedf(lerpf(0.0, how.tall, bend), 0.2)
		profile.append_array([Vector2(0.03, y - 0.05), Vector2(0.06, y), Vector2(0.03, y + 0.05)])
	profile.append(Vector2(0.03, how.tall))
	s.extrude(profile, -1.25, 1.25)


func _wire_post(s: Shape, how: Dictionary, _look: int) -> void:
	s.brush(Color(0.30, 0.34, 0.32), PAINTED)
	s.block(Vector3(0, SINK, 0), Vector3(0.05, how.tall + 0.05 - SINK, 0.05), Shape.UPRIGHT)
	s.snow(Vector3(-0.028, how.tall + 0.05, -0.028), Vector3(0.028, how.tall + 0.05, 0.028), 0.05)


## Edge of an old concrete bridge: a kerb with rust running out of it and a railing of upright bars.
func _bridge_kerb(s: Shape, how: Dictionary, look: int) -> void:
	s.brush(Color(0.53, 0.52, 0.49).darkened(look * 0.06), MINERAL + HALF_MORE, 0.3)
	s.extrude(PackedVector2Array([Vector2(0.21, SINK), Vector2(0.20, 0.25), Vector2(0.15, 0.30), Vector2(-0.24, 0.30), Vector2(-0.26, 0.27), Vector2(-0.26, 0.06), Vector2(-0.20, 0.0), Vector2(-0.20, SINK)]), -1.0, 1.0)
	s.box(Vector3(-1.0, SINK, -0.2), Vector3(1.0, 0.29, 0.2), Shape.ENDS)
	s.snow(Vector3(-1.0, 0.30, 0.035), Vector3(1.0, 0.30, 0.16), 0.07, 6)
	s.snow(Vector3(-1.0, 0.30, -0.235), Vector3(1.0, 0.30, -0.035), 0.08, 6)
	s.drift(-1.0, 1.0, 0.20, 0.15, 5, GREY_SNOW)
	var top: float = 0.30 + how.tall
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0.30, 0)) # rust counts from the kerb up
	s.brush(Color(0.50, 0.52, 0.53), PAINTED + HALF_MORE)
	KitEdges._bars(s, 0.95, Vector2(0.10, top - 0.33), 0.0, 0.135, 0.020)
	s.box(Vector3(-1.0, 0.09, -0.02), Vector3(1.0, 0.13, 0.02), Shape.ALL - Shape.ENDS)
	s.box(Vector3(-1.0, top - 0.36, -0.035), Vector3(1.0, top - 0.30, 0.035), Shape.ALL - Shape.ENDS)
	s.snow(Vector3(-0.98, top - 0.30, -0.033), Vector3(0.98, top - 0.30, 0.033), 0.05, 6)


func _bridge_post(s: Shape, how: Dictionary, _look: int) -> void:
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0.28, 0))
	s.brush(Color(0.47, 0.49, 0.50), PAINTED + HALF_MORE)
	s.block(Vector3.ZERO, Vector3(0.075, how.tall + 0.05, 0.075), Shape.UPRIGHT | Shape.TOP)
	s.brush(Color(0.40, 0.36, 0.33), RUSTY)
	s.block(Vector3(0, 0.01, 0), Vector3(0.17, 0.03, 0.17), Shape.UPRIGHT | Shape.TOP)
	s.snow(Vector3(-0.038, how.tall + 0.05, -0.038), Vector3(0.038, how.tall + 0.05, 0.038), 0.05)


## Two metres of tube with thin bars, standing on its own two legs.
func _thin_rail(s: Shape, how: Dictionary, _look: int) -> void:
	s.brush(Color(0.60, 0.62, 0.63), ZINC)
	var top: float = how.tall
	for x: float in [-0.95, 0.95]:
		s.rod(PackedVector3Array([Vector3(x, SINK, 0), Vector3(x, top - 0.06, 0), Vector3(x * 0.98, top - 0.015, 0), Vector3(x * 0.94, top, 0)]), 0.021, 6)
	s.rod(PackedVector3Array([Vector3(-0.90, top, 0), Vector3(0.90, top, 0)]), 0.021, 6)
	for y: float in [0.14, top - 0.13]:
		s.box(Vector3(-0.95, y, -0.010), Vector3(0.95, y + 0.022, 0.010), Shape.ALL - Shape.ENDS)
	KitEdges._bars(s, 0.93, Vector2(0.15, top - 0.12), 0.0, 0.116, 0.011)
	s.snow(Vector3(-0.90, top + 0.015, -0.016), Vector3(0.90, top + 0.015, 0.016), 0.030, 5)


# --- The wall at the river hairpin ---------------------------------------------------------------------

const BEAM := 0.69 # where the rusty beam runs, as a share of the height


## Brown brick between rusty steel posts, a beam across them, and the hill that leans on it from behind.
## Every panel has its own shape, so eight of them make one mesh.
func _retain(line: Line, stretch: Vector2, tall: float, options: Dictionary, dice: RandomNumberGenerator) -> void:
	var upper: PackedVector3Array = options.get("top", PackedVector3Array())
	var joints := Line.joints(stretch, KINDS.retaining_wall.long)
	var n := joints.size()
	var feet := PackedVector3Array()
	var tops := PackedVector3Array()
	var outs := PackedVector3Array() # away from the hill, towards the road
	for i in n:
		feet.append(line.spot(joints[i]))
		tops.append(line.spot(joints[i], upper) if upper.size() == line.points.size() else feet[i] + Vector3(0, tall, 0))
	for i in n:
		var ahead := feet[mini(i + 1, n - 1)] - feet[maxi(i - 1, 0)]
		outs.append(Vector3.UP.cross(ahead).normalized())
	for first in range(0, n - 1, 8):
		var last := mini(first + 8, n - 1)
		var origin := feet[(first + last) / 2]
		var s := Shape.new()
		s.dice.seed = dice.randi()
		for i in range(first, last):
			s.along = joints[i]
			_brick_panel(s, feet[i] - origin, feet[i + 1] - origin, tops[i] - origin, tops[i + 1] - origin, outs[i], outs[i + 1], i)
		s.along = 0.0
		for i in range(first, last + int(last == n - 1)):
			_steel_post(s, feet[i] - origin, tops[i] - origin, outs[i])
		var edge := _hill_edge(s, tops.slice(first, last + 1), outs.slice(first, last + 1), origin, options.get("back", 4.0))
		if first == 0:
			_hill_end(s, edge[0], feet[0] - origin, tops[0] - origin, outs[0], (feet[0] - feet[1]), true)
		if last == n - 1:
			_hill_end(s, edge[1], feet[-1] - origin, tops[-1] - origin, outs[-1], (feet[-1] - feet[-2]), false)
		var node := MeshKit.add(town.home(origin), s.mesh(), _stuff.fence, Transform3D(Basis.IDENTITY, origin))
		node.visibility_range_end = KINDS.retaining_wall.seen


func _brick_panel(s: Shape, a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, out_a: Vector3, out_b: Vector3, number: int) -> void:
	var dice := s.dice
	var place := KitEdges._between(a, b, a.distance_to(b), true)
	var c := KitEdges._face(place, a, b, ta, tb)
	var half: float = c[3].x
	s.frame = place
	var sunk := Vector3(0, SINK - 0.6, 0)
	var stands := Vector3(0, 0, dice.randf_range(-0.03, 0.02))
	s.brush(BROWN_BRICK.darkened(dice.randf_range(0.0, 0.16)), BRICK + HALF_MORE, maxf(c[1].y, c[2].y))
	s.open = 0.95
	s.quad(c[0] + sunk + stands, c[1] + stands, c[2] + stands, c[3] + sunk + stands)
	# Where the posts are the brick goes back into the dark.
	for x: float in [-half, half - 0.17]:
		s.brush(BROWN_BRICK.darkened(0.45), BRICK + HALF_MORE, 1.0)
		s.open = 0.45
		s.box(Vector3(x, SINK, 0.0), Vector3(x + 0.17, minf(c[1].y, c[2].y), stands.z + 0.006), Shape.FRONT)
	s.open = 1.0
	s.frame = KitEdges._between(a, b, a.distance_to(b)) # the snow at its foot climbs with the road
	_bank(s, a.distance_to(b) * 0.5, 0.0, 0.34, 8)
	s.frame = place
	# A pipe that lets the water out, and what became of the water.
	if number % 2 == 0:
		var x := dice.randf_range(-0.7, 0.7)
		var y := dice.randf_range(1.0, 1.35)
		s.brush(Color(0.36, 0.30, 0.26), RUSTY)
		s.rod(PackedVector3Array([Vector3(x, y + 0.02, -0.05), Vector3(x, y - 0.01, 0.16)]), 0.045, 7)
		s.brush(Color(0.46, 0.51, 0.54), ICE)
		_frozen(s, Vector3(x, y - 0.03, 0.015), dice.randf_range(0.05, 0.11), y)
	# And water that came over the top.
	if number % 3 == 1:
		s.brush(Color(0.46, 0.51, 0.54), ICE)
		var from: float = lerpf(c[1].y, c[2].y, 0.5) - 0.05
		_frozen(s, Vector3(dice.randf_range(-0.6, 0.6), from, 0.015), dice.randf_range(0.20, 0.45), dice.randf_range(0.7, 1.3))
	s.frame = Transform3D.IDENTITY
	# The beam lies in front of the posts and takes the anchors.
	var beam_a := a.lerp(ta, BEAM) + out_a * 0.12
	var beam_b := b.lerp(tb, BEAM) + out_b * 0.12
	var long := beam_a.distance_to(beam_b)
	s.frame = KitEdges._between(beam_a, beam_b, long)
	half = long * 0.5
	s.brush(Color(0.42, 0.33, 0.27), RUSTY, 0.24)
	s.extrude(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.15, 0.025), Vector2(0.04, 0.035), Vector2(0.04, 0.235), Vector2(0.15, 0.245), Vector2(0.15, 0.27), Vector2(0.0, 0.27)]), -half, half)
	s.snow(Vector3(-half, 0.27, 0.0), Vector3(half, 0.27, 0.145), 0.11, 7)
	s.snow(Vector3(-half, 0.03, 0.045), Vector3(half, 0.03, 0.145), 0.05, 5)
	if number % 2 == 1: # an anchor: plate, nut and the end of the rod
		s.brush(Color(0.38, 0.31, 0.27), RUSTY)
		s.box(Vector3(-0.17, -0.02, 0.14), Vector3(0.17, 0.29, 0.175))
		s.frame = s.frame * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.135, 0.17))
		s.turned(Vector3.ZERO, PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.07, 0.05), Vector2(0.03, 0.05), Vector2(0.03, 0.14), Vector2(0.0, 0.14)]), 6)
		s.frame = KitEdges._between(beam_a, beam_b, long)
	s.brush(Color(0.62, 0.69, 0.74), ICE)
	for i in dice.randi_range(7, 13):
		FenceStuff.icicle(s, Vector3(dice.randf_range(-half, half), 0.004, 0.142), pow(dice.randf(), 2.0) * 0.55 + 0.07, dice.randf_range(0.010, 0.020))
	s.frame = Transform3D.IDENTITY


## Ice that ran down a wall and froze: many thin runs side by side, each its own length.
static func _frozen(s: Shape, from: Vector3, wide: float, long: float) -> void:
	var before := s.frame
	var runs := maxi(roundi(wide / 0.018), 4)
	for k in runs:
		var t := (k + s.dice.randf()) / runs * 2.0 - 1.0
		var reach := long * clampf(1.05 - absf(t) * s.dice.randf_range(0.2, 0.9), 0.25, 1.0)
		var thick := s.dice.randf_range(0.013, 0.027)
		var drop := absf(t) * wide * 0.35 # the outer ones begin lower
		s.frame = before * Transform3D(Basis(Vector3.BACK, t * 0.04).scaled(Vector3(1.0, 1.0, 0.55)), from + Vector3(t * wide, -drop - reach, 0))
		s.turned(Vector3.ZERO, PackedVector2Array([Vector2(thick * s.dice.randf_range(0.1, 1.3), 0.0), Vector2(thick * 1.25, reach * 0.3), Vector2(thick * s.dice.randf_range(0.7, 1.1), reach * 0.65), Vector2(thick * 0.5, reach)]), 6)
	s.frame = before


func _steel_post(s: Shape, foot: Vector3, top: Vector3, out: Vector3) -> void:
	var tall := top.y - foot.y
	s.frame = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), foot)
	s.brush(Color(0.42, 0.33, 0.27), RUSTY, tall)
	s.box(Vector3(-0.115, SINK, 0.10), Vector3(0.115, tall + 0.06, 0.12), Shape.ALL - Shape.BOTTOM)
	s.open = 0.5
	s.box(Vector3(-0.01, SINK, -0.05), Vector3(0.01, tall, 0.10), Shape.ENDS)
	s.open = 1.0
	s.snow(Vector3(-0.115, tall + 0.06, -0.02), Vector3(0.115, tall + 0.06, 0.12), 0.09)
	s.frame = Transform3D.IDENTITY


## The edge of the slope above: frozen earth, roots, dead grass, and snow that leans out over the wall.
## Gives back the snow's outline at its first and at its last post.
func _hill_edge(s: Shape, tops: PackedVector3Array, outs: PackedVector3Array, origin: Vector3, back: float) -> Array[PackedVector3Array]:
	var dice := s.dice
	var ends: Array[PackedVector3Array] = []
	# Metres in front of the wall, metres above its top, how unevenly the snow lies.
	var earth := [Vector3(0.0, -0.34, 0), Vector3(0.07, -0.20, 0), Vector3(0.11, -0.02, 0)]
	var snow := [Vector3(0.09, -0.10, 0.01), Vector3(0.19, -0.05, 0.03), Vector3(0.23, 0.07, 0.04), Vector3(0.13, 0.22, 0.05), Vector3(-0.2, 0.38, 0.12), Vector3(-back * 0.3, 0.46, 0.14), Vector3(-back * 0.65, 0.50, 0.14), Vector3(-back, 0.34, 0.10), Vector3(-back - 0.15, -1.6, 0.0)]
	var steps := 8
	var count := (tops.size() - 1) * steps
	var spot := func(k: int) -> Array:
		var i := mini(k / steps, tops.size() - 2)
		var t := float(k - i * steps) / steps
		return [tops[i].lerp(tops[i + 1], t), outs[i].lerp(outs[i + 1], t).normalized()]
	for sheet in 2:
		var rows: Array = [earth, snow][sheet]
		s.brush([Color(0.36, 0.28, 0.22), WHITE][sheet], [GROUND, SNOW][sheet])
		var points := PackedVector3Array()
		for k in count + 1:
			var here: Array = spot.call(k)
			var at: Vector3 = here[0]
			var wave := 0.8 * _rough.get_noise_2d(at.x * 0.55, at.z * 0.55) + 0.7 * _rough.get_noise_2d(at.x * 1.9, at.z * 1.9)
			for j in rows.size():
				var p: Vector3 = rows[j]
				var loose := 1.0 if j < 4 and sheet == 1 else 0.35
				points.append(at - origin + here[1] * (p.x + wave * 0.16 * loose * float(j > 0)) + Vector3(0, p.y + wave * 0.14 * float(j > 0 and j < 8), 0))
		var wide := rows.size()
		if sheet == 1:
			ends = [points.slice(0, wide), points.slice(points.size() - wide)]
		var base := -1
		for k in points.size():
			var j := k % wide
			var before := points[maxi(k - wide, j)]
			var after := points[mini(k + wide, points.size() - wide + j)]
			var up := points[k + (1 if j < wide - 1 else 0)] - points[k - (1 if j > 0 else 0)]
			s.ledge = rows[j].z
			var number := s.point(points[k], up.cross(after - before), 0.10 if sheet == 0 else 1.0, 0.0)
			if base < 0:
				base = number
		for k in count:
			for j in wide - 1:
				var i := base + k * wide + j
				s.corners(i + wide, i + wide + 1, i + 1, i)
	s.ledge = 99.0
	for i in tops.size() - 1:
		for k in dice.randi_range(7, 11):
			var t := dice.randf()
			var out := outs[i].lerp(outs[i + 1], t)
			var side := out.cross(Vector3.UP)
			var at := tops[i].lerp(tops[i + 1], t) - origin + out * 0.10 + Vector3(0, dice.randf_range(-0.12, 0.05), 0)
			if k < 5:
				# A root: out of the earth, over the edge, down the wall.
				s.brush(Color(0.33, 0.25, 0.19), TIMBER + HALF_MORE)
				var path := PackedVector3Array([at])
				var way := out * 0.9 + side * dice.randf_range(-0.7, 0.7) + Vector3(0, 0.1, 0)
				var long := dice.randf_range(0.35, 1.5)
				for step in 6:
					path.append(path[-1] + way.normalized() * long / 6.0)
					way = way * 0.45 + Vector3(0, -0.75, 0) + side * dice.randf_range(-0.45, 0.45) - out * 0.05
				s.rod(path, dice.randf_range(0.007, 0.022), 4)
			else:
				# A tuft of last summer's grass, combed down by the snow.
				s.brush(Color(0.60, 0.50, 0.33), TIMBER + HALF_MORE)
				for blade in 9:
					var lean := side * dice.randf_range(-0.10, 0.10)
					var root := at + side * dice.randf_range(-0.12, 0.12)
					var knee := root + out * dice.randf_range(0.08, 0.16) + lean * 0.4 + Vector3(0, dice.randf_range(-0.04, 0.05), 0)
					var bend := knee + out * dice.randf_range(0.01, 0.06) + lean - Vector3(0, dice.randf_range(0.10, 0.24), 0)
					var tip := bend + lean * 0.8 - out * 0.02 - Vector3(0, dice.randf_range(0.08, 0.28), 0)
					var thick := side * 0.0045
					s.quad(root - thick, knee - thick, knee + thick, root + thick)
					s.quad(bend - thick, knee - thick, knee + thick, bend + thick)
					s.triangle(bend + thick, bend - thick, tip)
	return ends


## Where the wall stops the hill runs down beside it, so that nobody looks in behind the bricks.
func _hill_end(s: Shape, edge: PackedVector3Array, foot: Vector3, top: Vector3, out: Vector3, ahead: Vector3, first: bool) -> void:
	const N := 6
	var way := Vector3(ahead.x, 0, ahead.z).normalized()
	var across := edge.size() - 1 # its last point is under the ground already
	for sheet: Array in [[-1, 1, Color(0.36, 0.28, 0.22), GROUND], [0, across, WHITE, SNOW]]:
		s.brush(sheet[2], sheet[3])
		s.ledge = 0.05
		var base := -1
		for j in range(sheet[0], sheet[1]):
			for k in N + 1:
				var v := float(k) / N
				var p := (top - Vector3(0, 0.4, 0)).lerp(foot + Vector3(0, SINK - 0.6, 0), v)
				if j >= 0:
					p = edge[j] - (way * 0.2 + Vector3(0, 0.08, 0)) * float(k == 0) # begins inside the snow above
					var rough := _rough.get_noise_2d(j * 0.7 + p.x, v * 3.0) * 0.6 * sin(v * PI)
					p += way * (3.8 * pow(v, 0.8) + rough) - out * v * (maxf((p - top).dot(out), 0.0) + 1.3 * (1.0 - float(j) / across))
					p.y = lerpf(p.y, foot.y + SINK - 0.6, v)
				var i := s.point(p, way + Vector3(0, 0.6, 0) if sheet[0] == 0 else out + way * 0.3, 1.0 if sheet[0] == 0 else 0.4)
				if base < 0:
					base = i
		for j in sheet[1] - sheet[0] - 1:
			for k in N:
				var a: int = base + j * (N + 1) + k
				var b: int = a + N + 1
				if first:
					s.corners(a + 1, a, b, b + 1)
				else:
					s.corners(b + 1, b, a, a + 1)
	s.ledge = 99.0


# --- Power line ---------------------------------------------------------------------------------------------

const CROSSARM := [Vector3(-0.75, 8.62, 0), Vector3(0.0, 8.95, 0), Vector3(0.75, 8.62, 0)] # where the wires sit, on a pole of 9 m


func _wire(line: Line, stretch: Vector2, tall: float, options: Dictionary, dice: RandomNumberGenerator, joined := false) -> void:
	var kind := "pole_" + str(options.get("pole", "wood"))
	var joints := Line.joints(stretch, options.get("every", KINDS.wire_line.long))
	var last := joints.size() - 1
	var before := []
	for i in last + 1:
		var way := line.spot(minf(joints[i] + 1.0, stretch.y)) - line.spot(maxf(joints[i] - 1.0, stretch.x))
		way.y = 0.0
		way = way.normalized()
		var foot := line.spot(joints[i]) + way.cross(Vector3.UP) * float(options.get("reach", 0.0))
		var turn := Basis(way.cross(Vector3.UP), Vector3.UP, -way) # the arm lies across the line
		var place := Transform3D(turn * Basis(Vector3.BACK, dice.randfn(0.0, 0.014)) * Basis(Vector3.RIGHT, dice.randfn(0.0, 0.010)), foot)
		if i > 0 or not joined:
			_put([kind], {"seen": 260.0}, {"tall": tall}, dice.randi() % 2, place)
			town.taken.note("post", "pole", Taken.patch(place, Rect2(-0.25, -0.35, 0.5, 0.7)), 0.0, tall, -1, options.get("level", 0))
		var ends := CROSSARM.map(func(p: Vector3) -> Vector3: return place * (p + Vector3(0, tall - 9.0, 0)))
		if before:
			_span(before, ends)
		before = ends


## Three wires from pole to pole, as ribbons that the shader turns to the camera.
func _span(from: Array, to: Array) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	var origin: Vector3 = (from[1] + to[1]) * 0.5
	const N := 14
	for w in from.size():
		var sag: float = from[w].distance_to(to[w]) * 0.022 * (1.0 + 0.18 * w)
		var path := PackedVector3Array()
		for i in N + 1:
			var t := float(i) / N
			path.append((from[w] as Vector3).lerp(to[w], t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0) - origin)
		for i in N + 1:
			var ahead := (path[mini(i + 1, N)] - path[maxi(i - 1, 0)]).normalized()
			for side: float in [-1.0, 1.0]:
				points.append(path[i])
				normals.append(ahead)
				uvs.append(Vector2(0.007, side))
			if i < N:
				var k := points.size() - 2
				order.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshKit.add(town.home(origin), mesh, _stuff.cable, Transform3D(Basis.IDENTITY, origin), 1, false)
	node.visibility_range_end = 200.0
	node.visibility_range_end_margin = 0.01 # not one for the veil: the haze has it by then


func _insulators(s: Shape, tall: float) -> void:
	for p: Vector3 in CROSSARM:
		var at := p + Vector3(0, tall - 9.0, 0)
		s.brush(Color(0.30, 0.29, 0.28), STEEL)
		s.block(at - Vector3(0, 0.16, 0), Vector3(0.022, 0.10, 0.022), Shape.UPRIGHT)
		s.brush(Color(0.70, 0.71, 0.70), PAINTED)
		s.turned(at - Vector3(0, 0.09, 0), PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.055, 0.02), Vector2(0.035, 0.045), Vector2(0.045, 0.06), Vector2(0.03, 0.10), Vector2(0.0, 0.12)]), 7)


## A tarred log tied with wire to a stump of concrete, as all over the country.
func _pole_wood(s: Shape, how: Dictionary, look: int) -> void:
	var tall: float = how.tall
	s.brush(Color(0.34, 0.28, 0.23), TIMBER + HALF_MORE, 9.0)
	s.turned(Vector3(0, 0.35, 0), PackedVector2Array([Vector2(0.135, 0.0), Vector2(0.125, 2.5), Vector2(0.10, tall - 0.55), Vector2(0.0, tall - 0.50)]), 9)
	s.brush(Color(0.56, 0.55, 0.53), MINERAL, 2.2)
	s.taper(Vector3(0, SINK, 0.24), Vector2(0.11, 0.12), Vector2(0.09, 0.09), 2.35 - SINK)
	s.box(Vector3(-0.09, 2.34, 0.15), Vector3(0.09, 2.35, 0.33), Shape.TOP)
	s.snow(Vector3(-0.09, 2.35, 0.14), Vector3(0.09, 2.35, 0.33), 0.08, 1)
	s.brush(Color(0.30, 0.25, 0.22), RUSTY)
	for y: float in [0.75, 1.85]:
		for k in 3:
			s.box(Vector3(-0.15, y + k * 0.03, -0.14), Vector3(0.15, y + k * 0.03 + 0.016, 0.36), Shape.UPRIGHT)
	s.brush(Color(0.33, 0.27, 0.22), TIMBER)
	s.box(Vector3(-0.92, tall - 0.62, 0.06), Vector3(0.92, tall - 0.51, 0.16))
	s.snow(Vector3(-0.92, tall - 0.51, 0.06), Vector3(0.92, tall - 0.51, 0.16), 0.05, 4)
	s.brush(Color(0.30, 0.27, 0.25), RUSTY)
	for side: float in [-1.0, 1.0]:
		s.rod(PackedVector3Array([Vector3(side * 0.60, tall - 0.56, 0.17), Vector3(0, tall - 1.15, 0.12)]), 0.014, 3)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.11))
	_insulators(s, tall)
	s.frame = Transform3D.IDENTITY
	if look == 1: # a second leg, where the line pulls
		s.brush(Color(0.36, 0.30, 0.25), TIMBER + HALF_MORE, 9.0)
		s.rod(PackedVector3Array([Vector3(0, SINK, -2.1), Vector3(0, tall - 1.8, -0.1)]), 0.10, 8)
	s.drift(-0.3, 0.3, 0.12, 0.12, 2)


func _pole_concrete(s: Shape, how: Dictionary, _look: int) -> void:
	var tall: float = how.tall
	s.brush(Color(0.60, 0.59, 0.56), MINERAL, tall)
	s.taper(Vector3(0, SINK, 0), Vector2(0.125, 0.14), Vector2(0.075, 0.085), tall - 0.18 - SINK)
	s.box(Vector3(-0.075, tall - 0.19, -0.085), Vector3(0.075, tall - 0.18, 0.085), Shape.TOP)
	s.brush(Color(0.30, 0.29, 0.28), STEEL)
	s.box(Vector3(-0.85, tall - 0.60, 0.08), Vector3(0.85, tall - 0.53, 0.15))
	s.snow(Vector3(-0.85, tall - 0.53, 0.08), Vector3(0.85, tall - 0.53, 0.15), 0.045, 4)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05))
	_insulators(s, tall)
	s.frame = Transform3D.IDENTITY
	s.brush(Color(0.75, 0.62, 0.10), PAINTED)
	s.box(Vector3(-0.09, 2.25, 0.10), Vector3(0.09, 2.45, 0.128))
	s.drift(-0.25, 0.25, 0.12, 0.12, 2)


# --- Demo ------------------------------------------------------------------------------------------------------

## A straight piece of edge beside the test street, from z = `from` on, seen from the street.
func _demo(kind: String, x: float, from: float, long: float, options := {}, climb := 0.0) -> void:
	var path := PackedVector3Array()
	var count := ceili(long / 2.0)
	for i in count + 1:
		var t := float(i) / count
		var z := from - long * (t if x > 0.0 else 1.0 - t)
		path.append(Vector3(x, climb * (from - z), z))
	run(kind, path, options)
	if climb:
		var middle := Vector3(x, climb * long * 0.5 - 0.02, from - long * 0.5)
		var bank := BoxMesh.new() # the ground of the test street is flat
		bank.size = Vector3(3.4, 6.0, long)
		MeshKit.add(town, bank, Town.paint(Color(0.62, 0.64, 0.69), 0.92), Transform3D(Basis(Vector3.RIGHT, atan(climb)), middle).translated_local(Vector3(0, -3.0, 0)))


func demo() -> Array:
	var stand := func(x: float, z: float, turn := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z))
	var left := PI * 0.5 # looks at the road from its left side
	var right := -PI * 0.5
	_demo("sound_screen", 7.0, 50.0, 60.0)
	_demo("sound_screen", -7.0, 50.0, 48.0, {"seed": 4}, 0.06)
	_demo("sound_glass", 6.4, -14.0, 18.0)
	_demo("brown_sheet", -6.4, -14.0, 20.0, {"mesh": true})
	_demo("brown_sheet", 6.4, -40.0, 20.0, {"colour": "green"}, 0.10)
	_demo("black_sheet", -6.4, -40.0, 20.0)
	_demo("brick_sheet", 6.4, -66.0, 17.5)
	_demo("brick_sheet", -6.4, -66.0, 17.5, {"fill": "timber"})
	_demo("brick_sheet", 6.4, -90.0, 17.5, {"fill": "iron"}, 0.08)
	_demo("creeper_wall", -6.4, -90.0, 21.0)
	_demo("pink_stone", 6.4, -116.0, 18.0)
	_demo("pink_stone", -6.4, -116.0, 18.0, {"fill": "cloth"})
	_demo("field_fence", 6.4, -140.0, 20.0)
	_demo("bar_rail", -4.6, -140.0, 18.0)
	_demo("ped_rail", 4.6, -164.0, 16.0)
	put("wood_stop", stand.call(-6.6, -172.0, left))
	put("info_board", stand.call(8.0, -196.0, -0.35))
	put("earth_heap", stand.call(-9.0, -196.0, left))
	put("concrete_blocks", stand.call(-4.9, -206.0, left), {"count": 4})
	put("concrete_blocks", stand.call(5.0, -206.0, right), {"count": 4, "bare": true})
	put("height_portal", stand.call(5.6, -222.0))
	put("crossing_plates", stand.call(0.0, -246.0), {"wide": 8.0})
	put("crossing_hut", stand.call(-9.6, -238.0, 0.35))
	put("crossing_boom", stand.call(4.9, -240.0), {"arm": 5.0})
	put("crossing_lights", stand.call(5.9, -239.4))
	put("crossing_boom", stand.call(-4.9, -252.0, PI), {"arm": 5.0, "down": 1.0})
	put("crossing_lights", stand.call(-5.9, -252.6, PI), {"blink": true})
	var poles := PackedVector3Array()
	for i in 24:
		poles.append(Vector3(12.0, 0, 60.0 - i * 16.0)) # none of them on the rails
	run("wire_line", poles)
	var others := PackedVector3Array()
	for i in 10:
		others.append(Vector3(-14.0, 0, -150.0 - i * 16.0))
	run("wire_line", others, {"pole": "concrete"})
	# Round the outside of a bend to the left, straight ahead of whoever comes down the street.
	var wall := PackedVector3Array()
	for i in 31:
		var a := -0.45 + i * 2.72 / 30.0
		wall.append(Vector3(-13.0 + cos(a) * 22.0, 0, -318.0 - sin(a) * 22.0))
	run("retaining_wall", wall)
	return [["canyon", Vector3(1.8, 1.15, 52), Vector3(0.4, 1.9, 10)],
		["screen_near", Vector3(1.8, 1.15, 26), Vector3(7.0, 2.2, 17)],
		["glass", Vector3(1.2, 1.15, -12), Vector3(6.4, 1.8, -24)],
		["brown_mesh", Vector3(-1.2, 1.15, -12), Vector3(-6.4, 1.8, -24)],
		["green_climbing", Vector3(1.2, 1.15, -38), Vector3(6.4, 2.4, -52)],
		["black", Vector3(-1.2, 1.15, -38), Vector3(-6.4, 1.8, -51)],
		["brick", Vector3(1.4, 1.15, -64), Vector3(6.4, 1.4, -76)],
		["brick_timber", Vector3(-1.4, 1.15, -65), Vector3(-6.4, 1.4, -75)],
		["brick_iron", Vector3(1.4, 1.15, -88), Vector3(6.4, 1.8, -100)],
		["creeper", Vector3(-1.4, 1.15, -89), Vector3(-6.4, 1.6, -100)],
		["pink", Vector3(1.4, 1.15, -114), Vector3(6.4, 1.8, -126)],
		["pink_cloth", Vector3(-1.4, 1.15, -114), Vector3(-6.4, 1.8, -126)],
		["field", Vector3(1.4, 1.15, -138), Vector3(6.4, 1.2, -150)],
		["bar_rail", Vector3(-0.6, 1.15, -139), Vector3(-4.6, 0.8, -147)],
		["ped_rail", Vector3(1.0, 1.15, -162), Vector3(4.6, 0.7, -170)],
		["wood_stop", Vector3(-0.8, 1.15, -163), Vector3(-6.4, 1.3, -172)],
		["works", Vector3(1.8, 1.15, -182), Vector3(0.5, 1.2, -200)],
		["heap", Vector3(-1.4, 1.15, -187), Vector3(-8.4, 0.9, -196)],
		["crossing", Vector3(1.8, 1.15, -220), Vector3(0.2, 1.9, -246)],
		["hut", Vector3(0.6, 1.15, -229), Vector3(-9.0, 1.8, -239)],
		["boom", Vector3(1.4, 1.15, -231), Vector3(5.2, 2.2, -240)],
		["rails", Vector3(1.8, 1.4, -240.5), Vector3(8.5, 0.0, -247)],
		["rails_along", Vector3(1.4, 1.15, -243), Vector3(20.0, 0.4, -248)],
		["blinking", Vector3(-1.8, 1.15, -266), Vector3(-3.5, 1.8, -252)],
		["poles", Vector3(1.8, 1.15, -128), Vector3(9.0, 5.0, -170)],
		["wall", Vector3(1.8, 1.15, -300), Vector3(1.0, 2.4, -335)],
		["wall_turn", Vector3(-2.0, 1.15, -322), Vector3(-4.0, 2.4, -339)],
		["wall_near", Vector3(-9.0, 1.15, -332), Vector3(-11.5, 2.6, -340)],
		["wall_above", Vector3(-6.0, 8.5, -326), Vector3(-9.0, 4.6, -341)]]
