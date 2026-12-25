class_name KitWorks
extends RefCounted
## Technical things along the way: a flyover that nobody has finished, an electric
## substation, a radio mast and the lamp masts of a motorway.
##
##   bridge_pillars  the middle of the first row; the row runs along X, more stand behind it (-Z)
##                   count (3) pillars in a row, rows (1), step (22) metres between rows, tall (7),
##                   states: what each row looks like, "busy" (scaffold and crane beam), "bare" or "stumps",
##                   light (true): a lamp on legs before every busy row
##   substation      the middle of the field, the gate on the right of the front
##   radio_mast      its foot; the ropes reach 32 m, one of them straight back
##   mast_lamps      its foot; light (true): throws light by itself
##
## Feet and fences follow options.ground, a Callable that takes a world Vector2(x, z) and
## gives the height there; without it the ground is taken to be level.

const CONCRETE := Color(0.60, 0.585, 0.56)
const FRESH := Color(0.68, 0.67, 0.65)
const WHITEWASH := Color(0.80, 0.80, 0.78)
const YELLOW := Color(0.80, 0.52, 0.05)
const RUST := Color(0.36, 0.20, 0.13)
const TIMBER := Color(0.50, 0.40, 0.27)
const ZINC := Color(0.55, 0.56, 0.57)
const GREY := Color(0.42, 0.45, 0.46)
const DARK := Color(0.17, 0.175, 0.18)
const CERAMIC := Color(0.36, 0.17, 0.10)
const MAST_RED := Color(0.72, 0.11, 0.07)
const MAST_WHITE := Color(0.84, 0.84, 0.82)
const RED := Color(1.0, 0.06, 0.03)
const COLD := Color(0.80, 0.90, 1.0)
const WARM := Color(1.0, 0.76, 0.46)

const APART := 4.3 # metres from pillar to pillar
const PILLAR := 0.8 # its radius
const FIELD := Vector2(60, 40)
const PORTAL := 11.0
const BAY := 12.0
const PORTALS := [10.0, -3.0, -15.0] # rows, along z
const PHASES := [-3.6, 0.0, 3.6]
const PANEL := 2.5 # metres of fence
const MAST := 70.0
const ROPES := 32.0
const LAMP_TOP := 19.7

var town: Town
var _concrete: ShaderMaterial
var _steel: ShaderMaterial
var _rods: ShaderMaterial
var _yard: ShaderMaterial # under the floodlights of the substation
var _yard_rods: ShaderMaterial
var _copies := {} # kind -> places
var _reds: Array[Transform3D] = [] # lamps that burn, and those that blink
var _blinking: Array[Transform3D] = []


func _init(on: Town) -> void:
	town = on
	_concrete = _solid({"streaks": 0.36, "cover": 0.55})
	_steel = _solid({"gloss": 0.42, "streaks": 0.16, "cover": 0.5})
	_rods = _rod({})
	_yard = _solid({"gloss": 0.55, "streaks": 0.2, "cover": 0.55, "flood_tint": Vector3(0.80, 0.90, 1.0), "flood_tall": 16.0})
	_yard_rods = _rod({"flood_tint": Vector3(0.80, 0.90, 1.0), "flood_from": 12.0, "flood_tall": 16.0})


func _solid(values: Dictionary, far := "") -> ShaderMaterial:
	var all := {"noise": town.noise}.merged(values)
	if far:
		all.sight = town.plan.map.view()
	return town.shader("kit_mark_solid" + far, all)


func _rod(values: Dictionary) -> ShaderMaterial:
	return town.shader("kit_works_rod", {"noise": town.noise, "sight": town.plan.map.view()}.merged(values))


func put(kind: String, place: Transform3D, options := {}) -> void:
	match kind:
		"bridge_pillars": _bridge_pillars(place, options)
		"substation": _substation(place, options)
		"radio_mast": _radio_mast(place, options)
		"mast_lamps":
			_copies.get_or_add(kind, []).append(place)
			town.taken.note("lamp", kind, Taken.patch(place, Rect2(-0.6, -0.6, 1.2, 1.2)), 0.0, 20.0)
			if options.get("light", true):
				town.omni(place * Vector3(0, LAMP_TOP - 2.0, 0), Town.WHITE_LED, 260.0, 42.0, 150.0).light_specular = 0.3
		_: push_error("no technical thing called " + kind)


func finish() -> void:
	for kind: String in _copies:
		var places: Array = _copies[kind]
		match kind:
			"mast_lamps":
				town.scatter(_lamp_mast(), _steel, places, false, town.reach, 0.0, false)
				var rings: Array[Transform3D] = []
				for place: Transform3D in places:
					rings.append(place * Transform3D(Basis.IDENTITY, Vector3(0, LAMP_TOP - 0.1, 0)))
				town.halo(rings, COLD, 6.5, 1.25)
	if _reds:
		town.halo(_reds, RED, 2.6, 0.9)
	if _blinking:
		_beacons(_blinking, 7.0, 3.4, 0.35)


