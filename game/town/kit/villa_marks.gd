class_name KitVillaMarks
extends RefCounted
## The buildings of Рублёвка one steers by, each one mesh of a KitVillaHeap. `place` is the
## middle of the front on the ground, +z looks to the road and the thing lies behind it. They
## stand upright on any slope, and their walls go 2 m into the ground wherever that is.

const V = preload("res://town/kit/villa_heap.gd")
const WHITE := Color(0.76, 0.75, 0.71)
const TRIM := Color(0.72, 0.69, 0.62)
const RED_BRICK := Color(0.50, 0.20, 0.145)
const GREEN := Color(0.17, 0.44, 0.28)
const DARK := Color(0.16, 0.16, 0.17)
const IRON := Color(0.17, 0.17, 0.18)
const STONE := Color(0.64, 0.60, 0.51)
const BLACK := Color(0.25, 0.235, 0.225)
const GREY := Color(0.52, 0.53, 0.54)
const BLUE := Color(0.10, 0.22, 0.52)
const WARM := Color(1.0, 0.72, 0.42)
const COOL := Color(0.86, 0.93, 1.0)

## Width along x, depth along z and height; whether it throws a shadow.
const KINDS := {
	"fairy_gate": [Vector3(16.2, 2.8, 11.0), true], "castle_gate": [Vector3(9.0, 7.2, 9.4), true],
	"mall_red": [Vector3(90.0, 25.0, 13.4), false], "pale_office": [Vector3(30.0, 20.0, 12.2), false],
	"white_church": [Vector3(10.0, 20.0, 16.0), false], "police_post": [Vector3(12.0, 8.0, 7.4), true],
	"dps_cabin": [Vector3(3.2, 2.7, 3.4), true], "black_house": [Vector3(30.0, 14.6, 7.4), true],
	"long_restaurant": [Vector3(40.0, 15.0, 5.6), true], "white_cafe": [Vector3(12.0, 10.0, 7.2), true],
	"shop_row": [Vector3(30.0, 10.0, 4.9), true], "station_small": [Vector3(24.0, 9.6, 8.6), false],
	"portal_row": [Vector3(100.0, 11.6, 9.6), false], "guard_cabin": [Vector3(3.6, 3.6, 3.9), true],
}

var town: Town
var _material: ShaderMaterial
var _glows := {} # colour -> places
var _origin := Vector3.ZERO # of the one being built
var _place := Transform3D.IDENTITY


func _init(on: Town, material: ShaderMaterial) -> void:
	town = on
	_material = material


static func ground(kind: String, _options := {}) -> Vector3:
	return KINDS[kind][0] if KINDS.has(kind) else Vector3.ZERO


func put(kind: String, place: Transform3D, options := {}) -> void:
	if not KINDS.has(kind):
		push_error("no building called " + kind)
		return
	var out := Vector3(place.basis.z.x, 0, place.basis.z.z).normalized()
	_place = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), place.origin)
	_origin = place.origin
	var origin := _origin
	var heap := KitVillaHeap.new()
	heap.at = Transform3D(_place.basis, Vector3.ZERO)
	heap.ground = func(p: Vector3) -> float: return _under(p + origin) - origin.y
	heap.own = fposmod(place.origin.x * 0.37 + place.origin.z * 0.61, 10.0)
	call("_" + kind, heap, options)
	var node := MeshKit.add(town.home(_origin), heap.mesh(), _material, Transform3D(Basis.IDENTITY, _origin), 1, KINDS[kind][1])
	if KINDS[kind][1]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var size: Vector3 = KINDS[kind][0]
	if kind != "portal_row":
		town.taken.note("house", kind, Taken.patch(_place, Rect2(-size.x * 0.5, -size.y, size.x, size.y)), 0.0, size.z)


## Height of the ground at a place. Where the plan is flat it is where the building was put.
func _under(p: Vector3) -> float:
	return town.plan.height(Vector2(p.x, p.z)) if town.plan.relief else _origin.y


func finish() -> void:
	for colour: Color in _glows:
		town.halo(_glows[colour], colour, 2.6, 0.7)
	_glows.clear()


# --- Helpers --------------------------------------------------------------------------

func _glow(at: Vector3, colour := WARM) -> void:
	_glows.get_or_add(colour, []).append(Transform3D(Basis.IDENTITY, _place * at))


## Its one real light. The reflection in the windows is kept dim.
func _light(at: Vector3, colour: Color, energy: float, reach: float, seen_from := 90.0) -> void:
	town.omni(_place * at, colour, energy, reach, seen_from).light_specular = 0.15


## Town whitens the letters of a lit sign; these keep their colour.
func _sign(text: String, at: Transform3D, colour: Color, size: float, strength := 1.7) -> Label3D:
	var label := town.sign_text(text, _place * at, colour, size)
	label.modulate = Color(colour.r * strength, colour.g * strength, colour.b * strength)
	return label