## Lamps that carry through the haze, a kilometre and more.
func _beacons(places: Array, size: float, strength: float, blink: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	MeshKit.scatter(town, quad, town.shader("kit_mark_beacon", {"colour": RED, "strength": strength, "blink": blink, "haze": 0.0008}), places, false).extra_cull_margin = 16000.0


func _show(mesh: ArrayMesh, material: Material, place: Transform3D, seen_from: float, shadows := false) -> void:
	var node := MeshKit.add(town.home(place.origin), mesh, material, place, 1, shadows)
	node.visibility_range_end = seen_from
	node.visibility_range_end_margin = 0.01 # thin things must not fade, and the haze has them by then


## Height of the ground under a spot, counted from the place.
static func _low(place: Transform3D, spot: Vector3, options: Dictionary) -> float:
	if not options.has("ground"):
		return 0.0
	var there := place * spot
	return options.ground.call(Vector2(there.x, there.z)) - place.origin.y


static func ground(kind: String, options := {}) -> Vector3:
	match kind:
		"bridge_pillars":
			return Vector3((options.get("count", 3) - 1) * APART + 6.4, (options.get("rows", 1) - 1) * options.get("step", 22.0) + 6.0, options.get("tall", 7.0) + 4.4)
		"substation": return Vector3(FIELD.x + 1.0, FIELD.y + 1.0, 23.0)
		"radio_mast": return Vector3(ROPES * 1.74, ROPES * 1.52, MAST + 4.0)
		"mast_lamps": return Vector3(2.7, 2.7, 20.0)
	return Vector3.ZERO


# --- Rods -------------------------------------------------------------------------

## Gathers tubes, bars and wires for kit_works_rod: two triangles each, however near or far.
class Rods:
	extends RefCounted

	var at := Transform3D.IDENTITY
	var paint := Color.WHITE
	var lit := 0.0
	var _points := PackedVector3Array()
	var _ways := PackedVector3Array()
	var _colours := PackedColorArray()
	var _edges := PackedVector2Array()
	var _sizes := PackedVector2Array()

	func use(colour: Color, flood := 0.0) -> Rods:
		paint = colour
		lit = flood
		return self

	func rod(a: Vector3, b: Vector3, thick: float) -> void:
		var from := at * a
		var to := at * b
		var way := (to - from).normalized()
		_points.append_array([from, to, from, from, to, to])
		_ways.append_array([way, way, way, way, way, way])
		_colours.append_array([paint, paint, paint, paint, paint, paint])
		_edges.append_array([Vector2(-1, from.y), Vector2(-1, to.y), Vector2(1, from.y), Vector2(1, from.y), Vector2(-1, to.y), Vector2(1, to.y)])
		var size := Vector2(thick * 0.5, lit)
		_sizes.append_array([size, size, size, size, size, size])

	func line(path: PackedVector3Array, thick: float) -> void:
		for i in path.size() - 1:
			rod(path[i], path[i + 1], thick)

	## A wire between two points that sags in the middle.
	func hang(a: Vector3, b: Vector3, sag: float, thick: float, steps := 7) -> void:
		var path := PackedVector3Array()
		for i in steps + 1:
			var t := float(i) / steps
			path.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
		line(path, thick)

	func ring(middle: Vector3, radius: float, thick: float, steps := 14) -> void:
		var path := PackedVector3Array()
		for i in steps + 1:
			path.append(middle + Vector3(cos(TAU * i / steps), 0, sin(TAU * i / steps)) * radius)
		line(path, thick)

	## A square lattice post: four legs, laced. `half` is its half width below and above.
	func lattice(foot: Vector3, tall: float, half: Vector2, bays: int, leg: float, lace: float) -> void:
		for i in bays:
			var a := square(foot, tall * i / bays, lerpf(half.x, half.y, float(i) / bays))
			var b := square(foot, tall * (i + 1) / bays, lerpf(half.x, half.y, float(i + 1) / bays))
			for k in 4:
				var n := (k + 1) % 4
				rod(a[k], b[k], leg)
				rod(b[k], b[n], lace)
				rod(a[k] if i % 2 else a[n], b[n] if i % 2 else b[k], lace)

	static func square(foot: Vector3, y: float, half: float) -> PackedVector3Array:
		return PackedVector3Array([foot + Vector3(-half, y, -half), foot + Vector3(half, y, -half), foot + Vector3(half, y, half), foot + Vector3(-half, y, half)])

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _ways
		arrays[Mesh.ARRAY_COLOR] = _colours
		arrays[Mesh.ARRAY_TEX_UV] = _edges
		arrays[Mesh.ARRAY_TEX_UV2] = _sizes
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.custom_aabb = made.get_aabb().grow(0.6) # they widen in the distance
		return made


# --- The flyover that nobody has finished -----------------------------------------

func _bridge_pillars(place: Transform3D, options: Dictionary) -> void:
	var count: int = options.get("count", 3)
	var rows: int = options.get("rows", 1)
	var step: float = options.get("step", 22.0)
	var tall: float = options.get("tall", 7.0)
	var states: Array = options.get("states", ["busy", "bare", "stumps"])
	var stone := KitMarkHeap.new()
	var steel := KitMarkHeap.new()
	var rods := Rods.new()
	var half := (count - 1) * APART * 0.5
	var whole := town.taken.whole()
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for row in rows:
		var state: String = states[row % states.size()]
		var z := -row * step
		for i in count:
			var spot := Vector3(-half + i * APART, 0, z)
			var low := _low(place, spot, options)
			var top := tall if state != "stumps" else tall * dice.randf_range(0.62, 1.02)
			_pillar(stone, spot, low, top)
			town.taken.note("house", "bridge_pillars", Taken.patch(place, Rect2(spot.x - 1.5, spot.z - 1.5, 3.0, 3.0)), 0.0, tall, whole)
			if state == "stumps":
				_bristle(rods, spot + Vector3(0, top, 0), dice)
		var turned := Transform3D(Basis.IDENTITY, Vector3(0, 0, z))
		stone.at = turned
		steel.at = turned
		rods.at = turned
		if state != "stumps":
			_cross_beam(stone, rods, half, tall, dice)
		if state == "busy":
			_scaffold(steel, rods, Vector3(-half, _low(place, Vector3(-half, 0, z), options), 0), tall)
			_formwork(steel, rods, half, tall)
			_crane_beam(steel, rods, half, tall, _low(place, Vector3(half, 0, z + 1.0), options))
			_reds.append(place * Transform3D(Basis.IDENTITY, Vector3(half + 5.0, tall + 4.55, z)))
			if options.get("light", true):
				_work_light(steel, rods, Vector3(0.2, _low(place, Vector3(0.2, 0, z + 5.0), options), 5.0))
				var bulb := Vector3(0.2, 4.3, z + 5.0)
				town.halo([place * Transform3D(Basis.IDENTITY, bulb)], COLD, 3.0, 0.6)
				town.omni(place * (bulb + Vector3(0, 0.4, 0.5)), Town.WHITE_LED, 90.0, 24.0, 150.0).light_specular = 0.2
			_stock(stone, steel, rods, Vector3(half * 0.35, _low(place, Vector3(half * 0.35, 0, z + 3.0), options), 3.4))
		stone.at = Transform3D.IDENTITY
		steel.at = Transform3D.IDENTITY
		rods.at = Transform3D.IDENTITY
	_show(stone.mesh(), _concrete, place, town.reach, true)
	if not steel.is_empty():
		_show(steel.mesh(), _steel, place, town.reach, true)
	_show(rods.mesh(), _rods, place, 260.0)


func _pillar(stone: KitMarkHeap, spot: Vector3, low: float, top: float) -> void:
	stone.use(CONCRETE.darkened(0.12)).block(spot + Vector3(0, low - 2.0, 0), Vector3(3.0, 2.25, 3.0))
	# The seams between the lifts in which it was cast.
	var profile := PackedVector2Array([Vector2(PILLAR, low - 1.0)])
	var seam := 1.9
	while seam < top - 0.6:
		profile.append_array([Vector2(PILLAR, seam - 0.03), Vector2(PILLAR - 0.022, seam - 0.012), Vector2(PILLAR - 0.022, seam + 0.012), Vector2(PILLAR, seam + 0.03)])
		seam += 2.4
	profile.append_array([Vector2(PILLAR, top), Vector2(0, top)])
	stone.use(FRESH).lathe(spot, profile, 22)


## Steel that waits for the next lift of concrete, a little bent.
func _bristle(rods: Rods, top: Vector3, dice: RandomNumberGenerator) -> void:
	rods.use(RUST)
	for i in 16:
		var way := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		var lean := way.rotated(Vector3.UP, dice.randf_range(-1.0, 1.0)) * dice.randf_range(0.0, 0.10)
		rods.rod(top + way * 0.68 - Vector3(0, 0.05, 0), top + way * 0.68 + lean + Vector3(0, dice.randf_range(1.25, 1.6), 0), 0.032)
	for y: float in [0.30, 0.75]:
		rods.ring(top + Vector3(0, y, 0), 0.69, 0.018)


func _cross_beam(stone: KitMarkHeap, rods: Rods, half: float, tall: float, dice: RandomNumberGenerator) -> void:
	var x := half + 1.7
	var section := PackedVector2Array([Vector2(-x, tall + 0.62), Vector2(-x, tall + 1.35), Vector2(x, tall + 1.35), Vector2(x, tall + 0.62), Vector2(x - 1.1, tall), Vector2(-x + 1.1, tall), Vector2(-x, tall + 0.62)])
	stone.use(FRESH.darkened(0.04)).sweep([Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.9)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.9))], section, true)
	var top := tall + 1.35
	var many := int(x * 2.0 / 2.6)
	for i in many: # where the girders will lie
		stone.use(CONCRETE).block(Vector3(-x + (i + 0.5) * x * 2.0 / many, top, 0), Vector3(0.75, 0.22, 0.85))
	rods.use(RUST)
	for i in int(x * 2.0 / 0.32):
		for side: float in [-0.78, 0.78]:
			var foot := Vector3(-x + 0.16 + i * 0.32, top - 0.03, side)
			rods.rod(foot, foot + Vector3(dice.randf_range(-0.07, 0.07), dice.randf_range(0.55, 0.80), dice.randf_range(-0.05, 0.05)), 0.028)
	for side: float in [-0.78, 0.78]:
		rods.rod(Vector3(-x + 0.1, top + 0.38, side), Vector3(x - 0.1, top + 0.40, side), 0.02)
	for end: float in [-1.0, 1.0]:
		for i in 6:
			for y: float in [0.80, 1.22]:
				var foot := Vector3(end * (x - 0.02), tall + y, -0.7 + i * 0.28)
				rods.rod(foot, foot + Vector3(end * dice.randf_range(0.5, 0.72), dice.randf_range(-0.06, 0.03), 0), 0.028)


## A yellow tower of tubes round the first pillar, with boards and a ladder.
func _scaffold(steel: KitMarkHeap, rods: Rods, foot: Vector3, tall: float) -> void:
	const HALF := 1.75
	var tops := tall + 1.6
	rods.use(YELLOW)
	var posts: Array[Vector3] = []
	for k: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0)]:
		posts.append(Vector3(foot.x + k.x * HALF, 0, k.y * HALF))
	var levels := [foot.y + 0.25]
	while levels[-1] + 2.0 < tops:
		levels.append(levels[-1] + 2.0)
	for k in 8:
		var a := posts[k]
		var b := posts[(k + 1) % 8]
		rods.rod(a + Vector3(0, foot.y - 0.3, 0), a + Vector3(0, tops + 0.25, 0), 0.060)
		steel.use(TIMBER).block(a + Vector3(0, foot.y - 0.1, 0), Vector3(0.35, 0.16, 0.35))
		for n in levels.size():
			var y: float = levels[n]
			rods.rod(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.050)
			if n > 0:
				rods.rod(a + Vector3(0, y + 1.0, 0), b + Vector3(0, y + 1.0, 0), 0.045) # to hold on to
			if n < levels.size() - 1 and (k + n) % 2:
				rods.rod(a + Vector3(0, y, 0), b + Vector3(0, y + 2.0, 0), 0.045)
	for n in range(1, levels.size()):
		var y: float = levels[n]
		for side: float in [-1.0, 1.0]:
			if y + 0.1 < tall or n == levels.size() - 1:
				for i in 3:
					steel.use(TIMBER.darkened(0.12 * i)).box(Vector3(foot.x, y + 0.05, side * (HALF - 0.13 - i * 0.25)), Vector3(HALF * 2.0 + 0.3 * (1 + i % 2), 0.045, 0.23))
				steel.use(YELLOW).box(Vector3(foot.x, y + 0.15, side * (HALF + 0.02)), Vector3(HALF * 2.0, 0.15, 0.025)) # kick board
	for n in levels.size() - 1: # ladders lean from deck to deck, in front
		var x := foot.x + (-1.2 if n % 2 else 1.2)
		_ladder(rods, Vector3(x, levels[n], HALF + 0.10), Vector3(x + (0.5 if n % 2 else -0.5), levels[n + 1] + 0.9, HALF + 0.10), Vector3(0, 0, 1))


func _ladder(rods: Rods, a: Vector3, b: Vector3, out: Vector3) -> void:
	var aside := (b - a).cross(out).normalized() * 0.21
	rods.rod(a - aside, b - aside, 0.045)
	rods.rod(a + aside, b + aside, 0.045)
	var many := int(a.distance_to(b) / 0.32)
	for i in many:
		var middle := a.lerp(b, (i + 0.5) / many)
		rods.rod(middle - aside, middle + aside, 0.028)


## The end of the beam is still in its yellow mould, and so is the head of the pillar under it.
func _formwork(steel: KitMarkHeap, rods: Rods, half: float, tall: float) -> void:
	var end := -half - 1.7
	var wide := 3.9
	for side: float in [-1.0, 1.0]:
		steel.use(YELLOW.darkened(0.1)).box(Vector3(end + wide * 0.5, tall + 0.74, side * 0.96), Vector3(wide, 1.45, 0.07))
		for i in 7:
			steel.use(YELLOW).box(Vector3(end + 0.06 + i * (wide - 0.12) / 6.0, tall + 0.74, side * 1.045), Vector3(0.09, 1.5, 0.12))
		for y: float in [0.35, 1.15]:
			steel.use(YELLOW.darkened(0.2)).box(Vector3(end + wide * 0.5, tall + y, side * 1.13), Vector3(wide + 0.2, 0.12, 0.07))
	for i in 4: # they hold the two sides together over the top
		rods.use(DARK).rod(Vector3(end + 0.5 + i * 0.95, tall + 1.52, -1.2), Vector3(end + 0.5 + i * 0.95, tall + 1.52, 1.2), 0.04)
	var spot := Vector3(-half, 0, 0)
	steel.use(YELLOW.darkened(0.1)).lathe(spot, PackedVector2Array([Vector2(0.80, tall - 2.3), Vector2(0.90, tall - 2.3), Vector2(0.90, tall - 0.02), Vector2(0.80, tall - 0.02)]), 18)
	for y: float in [2.25, 1.55, 0.85, 0.12]:
		steel.use(YELLOW).lathe(spot, PackedVector2Array([Vector2(0.89, tall - y - 0.05), Vector2(1.0, tall - y - 0.05), Vector2(1.0, tall - y + 0.05), Vector2(0.89, tall - y + 0.05)]), 18, false)
	for i in 6:
		var turn := Basis(Vector3.UP, TAU * (i + 0.5) / 6.0)
		steel.box(spot + turn * Vector3(0, 0, 0.96) + Vector3(0, tall - 1.18, 0), Vector3(0.10, 2.25, 0.13), turn)