static func _front(x := 0.0, y := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## The four sides of a box from above: front, right, back, left.
static func _sides(box: Rect2) -> Array[Transform3D]:
	var c := box.get_center()
	return [_front(c.x, 0, box.end.y), V.facing(Vector3(box.end.x, 0, c.y), Vector3.RIGHT),
			V.facing(Vector3(c.x, 0, box.position.y), Vector3.FORWARD), V.facing(Vector3(box.position.x, 0, c.y), Vector3.LEFT)]


static func _half(box: Rect2, side: int) -> float:
	return (box.size.x if side % 2 == 0 else box.size.y) * 0.5


## Walls round a box; from y0 0 on down into the ground. The paint must have been chosen.
func _shell(h: KitVillaHeap, box: Rect2, y0: float, y1: float, storey := 3.0, floor_at := 0.0) -> void:
	var on := _sides(box)
	var size := h._size
	for k in 4:
		var half := _half(box, k)
		if y0 <= 0.0:
			if size != Vector2.ZERO:
				var low := minf(h.ground_at(on[k] * Vector3(-half, 0, 0)), h.ground_at(on[k] * Vector3(half, 0, 0))) - 2.0
				h.face(on[k], -half, minf(low, -2.0), half, y1, 0.0, Vector2(half, 0))
			else:
				h.wall_of(on[k], -half, half, y1, floor_at, storey)
				h._size = size
		else:
			h.face(on[k], -half, y0, half, y1, 0.0, Vector2(half, 0))


## A flat roof: a rim and a thick white bed on it.
func _flat_roof(h: KitVillaHeap, box: Rect2, y: float, over: float, rim: Color, high := 0.3, bed := 0.28) -> void:
	var b := box.grow(over)
	h.of(V.PAINT, rim)
	h.crate(_front(), Vector3(b.position.x, y, b.position.y), Vector3(b.end.x, y + high, b.end.y), over > 0.05, true)
	h.snow(_front(), Vector3(b.position.x + 0.03, y + high, b.position.y + 0.03), Vector3(b.end.x - 0.03, y + high + bed, b.end.y - 0.03))


## A long band of glass with a lit hall behind it. `share` of it is lit.
func _band(h: KitVillaHeap, on: Transform3D, x0: float, x1: float, y0: float, y1: float, share: float, pane := 1.5, frame := DARK, z := 0.04, plain := false) -> void:
	h.of(V.HALL, frame, share + (2.0 if plain else 0.0), Vector2(pane, y1 - y0))
	h.face(on, x0, y0, x1, y1, z, Vector2(-x0, -y0))


## A ledge along the front of a frame, with snow on it.
func _ledge(h: KitVillaHeap, on: Transform3D, x0: float, x1: float, y: float, high: float, out: float, paint: Color, snow := true) -> void:
	h.of(V.PAINT, paint)
	h.crate(on, Vector3(x0, y, -0.02), Vector3(x1, y + high, out), true)
	if snow:
		h.snow(on, Vector3(x0 + 0.01, y + high, 0.0), Vector3(x1 - 0.01, y + high + 0.10, out - 0.01))


## A round tower with a pointed roof, a foot, and rings of white round it; returns the height of its tip.
func _turret(h: KitVillaHeap, foot: Vector3, r: float, top: float, peak: float, wall: Color, stuff: int, flags: int, rings: Array, roof: Color, roof_stuff: int, cover: float, sides := 14) -> float:
	var low := minf(h.ground_at(foot), 0.0) - 2.0
	h.foot = h.ground_at(foot)
	h.of(stuff, wall, flags)
	h.turned(foot, [[r, low], [r, top]], sides)
	h.of(V.PLASTER, TRIM)
	h.turned(foot, [[r + 0.14, low], [r + 0.14, maxf(h.foot, 0.0) + 0.75], [r, maxf(h.foot, 0.0) + 0.95]], sides)
	for y: float in rings:
		h.turned(foot, [[r, y - 0.13], [r + 0.09, y - 0.08], [r + 0.09, y + 0.08], [r, y + 0.14]], sides)
	h.turned(foot, [[r, top - 0.62], [r + 0.20, top - 0.34], [r + 0.20, top - 0.08], [r + 0.30, top - 0.04], [r + 0.30, top + 0.06]], sides)
	var strong := h.lit
	h.lit = strong * 2.6 # the lamps for the roof stand on the roof
	h.of(roof_stuff, roof, cover)
	h.turned(foot, [[r + 0.38, top + 0.02], [r * 0.80, top + (peak - top) * 0.22], [r * 0.42, top + (peak - top) * 0.58], [0.05, peak]], sides)
	h.lit = strong
	h.of(V.GOLD, Color(0.74, 0.52, 0.18))
	h.turned(foot + Vector3(0, peak - 0.08, 0), [[0.05, 0.0], [0.13, 0.12], [0.05, 0.26], [0.02, 0.32], [0.012, 0.75]], 8)
	h.foot = 0.0
	return peak + 0.67


## Two leaves of an iron gate between x -half and half, bars up to a curve.
func _iron_gate(h: KitVillaHeap, on: Transform3D, half: float, curve: Callable, pitch := 0.16) -> void:
	h.of(V.IRON, IRON)
	var bars := int(half / pitch)
	for s: float in [-1.0, 1.0]:
		for k in bars + 1:
			var x := s * (0.03 + (half - 0.06) * k / bars)
			var top: float = curve.call(x)
			var thick := 0.075 if k == 0 or k == bars else 0.032
			h.crate(on, Vector3(x - thick * 0.5, 0.06, -thick * 0.5), Vector3(x + thick * 0.5, top, thick * 0.5))
		for y: float in [0.12, 1.15, 1.45]:
			var a := minf(s * 0.03, s * (half - 0.03))
			h.crate(on, Vector3(a, y, -0.03), Vector3(a + half - 0.06, y + 0.07, 0.03), true)
	# Rings between the two middle rails.
	h.of(V.IRON, IRON)
	var many := int(half * 2.0 / 0.42)
	for k in many:
		var c := on * Vector3((k + 0.5) / many * 2.0 * half - half, 1.335, 0)
		for side in 6:
			var a := Vector2.from_angle(TAU * side / 6.0) * 0.11
			var b := Vector2.from_angle(TAU * (side + 1) / 6.0) * 0.11
			h.bar(c + Vector3(a.x, a.y, 0), c + Vector3(b.x, b.y, 0), 0.025)


## A lantern on a curved arm of a wall.
func _wall_lantern(h: KitVillaHeap, on: Transform3D, x: float, y: float, size := 0.5) -> void:
	var at := on * Vector3(x, y, 0.55)
	h.of(V.IRON, IRON)
	h.bar(on * Vector3(x, y + 0.65, 0.0), on * Vector3(x, y + 0.75, 0.55), 0.05)
	h.bar(on * Vector3(x, y + 0.25, 0.02), on * Vector3(x, y + 0.70, 0.40), 0.035)
	h.bar(at + Vector3(0, 0.5, 0), at + Vector3(0, 0.75, 0), 0.03)
	h.lantern(at, size)
	_glow(at)


# --- The gate of the sanatorium ---------------------------------------------------------

## Red brick with white belts and pointed green roofs. options: pillar (metres from the left end of
## the gate to the single one; 12, 0 for none), text.
func _fairy_gate(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 1.3)
	var on := _front(0, 0, -0.45)
	h.of(V.BRICK, RED_BRICK, V.STRIPES)
	var arch := h.gateway(on, -3.1, 3.1, -2.2, 7.35, 0.0, 0.0, Vector2(2.5, 5.2), 1, 1.5, 12)
	h.face(V.facing(Vector3(0, 0, -1.95), Vector3.FORWARD), -3.1, 5.2, 3.1, 7.35)
	for s: float in [-1.0, 1.0]: # what of the wall is seen from behind beside the arch
		h.face(V.facing(Vector3(s * 2.8, 0, -1.95), Vector3.FORWARD), -0.32, -2.0, 0.32, 5.4)
	h.of(V.PLASTER, WHITE)
	h.hood(on, arch, 0.36, 0.14)
	h.crate(on, Vector3(-0.24, 5.05, 0), Vector3(0.24, 5.78, 0.24), true)
	for s: float in [-1.0, 1.0]:
		h.crate(on, Vector3(s * 2.5 - 0.42, 2.45, -0.1), Vector3(s * 2.5 + 0.42, 2.72, 0.2), true)
	# The board with the name, and the wavy crown over it.
	h.crate(on, Vector3(-2.42, 5.82, 0), Vector3(2.42, 6.98, 0.10), true)
	h.of(V.PLASTER, Color(0.36, 0.10, 0.08))
	h.face(on, -2.3, 5.92, 2.3, 6.88, 0.115)
	_sign(options.get("text", "БАРВИХА"), _front(0, 6.42, -0.45 + 0.15), Color(1.0, 0.82, 0.50), 0.82)
	_ledge(h, on, -3.1, 3.1, 7.15, 0.24, 0.26, WHITE)
	for one: Array in [[0.0, 0.92, 1.9], [-1.62, 0.62, 1.25], [1.62, 0.62, 1.25]]:
		var x: float = one[0]
		var wide: float = one[1]
		var tall: float = one[2]
		var top := V.arch(wide, 0.0, 2, Vector2(wide, tall * 0.5), 8)
		for k in top.size():
			top[k] += Vector2(x, 7.39 + tall * 0.5)
		var ring := top.duplicate()
		ring.append(Vector2(x + wide, 7.36))
		ring.append(Vector2(x - wide, 7.36))
		h.of(V.BRICK, RED_BRICK)
		h.panel(on, ring, 0.02)
		h.panel(V.facing(Vector3(0, 0, -0.95), Vector3.FORWARD), ring)
		h.of(V.PLASTER, WHITE)
		h.hood(on, top, 0.17, 0.12)
		h.window(on, x, 7.36 + tall * 0.42, Vector2(wide * 0.30, wide * 0.42), WHITE, V.ROUND | V.DARK, false, 0.10, 0.05)
	# Two large towers, and two small ones at the ends.
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 3.88, 0, -1.25)
		var r := 1.32
		_turret(h, foot, r, 7.55, 10.35, RED_BRICK, V.BRICK, V.STRIPES, [3.5, 5.55], GREEN, V.TILES, 0.42, 16)
		for turn: float in [-1.18, -0.59, 0.0, 0.59, 1.18]:
			var side := V.facing(foot, Vector3.BACK.rotated(Vector3.UP, turn)) * _front(0, 0, r - 0.01)
			h.window(side, 0, 6.28, Vector2(0.17, 0.46), WHITE, V.ROUND | V.BARE * 0, absf(turn) < 0.7, 0.10, 0.07)
		h.window(V.facing(foot, Vector3.BACK) * _front(0, 0, r - 0.01), 0, 4.5, Vector2(0.20, 0.55), WHITE, V.POINTED, false, 0.12, 0.07)
		_wall_lantern(h, V.facing(foot, Vector3.BACK) * _front(0, 0, r), 0.0, 2.45, 0.52)
		# The wall with a door for people on foot.
		var wall := _front(0, 0, -0.75)
		var a := 5.05 if s > 0.0 else -6.95
		h.of(V.BRICK, RED_BRICK, V.STRIPES)
		h.foot = h.ground_at(Vector3(a + 0.95, 0, -0.75))
		var door := h.gateway(wall, a, a + 1.9, minf(h.foot, 0.0) - 2.2, 4.35, a + 0.95, 0.0, Vector2(0.62, 2.75), 2, 1.0, 6)
		h.face(V.facing(Vector3(a + 0.95, 0, -1.75), Vector3.FORWARD), -0.95, 2.7, 0.95, 4.35)
		h.of(V.PLASTER, WHITE)
		h.hood(wall, door, 0.2, 0.10)
		_ledge(h, wall, a, a + 1.9, 4.2, 0.18, 0.18, WHITE, false)
		h.foot = 0.0
		for k in 3:
			h.of(V.BRICK, RED_BRICK)
			var x := a + 0.32 + k * 0.63
			h.crate(wall, Vector3(x - 0.2, 4.38, -0.45), Vector3(x + 0.2, 4.95, 0.02), false, true)
			h.of(V.PLASTER, WHITE)
			h.crate(wall, Vector3(x - 0.24, 4.95, -0.49), Vector3(x + 0.24, 5.06, 0.06), true, true)
			h.snow(wall, Vector3(x - 0.23, 5.06, -0.48), Vector3(x + 0.23, 5.20, 0.05))
		_iron_gate(h, _front(a + 0.95, 0, -1.2), 0.60, func(x: float) -> float: return 2.35 - absf(x) * 0.9, 0.14)
		_turret(h, Vector3(s * 7.3, 0, -1.2), 0.74, 5.2, 7.35, RED_BRICK, V.BRICK, V.STRIPES, [2.9], GREEN, V.TILES, 0.42, 12)
		h.window(_front(s * 7.3, 0, -1.2 + 0.73), 0, 3.95, Vector2(0.15, 0.42), WHITE, V.ROUND, true, 0.09, 0.05)
	_iron_gate(h, _front(0, 0, -1.2), 2.48, func(x: float) -> float: return 3.1 + 0.75 * cos(x / 2.48 * PI * 0.5) - 0.25 * cos(x * 9.0) * 0.4)
	var away: float = options.get("pillar", 12.0)
	if away > 0.0:
		var foot := Vector3(-8.0 - away, 0, -1.2)
		_turret(h, foot, 0.92, 5.3, 7.7, RED_BRICK, V.BRICK, V.STRIPES, [2.9], GREEN, V.TILES, 0.42, 14)
		for turn: float in [-0.7, 0.0, 0.7]:
			h.window(V.facing(foot, Vector3.BACK.rotated(Vector3.UP, turn)) * _front(0, 0, 0.90), 0, 4.0, Vector2(0.17, 0.46), WHITE, V.ROUND, turn == 0.0, 0.10, 0.06)
		town.taken.note("house", "fairy_gate", Taken.patch(_place, Rect2(foot.x - 1.1, -2.3, 2.2, 2.2)), 0.0, 8.0)
	_light(Vector3(0, 3.6, 3.4), Color(1.0, 0.78, 0.52), 22.0, 17.0, 160.0)


# --- The gatehouse of the castle ----------------------------------------------------------