## A yellow girder on two trestles, with a hoist at the end that hangs over, and a ladder up to it.
func _crane_beam(steel: KitMarkHeap, rods: Rods, half: float, tall: float, low: float) -> void:
	var top := tall + 1.35
	var from := half - 5.2
	var to := half + 5.2
	var y := top + 2.45
	steel.use(YELLOW)
	for flange: float in [-0.36, 0.36]:
		steel.box(Vector3((from + to) * 0.5, y + flange, 0), Vector3(to - from, 0.06, 0.46))
	steel.use(YELLOW.darkened(0.08)).box(Vector3((from + to) * 0.5, y, 0), Vector3(to - from, 0.70, 0.12))
	for i in 11:
		steel.box(Vector3(lerpf(from + 0.1, to - 0.1, i / 10.0), y, 0), Vector3(0.05, 0.68, 0.40))
	steel.use(YELLOW)
	for x: float in [half - 4.0, half + 0.9]:
		for side: float in [-1.0, 1.0]:
			steel.bar(Vector3(x, top, side * 0.72), Vector3(x, y - 0.4, side * 0.16), 0.17)
			steel.block(Vector3(x, top, side * 0.72), Vector3(0.42, 0.05, 0.36))
		steel.box(Vector3(x, top + 0.75, 0), Vector3(0.10, 0.10, 1.0))
		rods.use(YELLOW).rod(Vector3(x, top + 0.2, 0.68), Vector3(x + (0.9 if x < half else -0.9), y - 0.42, 0.1), 0.07)
	# The hoist, its rope and hook.
	var hoist := Vector3(half + 3.3, y - 0.62, 0)
	steel.use(DARK).box(hoist, Vector3(0.75, 0.42, 0.55))
	steel.use(RED.darkened(0.45)).box(hoist + Vector3(0.52, 0.02, 0), Vector3(0.3, 0.32, 0.34))
	for x: float in [-0.12, 0.12]:
		rods.use(DARK).rod(hoist + Vector3(x, -0.2, 0), hoist + Vector3(x * 0.6, -3.1, 0), 0.022)
	steel.use(YELLOW).box(hoist + Vector3(0, -3.25, 0), Vector3(0.24, 0.36, 0.16))
	rods.use(DARK).line(PackedVector3Array([hoist + Vector3(0, -3.4, 0), hoist + Vector3(0, -3.6, 0), hoist + Vector3(0.1, -3.72, 0), hoist + Vector3(0.18, -3.6, 0)]), 0.05)
	# The red lamp at its end.
	steel.use(DARK).block(Vector3(half + 5.0, y + 0.39, 0), Vector3(0.12, 0.28, 0.12))
	steel.use(Color(1.0, 0.08, 0.05), 1.0).block(Vector3(half + 5.0, y + 0.67, 0), Vector3(0.15, 0.17, 0.15))
	# Up the pillar in a cage of hoops.
	var x := half
	rods.use(YELLOW)
	_ladder(rods, Vector3(x, low + 0.2, 1.12), Vector3(x, top + 1.1, 1.12), Vector3(0, 0, 1))
	var hoop := low + 2.6
	while hoop < top + 1.0:
		var bow := PackedVector3Array()
		for i in 7:
			var a := PI * i / 6.0
			bow.append(Vector3(x - cos(a) * 0.36, hoop, 1.12 + sin(a) * 0.70))
		rods.line(bow, 0.032)
		hoop += 0.9
	for a: float in [0.25, 0.5, 0.75]:
		var at := Vector3(x - cos(PI * a) * 0.36, 0, 1.12 + sin(PI * a) * 0.70)
		rods.rod(at + Vector3(0, low + 2.6, 0), at + Vector3(0, hoop - 0.9, 0), 0.028)


## A lamp on three legs that looks up at the work.
func _work_light(steel: KitMarkHeap, rods: Rods, foot: Vector3) -> void:
	rods.use(YELLOW)
	for i in 3:
		var way := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / 3.0)
		rods.rod(foot + way * 0.75 - Vector3(0, 0.3, 0), foot + Vector3(0, 1.7, 0), 0.045)
	rods.rod(foot + Vector3(0, 0.5, 0), Vector3(foot.x, 4.2, foot.z), 0.06)
	rods.rod(Vector3(foot.x - 0.42, 4.2, foot.z), Vector3(foot.x + 0.42, 4.2, foot.z), 0.05)
	for x: float in [-0.26, 0.26]:
		var turn := Basis(Vector3.UP, PI - x) * Basis(Vector3.RIGHT, -0.15)
		var lamp := Vector3(foot.x + x, 4.42, foot.z)
		steel.use(DARK).box(lamp, Vector3(0.42, 0.34, 0.12), turn)
		steel.use(Color(0.90, 0.96, 1.0), 0.6).box(lamp + turn * Vector3(0, 0, 0.065), Vector3(0.35, 0.27, 0.02), turn)


## What lies about: moulds in a stack, a bundle of steel, blocks.
func _stock(stone: KitMarkHeap, steel: KitMarkHeap, rods: Rods, foot: Vector3) -> void:
	for i in 5:
		steel.use(YELLOW.darkened(0.08 * (i % 3))).box(foot + Vector3(0.05 * (i % 2), 0.16 + i * 0.15, 0), Vector3(2.4, 0.11, 1.2), Basis(Vector3.UP, 0.05 * (i % 3 - 1)))
	for x: float in [-0.9, 0.9]:
		steel.use(TIMBER).box(foot + Vector3(x, -0.2, 0), Vector3(0.14, 0.62, 1.3))
	for i in 14:
		var y := 0.10 + 0.05 * (i % 4)
		rods.use(RUST).rod(foot + Vector3(-4.6, y, 0.3 + 0.045 * i - 0.3), foot + Vector3(-1.7 + 0.1 * (i % 3), y, 0.25 + 0.05 * i - 0.3), 0.035)
	for i in 3:
		stone.use(CONCRETE.darkened(0.1)).block(foot + Vector3(2.6 + 0.62 * i, -0.5, 0.2 - 0.12 * i), Vector3(0.58, 1.1, 1.2))


# --- The substation ---------------------------------------------------------------

func _substation(place: Transform3D, options: Dictionary) -> void:
	var lift := Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0))
	var field := place * lift
	var solid := KitMarkHeap.new()
	solid.flood(12.0, -0.16)
	var rods := Rods.new()
	_field(solid)
	var columns: Array[Transform3D] = []
	var beams: Array[Transform3D] = []
	var strings: Array[Transform3D] = []
	var stands: Array[Transform3D] = []
	rods.use(DARK, 0.12)
	for r in PORTALS.size():
		var z: float = PORTALS[r]
		for i in 5:
			var x := (i - 2) * BAY
			columns.append(field * Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
			solid.use(CONCRETE).block(Vector3(x, -0.6, z), Vector3(1.5, 0.85, 1.5))
			if i == 4:
				continue
			beams.append(field * Transform3D(Basis.IDENTITY, Vector3(x + BAY * 0.5, PORTAL - 0.65, z)))
			for shift: float in PHASES:
				var hold := Vector3(x + BAY * 0.5 + shift, PORTAL - 0.72, z)
				strings.append(field * Transform3D(Basis(Vector3.RIGHT, PI), hold))
				var tip := Vector3(0, -1.78, 0)
				if r < 2:
					var next: float = PORTALS[r + 1]
					var a := hold + tip
					var b := Vector3(hold.x, hold.y, next) + tip
					rods.hang(a, b, 0.55, 0.034)
					var middle := (a + b) * 0.5
					for dz: float in [2.4, -2.4]: # what stands under the wires, and the rod between
						stands.append(field * Transform3D(Basis.IDENTITY, Vector3(hold.x, 0, middle.z + dz)))
					rods.use(ZINC, 0.12).rod(Vector3(hold.x, 4.62, middle.z + 2.4), Vector3(hold.x, 4.62, middle.z - 2.4), 0.075)
					rods.use(DARK, 0.12).hang(Vector3(hold.x, middle.y - 0.53, middle.z + 1.2), Vector3(hold.x, 4.65, middle.z + 2.4), 0.25, 0.028, 5)
				else: # out over the fence behind
					rods.hang(hold + tip, Vector3(hold.x * 1.05, 14.5, -62.0), 2.6, 0.034, 9)
	for x: float in [-13.0, 11.0]:
		_transformer(solid, rods, Vector3(x, 0, 15.2))
	_control_house(solid, Vector3(-1.0, 0, 15.6))
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 28.0, 0, 17.6)
		solid.use(CONCRETE).block(foot - Vector3(0, 0.6, 0), Vector3(2.2, 0.9, 2.2))
		rods.use(ZINC, 0.14).lattice(foot, 20.0, Vector2(0.75, 0.22), 14, 0.10, 0.05)
		rods.rod(foot + Vector3(0, 20.0, 0), foot + Vector3(0, 23.0, 0), 0.05)
		for k: float in [-0.55, 0.55]:
			var turn := Basis(Vector3.UP, PI + side * 0.75 + k * 0.5) * Basis(Vector3.RIGHT, 0.62)
			var lamp := foot + Vector3(-side * 0.2 + k, 12.6, -0.6)
			solid.use(DARK).box(lamp, Vector3(0.62, 0.46, 0.18), turn)
			solid.use(Color(0.90, 0.96, 1.0), 1.0).box(lamp + turn * Vector3(0, 0, 0.095), Vector3(0.52, 0.36, 0.02), turn)
		rods.rod(foot + Vector3(-1.0, 12.3, -0.55), foot + Vector3(1.0, 12.3, -0.55), 0.07)
		town.halo([field * Transform3D(Basis.IDENTITY, foot + Vector3(-side * 0.2, 12.6, -0.8))], COLD, 7.5, 1.35)
	var light := town.omni(field * Vector3(5.5, 9.0, 4.0), Town.WHITE_LED, 260.0, 42.0, 190.0) # clear of every post
	light.light_specular = 0.0 # it stands for both floodlights and must not be seen itself
	light.light_volumetric_fog_energy = 0.0
	_gate(solid, rods, Vector3(20.0, 0, FIELD.y * 0.5))
	_show(solid.mesh(), _yard, field, town.reach, false)
	_show(rods.mesh(), _yard_rods, field, town.reach)
	var column := Rods.new()
	column.use(ZINC, 0.14).lattice(Vector3.ZERO, PORTAL, Vector2(0.52, 0.30), 9, 0.095, 0.05)
	column.lattice(Vector3(0, PORTAL, 0), 2.4, Vector2(0.30, 0.04), 2, 0.07, 0.04)
	town.scatter(column.mesh(), _yard_rods, columns, false, town.reach, 0.0, false)
	town.scatter(_portal_beam(), _yard_rods, beams, false, town.reach, 0.0, false)
	town.scatter(_string(), _yard, strings, false, 170.0)
	town.scatter(_stand(), _yard, stands, false, 170.0)
	_yard_fence(place, options)
	town.taken.note("house", "substation", Taken.patch(place, Rect2(-FIELD * 0.5, FIELD)), 0.0, 13.0)


## A bed of gravel with sloping edges, for ground that falls away.
func _field(solid: KitMarkHeap) -> void:
	solid.use(Color(0.45, 0.44, 0.42))
	var top := KitMarkHeap.rect(FIELD.x + 1.6, FIELD.y + 1.6)
	var foot := KitMarkHeap.rect(FIELD.x + 8.0, FIELD.y + 8.0)
	solid.plate(top, 0.0)
	for i in 4:
		var n := (i + 1) % 4
		solid.quad(Vector3(foot[n].x, -2.6, foot[n].y), Vector3(top[n].x, 0, top[n].y), Vector3(top[i].x, 0, top[i].y), Vector3(foot[i].x, -2.6, foot[i].y))
	for z: float in [4.0, -9.0]: # cable ducts with their lids
		solid.use(CONCRETE).block(Vector3(0, 0, z), Vector3(50.0, 0.16, 0.8))


func _portal_beam() -> ArrayMesh:
	var rods := Rods.new()
	rods.use(ZINC, 0.14)
	var many := 10
	var half := BAY * 0.5
	for y: float in [0.0, 0.62]:
		for z: float in [-0.30, 0.30]:
			rods.rod(Vector3(-half, y, z), Vector3(half, y, z), 0.085)
	for i in many:
		var a := lerpf(-half, half, float(i) / many)
		var b := lerpf(-half, half, float(i + 1) / many)
		for z: float in [-0.30, 0.30]:
			rods.rod(Vector3(a, 0.0 if i % 2 else 0.62, z), Vector3(b, 0.62 if i % 2 else 0.0, z), 0.045)
		for y: float in [0.0, 0.62]:
			rods.rod(Vector3(a, y, -0.30 if i % 2 else 0.30), Vector3(b, y, 0.30 if i % 2 else -0.30), 0.04)
	return rods.mesh()


## Glass discs on a rod along +Y.
func _string() -> ArrayMesh:
	var heap := KitMarkHeap.new()
	heap.flood(4.0, -0.34)
	var profile := PackedVector2Array([Vector2(0.03, 0.0)])
	for i in 8:
		profile.append_array([Vector2(0.135, 0.14 + i * 0.165), Vector2(0.04, 0.20 + i * 0.165)])
	profile.append(Vector2(0.03, 1.72))
	heap.use(Color(0.52, 0.62, 0.60)).lathe(Vector3.ZERO, profile, 6)
	return heap.mesh()


## A post insulator on its steel stand.
func _stand() -> ArrayMesh:
	var heap := KitMarkHeap.new()
	heap.flood(12.0, -0.14)
	heap.use(CONCRETE).block(Vector3(0, -0.5, 0), Vector3(0.8, 0.75, 0.8))
	for x: float in [-0.2, 0.2]:
		heap.use(ZINC).block(Vector3(x, 0.2, 0), Vector3(0.09, 2.5, 0.12))
	heap.block(Vector3(0, 2.7, 0), Vector3(0.75, 0.1, 0.42))
	_china(heap, Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), 1.65, 0.17, 6)
	heap.use(ZINC).block(Vector3(0, 4.45, 0), Vector3(0.3, 0.22, 0.42))
	return heap.mesh()