func _castle_gate(h: KitVillaHeap, _options: Dictionary) -> void:
	h.flood(0.0, 0.42)
	var box := Rect2(-2.9, -6.6, 7.2, 6.3)
	var on := _sides(box)
	var roof := Color(0.27, 0.28, 0.31)
	const TOP := 5.3
	h.of(V.STONE, STONE)
	var front := on[0]
	var arch := h.gateway(front, -3.6, 3.6, -2.2, TOP, 0.0, 0.0, Vector2(1.72, 4.1), 2, 1.3, 10)
	for k in [1, 2, 3]:
		h.wall_of(on[k], -_half(box, k), _half(box, k), TOP)
	h.of(V.PAINT, Color(0.05, 0.045, 0.04))
	h.face(_front(front.origin.x, 0, front.origin.z - 1.3), -1.72, 0, 1.72, 4.1)
	h.of(V.PLASTER, STONE.lightened(0.18))
	h.hood(front, arch, 0.34, 0.13)
	for s: float in [-1.0, 1.0]:
		h.of(V.PLASTER, STONE.lightened(0.10))
		h.crate(front, Vector3(s * 1.9 - 0.18, -1.0, 0), Vector3(s * 1.9 + 0.18, 1.2, 0.13))
		_wall_lantern(h, front, s * 2.55, 2.35, 0.55)
	_iron_gate(h, _front(front.origin.x, 0, front.origin.z - 0.7), 1.70, func(x: float) -> float: return 2.95 + 0.5 * cos(x * 0.92))
	# A steep gable over the arch, in front of the steep roof.
	var c := box.get_center()
	h.hipped(box.grow(0.35), TOP, 3.75 / 3.5, 0.35, DARK, roof, V.SLATE, 0.40)
	h.of(V.STONE, STONE)
	var peak := 2.75
	h.panel(front, PackedVector2Array([Vector2(-1.5, TOP - 0.3), Vector2(1.5, TOP - 0.3), Vector2(1.5, TOP + 0.35), Vector2(0, TOP + 0.35 + peak), Vector2(-1.5, TOP + 0.35)]), 0.12)
	for s: float in [-1.0, 1.0]:
		h.face(_front(front.origin.x, 0, front.origin.z + 0.12) * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 1.5, 0, -1.0)), -1.0, TOP - 0.2, 1.0, TOP + 0.4)
	h.gabled(Rect2(front.origin.x - 1.5, front.origin.z - 3.0, 3.0, 3.1), false, TOP + 0.35, peak / 1.5, 0.18, 0.16, STONE.lightened(0.12), roof, V.SLATE, 0.40)
	for s: float in [-0.36, 0.36]:
		h.window(front, s, TOP + 0.75, Vector2(0.21, 0.62), STONE.lightened(0.2), V.POINTED | V.PANES | V.DARK, true, 0.12, 0.16)
	# The stair tower on the left corner, slits climbing round it.
	var foot := Vector3(box.position.x - 0.15, 0, box.end.y - 0.75)
	_turret(h, foot, 1.22, 6.5, 9.15, STONE, V.STONE, 0, [], roof, V.SLATE, 0.36, 16)
	for one: Array in [[-0.5, 1.9], [0.15, 3.5], [0.7, 5.1]]:
		h.window(V.facing(foot, Vector3.BACK.rotated(Vector3.UP, one[0])) * _front(0, 0, 1.21), 0, one[1], Vector2(0.13, 0.48), STONE.lightened(0.18), V.ROUND | V.DARK, one[1] > 3.0, 0.11, 0.06)
	# Buttresses, a ledge, windows on the sides.
	for x: float in [3.3, ]:
		h.of(V.STONE, STONE.darkened(0.05))
		h.crate(front, Vector3(x - 0.42, -2.0, 0), Vector3(x + 0.42, 2.3, 0.75))
		h.crate(front, Vector3(x - 0.36, 2.3, 0), Vector3(x + 0.36, 3.9, 0.42))
		h.snow(front, Vector3(x - 0.42, 2.3, 0.4), Vector3(x + 0.42, 2.42, 0.75))
		h.snow(front, Vector3(x - 0.36, 3.9, 0.02), Vector3(x + 0.36, 4.04, 0.42))
	_ledge(h, front, -2.4, 3.6, 4.72, 0.16, 0.13, STONE.lightened(0.12))
	_ledge(h, on[1], -3.15, 3.15, 4.72, 0.16, 0.13, STONE.lightened(0.12))
	for k: int in [1, 3]:
		for x: float in [-1.6, 1.4]:
			h.window(on[k], x, 2.9, Vector2(0.36, 0.72), STONE.lightened(0.16), V.POINTED | V.PANES | V.DARK, k == 1 and x > 0.0, 0.14)
	h.chimney(Vector3(c.x + 1.3, TOP + 1.4, c.y - 1.1), 0.7, 0.9, 2.45, STONE, V.STONE)
	_light(Vector3(front.origin.x, 3.0, 2.3), Color(1.0, 0.72, 0.42), 11.0, 11.0, 110.0)


# --- Shopping centre and office -------------------------------------------------------------

## Three storeys of dark red plates and bands of light, terraces under the roof. options: text.
func _mall_red(h: KitVillaHeap, options: Dictionary) -> void:
	const RED := Color(0.56, 0.16, 0.13)
	const PLATE := Vector2(1.5, 0.72)
	const TALL := 13.0
	h.flood(0.0, 0.42)
	# From left to right: a wing with a terrace on top, the glass hall of the entrance, a full
	# block, and the corner that is cut open under the roof.
	var wing := Rect2(-45, -25, 36, 23.8)
	var hall := Rect2(-9.5, -24, 17, 24)
	var block := Rect2(7, -25, 26, 24.2)
	var corner := Rect2(32.5, -25, 12.5, 23.2)
	for one: Array in [[wing, 9.2], [block, TALL], [corner, 9.2]]:
		h.of(V.PANELS, RED, 0.0, PLATE)
		_shell(h, one[0], 0.0, one[1])
		h.of(V.PAINT, DARK)
		var box: Rect2 = one[0]
		h.face(_sides(box)[0], -box.size.x * 0.5, -0.3, box.size.x * 0.5, 0.45, 0.05)
	# What stands back over the terraces.
	for one: Array in [[Rect2(-43.5, -24, 34.5, 18.0), 0.55], [Rect2(32.5, -24, 9.5, 17.5), 0.9]]:
		var box: Rect2 = one[0]
		h.of(V.PANELS, Color(0.24, 0.235, 0.24), 0.0, Vector2(1.5, 3.0))
		_shell(h, box, 9.2, 12.7)
		var on := _sides(box)
		_band(h, on[0], -box.size.x * 0.5 + 0.6, box.size.x * 0.5 - 0.4, 9.35, 12.2, one[1])
		var side := on[3] if box.position.x < 0.0 else on[1]
		_band(h, side, -6.0, 6.0, 9.35, 12.2, 0.6)
		_flat_roof(h, box, 12.7, 1.3, DARK, 0.28)
	for box: Rect2 in [wing, corner]:
		h.snow(_front(), Vector3(box.position.x + 0.1, 9.2, -8.0), Vector3(box.end.x - 0.1, 9.36, box.end.y - 0.35))
		var on := _sides(box)
		_ledge(h, on[0], -box.size.x * 0.5, box.size.x * 0.5, 9.06, 0.2, 0.14, DARK)
		h.of(V.RAIL, DARK, 2.0)
		h.face(on[0], -box.size.x * 0.5, 9.26, box.size.x * 0.5, 10.3, -0.1, Vector2(0, -9.26))
		h.of(V.IRON, Color(0.4, 0.4, 0.41))
		h.crate(on[0], Vector3(-box.size.x * 0.5, 10.3, -0.14), Vector3(box.size.x * 0.5, 10.36, -0.06), true, true)
		var side := on[3] if box.position.x < 0.0 else on[1]
		h.of(V.RAIL, DARK, 2.0)
		h.face(side, -11.0, 9.26, 11.0, 10.3, -0.1, Vector2(0, -9.26))
	_flat_roof(h, block, TALL, 0.12, Color(0.30, 0.095, 0.075), 0.35)
	# Shop windows below, long bands above. Upright fins break them up.
	for one: Array in [[wing, 0.92, 0.75], [block, 0.85, 0.7], [corner, 1.0, 0.9]]:
		var box: Rect2 = one[0]
		var on := _sides(box)[0]
		var half := box.size.x * 0.5
		var parts := roundi(box.size.x / 9.0)
		for k in parts:
			var x := -half + (k + 0.5) * box.size.x / parts
			var w := box.size.x / parts * 0.5 - 0.45
			_band(h, on, x - w, x + w, 0.5, 4.0, one[1], 1.75)
			_ledge(h, on, x - w - 0.1, x + w + 0.1, 4.05, 0.14, 0.9 if k % 2 == 0 else 0.25, DARK)
		_band(h, on, -half + 1.2, half - 1.2, 5.55, 8.05, one[2], 1.5)
		if box == block:
			_band(h, on, -half + 1.2, half - 5.0, 9.75, 12.0, 0.6, 1.5)
		h.of(V.PAINT, RED.darkened(0.25))
		for k in int(box.size.x / 4.5) + 1:
			var x := -half + 0.2 + k * (box.size.x - 0.4) / int(box.size.x / 4.5)
			h.crate(on, Vector3(x - 0.13, 5.3, 0), Vector3(x + 0.13, 8.3, 0.38), true)
	for one: Array in [[wing, 3], [corner, 1]]:
		var on: Transform3D = _sides(one[0])[one[1]]
		_band(h, on, -10.5, 4.0, 5.55, 8.05, 0.6)
		_band(h, on, -9.0, 1.0, 0.5, 4.0, 0.7, 1.75)
	# The hall: glass from the ground to the roof between dark posts, a flat canopy.
	var on := _sides(hall)[0]
	h.of(V.PANELS, Color(0.24, 0.235, 0.24), 0.0, Vector2(1.5, 3.0))
	_shell(h, hall, 0.0, TALL - 0.4)
	_flat_roof(h, hall, TALL - 0.4, 0.5, DARK, 0.4)
	for y: float in [0.1, 4.6, 8.8]:
		_band(h, on, -8.1, 8.1, y, y + (4.3 if y < 1.0 else (4.0 if y < 5.0 else 3.6)), 1.0, 2.02, DARK, 0.04, y > 1.0)
	h.of(V.PAINT, DARK)
	for k in 5:
		var x := -8.1 + k * 4.05
		h.crate(on, Vector3(x - 0.13, -1.0, 0.0), Vector3(x + 0.13, TALL - 0.4, 0.3))
	h.crate(on, Vector3(-4.6, 3.6, 0), Vector3(4.6, 3.85, 3.4), true)
	h.snow(on, Vector3(-4.6, 3.85, 0.02), Vector3(4.6, 4.05, 3.38))
	for s: float in [-4.3, 4.3]:
		h.crate(on, Vector3(s - 0.09, -1.5, 3.0), Vector3(s + 0.09, 3.6, 3.18))
	h.of(V.GLOW, Color(1.0, 0.88, 0.70), 3.5)
	h.crate(on, Vector3(-4.4, 3.56, 3.38), Vector3(4.4, 3.64, 3.44), true)
	# The name stands on a frame at the edge of the roof.
	const SIZE := 3.0
	var at := _sides(block)[0] * _front(-1.0, TALL + 0.55 + SIZE * 0.42, -0.6)
	var letters := _sign(options.get("text", "DREAM HOUSE"), at, Color(0.95, 0.97, 1.0), SIZE)
	letters.visibility_range_end = 420.0
	h.of(V.IRON, IRON)
	for k in 9:
		var x := -12.0 + k * 3.0
		h.bar(at * Vector3(x, -1.8, -0.15), at * Vector3(x, 1.0, -0.15), 0.08)
		h.bar(at * Vector3(x, 0.6, -0.15), at * Vector3(x, -1.6, -1.7), 0.06)
	h.bar(at * Vector3(-12.0, -0.6, -0.12), at * Vector3(12.0, -0.6, -0.12), 0.07)
	town.halo([_place * at * _front(-6, 0, 0.6), _place * at * _front(0, 0, 0.6), _place * at * _front(6, 0, 0.6)], Color(0.80, 0.90, 1.0), 12.0, 0.16)
	# Plant on the roof.
	h.of(V.CONCRETE, Color(0.36, 0.37, 0.38))
	for one: Array in [[12.0, -14.0, 5.0], [24.0, -18.0, 7.0], [-3.0, -16.0, 4.5]]:
		h.crate(_front(one[0], TALL + 0.3, one[1]), Vector3(-one[2] * 0.5, 0, -1.6), Vector3(one[2] * 0.5, 1.7, 1.6), false, true)
		h.snow(_front(one[0], TALL + 0.3, one[1]), Vector3(-one[2] * 0.5, 1.7, -1.6), Vector3(one[2] * 0.5, 1.95, 1.6))
	_light(on * Vector3(0, 2.9, 5.0), Color(1.0, 0.80, 0.56), 30.0, 21.0, 120.0)