func _china(heap: KitMarkHeap, place: Transform3D, tall: float, wide: float, ribs: int) -> void:
	var profile := PackedVector2Array([Vector2(wide * 0.62, 0.0)])
	for i in ribs:
		profile.append_array([Vector2(wide, tall * (i + 0.35) / ribs), Vector2(wide * 0.62, tall * (i + 0.95) / ribs)])
	profile.append(Vector2(0, tall))
	var had := heap.at
	heap.at = had * place
	heap.use(CERAMIC).lathe(Vector3.ZERO, profile, 8)
	heap.at = had


func _transformer(solid: KitMarkHeap, rods: Rods, foot: Vector3) -> void:
	solid.at = Transform3D(Basis.IDENTITY, foot)
	rods.at = solid.at
	solid.use(CONCRETE).block(Vector3(0, -0.6, 0), Vector3(9.0, 0.95, 5.0))
	solid.use(GREY).block(Vector3(0, 0.55, 0), Vector3(5.0, 2.7, 2.3))
	solid.use(GREY.lightened(0.08)).block(Vector3(0, 3.25, 0), Vector3(5.2, 0.14, 2.5))
	for i in 9: # ribs of the tank
		solid.use(GREY.darkened(0.08)).box(Vector3(-2.4 + i * 0.6, 1.9, 0), Vector3(0.09, 2.5, 2.44))
	for side: float in [-1.0, 1.0]: # coolers, fin by fin, with their fans
		for i in 12:
			solid.use(GREY.lightened(0.05)).box(Vector3(side * 3.35, 2.0, -1.05 + i * 0.19), Vector3(1.15, 2.4, 0.045))
		for y: float in [0.9, 3.05]:
			solid.box(Vector3(side * 3.0, y, 0), Vector3(1.6, 0.14, 0.14))
	# The drum for the oil, on legs above the lid.
	solid.at = Transform3D(Basis(Vector3.BACK, PI * 0.5), foot + Vector3(-0.4, 4.55, -0.75))
	solid.use(GREY.lightened(0.05)).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, -1.7), Vector2(0.38, -1.7), Vector2(0.44, -1.6), Vector2(0.44, 1.6), Vector2(0.38, 1.7), Vector2(0, 1.7)]), 12)
	solid.at = Transform3D(Basis.IDENTITY, foot)
	for x: float in [-1.6, 0.8]:
		solid.use(GREY).block(Vector3(x, 3.35, -0.75), Vector3(0.14, 0.9, 0.5))
	for i in 3:
		var tip := Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(-1.6 + i * 1.6, 3.4, 0.45))
		solid.use(ZINC).block(tip.origin - Vector3(0, 0.05, 0), Vector3(0.5, 0.35, 0.5))
		_china(solid, tip.translated_local(Vector3(0, 0.25, 0)), 2.1, 0.19, 10)
		rods.use(ZINC, 0.14).rod(tip * Vector3(0, 2.3, 0), tip * Vector3(0, 2.75, 0), 0.05)
		rods.use(DARK, 0.12).hang(tip * Vector3(0, 2.7, 0), Vector3(signf(foot.x) * BAY * (1.5 if absf(foot.x) > 12.0 else 0.5) - foot.x + PHASES[i], PORTAL - 2.5, PORTALS[0] - foot.z), 0.3, 0.034, 6)
	solid.at = Transform3D.IDENTITY
	rods.at = Transform3D.IDENTITY


## A low brick house with two lit windows and a lamp over the door.
func _control_house(solid: KitMarkHeap, foot: Vector3) -> void:
	solid.at = Transform3D(Basis.IDENTITY, foot)
	solid.use(Color(0.62, 0.55, 0.47)).block(Vector3(0, -0.5, 0), Vector3(9.0, 4.3, 5.0))
	solid.use(CONCRETE).block(Vector3(0, 3.8, 0), Vector3(9.6, 0.24, 5.6))
	for x: float in [-3.1, -1.2, 3.2]:
		solid.use(WHITEWASH).box(Vector3(x, 2.1, 2.5), Vector3(1.4, 1.3, 0.10))
		solid.use(Color(1.0, 0.86, 0.62), 0.16 if x < 0.0 else 0.0).box(Vector3(x - 0.33, 2.1, 2.54), Vector3(0.58, 1.14, 0.06))
		solid.box(Vector3(x + 0.33, 2.1, 2.54), Vector3(0.58, 1.14, 0.06))
	solid.use(Color(0.24, 0.30, 0.34)).box(Vector3(1.2, 1.25, 2.51), Vector3(1.1, 2.2, 0.08))
	solid.use(DARK).box(Vector3(1.2, 2.75, 2.65), Vector3(0.3, 0.12, 0.3))
	solid.use(Color(1.0, 0.86, 0.62), 0.8).box(Vector3(1.2, 2.66, 2.68), Vector3(0.24, 0.06, 0.24))
	solid.at = Transform3D.IDENTITY


const GATE := 6.0

func _gate(solid: KitMarkHeap, rods: Rods, middle: Vector3) -> void:
	solid.at = Transform3D(Basis.IDENTITY, middle)
	rods.at = solid.at
	for side: float in [-1.0, 1.0]:
		solid.use(WHITEWASH).block(Vector3(side * (GATE * 0.5 - 0.1), -1.0, 0), Vector3(0.36, 3.6, 0.36))
		solid.use(Color(0.25, 0.36, 0.40)).box(Vector3(side * 1.36, 1.25, 0), Vector3(2.62, 2.1, 0.05))
		for y: float in [0.25, 1.25, 2.28]:
			solid.box(Vector3(side * 1.36, y, 0.045), Vector3(2.66, 0.07, 0.05))
		_warning(solid, Vector3(side * 1.36, 1.55, 0.08))
	solid.at = Transform3D.IDENTITY
	rods.at = Transform3D.IDENTITY


## A yellow triangle with a black flash.
func _warning(solid: KitMarkHeap, middle: Vector3) -> void:
	var tri := func(size: float, z: float) -> void:
		var a := middle + Vector3(-size, -size * 0.62, z)
		_facet(solid, a, middle + Vector3(0, size * 1.1, z), middle + Vector3(size, -size * 0.62, z))
	solid.use(DARK)
	tri.call(0.26, 0.0)
	solid.use(Color(0.95, 0.74, 0.08))
	tri.call(0.215, 0.004)
	solid.use(DARK)
	solid.quad(middle + Vector3(-0.045, -0.005, 0.008), middle + Vector3(0.025, 0.15, 0.008), middle + Vector3(0.045, 0.02, 0.008), middle + Vector3(-0.01, -0.01, 0.008))
	solid.quad(middle + Vector3(-0.03, -0.11, 0.008), middle + Vector3(0.0, 0.03, 0.008), middle + Vector3(0.05, 0.02, 0.008), middle + Vector3(-0.03, -0.11, 0.008))


## One triangle, clockwise from the front.
static func _facet(heap: KitMarkHeap, a: Vector3, b: Vector3, c: Vector3) -> void:
	var out := (c - a).cross(b - a).normalized()
	heap._push(PackedVector3Array([a, b, c]), PackedVector3Array([out, out, out]))


## White panels with rows of diamonds pressed into them, and wire on top.
func _yard_fence(place: Transform3D, options: Dictionary) -> void:
	var panels: Array[Transform3D] = []
	var wires := Rods.new()
	wires.use(ZINC)
	var corners := KitMarkHeap.rect(FIELD.x, FIELD.y)
	for side in 4:
		var a := corners[side]
		var b := corners[(side + 1) % 4]
		var many := roundi(a.distance_to(b) / PANEL)
		var way := (b - a).normalized()
		var turn := Basis(Vector3(-way.x, 0, -way.y), Vector3.UP, Vector3(-way.x, 0, -way.y).cross(Vector3.UP)) # its face looks out
		for i in many:
			var middle := a.lerp(b, (i + 0.5) / many)
			if side == 2 and absf(middle.x - 20.0) < GATE * 0.5:
				continue
			var spot := Vector3(middle.x, 0, middle.y)
			spot.y = _low(place, spot, options)
			panels.append(place * Transform3D(turn, spot))
			for k in 3:
				var over := spot + Vector3(0, 2.62 + k * 0.13, 0)
				var reach := Vector3(way.x, 0, way.y) * PANEL * 0.5
				wires.rod(over - reach, over + reach, 0.018)
	var heap := KitMarkHeap.new()
	heap.use(WHITEWASH).block(Vector3(0, -1.0, 0), Vector3(PANEL - 0.04, 3.35, 0.09))
	for y in 4:
		for x in 4:
			var middle := Vector3(-PANEL * 0.375 + x * PANEL * 0.25, 0.38 + y * 0.55, 0)
			var tip := middle + Vector3(0, 0, 0.085) # only the outer side has them
			var ring := [middle + Vector3(0, 0.25, 0.046), middle + Vector3(0.27, 0, 0.046), middle + Vector3(0, -0.25, 0.046), middle + Vector3(-0.27, 0, 0.046)]
			for k in 4:
				_facet(heap, ring[k], ring[(k + 1) % 4], tip)
	heap.use(CONCRETE.lightened(0.15)).block(Vector3(PANEL * 0.5, -1.2, 0), Vector3(0.20, 3.7, 0.18))
	heap.use(ZINC).block(Vector3(PANEL * 0.5, 2.5, 0), Vector3(0.035, 0.45, 0.035))
	town.scatter(heap.mesh(), _solid({"streaks": 0.3, "cover": 0.55}), panels, true, 260.0)
	_show(wires.mesh(), _rods, place, 200.0)


# --- The radio mast ---------------------------------------------------------------

func _radio_mast(place: Transform3D, options: Dictionary) -> void:
	var rods := Rods.new()
	var solid := KitMarkHeap.new()
	const HALF := 0.62
	const BAYS := 56
	# Its foot comes to a point and stands on a ball of china.
	solid.use(CONCRETE).block(Vector3(0, _low(place, Vector3.ZERO, options) - 2.0, 0), Vector3(2.6, 2.7, 2.6))
	solid.use(CERAMIC).lathe(Vector3(0, 0.7, 0), PackedVector2Array([Vector2(0.24, 0), Vector2(0.30, 0.12), Vector2(0.16, 0.38), Vector2(0, 0.38)]), 10)
	for i in BAYS:
		var y0 := 1.05 + (MAST - 1.05) * i / BAYS
		var y1 := 1.05 + (MAST - 1.05) * (i + 1) / BAYS
		rods.use(MAST_WHITE if int(y0 / 10.0) % 2 else MAST_RED, 1.0)
		var a := Rods.square(Vector3.ZERO, y0, HALF * clampf(i / 2.0, 0.12, 1.0))
		var b := Rods.square(Vector3.ZERO, y1, HALF * clampf((i + 1) / 2.0, 0.12, 1.0))
		for k in 4:
			var n := (k + 1) % 4
			rods.rod(a[k], b[k], 0.105)
			rods.rod(b[k], b[n], 0.05)
			rods.rod(a[k] if i % 2 else a[n], b[n] if i % 2 else b[k], 0.05)
	rods.use(DARK, 0.06).rod(Vector3(0.25, 1.2, 0.5), Vector3(0.25, 58.0, 0.5), 0.10) # cables, ladder
	for x: float in [-0.35, -0.02]:
		rods.use(ZINC, 0.06).rod(Vector3(x, 1.2, 0.5), Vector3(x, MAST, 0.5), 0.045)
	rods.use(MAST_RED, 1.0).rod(Vector3(0, MAST - 0.5, 0), Vector3(0, MAST + 3.6, 0), 0.09)
	# Ropes to three blocks, one of them straight behind.
	for i in 3:
		var way := Vector3(0, 0, -1).rotated(Vector3.UP, TAU * i / 3.0)
		var foot := way * ROPES
		foot.y = _low(place, foot, options)
		solid.at = Transform3D(Basis.looking_at(way), foot)
		solid.use(CONCRETE).box(Vector3(0, -0.7, 0), Vector3(1.8, 2.6, 1.5), Basis(Vector3.RIGHT, 0.2))
		solid.at = Transform3D.IDENTITY
		for level: float in [23.0, 45.0, 65.0]:
			rods.use(ZINC, 0.16).hang(way * HALF + Vector3(0, level, 0), foot + Vector3(0, 0.55, 0) + way * (level - 45.0) * 0.012, 0.7, 0.034, 8)
		town.taken.note("post", "radio_mast", Taken.patch(place * Transform3D(Basis.IDENTITY, foot), Rect2(-0.9, -0.9, 1.8, 1.8)), 0.0, 1.0)
	town.taken.note("house", "radio_mast", Taken.patch(place, Rect2(-3.5, -3.5, 7.0, 7.0)), 0.0, MAST)
	# What it is there for: panels at two heights, drums on the way up.
	for y: float in [54.0, 40.0]:
		for i in 6:
			var turn := Basis(Vector3.UP, TAU * (i + 0.5) / 6.0)
			solid.flood(0.0, 0.3).use(MAST_WHITE).box(turn * Vector3(0, 0, 1.25) + Vector3(0, y, 0), Vector3(0.30, 2.1, 0.13), turn)
			rods.use(ZINC, 0.08).rod(turn * Vector3(0, 0, 0.5) + Vector3(0, y + 0.6, 0), turn * Vector3(0, 0, 1.2) + Vector3(0, y + 0.6, 0), 0.05)
		rods.ring(Vector3(0, y - 0.9, 0), 1.15, 0.05, 12)
	for drum: Array in [[31.0, 0.5, 0.75], [47.0, 2.4, 0.55], [28.5, -1.2, 0.5]]:
		var turn := Basis(Vector3.UP, drum[1])
		solid.at = Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, drum[0], 0) + turn * Vector3(0, 0, HALF + 0.25))
		solid.use(MAST_WHITE.darkened(0.05)).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, 0), Vector2(drum[2], 0), Vector2(drum[2], 0.42), Vector2(drum[2] * 0.9, 0.48), Vector2(0, 0.52)]), 16)
	solid.at = Transform3D.IDENTITY
	solid.flood(0.0, 0.0)
	_mast_yard(solid, rods, place, options)
	_show(rods.mesh(), _rod({"flood_tint": Vector3(1.0, 0.88, 0.76), "flood_tall": 70.0}), place, town.reach * 1.25)
	_show(solid.mesh(), _solid({"streaks": 0.2, "gloss": 0.6, "flood_tall": 90.0}, "_far"), place, town.reach * 1.25)
	# Two lamps at each height, on arms: from any side one is seen.
	for y: float in [MAST + 3.7, MAST * 0.5]:
		_blinking.append(place * Transform3D(Basis.IDENTITY, Vector3(0, y, 0)))