## Three storeys of pale stone in deep piers with glass between them, a glass corner.
func _pale_office(h: KitVillaHeap, options: Dictionary) -> void:
	const TALL := 11.4
	const PALE := Color(0.68, 0.64, 0.56)
	h.flood(0.0, 0.35)
	var box := Rect2(-15, -20, 30, 20)
	var on := _sides(box)
	h.of(V.PANELS, PALE, 0.7, Vector2(1.2, 0.6))
	_shell(h, box, 0.0, TALL)
	h.of(V.PAINT, PALE.darkened(0.45))
	for k in 4:
		h.face(on[k], -_half(box, k), -2.0, _half(box, k), 0.5, 0.03)
	for k in 4:
		var half := _half(box, k)
		var many := roundi(half * 2.0 / 3.0)
		for i in many:
			var x := -half + (i + 0.5) * half * 2.0 / many
			if k == 0 and x < -8.0 or k == 3 and x > 4.5:
				continue # the glass corner
			for row in 3:
				var y: float = [2.1, 6.15, 9.55][row]
				var lit := fposmod(sin(i * 12.9 + row * 78.2 + k * 3.1) * 437.5, 1.0) < float(options.get("lit", 0.24))
				h.window(on[k], x, y, Vector2(0.92, 1.42 if row else 1.55), PALE.darkened(0.2), V.DARK | V.WIDE, lit, 0.10)
				if k == 0 and row > 0:
					h.of(V.RAIL, DARK, 0.0)
					h.face(on[k], x - 0.95, y - 1.45, x + 0.95, y - 0.55, 0.10, Vector2(-x, -y + 1.45))
			if k != 2:
				h.of(V.PANELS, PALE.lightened(0.06), 0.7, Vector2(1.2, 0.6))
				h.crate(on[k], Vector3(x + 1.18, -2.0, 0), Vector3(x + 1.82, 10.95, 0.28))
	for one: Array in [[on[0], -15.02, -8.2], [on[3], 4.8, 10.02]]:
		for y: float in [0.5, 4.3, 8.0]:
			_band(h, one[0], one[1], one[2], y, y + (3.5 if y < 8.0 else 3.0), 0.75, 1.7, DARK, 0.06, true)
	for k in 4:
		_ledge(h, on[k], -_half(box, k) - 0.05, _half(box, k) + 0.05, 4.02, 0.20, 0.34, PALE, k != 2)
	_flat_roof(h, box, TALL - 0.3, 0.55, PALE.lightened(0.05), 0.42)
	h.of(V.PANELS, GREY, 0.5, Vector2(1.5, 1.5))
	h.crate(_front(4, TALL + 0.1, -11), Vector3(-6, 0, -4), Vector3(6, 1.9, 3), false, true)
	h.snow(_front(4, TALL + 0.1, -11), Vector3(-6, 1.9, -4), Vector3(6, 2.15, 3))
	# The entrance
	h.of(V.PAINT, DARK)
	h.crate(on[0], Vector3(1.0, 3.2, 0), Vector3(5.0, 3.42, 2.2), true)
	h.snow(on[0], Vector3(1.0, 3.42, 0.02), Vector3(5.0, 3.6, 2.18))
	_band(h, on[0], 1.3, 4.7, 0.1, 3.1, 1.0, 0.85, DARK, 0.32, true)
	_light(Vector3(3, 2.6, 2.8), Color(1.0, 0.84, 0.62), 12.0, 13.0)


# --- The church --------------------------------------------------------------------------------

## White, one gold dome, floodlit from below; behind it on the right a low belfry.
func _white_church(h: KitVillaHeap, options: Dictionary) -> void:
	const PALE := Color(0.80, 0.79, 0.76)
	const GILT := Color(0.80, 0.56, 0.20)
	var strong: float = options.get("flood", 1.45)
	h.flood(0.0, strong)
	var nave := Rect2(-4.3, -11.6, 8.6, 8.6)
	var on := _sides(nave)
	const TOP := 6.5
	h.of(V.PLASTER, PALE)
	_shell(h, nave, 0.0, TOP)
	var roof := Color(0.22, 0.30, 0.27)
	for k in 4:
		# Three round gables on every side, flat pillars between them.
		for i in 3:
			var x := (i - 1) * 2.86
			var r := 1.36
			var top := V.arch(r, 0.0, 1, Vector2(r, r * 0.5), 8)
			for j in top.size():
				top[j] += Vector2(x, TOP + r * 0.5)
			h.of(V.PLASTER, PALE)
			h.panel(on[k], top)
			h.hood(on[k], top, 0.15, 0.16)
			if k != 2:
				h.window(on[k], x, 4.35 if i != 1 or k else 4.75, Vector2(0.27, 1.05), WHITE, V.ROUND | V.PANES | V.DARK, i == 1 or k == 1, 0.20)
			h.of(roof_stuff_of(), roof, 0.92)
			for j in top.size() - 1: # the vault behind the gable
				var a := on[k] * Vector3(top[j].x, top[j].y + 0.12, 0.14)
				var b := on[k] * Vector3(top[j + 1].x, top[j + 1].y + 0.12, 0.14)
				var back := on[k].basis.z * -2.4
				h.quad(a, a + back, b + back, b)
		h.of(V.PLASTER, PALE)
		for i in 4:
			var x := (i - 1.5) * 2.86
			h.crate(on[k], Vector3(x - 0.26, -1.5, 0), Vector3(x + 0.26, TOP + 0.05, 0.16))
			h.crate(on[k], Vector3(x - 0.34, TOP - 0.28, 0), Vector3(x + 0.34, TOP - 0.02, 0.24), true)
		h.crate(on[k], Vector3(-4.4, -1.8, 0), Vector3(4.4, 0.7, 0.24))
		# A belt of little arches half way up.
		h.crate(on[k], Vector3(-4.3, 2.72, 0), Vector3(4.3, 2.86, 0.13), true)
	h.hipped(nave.grow(-0.2), TOP + 0.5, 0.35, 0.0, roof, roof, V.SEAM, 1.0)
	# The drum and the dome.
	var middle := Vector3(0, 0, nave.get_center().y)
	const R := 1.62
	h.of(V.PLASTER, PALE)
	h.turned(middle, [[2.1, TOP + 0.6], [2.1, TOP + 1.6], [R, TOP + 1.75], [R, 11.0]], 20)
	h.foot = TOP + 1.4 # lamps on the roof light the drum
	for k in 8:
		var side := V.facing(middle, Vector3.BACK.rotated(Vector3.UP, TAU * k / 8.0)) * _front(0, 0, R - 0.02)
		h.window(side, 0, 9.55, Vector2(0.20, 0.95), WHITE, V.ROUND | V.DARK, k % 2 == 0, 0.15, 0.06)
	h.of(V.PLASTER, PALE)
	h.turned(middle, [[R, 10.75], [R + 0.20, 10.95], [R + 0.20, 11.15], [R + 0.05, 11.2]], 20)
	h.of(V.GOLD, GILT)
	var y := 11.18
	h.turned(middle, [[R * 0.98, y], [R * 1.16, y + 0.42], [R * 1.24, y + 0.88], [R * 1.17, y + 1.32], [R * 0.93, y + 1.78], [R * 0.60, y + 2.18], [R * 0.32, y + 2.50], [R * 0.14, y + 2.82], [0.05, y + 3.1]], 24)
	_cross(h, middle + Vector3(0, y + 3.0, 0), 1.85)
	h.foot = 0.0
	# The porch with its door, and the round end behind.
	var porch := Rect2(-2.1, -3.0, 4.2, 2.9)
	h.of(V.PLASTER, PALE)
	_shell(h, porch, 0.0, 3.5)
	var door := _sides(porch)[0]
	h.gabled(porch, false, 3.5, 0.75, 0.25, 0.2, PALE, roof, V.SEAM, 0.9)
	h.of(V.PLASTER, PALE)
	h.panel(door, PackedVector2Array([Vector2(-2.1, 3.5), Vector2(2.1, 3.5), Vector2(0, 5.07)]))
	h.window(door, 0, 1.45, Vector2(0.72, 1.40), WHITE, V.ROUND | V.BROWN | V.PANES, true, 0.12, 0.05)
	for one: Array in [[0.95, 0.16], [1.28, 0.24]]:
		var top := V.arch(one[0], 0.0, 1, Vector2(0.72, 1.40), 8)
		for k in top.size():
			top[k] += Vector2(0, 1.45)
		h.of(V.PLASTER, PALE)
		h.hood(door, top, 0.18, one[1])
	h.of(V.GLOW, Color(1.0, 0.66, 0.28), 1.6)
	h.panel(door, V.circle(0.36, 12, Vector2(0, 3.95)), 0.04)
	h.of(V.CONCRETE, Color(0.42, 0.41, 0.39))
	h.crate(door, Vector3(-1.6, -1.5, 0), Vector3(1.6, 0.18, 1.2))
	h.of(V.PLASTER, PALE)
	var apse := Vector3(0, 0, nave.position.y)
	h.turned(apse, [[2.5, -2.0], [2.5, 4.3], [2.68, 4.4], [2.68, 4.6]], 16)
	h.of(V.SEAM, roof, 0.95)
	h.turned(apse, [[2.75, 4.58], [2.2, 5.3], [1.2, 5.8], [0.0, 5.95]], 16)
	# The belfry: a square foot, an open storey with bells, a tent roof.
	var foot := Vector2(3.1, -18.0)
	h.of(V.PLASTER, PALE)
	var tower := V.rect(3.4, 3.4, foot)
	var low := Rect2(foot - Vector2(1.7, 1.7), Vector2(3.4, 3.4))
	_shell(h, low, 0.0, 4.2)
	h.prism(tower, 4.15, 4.4, 0.18, true)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		h.crate(_front(foot.x + s.x * 1.3, 4.4, foot.y + s.y * 1.3), Vector3(-0.32, 0, -0.32), Vector3(0.32, 2.3, 0.32), false, true)
	h.prism(tower, 6.7, 7.1, 0.12, true)
	for k in 4:
		var side := _sides(low)[k] * _front(0, 0, -0.08)
		h.of(V.PLASTER, PALE)
		h.hood(side, V.arch(1.02, 0.0, 1, Vector2(1.02, 3.15), 8), 0.6, 0.02)
	h.of(V.IRON, Color(0.42, 0.30, 0.14))
	h.turned(Vector3(foot.x, 5.35, foot.y), [[0.52, 0.0], [0.42, 0.18], [0.30, 0.62], [0.16, 0.82], [0.0, 0.86]], 10)
	h.of(V.SEAM, roof, 0.6)
	h.lathe(Vector3(foot.x, 7.1, foot.y), PackedVector2Array([Vector2(2.75, 0), Vector2(0.35, 2.1)]), 4, false, PI * 0.25)
	h.of(V.GOLD, GILT)
	h.turned(Vector3(foot.x, 9.1, foot.y), [[0.34, 0.0], [0.44, 0.25], [0.34, 0.55], [0.10, 0.85], [0.02, 1.0]], 12)
	_cross(h, Vector3(foot.x, 10.0, foot.y), 0.9)
	_light(Vector3(0, 2.2, 3.4), Color(1.0, 0.76, 0.50), 9.0, 11.0)


static func roof_stuff_of() -> int:
	return V.SEAM


## An orthodox cross of gold, `tall` high.
func _cross(h: KitVillaHeap, foot: Vector3, tall: float) -> void:
	h.of(V.GOLD, Color(0.85, 0.62, 0.24))
	var t := tall * 0.045
	h.crate(_front(foot.x, foot.y, foot.z), Vector3(-t, 0, -t * 0.6), Vector3(t, tall, t * 0.6), false, true)
	h.crate(_front(foot.x, foot.y, foot.z), Vector3(-tall * 0.29, tall * 0.62, -t * 0.6), Vector3(tall * 0.29, tall * 0.62 + t * 2.0, t * 0.6), true, true)
	h.crate(_front(foot.x, foot.y, foot.z), Vector3(-tall * 0.13, tall * 0.80, -t * 0.6), Vector3(tall * 0.13, tall * 0.80 + t * 2.0, t * 0.6), true, true)
	h.bar(foot + Vector3(-tall * 0.17, tall * 0.40, 0), foot + Vector3(tall * 0.17, tall * 0.30, 0), t * 2.0)


# --- The police ---------------------------------------------------------------------------------

## Grey plates, two storeys, a round glass corner upstairs from which the road is watched.
## options: corner (-1 on the left as seen from the road, 1 on the right).
func _police_post(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 0.10)
	var m := -signf(options.get("corner", -1.0)) # everything is laid out for the left one
	var box := Rect2(-6, -8, 12, 7.4)
	var on := _sides(box)
	const TALL := 6.7
	h.of(V.PANELS, GREY, 0.5, Vector2(1.2, 1.1))
	_shell(h, box, 0.0, TALL)
	h.of(V.PAINT, DARK)
	for k in 4:
		h.face(on[k], -_half(box, k), -2.0, _half(box, k), 0.4, 0.03)
	h.of(V.PAINT, BLUE)
	for k in 4:
		h.crate(on[k], Vector3(-_half(box, k) - 0.05, 3.12, 0), Vector3(_half(box, k) + 0.05, 3.62, 0.06), true)
	_flat_roof(h, box, TALL, 0.15, DARK, 0.3)
	for one: Array in [[0, -0.4, 5.0, true], [0, 2.0, 5.0, true], [0, 4.4, 5.0, false], [1, 1.8, 5.0, false], [1, -1.4, 5.0, false], [0, 0.0, 1.75, false], [0, 4.6, 1.75, true], [1, 1.6, 1.75, false], [2, 2.0, 5.0, false], [2, -2.0, 5.0, false], [3, -2.0, 5.0, false], [3, 0.6, 1.75, false]]:
		var side: int = one[0]
		var wall := on[side if m > 0.0 or side % 2 == 0 else 4 - side]
		h.window(wall, one[1] * m, one[2], Vector2(0.85, 0.68), DARK, V.DARK | V.WIDE | V.BARE, one[3], 0.06)
		if one[2] < 2.0: # bars before the lower ones
			h.of(V.IRON, Color(0.35, 0.35, 0.36))
			for k in 6:
				var x: float = one[1] * m - 0.75 + k * 0.3
				h.crate(wall, Vector3(x - 0.012, 1.05, 0.07), Vector3(x + 0.012, 2.45, 0.095))
	# The door under a small roof.
	var door := on[0] * _front(2.3 * m)
	h.of(V.PAINT, Color(0.30, 0.32, 0.35))
	h.face(door, -0.55, 0.15, 0.55, 2.45, 0.04)
	h.of(V.CONCRETE, Color(0.36, 0.35, 0.34))
	h.crate(door, Vector3(-0.9, -1.6, 0), Vector3(0.9, 0.15, 1.3))
	_ledge(h, door, -0.9, 0.9, 2.62, 0.1, 1.2, BLUE)
	h.of(V.GLOW, COOL, 5.0)
	h.crate(door, Vector3(-0.3, 2.54, 0.45), Vector3(0.3, 2.60, 0.65), true)
	_glow(door * Vector3(0, 2.45, 0.6), COOL)
	# The round corner: a drum on a post, glass all round it.
	var c := Vector3(-4.6 * m, 0, -2.1)
	const R := 2.35
	h.of(V.PANELS, GREY.lightened(0.1), 0.45, Vector2(1.0, 0.6))
	h.turned(c, [[1.15, -2.0], [1.15, 2.6], [R, 3.1]], 16)
	h.of(V.PAINT, BLUE)
	h.turned(c, [[R, 3.1], [R + 0.05, 3.12], [R + 0.05, 3.72], [R, 3.75]], 24)
	h.of(V.PANELS, WHITE, 0.45, Vector2(1.0, 0.6))
	h.turned(c, [[R, 3.75], [R, 4.15]], 24)
	h.turned(c, [[R, 5.95], [R, 6.25]], 24)
	const PARTS := 20
	var arc := TAU * R / PARTS
	for k in PARTS:
		var a := TAU * (k + 0.5) / PARTS
		var side := V.facing(c, Vector3(cos(a), 0, sin(a))) * _front(0, 0, R * cos(PI / PARTS))
		var w := R * tan(PI / PARTS)
		if side.origin.z < box.end.y - 0.3 and side.origin.x * m > box.position.x + 0.3:
			continue
		h.of(V.HALL, DARK, 3.0, Vector2(w * 2.0, 1.8))
		h.face(side, -w, 4.15, w, 5.95, 0.0, Vector2(w - k * arc, -4.15))
	h.of(V.PAINT, DARK)
	h.turned(c, [[R, 6.2], [R + 0.42, 6.3], [R + 0.42, 6.55], [0.0, 6.6]], 24)
	h.of(V.SNOW)
	h.turned(c, [[R + 0.40, 6.55], [R + 0.28, 6.80], [R * 0.6, 6.9], [0.0, 6.92]], 20)
	# Aerials on the roof, a dish, and a lamp that looks down on the road.
	h.of(V.IRON, Color(0.42, 0.42, 0.43))
	for one: Array in [[-2.0, -4.0, 5.2], [1.2, -5.5, 3.6], [3.6, -3.0, 2.6]]:
		var foot := Vector3(one[0], TALL + 0.2, one[1])
		h.crate(_front(foot.x, foot.y, foot.z), Vector3(-0.03, 0, -0.03), Vector3(0.03, one[2], 0.03), false, true)
		for k in 3:
			h.bar(foot + Vector3(-0.45, one[2] - 0.3 - k * 0.35, 0), foot + Vector3(0.45, one[2] - 0.3 - k * 0.35, 0), 0.025)
	h.bar(Vector3(-2.0, TALL + 3.4, -4.0), Vector3(-0.3, TALL + 0.3, -4.0), 0.012)
	h.bar(Vector3(-2.0, TALL + 3.4, -4.0), Vector3(-3.6, TALL + 0.3, -5.2), 0.012)
	h.of(V.GLOW, Color(1.0, 0.07, 0.04), 6.0)
	h.crate(_front(-2.0, TALL + 5.4, -4.0), Vector3(-0.07, 0, -0.07), Vector3(0.07, 0.16, 0.07), true, true)
	_glow(Vector3(-2.0, TALL + 5.5, -4.0), Color(1.0, 0.06, 0.03))
	_light(door * Vector3(0, 2.5, 2.0), Color(0.86, 0.92, 1.0), 9.0, 10.0)


## A cabin by the roadside.
func _dps_cabin(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 0.06)
	var box := Rect2(-1.5, -2.6, 3.0, 2.5)
	var on := _sides(box)
	const TALL := 2.75
	h.of(V.CONCRETE, Color(0.34, 0.33, 0.32))
	h.crate(_front(0, 0, -1.35), Vector3(-1.75, -1.6, -1.5), Vector3(1.75, 0.16, 1.5), false, true)
	h.of(V.PANELS, WHITE, 0.4, Vector2(1.5, 3.0))
	for k in 4:
		h.face(on[k], -_half(box, k), 0.1, _half(box, k), TALL)
	h.of(V.PANELS, GREY.darkened(0.1), 0.5, Vector2(1.5, 0.9))
	for k in 4:
		h.crate(on[k], Vector3(-_half(box, k) - 0.02, 0.16, 0), Vector3(_half(box, k) + 0.02, 0.86, 0.03))
	h.of(V.PAINT, BLUE)
	for k in 4:
		h.crate(on[k], Vector3(-_half(box, k) - 0.02, 0.86, 0), Vector3(_half(box, k) + 0.02, 1.06, 0.035))
		h.crate(on[k], Vector3(-_half(box, k) - 0.02, 2.36, 0), Vector3(_half(box, k) + 0.02, TALL, 0.035), true)
	h.of(V.IRON, Color(0.45, 0.46, 0.47))
	for x: float in [-1.5, 1.5]:
		for z: float in [-2.6, -0.1]:
			h.crate(_front(x, 0, z), Vector3(-0.05, 0.1, -0.05), Vector3(0.05, TALL, 0.05), false, true)
	h.window(on[0], -0.32, 1.70, Vector2(0.92, 0.55), DARK, V.DARK | V.WIDE | V.BARE, true, 0.07)
	h.window(on[1], 0.1, 1.70, Vector2(0.75, 0.55), DARK, V.DARK | V.WIDE | V.BARE, true, 0.07)
	h.window(on[3], 0.45, 1.70, Vector2(0.50, 0.55), DARK, V.DARK | V.BARE, true, 0.07)
	h.of(V.PAINT, GREY)
	h.face(on[3], -1.0, 0.18, -0.2, 2.25, 0.045)
	h.of(V.PAINT, GREY.darkened(0.15))
	h.crate(on[0], Vector3(0.82, 1.2, 0), Vector3(1.38, 1.62, 0.28), true) # cooler
	_flat_roof(h, box, TALL, 0.18, DARK, 0.14, 0.22)
	# The sign stands on the roof: a white box with blue letters.
	h.of(V.PAINT, DARK)
	h.crate(_front(0, TALL + 0.36, -0.12), Vector3(-0.86, 0.06, -0.10), Vector3(0.86, 0.66, 0.10), true, true)
	h.of(V.GLOW, Color(0.10, 0.26, 0.85), 1.1)
	h.face(_front(0, TALL + 0.36, -0.12), -0.80, 0.11, 0.80, 0.61, 0.105)
	h.face(V.facing(Vector3(0, TALL + 0.36, -0.12), Vector3.FORWARD), -0.80, 0.11, 0.80, 0.61, 0.105)
	for x: float in [-0.6, 0.6]:
		h.of(V.PAINT, DARK)
		h.crate(_front(x, TALL + 0.1, -0.12), Vector3(-0.03, 0, -0.03), Vector3(0.03, 0.34, 0.03))
	h.snow(_front(0, TALL + 0.36, -0.12), Vector3(-0.86, 0.66, -0.10), Vector3(0.86, 0.75, 0.10))
	_sign(options.get("text", "ДПС"), _front(0, TALL + 0.725, -0.12 + 0.13), Color(0.95, 0.97, 1.0), 0.52)
	h.of(V.IRON, Color(0.4, 0.4, 0.41))
	h.crate(_front(1.2, TALL + 0.2, -2.2), Vector3(-0.015, 0, -0.015), Vector3(0.015, 2.1, 0.015), false, true)
	_glow(Vector3(0, TALL + 0.5, -0.1), Color(0.35, 0.55, 1.0))
	_light(Vector3(0, 2.0, 1.5), Color(1.0, 0.86, 0.66), 5.0, 7.0, 70.0)