## A cabin beside the foot, and a fence round both.
func _mast_yard(solid: KitMarkHeap, rods: Rods, place: Transform3D, options: Dictionary) -> void:
	var low := _low(place, Vector3(0, 0, 2.0), options)
	var foot := Vector3(-1.6, low, 2.9)
	solid.use(CONCRETE).block(foot - Vector3(0, 1.2, 0), Vector3(3.6, 1.4, 2.6))
	solid.use(Color(0.50, 0.56, 0.53)).block(foot + Vector3(0, 0.2, 0), Vector3(3.2, 2.5, 2.2))
	for i in 11:
		solid.use(Color(0.46, 0.52, 0.49)).box(foot + Vector3(-1.5 + i * 0.3, 1.45, 0), Vector3(0.08, 2.4, 2.26))
	solid.use(Color(0.36, 0.40, 0.40)).box(foot + Vector3(0.7, 1.25, 1.12), Vector3(0.9, 2.0, 0.07))
	solid.use(ZINC).box(foot + Vector3(-0.85, 1.9, 1.2), Vector3(0.8, 0.6, 0.35))
	solid.use(Color(1.0, 0.86, 0.62), 0.9).box(foot + Vector3(0.7, 2.45, 1.2), Vector3(0.3, 0.10, 0.14))
	town.halo([place * Transform3D(Basis.IDENTITY, foot + Vector3(0.7, 2.4, 1.3))], WARM, 2.2, 0.6)
	rods.use(ZINC, 0.0)
	var ring := KitMarkHeap.rect(8.0, 9.0, Vector2(0, 0.8))
	for i in 4:
		var a := ring[i]
		var b := ring[(i + 1) % 4]
		for k in 3:
			var p := a.lerp(b, k / 3.0)
			var q := a.lerp(b, (k + 1) / 3.0)
			var from := Vector3(p.x, _low(place, Vector3(p.x, 0, p.y), options), p.y)
			var to := Vector3(q.x, _low(place, Vector3(q.x, 0, q.y), options), q.y)
			rods.rod(from - Vector3(0, 0.6, 0), from + Vector3(0, 2.1, 0), 0.06)
			for n in 8:
				rods.rod(from + Vector3(0, 0.15 + n * 0.27, 0), to + Vector3(0, 0.15 + n * 0.27, 0), 0.02)


# --- The lamp masts ---------------------------------------------------------------

## A round mast with a ring of eight lamps that look down and out.
func _lamp_mast() -> ArrayMesh:
	var heap := KitMarkHeap.new()
	heap.use(CONCRETE).block(Vector3(0, -1.6, 0), Vector3(1.2, 1.8, 1.2))
	heap.use(ZINC).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.42, 0.18), Vector2(0.42, 0.24), Vector2(0.25, 0.24), Vector2(0.235, 2.2), Vector2(0.19, 8.0), Vector2(0.145, 14.0), Vector2(0.10, 19.9), Vector2(0.17, 19.9), Vector2(0.15, 20.25), Vector2(0, 20.3)]), 12)
	heap.use(ZINC.darkened(0.25)).box(Vector3(0, 1.1, 0.235), Vector3(0.20, 0.62, 0.04))
	var hoop := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in 25:
		hoop.append(Vector3(cos(TAU * i / 24.0) * 1.02, LAMP_TOP, sin(TAU * i / 24.0) * 1.02))
		thick.append(0.045)
	heap.use(ZINC).limb(hoop, thick, 5)
	for i in 4:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * i / 4.0)
		heap.bar(Vector3(0, LAMP_TOP + 0.02, 0), way * 1.02 + Vector3(0, LAMP_TOP, 0), 0.06)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * (i + 0.5) / 8.0) * Basis(Vector3.RIGHT, 0.22)
		var middle := Basis(Vector3.UP, TAU * (i + 0.5) / 8.0) * Vector3(0, 0, 1.22) + Vector3(0, LAMP_TOP - 0.02, 0)
		heap.use(ZINC.darkened(0.2)).box(middle, Vector3(0.36, 0.11, 0.62), turn)
		heap.use(Color(0.86, 0.94, 1.0), 1.0).box(middle + turn * Vector3(0, -0.06, 0.03), Vector3(0.30, 0.03, 0.50), turn)
	return heap.mesh()


# --- For the pictures -------------------------------------------------------------

func demo() -> Array:
	var from_right := Basis(Vector3.UP, -PI * 0.5) # stands on the right and looks at the road
	var from_left := Basis(Vector3.UP, PI * 0.5)
	put("bridge_pillars", Transform3D(from_right, Vector3(12.5, 0, -14)), {"rows": 3, "step": 16.0})
	put("bridge_pillars", Transform3D(from_left, Vector3(-12.5, 0, -14)), {"states": ["stumps"]})
	put("substation", Transform3D(from_left, Vector3(-30, 0, -74)))
	put("radio_mast", Transform3D(Basis.IDENTITY, Vector3(16, 0, -330)))
	for i in 3:
		put("mast_lamps", Transform3D(Basis.IDENTITY, Vector3(-6.4, 0, -130.0 - i * 44.0)))
	return [
		["pillars", Vector3(1.8, 1.15, 12), Vector3(9, 3.8, -14)],
		["pillars_front", Vector3(-3.0, 1.15, -13.0), Vector3(12.5, 4.6, -14)],
		["pillars_crane", Vector3(1.8, 1.15, -25), Vector3(12.5, 5.6, -16)],
		["pillars_steel", Vector3(-1.8, 1.15, -6), Vector3(-12.5, 4.4, -14)],
		["yard_ahead", Vector3(1.8, 1.15, -18), Vector3(-14, 5, -74)],
		["yard_front", Vector3(3.4, 1.15, -74), Vector3(-30, 6, -72)],
		["yard_gate", Vector3(1.8, 1.15, -82), Vector3(-11, 2.6, -94)],
		["yard_high", Vector3(-2.0, 12.0, -44), Vector3(-28, 3, -76)],
		["mast", Vector3(1.8, 1.15, -210), Vector3(12, 30, -330)],
		["mast_foot", Vector3(1.8, 1.15, -306), Vector3(16, 8, -330)],
		["mast_250", Vector3(1.8, 1.15, -80), Vector3(8, 26, -330)],
		["mast_1000", Vector3(1.8, 1.15, 670), Vector3(4, 40, -330)],
		["lamps", Vector3(1.8, 1.15, -106), Vector3(-5, 9, -150)],
		["lamps_near", Vector3(1.8, 1.15, -122), Vector3(-6.4, 14, -130)],
	]