# --- The black house at the bend ------------------------------------------------------------------

## A wall of black planks as wide as the plot, and close behind it a long low house. The wall
## steps with the ground. options: tall (of the wall, 2.3).
func _black_house(h: KitVillaHeap, options: Dictionary) -> void:
	var tall: float = options.get("tall", 2.3)
	var box := Rect2(-14, -14.4, 28, 11)
	const TOP := 2.9
	const PARTS := 12
	var had := h.own
	for k in PARTS:
		h.own = had + k * 0.37 # no two fields have the same planks
		var a := -15.0 + 30.0 * k / PARTS
		var b := a + 30.0 / PARTS
		var on := _front((a + b) * 0.5, 0, -0.12)
		var half := (b - a) * 0.5
		var y := maxf(h.ground_at(on * Vector3(-half, 0, 0)), h.ground_at(on * Vector3(half, 0, 0))) + tall + (0.25 if k in [8, 9] else 0.0)
		h.of(V.PLANKS, BLACK if not k in [8, 9] else BLACK.lightened(0.03), 0, Vector2(0, -0.145))
		var size := h._size
		h.wall_of(on, -half, half, y)
		h._size = size
		h.of(V.PLANKS, BLACK, 0, Vector2(0, -0.145))
		h.face(V.facing(on.origin + Vector3(0, 0, -0.1), Vector3.FORWARD), -half, y - tall - 1.0, half, y)
		h.of(V.PAINT, BLACK.darkened(0.2))
		h.crate(on, Vector3(-half - 0.07, y - tall - 1.0, -0.12), Vector3(-half + 0.07, y + 0.04, 0.05), false, true)
		h.crate(on, Vector3(-half, y - 0.02, -0.16), Vector3(half, y + 0.05, 0.09), true, true)
		h.snow(on, Vector3(-half, y + 0.05, -0.16), Vector3(half, y + 0.19, 0.09))
	h.own = had
	h.of(V.IRON, Color(0.40, 0.40, 0.41)) # the seam and the handle of the gate
	h.crate(_front(7.5, 0, -0.12), Vector3(-0.02, 0.1, 0), Vector3(0.02, tall, 0.012))
	h.crate(_front(7.5, 0, -0.12), Vector3(0.12, 0.95, 0), Vector3(0.18, 1.25, 0.06), true)
	# The house
	var on := _sides(box)
	h.of(V.BOARDS, BLACK, 0, Vector2(0, -0.19))
	for k in 4:
		h.wall_of(on[k], -_half(box, k), _half(box, k), TOP)
		h._size = Vector2(0, -0.19)
	var roof := Color(0.40, 0.41, 0.43)
	var pitch := 0.62
	h.gabled(box, true, TOP, pitch, 0.75, 0.7, BLACK, roof, V.SEAM, 0.44)
	h.of(V.BOARDS, BLACK, 0, Vector2(0, -0.19))
	for k: int in [1, 3]:
		h.panel(on[k], PackedVector2Array([Vector2(-5.5, TOP), Vector2(5.5, TOP), Vector2(0, TOP + 5.5 * pitch)]))
		h.window(on[k], 0, TOP + 1.2, Vector2(0.75, 0.55), BLACK, V.DARK | V.WIDE | V.BARE, k == 3, 0.08)
	for i in 4:
		var x := -9.6 + i * 6.4
		h.dormer(_front(x, TOP + 0.62, box.end.y - 0.7), 2.1, 1.35, 2.4, BLACK, V.PLANKS, BLACK, V.DARK | V.WIDE | V.BARE, i in [1, 2], BLACK, roof, V.SEAM, 0.55)
	for i in 8:
		var x := -12.2 + i * 3.5
		h.window(on[0], x, 1.75, Vector2(0.85, 0.80), BLACK, V.DARK | V.WIDE | V.BARE, i in [2, 3, 6], 0.07)
	for x: float in [-6.4, 7.2]:
		h.chimney(Vector3(x, TOP + 2.2, box.get_center().y - 0.6), 0.85, 1.1, 2.0, Color(0.26, 0.25, 0.25), V.BRICK)
	h.of(V.GLOW, WARM, 5.0)
	h.crate(_front(3.2, 0, -0.12), Vector3(-0.05, 1.75, 0.02), Vector3(0.05, 2.0, 0.12), true)
	_glow(Vector3(3.2, 1.85, 0.1))
	_light(Vector3(3.2, 1.9, 0.9), WARM, 2.4, 5.5, 60.0)


# --- Restaurants and shops ----------------------------------------------------------------------------

## Long, dark and low, a glass porch, lamps round every window.
func _long_restaurant(h: KitVillaHeap, options: Dictionary) -> void:
	var wood := Color(0.27, 0.19, 0.13)
	var box := Rect2(-20, -15, 40, 12)
	const TOP := 3.5
	var on := _sides(box)
	for k in 4:
		h.of(V.BOARDS, wood, 0, Vector2(0, -0.2))
		h.wall_of(on[k], -_half(box, k), _half(box, k), TOP)
	h.of(V.STONE, STONE.darkened(0.25))
	for k in 4:
		h.crate(on[k], Vector3(-_half(box, k) - 0.06, -2.0, 0), Vector3(_half(box, k) + 0.06, 0.55, 0.10))
	var roof := Color(0.20, 0.19, 0.19)
	h.hipped(box.grow(0.95), TOP, 0.30, 0.95, wood.darkened(0.3), roof, V.SEAM, 0.72)
	const PORCH := -5.0
	var x := -18.2
	while x < 19.0:
		if absf(x - PORCH) > 3.6:
			h.window(on[0], x, 1.75, Vector2(0.92, 0.82), wood.darkened(0.3), V.PANES | V.BROWN | V.STRUNG, true, 0.17)
		x += 2.8
	for k: int in [1, 3]:
		for i in 3:
			h.window(on[k], (i - 1) * 3.4, 1.75, Vector2(0.92, 0.82), wood.darkened(0.3), V.PANES | V.BROWN | V.STRUNG, true, 0.17)
	# Posts under the eaves.
	h.of(V.PAINT, wood.darkened(0.2))
	for k in 9:
		var at := -19.6 + k * 4.9
		if absf(at - PORCH) > 3.0:
			h.crate(on[0], Vector3(at - 0.09, -0.5, 0.0), Vector3(at + 0.09, TOP - 0.1, 0.16))
	for k: int in [0, 1, 3]:
		h.of(V.GARLAND, wood.darkened(0.4), 0.42)
		h.face(on[k], -_half(box, k) - 0.9, TOP - 0.75, _half(box, k) + 0.9, TOP - 0.14, 0.90, Vector2(0, -TOP + 0.16))
	# The porch: glass on three sides under a gable of its own.
	var porch := Rect2(PORCH - 2.6, -3.0, 5.2, 2.9)
	h.of(V.STONE, STONE.darkened(0.25))
	h.crate(_front(PORCH, 0, 0), Vector3(-2.7, -2.0, -3.0), Vector3(2.7, 0.16, 0.0))
	for k: int in [0, 1, 3]:
		var side := _sides(porch)[k]
		_band(h, side, -_half(porch, k), _half(porch, k), 0.16, 3.0, 1.0, 1.3, wood.darkened(0.3), 0.0, true)
	h.of(V.PAINT, wood.darkened(0.3))
	for s: float in [-2.6, 0.0 - 0.75, 0.75, 2.6]:
		h.crate(_front(PORCH, 0, -0.1), Vector3(s - 0.09, 0.1, -0.06), Vector3(s + 0.09, 3.05, 0.09))
	h.gabled(porch, false, 3.05, 0.62, 0.4, 0.45, wood.darkened(0.3), roof, V.SEAM, 0.85)
	h.of(V.BOARDS, wood, 0, Vector2(0, -0.2))
	h.panel(_sides(porch)[0], PackedVector2Array([Vector2(-2.6, 3.0), Vector2(2.6, 3.0), Vector2(0, 4.65)]), 0.02)
	h.of(V.GARLAND, wood.darkened(0.4), 0.30)
	h.face(_sides(porch)[0], -2.9, 2.55, 2.9, 3.0, 0.42, Vector2(0, -2.98))
	var text: String = options.get("text", "РЕСТОРАН")
	h.of(V.PAINT, Color(0.10, 0.07, 0.05))
	h.crate(_front(PORCH, 3.12, 0.40), Vector3(-1.75, 0, 0), Vector3(1.75, 0.62, 0.10), true)
	h.snow(_front(PORCH, 3.12, 0.40), Vector3(-1.75, 0.62, 0), Vector3(1.75, 0.70, 0.10))
	_sign(text, _front(PORCH, 3.43, 0.53), Color(1.0, 0.55, 0.20), 0.42)
	h.chimney(Vector3(9.0, TOP + 1.2, -10.0), 1.1, 1.1, 1.6, RED_BRICK.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		_glow(Vector3(PORCH + s * 1.5, 2.2, 0.3))
	_light(Vector3(PORCH, 2.4, 1.8), WARM, 15.0, 13.0, 100.0)


## White below, a black storey under the roof, warm light and garlands.
func _white_cafe(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 0.22)
	var box := Rect2(-6, -10, 12, 9.6)
	const TOP := 3.7
	var on := _sides(box)
	h.of(V.PLASTER, Color(0.78, 0.77, 0.74))
	_shell(h, box, 0.0, TOP)
	h.of(V.PAINT, DARK)
	for k in 4:
		h.face(on[k], -_half(box, k), -2.0, _half(box, k), 0.35, 0.03)
	# The black storey leans in a little.
	var low := box.grow(0.12)
	var high := box.grow(-0.75)
	var a := [Vector3(low.position.x, TOP + 0.2, low.end.y), Vector3(low.end.x, TOP + 0.2, low.end.y), Vector3(low.end.x, TOP + 0.2, low.position.y), Vector3(low.position.x, TOP + 0.2, low.position.y)]
	var c := [Vector3(high.position.x, TOP + 3.0, high.end.y), Vector3(high.end.x, TOP + 3.0, high.end.y), Vector3(high.end.x, TOP + 3.0, high.position.y), Vector3(high.position.x, TOP + 3.0, high.position.y)]
	for k in 4:
		h.of(V.SEAM, Color(0.17, 0.17, 0.18), 0.12)
		h.slope(a[k], a[(k + 1) % 4], c[(k + 1) % 4], c[k])
		_ledge(h, on[k], -_half(box, k) - 0.25, _half(box, k) + 0.25, TOP, 0.2, 0.28, DARK)
	_flat_roof(h, high, TOP + 2.95, 0.18, DARK, 0.18, 0.26)
	for k: int in [0, 1, 3]:
		var many := 4 if k == 0 else 3
		for i in many:
			var x := (i - (many - 1) * 0.5) * 2.7
			h.dormer(on[k] * _front(x, TOP + 0.45, -0.20), 1.5, 1.75, 1.1, Color(0.17, 0.17, 0.18), V.SEAM, DARK, V.DARK | V.WIDE | V.BARE, (i + k) % 3 != 1, DARK, Color(0.17, 0.17, 0.18), V.SEAM, 0.75)
	for x: float in [-4.2, -1.6, 4.2]:
		h.window(on[0], x, 1.75, Vector2(1.02, 1.25), DARK, V.DARK | V.WIDE | V.STRUNG, true, 0.15)
	h.window(on[0], 1.35, 1.35, Vector2(0.62, 1.22), DARK, V.DARK | V.STRUNG, true, 0.15)
	for k: int in [1, 3]:
		for x: float in [-2.8, 0.0, 2.8]:
			h.window(on[k], x, 1.85, Vector2(0.95, 1.05), DARK, V.DARK | V.WIDE | V.STRUNG, true, 0.15)
	for k: int in [0, 1, 3]:
		h.of(V.GARLAND, Color(0.70, 0.69, 0.66), 0.32)
		h.face(on[k], -_half(box, k), TOP - 0.42, _half(box, k), TOP, 0.05, Vector2(0, -TOP + 0.03))
	h.of(V.CONCRETE, Color(0.38, 0.37, 0.36))
	h.crate(on[0], Vector3(0.2, -1.6, 0), Vector3(2.5, 0.12, 1.4))
	_sign(options.get("text", "КАФЕ"), _front(-1.6, TOP + 0.62, 0.05), Color(1.0, 0.64, 0.30), 0.62)
	for x: float in [0.35, 2.35]:
		_wall_lantern(h, on[0], x, 1.75, 0.34)
	_light(Vector3(1.0, 2.5, 2.2), WARM, 13.0, 12.0, 90.0)


## Four shops under one flat roof, each with its own board.
func _shop_row(h: KitVillaHeap, options: Dictionary) -> void:
	const TOP := 4.1
	var box := Rect2(-15, -10, 30, 9.6)
	var on := _sides(box)
	h.of(V.PANELS, Color(0.56, 0.53, 0.47), 0.6, Vector2(1.2, 4.0))
	_shell(h, box, 0.0, TOP)
	_flat_roof(h, box, TOP, 0.10, DARK, 0.45)
	var front := on[0]
	# name, colour of the letters, of the board, of the wall; what stands in the window
	var shops: Array = options.get("shops", [["ПЕКАРНЯ", Color(1.0, 0.52, 0.14), Color(0.17, 0.10, 0.07), Color(0.42, 0.28, 0.17), 1],
			["ПРОДУКТЫ", Color(0.95, 0.95, 0.92), Color(0.10, 0.32, 0.18), Color(0.62, 0.60, 0.54), 0],
			["ЦВЕТЫ", Color(1.0, 0.24, 0.42), Color(0.13, 0.12, 0.14), Color(0.34, 0.36, 0.35), 3],
			["АПТЕКА", Color(0.08, 0.85, 0.30), Color(0.12, 0.16, 0.14), Color(0.70, 0.70, 0.67), 2]])
	var wide := 30.0 / shops.size()
	for i in shops.size():
		var shop: Array = shops[i]
		var x := -15.0 + (i + 0.5) * wide
		h.of(V.BOARDS if i == 0 else (V.BRICK if i == 1 else V.PANELS), shop[3], 0.0, Vector2(0, -0.2) if i == 0 else (Vector2.ZERO if i == 1 else Vector2(1.25, 0.62)))
		h.face(front, x - wide * 0.5 + 0.12, -1.0, x + wide * 0.5 - 0.12, TOP - 0.05, 0.05, Vector2(-x, 0))
		var door := x + wide * 0.5 - 1.35 if i % 2 == 0 else x - wide * 0.5 + 1.35
		var glass := x - 0.85 if i % 2 == 0 else x + 0.85
		var had := h.own
		for one: Array in [[glass, wide * 0.5 - 1.45, 1.68, 1.10], [door, 0.58, 1.32, 1.22]]:
			h.own = had + i * 0.17
			h.of(V.SHOP, DARK, shop[4], Vector2(one[1], one[3]))
			h.face(front, one[0] - one[1], one[2] - one[3], one[0] + one[1], one[2] + one[3], 0.09, Vector2(-one[0], -one[2]))
		h.own = had
		_ledge(h, front, glass - wide * 0.5 + 1.35, glass + wide * 0.5 - 1.35, 0.46, 0.09, 0.26, DARK)
		h.of(V.PAINT, shop[2])
		h.crate(front, Vector3(x - wide * 0.5 + 0.35, 3.08, 0), Vector3(x + wide * 0.5 - 0.35, 3.92, 0.24), true)
		h.snow(front, Vector3(x - wide * 0.5 + 0.36, 3.92, 0.02), Vector3(x + wide * 0.5 - 0.36, 4.02, 0.23))
		var text: String = shop[0]
		_sign(text, _front(x, 3.5, box.end.y + 0.28), shop[1], minf(0.72, (wide - 1.6) / (text.length() * 0.80)))
		h.of(V.CONCRETE, Color(0.36, 0.35, 0.34))
		h.crate(front, Vector3(door - 1.0, -1.6, 0), Vector3(door + 1.0, 0.1, 1.3))
		if i == 3: # the green cross of a chemist's
			h.of(V.GLOW, Color(0.10, 0.90, 0.35), 4.0)
			var at := _front(x - wide * 0.5 + 0.15, 2.45, box.end.y + 0.75) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
			h.crate(at, Vector3(-0.42, -0.13, -0.06), Vector3(0.42, 0.13, 0.06), true, true)
			h.crate(at, Vector3(-0.13, -0.42, -0.06), Vector3(0.13, 0.42, 0.06), true, true)
			_glow(at.origin, Color(0.10, 0.90, 0.35))
		h.of(V.PAINT, Color(0.55, 0.55, 0.54)) # coolers over the boards of some
		if i % 2:
			h.crate(_front(x + 1.5, TOP + 0.45, -4.0), Vector3(-0.8, 0, -0.5), Vector3(0.8, 0.9, 0.5), false, true)
	h.of(V.GARLAND, DARK, 0.0)
	h.face(front, -15, TOP - 0.02, 15, TOP + 0.14, 0.13, Vector2(0, -TOP - 0.06))
	_light(Vector3(-3.0, 2.7, 2.6), Color(1.0, 0.82, 0.58), 17.0, 17.0, 100.0)


# --- The railway ---------------------------------------------------------------------------------------

## A station of a suburban line, with a clock in its gable. options: text, clock (hours).
func _station_small(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 0.30)
	const PALE := Color(0.74, 0.68, 0.54)
	const TOP := 4.6
	var roof := Color(0.20, 0.27, 0.24)
	var box := Rect2(-12, -9.2, 24, 8.6)
	var on := _sides(box)
	h.of(V.PLASTER, PALE, V.FOOT | V.CORNERS)
	_shell(h, box, 0.0, TOP, 4.0, 0.6)
	h.of(V.PAINT, WHITE)
	for k in 4:
		h.crate(on[k], Vector3(-_half(box, k) - 0.12, TOP - 0.42, 0), Vector3(_half(box, k) + 0.12, TOP - 0.18, 0.12), true)
	h.hipped(box.grow(0.6), TOP, 0.50, 0.6, WHITE, roof, V.SEAM, 0.66)
	for x: float in [-10.2, -7.6, -5.0, 5.0, 7.6, 10.2]:
		h.window(on[0], x, 2.35, Vector2(0.62, 1.22), WHITE, V.ROUND | V.PANES, x in [-5.0, -7.6, 7.6], 0.18)
	for k: int in [1, 3]:
		for x: float in [-2.2, 2.2]:
			h.window(on[k], x, 2.35, Vector2(0.62, 1.22), WHITE, V.ROUND | V.PANES, x > 0.0, 0.18)
	# The middle stands out, higher, with a gable.
	var hall := Rect2(-3.6, -7.0, 7.2, 7.0)
	const HIGH := 6.0
	h.of(V.PLASTER, PALE, V.FOOT | V.CORNERS)
	_shell(h, hall, 0.0, HIGH, 5.4, 0.6)
	h.gabled(hall, false, HIGH, 0.62, 0.45, 0.4, WHITE, roof, V.SEAM, 0.66)
	var front := _sides(hall)[0]
	h.of(V.PLASTER, PALE)
	h.panel(front, PackedVector2Array([Vector2(-3.6, HIGH), Vector2(3.6, HIGH), Vector2(0, HIGH + 2.23)]))
	_ledge(h, front, -3.7, 3.7, HIGH - 0.14, 0.18, 0.2, WHITE)
	for x: float in [-2.2, 2.2]:
		h.window(front, x, 2.45, Vector2(0.62, 1.4), WHITE, V.ROUND | V.PANES, true, 0.18)
	h.window(front, 0, 1.75, Vector2(0.95, 1.65), WHITE, V.ROUND | V.PANES | V.BROWN, true, 0.18)
	h.of(V.CONCRETE, Color(0.40, 0.39, 0.38))
	h.crate(front, Vector3(-2.0, -1.6, 0), Vector3(2.0, 0.14, 1.6))
	h.of(V.PAINT, BLUE.darkened(0.2))
	h.crate(front, Vector3(-2.35, 4.35, 0), Vector3(2.35, 5.25, 0.12), true)
	_sign(options.get("text", "УСОВО"), _front(0, 4.8, 0.16), Color(0.95, 0.97, 1.0), 0.75)
	# The clock: a lit face, twelve strokes, two hands.
	var c := Vector2(0, HIGH + 0.82)
	h.of(V.PAINT, DARK)
	h.panel(front, V.circle(0.66, 20, c), 0.05)
	h.of(V.GLOW, Color(1.0, 0.92, 0.74), 1.5)
	h.panel(front, V.circle(0.57, 20, c), 0.07)
	h.of(V.PAINT, Color(0.10, 0.10, 0.10))
	for k in 12:
		var way := Vector2.from_angle(TAU * k / 12.0)
		h.bar(front * Vector3(c.x + way.x * 0.44, c.y + way.y * 0.44, 0.08), front * Vector3(c.x + way.x * 0.53, c.y + way.y * 0.53, 0.08), 0.03)
	var hour: float = options.get("clock", 22.8)
	for hand: Array in [[hour / 12.0, 0.30, 0.055], [hour, 0.47, 0.035]]:
		var way := Vector2.from_angle(PI * 0.5 - TAU * float(hand[0]))
		h.bar(front * Vector3(c.x, c.y, 0.09), front * Vector3(c.x + way.x * hand[1], c.y + way.y * hand[1], 0.09), hand[2])
	_glow(front * Vector3(c.x, c.y, 0.3), Color(1.0, 0.86, 0.62))
	h.chimney(Vector3(-7.5, TOP + 0.8, -5.5), 0.8, 0.8, 2.0, RED_BRICK)
	_light(Vector3(0, 3.0, 2.6), Color(1.0, 0.82, 0.56), 13.0, 13.0)


## Steel portals over the railway that runs along x: `count` of them (3), `gap` metres apart (50).
func _portal_row(h: KitVillaHeap, options: Dictionary) -> void:
	var count: int = options.get("count", 3)
	var gap: float = options.get("gap", 50.0)
	var steel := Color(0.50, 0.51, 0.50)
	h.flood(0.0, 0.10)
	const TALL := 9.0
	const BACK := -11.2
	var feet := PackedFloat32Array()
	for k in count:
		var x := (k - (count - 1) * 0.5) * gap
		var base := maxf(h.ground_at(Vector3(x, 0, -0.4)), h.ground_at(Vector3(x, 0, BACK)))
		feet.append(base)
		for z: float in [-0.4, BACK]:
			h.of(V.CONCRETE, Color(0.40, 0.39, 0.37))
			h.crate(_front(x, base, z), Vector3(-0.4, h.ground_at(Vector3(x, 0, z)) - base - 2.0, -0.4), Vector3(0.4, 0.35, 0.4), false, true)
			h.snow(_front(x, base, z), Vector3(-0.4, 0.35, -0.4), Vector3(0.4, 0.45, 0.4))
			h.of(V.IRON, steel)
			for s: float in [-0.22, 0.22]:
				h.crate(_front(x, base, z + s), Vector3(-0.09, 0.3, -0.03), Vector3(0.09, TALL, 0.03), false, true)
			for i in 11:
				var side := 1.0 if i % 2 else -1.0
				h.bar(Vector3(x, base + 0.5 + i * 0.76, z + side * 0.22), Vector3(x, base + 1.26 + i * 0.76, z - side * 0.22), 0.05)
		for y: float in [TALL - 0.75, TALL]:
			for s: float in [-0.16, 0.16]:
				h.bar(Vector3(x + s, base + y, 0.1), Vector3(x + s, base + y, BACK - 0.5), 0.07)
		for i in 14:
			var z0 := -0.2 - i * 0.80
			var up := i % 2 == 0
			for s: float in [-0.16, 0.16]:
				h.bar(Vector3(x + s, base + TALL - (0.75 if up else 0.0), z0), Vector3(x + s, base + TALL - (0.0 if up else 0.75), z0 - 0.80), 0.045)
		h.snow(_front(x, base + TALL, 0), Vector3(-0.2, 0.03, BACK - 0.4), Vector3(0.2, 0.11, 0.0))
		# What carries the wires: a hanging arm and brown insulators over each track.
		for z: float in [-3.4, -8.2]:
			h.of(V.IRON, steel)
			h.bar(Vector3(x, base + TALL - 0.75, z), Vector3(x, base + 7.15, z), 0.05)
			h.bar(Vector3(x, base + 7.9, z - 1.1), Vector3(x, base + 5.85, z), 0.04)
			h.of(V.PAINT, Color(0.30, 0.13, 0.08))
			for i in 4:
				h.turned(Vector3(x, base + 7.16 - i * 0.13, z), [[0.03, 0.0], [0.09, 0.03], [0.03, 0.10]], 6)
	h.of(V.IRON, Color(0.12, 0.12, 0.12))
	for k in count - 1:
		var a := (k - (count - 1) * 0.5) * gap
		var b := a + gap
		for z: float in [-3.4, -8.2]:
			h.hang(Vector3(a, feet[k] + 6.6, z), Vector3(b, feet[k + 1] + 6.6, z), 0.75, 0.014, 8)
			h.hang(Vector3(a, feet[k] + 5.75, z), Vector3(b, feet[k + 1] + 5.75, z), 0.04, 0.014, 2)
			for i in 7:
				var t := (i + 1) / 8.0
				var high := lerpf(feet[k], feet[k + 1], t)
				h.bar(Vector3(lerpf(a, b, t), high + 5.72, z), Vector3(lerpf(a, b, t), high + 6.6 - 3.0 * t * (1.0 - t), z), 0.014)
		h.hang(Vector3(a, feet[k] + TALL + 0.5, -0.4), Vector3(b, feet[k + 1] + TALL + 0.5, -0.4), 0.9, 0.014, 8)


# --- Small ones ------------------------------------------------------------------------------------------

## White walls, a green pointed roof, glass on three sides and a stove going.
func _guard_cabin(h: KitVillaHeap, _options: Dictionary) -> void:
	h.flood(0.0, 0.08)
	var box := Rect2(-1.5, -3.3, 3.0, 3.0)
	var on := _sides(box)
	const TOP := 2.65
	h.of(V.CONCRETE, Color(0.34, 0.33, 0.32))
	h.crate(_front(0, 0, -1.8), Vector3(-1.65, -1.6, -1.65), Vector3(1.65, 0.14, 1.65), false, true)
	h.of(V.BOARDS, WHITE, 0, Vector2(0, -0.17))
	for k in 4:
		h.face(on[k], -1.5, 0.1, 1.5, TOP)
	h.of(V.PAINT, WHITE.darkened(0.1))
	for x: float in [-1.5, 1.5]:
		for z: float in [-3.3, -0.3]:
			h.crate(_front(x, 0, z), Vector3(-0.06, 0.1, -0.06), Vector3(0.06, TOP, 0.06), false, true)
	h.hipped(box.grow(0.3), TOP, 0.62, 0.3, GREEN.darkened(0.2), GREEN, V.TILES, 0.45)
	h.window(on[0], -0.45, 1.55, Vector2(0.68, 0.52), WHITE, 0, true, 0.10)
	h.window(on[1], 0.0, 1.55, Vector2(0.80, 0.52), WHITE, 0, true, 0.10)
	h.window(on[3], 0.0, 1.55, Vector2(0.60, 0.52), WHITE, 0, true, 0.10)
	h.of(V.PAINT, Color(0.30, 0.33, 0.31))
	h.face(on[0], 0.55, 0.14, 1.30, 2.15, 0.04)
	h.of(V.IRON, Color(0.35, 0.35, 0.36))
	h.crate(_front(0.8, TOP + 0.3, -2.5), Vector3(-0.07, 0, -0.07), Vector3(0.07, 1.0, 0.07), false, true)
	h.of(V.GLOW, WARM, 5.0)
	h.crate(on[0], Vector3(0.84, 2.30, 0.02), Vector3(1.02, 2.42, 0.14), true)
	_glow(on[0] * Vector3(0.93, 2.35, 0.2))
	_light(on[0] * Vector3(0.5, 2.1, 1.3), WARM, 4.5, 7.0, 70.0)


# --- Test street -------------------------------------------------------------------------------------------

func _along(kind: String, side: float, away: float, z: float, options := {}) -> void:
	put(kind, Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * away, 0, z)), options)


func shots() -> Array:
	_along("castle_gate", 1, 9, -76)
	_along("black_house", -1, 6, -84)
	_along("dps_cabin", 1, 6.5, -96)
	_along("police_post", 1, 12, -110, {"corner": 1})
	_along("white_cafe", -1, 12, -118)
	_along("shop_row", -1, 11, -146)
	_along("long_restaurant", 1, 9, -146)
	_along("station_small", -1, 24, -186)
	_along("portal_row", -1, 36, -170)
	_along("white_church", 1, 30, -186)
	_along("pale_office", 1, 14, -218)
	_along("portal_row", 1, 13, -273, {"count": 2})
	_along("mall_red", -1, 18, -272)
	_along("guard_cabin", 1, 6.5, -312)
	put("fairy_gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -342)))
	return [
		["fairy_gate", Vector3(1.8, 1.15, -316), Vector3(0, 5.0, -342)],
		["fairy_gate_90m", Vector3(1.8, 1.15, -252), Vector3(0, 5.0, -342)],
		["castle_gate", Vector3(-1.8, 1.15, -61), Vector3(9, 4.0, -76)],
		["mall", Vector3(1.8, 1.15, -204), Vector3(-18, 7.0, -272)],
		["mall_name", Vector3(1.8, 1.15, -318), Vector3(-18, 9.0, -284)],
		["office", Vector3(-1.8, 1.15, -196), Vector3(14, 5.0, -218)],
		["church", Vector3(-1.8, 1.15, -164), Vector3(30, 7.0, -190)],
		["police", Vector3(-1.8, 1.15, -92), Vector3(12, 3.6, -110)],
		["cabin", Vector3(-1.8, 1.15, -88), Vector3(6.5, 1.8, -96)],
		["black_house", Vector3(1.8, 1.15, -66), Vector3(-7, 2.8, -84)],
		["restaurant", Vector3(-1.8, 1.15, -128), Vector3(12, 2.6, -146)],
		["cafe", Vector3(1.8, 1.15, -106), Vector3(-12, 3.0, -118)],
		["shops", Vector3(1.8, 1.15, -132), Vector3(-11, 2.4, -146)],
		["station", Vector3(1.8, 1.15, -164), Vector3(-22, 4.0, -186)],
		["portals", Vector3(-1.8, 1.15, -238), Vector3(16, 5.0, -262)],
		["guard", Vector3(-1.8, 1.15, -303), Vector3(6.5, 1.8, -312)],
	]
