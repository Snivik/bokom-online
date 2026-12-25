class_name KitHaunts
extends KitVillaMarks
## Three places of Рублёвка that somebody grew up with, and what stands beside them: the
## restaurant Marani, Полюс Арена (which was once called Каток.ру) and Рублёвский Привоз.
## Made like the other landmarks: `place` is the middle of the front on the ground, +z looks
## to the road, and the building lies behind it.

const G = preload("res://town/kit/haunts_ground.gd")
const SILVER := Color(0.66, 0.68, 0.70)
const YELLOW := Color(0.93, 0.66, 0.08)
const RUST := Color(0.62, 0.31, 0.18)
const ORANGE := Color(0.72, 0.40, 0.17)
const TAUPE := Color(0.44, 0.42, 0.41)
const PALE := Color(0.70, 0.69, 0.64)
const CHROME := Color(0.60, 0.62, 0.65)
const ICE := Color(0.72, 0.88, 1.0)

## Width along x, depth along z and height; whether it throws a shadow.
const PLACES := {
	"marani": [Vector3(24.8, 25.4, 12.2), true], "marani_sign": [Vector3(6.4, 0.5, 2.4), true],
	"polyus_arena": [Vector3(82.6, 57.2, 17.8), false], "rink_mast": [Vector3(1.5, 0.5, 10.4), true],
	"rink_board": [Vector3(6.0, 0.4, 3.2), true], "privoz": [Vector3(73.0, 47.0, 11.9), false],
	"privoz_sign": [Vector3(5.2, 0.9, 3.4), true], "thuja": [Vector3(0.7, 0.7, 1.7), false],
}

var _green: ShaderMaterial
var _twigs: ShaderMaterial
var _dining: ShaderMaterial
var _cold: ShaderMaterial # the same as `_material`, but the floodlights are white
var _rooms: KitMarkHeap # the panes one can look through into a restaurant
var _bushes: Array[Array] = [[], [], []]


func _init(on: Town) -> void:
	super(on, on.shader("kit_villa", {"noise": on.noise}))
	_green = on.shader("kit_haunts_growth", {"noise": on.noise})
	_dining = on.shader("kit_haunts_room", {"noise": on.noise})
	_cold = _material.duplicate()
	_cold.shader = Shader.new()
	_cold.shader.code = _material.shader.code.replace("WARM = vec3(1.0, 0.70, 0.40)", "WARM = vec3(0.80, 0.90, 1.0)") \
			.replace("0.62 + 0.38 * cos(6.2832 * (uv.x / 3.4 + own.y))", "0.80").replace("vec3(1.0, 0.70, 0.46) * 0.105", "vec3(0.95, 0.85, 0.75) * 0.105")
	_twigs = on.shader("kit_fence_twigs", {"noise": on.noise})


static func ground(kind: String, _options := {}) -> Vector3:
	return PLACES[kind][0] if PLACES.has(kind) else Vector3.ZERO


func put(kind: String, place: Transform3D, options := {}) -> void:
	if not PLACES.has(kind):
		push_error("no place called " + kind)
		return
	if kind == "thuja":
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i((place.origin * 10.0).round().x, (place.origin * 10.0).round().z))
		var size: float = options.get("size", 1.0) * rng.randf_range(0.86, 1.12)
		_bushes[rng.randi() % 3].append(Transform3D(Basis.from_scale(Vector3(size, size * rng.randf_range(0.92, 1.1), size)).rotated(Vector3.UP, rng.randf() * TAU), place.origin - Vector3(0, 0.12, 0)))
		return
	var out := Vector3(place.basis.z.x, 0, place.basis.z.z).normalized()
	_place = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), place.origin)
	_origin = place.origin
	var origin := _origin
	var heap := KitVillaHeap.new()
	heap.at = Transform3D(_place.basis, Vector3.ZERO)
	heap.ground = func(p: Vector3) -> float: return _under(p + origin) - origin.y
	heap.own = fposmod(place.origin.x * 0.37 + place.origin.z * 0.61, 10.0)
	_rooms = KitMarkHeap.new()
	call("_" + kind, heap, options)
	if not _rooms.is_empty():
		MeshKit.add(town.home(_origin), _rooms.mesh(), _dining, _place, 1, false)
	var node := MeshKit.add(town.home(_origin), heap.mesh(), _cold if kind == "polyus_arena" else _material, Transform3D(Basis.IDENTITY, _origin), 1, PLACES[kind][1])
	if PLACES[kind][1]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var size: Vector3 = PLACES[kind][0]
	var parts := G.outlines(kind, _place)
	if not parts:
		parts = [["prop", Taken.patch(_place, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y)), 0.0, size.z]]
	var whole := town.taken.whole()
	for part: Array in parts:
		town.taken.note(part[0], kind, part[1], part[2], part[3], whole)


func finish() -> void:
	super()
	for look in 3:
		if _bushes[look]:
			town.scatter(KitHauntsGrowth.bush(look), _green, _bushes[look], false, 130.0)
			_bushes[look] = []


# --- Helpers --------------------------------------------------------------------------

## A flat piece of skin, corners clockwise as seen from outside, its seams turned by `turn`.
static func _skin(h: KitVillaHeap, corners: Array, turn := 0.0) -> void:
	var points := PackedVector3Array()
	for k in range(1, corners.size() - 1):
		points.append_array([corners[0], corners[k], corners[k + 1]])
	var out := Vector3.ZERO
	for k in range(0, points.size(), 3):
		out += (points[k + 2] - points[k]).cross(points[k + 1] - points[k])
	out = out.normalized()
	var along := Vector3.UP.cross(out)
	along = along.normalized() if along.length() > 0.05 else Vector3.RIGHT
	var up := out.cross(along)
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for p in points:
		normals.append(out)
		uvs.append(Vector2(along.dot(p), up.dot(p)).rotated(turn))
	h._push(points, normals, uvs)


## Bars on a sloping or an upright band of glass, from x0 to x1.
static func _rows(x0: float, x1: float, gap: float) -> PackedFloat32Array:
	var many := maxi(1, roundi((x1 - x0) / gap))
	var out := PackedFloat32Array()
	for k in many + 1:
		out.append(lerpf(x0, x1, float(k) / many))
	return out


## Letters with a face of their own, lit from inside.
func _letters(text: String, at: Transform3D, colour: Color, size: float, strength := 1.7, serif := false) -> Label3D:
	var label := _sign(text, at, colour, size, strength)
	label.double_sided = false
	if serif:
		var face := SystemFont.new()
		face.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif"])
		face.font_weight = 700
		label.font = face
	return label


## Letters painted on a board.
func _painted(text: String, at: Transform3D, colour: Color, size: float) -> Label3D:
	var label := town.sign_text(text, _place * at, colour, size, false)
	label.double_sided = false
	label.font_size = 128
	label.pixel_size = size / 128.0
	label.visibility_range_end = maxf(90.0, size * 110.0)
	(label.font as SystemFont).font_weight = 800
	return label


func _add_green(heap: KitMarkHeap) -> void:
	var node := MeshKit.add(town.home(_origin), heap.mesh(), _green, _place, 1, false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Panes from x0 to x1 of a frame with the dining room behind them; the floor is at y `floor_at`.
func _panes(on: Transform3D, x0: float, x1: float, y0: float, y1: float, floor_at: float, many: int, frame: Color, z := 0.05, along := 0.0) -> void:
	_rooms.use(frame)
	_rooms.lamp = x0 + along
	_rooms.lit = (x1 - x0) / many
	var a := Vector2(x0 + along, y0 - floor_at)
	var c := Vector2(x1 + along, y1 - floor_at)
	_rooms.quad(on * Vector3(x0, y0, z), on * Vector3(x0, y1, z), on * Vector3(x1, y1, z), on * Vector3(x1, y0, z),
			PackedVector2Array([a, Vector2(a.x, c.y), c, a, c, Vector2(c.x, a.y)]))


# --- Marani ---------------------------------------------------------------------------

func _marani(h: KitVillaHeap, _options: Dictionary) -> void:
	const FLOOR := 2.2
	const TOP := 4.95
	const WALL: float = G.MARANI_ROOM[2].y # z of the veranda's front
	const WOOD := Color(0.72, 0.71, 0.66)
	const DOOR := G.MARANI_DOOR
	var rng := RandomNumberGenerator.new()
	rng.seed = 69
	var ivy := KitMarkHeap.new()
	var stems := KitMarkHeap.new()
	h.flood(0.0, 0.10)
	var room := Rect2(G.MARANI_ROOM[0], G.MARANI_ROOM[2] - G.MARANI_ROOM[0])
	h.of(V.PLASTER, Color(0.34, 0.26, 0.20))
	_shell(h, room, 0.0, FLOOR)
	var on := _sides(room)
	# The veranda: groups of three panes in pale frames all round, warm inside.
	h.flood(FLOOR, 1.1)
	for side: int in [0, 1, 3]:
		var half := _half(room, side)
		var groups := roundi(half * 2.0 / 3.05)
		var wide := half * 2.0 / groups
		h.of(V.PAINT, WOOD)
		h.face(on[side], -half, FLOOR, half, TOP, 0.0)
		for k in groups:
			var x := -half + (k + 0.5) * wide
			if side == 0 and absf(x - DOOR) < 1.6:
				continue
			_panes(on[side], x - wide * 0.5 + 0.16, x + wide * 0.5 - 0.16, FLOOR + 0.34, TOP - 0.34, FLOOR, 3, WOOD, 0.05, side * 40.0)
			_ledge(h, on[side], x - wide * 0.5 + 0.1, x + wide * 0.5 - 0.1, FLOOR + 0.24, 0.07, 0.16, WOOD)
		h.of(V.PAINT, WOOD)
		for k in groups + 1:
			var x := -half + k * wide
			h.crate(on[side], Vector3(x - 0.11, FLOOR, 0.0), Vector3(x + 0.11, TOP, 0.13))
	for k in 9: # what shines out of it hangs in the snowy air
		_glow(Vector3(-11.0 + k * 2.75, FLOOR + 1.2, WALL + 0.5), Color(0.34, 0.21, 0.08))
	# Its roof: a flat slope with the ends of the rafters under the edge.
	var low := TOP + 0.10
	var high := TOP + 0.75
	var x0 := room.position.x - 0.75
	var x1 := room.end.x + 0.75
	var z1 := WALL + 0.95
	var z0 := room.position.y
	h.flood(0.0, 0.0)
	h.of(V.SEAM, Color(0.62, 0.62, 0.60), 0.93)
	h.slope(Vector3(x0, low, z1), Vector3(x1, low, z1), Vector3(x1, high, z0), Vector3(x0, high, z0))
	h.eave(Vector3(x0, low, z1), Vector3(x1, low, z1), Vector3.FORWARD, 0.95, WOOD, Color(0.62, 0.62, 0.60), V.SEAM, 0.95, 0.10)
	h.of(V.PAINT, WOOD)
	for side: float in [-1.0, 1.0]:
		var x := x0 if side < 0.0 else x1
		var a := Vector3(x, low - 0.2, z1)
		var b := Vector3(x, high - 0.2, z0)
		var tall := Vector3(0, 0.2, 0)
		if side > 0.0:
			h.quad(a, a + tall, b + tall, b)
		else:
			h.quad(b, b + tall, a + tall, a)
	for x in _rows(room.position.x + 0.2, room.end.x - 0.2, 1.02):
		h.crate(_front(), Vector3(x - 0.05, low - 0.30, WALL), Vector3(x + 0.05, low - 0.12, z1 + 0.10), true)
	h.of(V.GARLAND, WOOD, 0.0)
	h.face(_front(0, 0, z1 + 0.03), x0, low - 0.22, DOOR - 1.8, low - 0.02, 0.0, Vector2(0, -low + 0.12))
	h.face(_front(0, 0, z1 + 0.03), DOOR + 1.8, low - 0.22, x1, low - 0.02, 0.0, Vector2(0, -low + 0.12))
	# Creeper over the whole foot.
	for part: Array in [[-12.3, DOOR - 1.75], [DOOR + 1.75, 12.3]]:
		KitHauntsGrowth.stems(on[0], part[0], part[1], FLOOR + 0.2, 0.52, stems)
		KitHauntsGrowth.ivy(on[0], part[0], part[1], FLOOR + 0.20, 0.34, Color(0.40, 0.27, 0.17), rng, ivy)
	for side: int in [1, 3]:
		KitHauntsGrowth.stems(on[side], -4.1, 4.1, FLOOR + 0.2, 0.5, stems)
		KitHauntsGrowth.ivy(on[side], -4.1, 4.1, FLOOR + 0.18, 0.32, Color(0.40, 0.27, 0.17), rng, ivy)
	_marani_stairs(h, ivy, rng, DOOR, FLOOR, WALL, WOOD)
	# The house behind.
	h.flood(0.0, 0.5)
	var house := Rect2(G.MARANI_HOUSE[0], G.MARANI_HOUSE[2] - G.MARANI_HOUSE[0])
	const EAVE := 7.5
	const ROOF := Color(0.33, 0.185, 0.15)
	h.of(V.PLASTER, Color(0.70, 0.58, 0.45), V.CORNERS)
	_shell(h, house, 0.0, EAVE)
	var walls := _sides(house)
	for x: float in [-6.0, -2.2, 2.2, 6.0]:
		h.window(walls[0], x, 6.45, Vector2(0.62, 0.62), WHITE, 0, rng.randf() < 0.7)
	for side: int in [1, 3]:
		for x: float in [-4.4, 0.0, 4.4]:
			for y: float in [1.7, 5.9]:
				h.window(walls[side], x, y, Vector2(0.6, 0.78), WHITE, 0, rng.randf() < 0.4)
	const PITCH := 0.62
	var over := house.grow(0.65)
	h.flood(0.0, 0.0)
	h.hipped(over, EAVE, PITCH, 0.65, Color(0.42, 0.36, 0.30), ROOF, V.TILES, 0.72)
	var lean := Vector3(0, 1.0, PITCH).normalized()
	var roof_on := Transform3D(Basis(Vector3.RIGHT, lean.cross(Vector3.RIGHT), lean), Vector3(house.get_center().x, EAVE, over.end.y))
	for x: float in [-1.0, 1.8, 4.0]: # windows in the roof, right of the letters
		h.window(roof_on, x, 2.7, Vector2(0.40, 0.62), Color(0.20, 0.15, 0.13), V.DARK, x > 0.0, 0.10, 0.07)
	for side: float in [-1.0, 1.0]:
		var out := Vector3(side, 0, 0)
		var tip := Vector3(side * PITCH, 1.0, 0).normalized()
		var beside := Vector3.UP.cross(out)
		var flank := Transform3D(Basis(beside, tip.cross(beside), tip), Vector3(over.get_center().x + side * over.size.x * 0.5, EAVE, house.get_center().y))
		for x: float in [-1.6, 1.6]:
			h.window(flank, x, 2.7, Vector2(0.40, 0.62), Color(0.20, 0.15, 0.13), V.DARK, x > 0.0, 0.10, 0.07)
	h.chimney(Vector3(5.6, 9.3, house.get_center().y + 0.8), 1.1, 0.8, 2.9, Color(0.52, 0.36, 0.28))
	# The name stands on a frame over the edge of the roof.
	var name_z := over.end.y + 0.10
	h.of(V.IRON, IRON)
	for y: float in [EAVE + 0.32, EAVE + 1.18]:
		h.bar(Vector3(-6.6, y, name_z - 0.12), Vector3(-0.4, y, name_z - 0.12), 0.05)
	for k in 5:
		var x := -6.4 + k * 1.45
		h.bar(Vector3(x, EAVE - 0.05, name_z - 0.12), Vector3(x, EAVE + 1.3, name_z - 0.12), 0.05)
		h.bar(Vector3(x, EAVE + 1.1, name_z - 0.14), Vector3(x, EAVE + 0.8, name_z - 1.5), 0.04)
	_letters("MARANI", _front(-3.5, EAVE + 0.80, name_z), Color(1.0, 0.21, 0.01), 1.75, 2.0, true)
	for k in 8:
		_glow(Vector3(-6.0 + k * 0.72, EAVE + 0.75, name_z - 0.2), Color(0.62, 0.20, 0.03))
	# Two lamps with round globes at the edge of the car park.
	for spot: Vector2 in G.MARANI_LAMPS:
		h.of(V.IRON, Color(0.44, 0.47, 0.50))
		h.post(Vector3(spot.x, -1.2, spot.y), 0.065, 0.05, 5.0, 8)
		h.of(V.GLOW, Color(1.0, 0.86, 0.66), 3.2)
		h.lathe(Vector3(spot.x, 3.95, spot.y), PackedVector2Array([Vector2(0.0, -0.2), Vector2(0.14, -0.14), Vector2(0.2, 0.0), Vector2(0.14, 0.14), Vector2(0.0, 0.2)]), 10)
		_glow(Vector3(spot.x, 3.95, spot.y), Color(1.0, 0.84, 0.62))
	_add_green(ivy)
	MeshKit.add(town.home(_origin), stems.mesh(), _twigs, _place, 1, false)
	_light(Vector3(DOOR, 4.2, -1.2), WARM, 8.0, 16.0, 90.0)


## Black open steps up to the glass door, chrome rails, and a round canopy that lets light through.
func _marani_stairs(h: KitVillaHeap, ivy: KitMarkHeap, rng: RandomNumberGenerator, x: float, top: float, wall: float, wood: Color) -> void:
	const HALF := 1.65
	const STEPS := 11
	const BLACK_STEP := Color(0.13, 0.13, 0.14)
	var run := (-0.25 - wall - 0.6) / STEPS
	h.flood(0.0, 0.0)
	h.of(V.PAINT, Color(0.055, 0.05, 0.05))
	h.face(_front(x, 0, wall + 0.02), -HALF, -1.5, HALF, top)
	h.of(V.PAINT, BLACK_STEP)
	h.crate(_front(x), Vector3(-HALF, top - 0.07, wall), Vector3(HALF, top, wall + 0.62), true)
	for k in STEPS:
		var y := top - (k + 1) * top / (STEPS + 1.0)
		var z := wall + 0.6 + k * run
		h.of(V.PAINT, BLACK_STEP)
		h.crate(_front(x), Vector3(-HALF, y - 0.05, z - 0.02), Vector3(HALF, y, z + run + 0.02), true)
		if k % 3 != 1: # trodden snow in the corners
			var s := -1.0 if k % 2 else 1.0
			h.snow(_front(x), Vector3(minf(s * HALF, s * (HALF - 0.55)), y, z), Vector3(maxf(s * HALF, s * (HALF - 0.55)), y + 0.05, z + run))
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(x + s * (HALF + 0.05), 0.12, -0.2)
		var head := Vector3(x + s * (HALF + 0.05), top, wall + 0.6)
		h.of(V.PAINT, Color(0.20, 0.21, 0.23))
		h.bar(foot + Vector3(0, -0.12, 0), head + Vector3(0, -0.1, 0), 0.07, 0.26)
		h.of(V.GOLD, CHROME)
		var rail := Vector3(0, 0.95, 0)
		h.limb(PackedVector3Array([foot + Vector3(0, 0.55, 0.22), foot + Vector3(0, 0.88, 0.14), foot + rail, head + rail, head + rail + Vector3(0, 0, -0.55)]), PackedFloat32Array([0.034, 0.034, 0.034, 0.034, 0.034]), 6)
		for k in 4:
			h.bar(foot + Vector3(0, 0.2 + k * 0.18, 0), head + Vector3(0, 0.2 + k * 0.18, 0), 0.016)
		for k in 4:
			var p := foot.lerp(head, (k + 0.05) / 3.1)
			h.bar(p, p + rail, 0.045)
	# The door, two leaves of glass, wide open light behind it.
	_panes(_front(x, 0, wall), -HALF + 0.15, HALF - 0.15, top + 0.02, top + 2.55, top, 4, wood, 0.06, x)
	h.of(V.GOLD, CHROME)
	for s: float in [-0.12, 0.12]:
		h.bar(Vector3(x + s, top + 0.8, wall + 0.13), Vector3(x + s, top + 1.5, wall + 0.13), 0.03)
	h.post(Vector3(x + HALF - 0.28, top, wall + 0.36), 0.15, 0.15, 0.75, 10)
	# The canopy: ribs over a low arch, milky panes that glow from the lamps below them.
	const REACH := 3.45
	const RISE := 0.62
	var arc := PackedVector2Array()
	for k in 9:
		var t := k / 8.0 * 2.0 - 1.0
		arc.append(Vector2(t * (HALF + 0.35), top + 2.62 + RISE * (1.0 - t * t)))
	for k in 8:
		var a := arc[k]
		var b := arc[k + 1]
		h.of(V.GLOW, Color(0.95, 0.72, 0.46), 0.34 + 0.12 * (k % 2))
		h.quad(Vector3(x + a.x, a.y, wall), Vector3(x + a.x, a.y, wall + REACH), Vector3(x + b.x, b.y, wall + REACH), Vector3(x + b.x, b.y, wall))
		h.of(V.SNOW)
		var up := Vector3(0, 0.10, 0)
		h.quad(Vector3(x + b.x, b.y, wall + REACH) + up, Vector3(x + b.x, b.y, wall) + up, Vector3(x + a.x, a.y, wall) + up, Vector3(x + a.x, a.y, wall + REACH) + up)
		h.quad(Vector3(x + a.x, a.y, wall + REACH), Vector3(x + a.x, a.y, wall + REACH) + up, Vector3(x + b.x, b.y, wall + REACH) + up, Vector3(x + b.x, b.y, wall + REACH))
	h.of(V.PAINT, wood)
	for k in 5:
		var z := wall + 0.1 + k * (REACH - 0.15) / 4.0
		for m in 8:
			h.bar(Vector3(x + arc[m].x, arc[m].y - 0.05, z), Vector3(x + arc[m + 1].x, arc[m + 1].y - 0.05, z), 0.07, 0.10)
	for s: float in [-1.0, 1.0]:
		var px := x + s * (HALF + 0.28)
		h.crate(_front(), Vector3(px - 0.07, top + 2.45, wall), Vector3(px + 0.07, top + 2.64, wall + REACH + 0.05), true)
		h.crate(_front(), Vector3(px - 0.10, -1.6, wall + REACH - 0.28), Vector3(px + 0.10, top + 2.5, wall + REACH - 0.08), false, true)
		h.bar(Vector3(px, top + 1.7, wall + REACH - 0.18), Vector3(px - s * 0.75, top + 2.75, wall + REACH - 0.18), 0.09)
		KitHauntsGrowth.tuft(ivy, Vector3(px - s * 0.25, top + 2.35, wall + REACH - 0.05), 0.27, 0.95, Color(0.34, 0.30, 0.14), false, rng)
		KitHauntsGrowth.tuft(ivy, Vector3(px + s * 0.10, top + 2.40, wall + 1.7), 0.24, 0.7, Color(0.28, 0.26, 0.13), false, rng)
		# Creeper has climbed the posts.
		KitHauntsGrowth.tuft(ivy, Vector3(px, -0.35, wall + REACH - 0.18), 0.25, 4.3, Color(0.40, 0.27, 0.17), true, rng)
		# Pots with little firs beside the door.
		h.of(V.PAINT, wood)
		h.crate(_front(), Vector3(px - s * 0.62 - 0.22, top, wall + 0.10), Vector3(px - s * 0.62 + 0.22, top + 0.75, wall + 0.52))
		KitHauntsGrowth.tuft(ivy, Vector3(px - s * 0.62, top + 0.7, wall + 0.31), 0.26, 0.95, Color(0.12, 0.17, 0.10), true, rng)
	h.of(V.GARLAND, wood, 0.0)
	for k in 8:
		var a := Vector3(x + arc[k].x, arc[k].y, wall + REACH + 0.06)
		var b := Vector3(x + arc[k + 1].x, arc[k + 1].y, wall + REACH + 0.06)
		var tall := Vector3(0, 0.1, 0)
		h._push(PackedVector3Array([a - tall, a + tall, b + tall, a - tall, b + tall, b - tall]), PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]),
				PackedVector2Array([Vector2(a.x, -0.1), Vector2(a.x, 0.1), Vector2(b.x, 0.1), Vector2(a.x, -0.1), Vector2(b.x, 0.1), Vector2(b.x, -0.1)]))
	_glow(Vector3(x, top + 2.9, wall + 1.8))


func _marani_sign(h: KitVillaHeap, _options: Dictionary) -> void:
	const SLAT := Color(0.24, 0.26, 0.29)
	h.flood(0.0, 0.25)
	h.of(V.PAINT, SLAT.darkened(0.3))
	for x: float in [-3.1, -1.03, 1.03, 3.1]:
		h.crate(_front(), Vector3(x - 0.05, -1.6, -0.06), Vector3(x + 0.05, 1.16, 0.05), false, true)
	h.of(V.PAINT, SLAT)
	for k in 7:
		h.crate(_front(), Vector3(-3.1, 0.12 + k * 0.145, -0.02), Vector3(3.1, 0.22 + k * 0.145, 0.03), true, true)
	h.snow(_front(), Vector3(-3.12, 1.13, -0.07), Vector3(3.12, 1.24, 0.07))
	# A white box with the round mark, the letters stand beside it on the fence.
	h.of(V.GLOW, Color(1.0, 0.95, 0.88), 0.85)
	h.crate(_front(), Vector3(-2.95, 1.16, -0.14), Vector3(-1.85, 2.26, 0.14), false, true)
	h.snow(_front(), Vector3(-2.96, 2.26, -0.15), Vector3(-1.84, 2.38, 0.15))
	h.of(V.PAINT, Color(0.10, 0.09, 0.09))
	for z: float in [0.15, -0.15]:
		var on := _front(-2.4, 1.71, z) if z > 0.0 else V.facing(Vector3(-2.4, 1.71, z), Vector3.FORWARD)
		h.panel(on, KitMarkHeap.circle(0.40, 18))
	for back: bool in [false, true]:
		var turn := Basis(Vector3.UP, PI) if back else Basis.IDENTITY
		_letters("M", Transform3D(turn, Vector3(-2.4, 1.71, -0.16 if back else 0.16)), Color(1.0, 0.95, 0.88), 0.52, 0.9, true)
		_letters("MARANI", Transform3D(turn, Vector3(0.75, 1.68, -0.04 if back else 0.06)), Color(1.0, 0.50, 0.03), 0.95, 1.35, true)
		_letters("RESTAURANT", Transform3D(turn, Vector3(0.75, 1.30, -0.04 if back else 0.06)), Color(1.0, 0.86, 0.62), 0.20, 1.4)
	h.of(V.IRON, IRON)
	h.bar(Vector3(-1.2, 1.42, -0.01), Vector3(2.75, 1.42, -0.01), 0.03)
	_glow(Vector3(0.75, 1.65, 0.0), Color(1.0, 0.66, 0.22))


# --- Полюс Арена ------------------------------------------------------------------------

func _polyus_arena(h: KitVillaHeap, _options: Dictionary) -> void:
	const L: float = G.ARENA[0].x # the left corner
	const E: float = G.ARENA[5].x # where the front steps back
	const R: float = G.ARENA[2].x
	const BACK: float = G.ARENA[0].y
	const LOW := 8.5 # the edge of the lower fold
	const BAND := 11.8
	const HIGH := 13.7
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var t0 := Vector3(-40.4, 16.6, -2.6)
	var t1 := Vector3(-25.8, 17.6, -3.2)
	var r1 := Vector3(-25.8, 10.2, -2.4)
	var r2 := Vector3(-21.6, 6.9, 0.0)
	var r3 := Vector3(-21.6, 10.2, -2.4)
	var k1 := Vector3(-37.0, 6.7, 0.0)
	var k2 := Vector3(-28.6, 6.7, 0.0)
	var l0 := Vector3(L, -2.0, -2.2)
	var skin := func(tone: float, cover := 0.0) -> void: h.of(V.SEAM, SILVER * Color(tone, tone, tone), cover)
	# The left corner, folded like paper round the entrance.
	h.flood(2.0, 0.55)
	skin.call(0.62)
	_skin(h, [l0, t0, k1], 0.75)
	skin.call(0.80)
	_skin(h, [l0, k1, Vector3(k1.x, -2.0, 0.0)])
	h.flood(7.0, 0.62)
	skin.call(1.18)
	_skin(h, [t0, t1, r1])
	h.flood(4.0, 0.5)
	skin.call(0.86)
	_skin(h, [t0, r1, k1], -0.35)
	h.flood(0.0, 0.3)
	skin.call(0.95, 0.82)
	_skin(h, [k1, r1, k2], 0.1)
	_skin(h, [k2, r1, r3], 0.1)
	_skin(h, [k2, r3, r2], 0.1)
	h.flood(0.0, 0.55)
	skin.call(1.05)
	_skin(h, [Vector3(k2.x, -2.0, 0.0), k2, r2, Vector3(r2.x, -2.0, 0.0)])
	skin.call(0.7)
	_skin(h, [r1, t1, Vector3(t1.x, 17.4, -5.4), Vector3(r1.x, 10.2, -5.4)])
	_skin(h, [Vector3(r2.x, -2.0, 0.0), r2, r3, Vector3(r2.x, 10.2, -4.0), Vector3(r2.x, -2.0, -4.0)])
	_funnel(h, k1, k2)
	# The two long folds over the front with the band of windows between them.
	const J := 10.5 # where the lower fold runs down to the ground
	h.flood(0.0, 0.40)
	skin.call(0.96, 0.86)
	_skin(h, [Vector3(r2.x, LOW, 0.0), Vector3(r2.x, BAND, -4.0), Vector3(E, BAND, -4.0), Vector3(E, LOW, 0.0)], 0.12)
	h.flood(0.0, 0.6)
	skin.call(0.94)
	_skin(h, [Vector3(J, LOW, 0.0), Vector3(E, LOW, 0.0), Vector3(E, -2.0, 0.0), Vector3(16.0, -2.0, 0.0)], 0.62)
	h.flood(9.0, 0.6)
	skin.call(0.98)
	_skin(h, [Vector3(t1.x, HIGH, -3.2), Vector3(t1.x, 17.4, -5.2), Vector3(E, 16.8, -5.2), Vector3(E, HIGH, -3.2)], 0.62)
	h.of(V.PAINT, SILVER.darkened(0.55))
	h.quad(Vector3(t1.x, HIGH, -4.1), Vector3(t1.x, HIGH, -3.2), Vector3(E, HIGH, -3.2), Vector3(E, HIGH, -4.1))
	h.quad(Vector3(r2.x, LOW, -1.9), Vector3(r2.x, LOW, 0.0), Vector3(E, LOW, 0.0), Vector3(E, LOW, -1.9))
	h.of(V.PAINT, SILVER)
	h.bar(Vector3(r2.x, LOW, 0.02), Vector3(E, LOW, 0.02), 0.07)
	_ice_band(h, rng, t1.x, E, BAND, HIGH, -4.0)
	# The glazed front, two storeys, and the yellow fins that lean before it.
	h.flood(0.0, 0.0)
	var glass := _front(0, 0, -1.9)
	h.of(V.PAINT, DARK)
	h.face(glass, r2.x, -2.0, 17.0, 0.15)
	_band(h, glass, r2.x, 16.0, 0.10, 3.7, 0.9, 1.22, DARK, 0.0, true)
	_band(h, glass, r2.x, 14.0, 4.0, LOW, 0.85, 1.22, DARK, 0.0, true)
	h.of(V.PAINT, DARK)
	h.crate(glass, Vector3(r2.x, 3.68, 0), Vector3(16.0, 4.02, 0.10), true)
	h.crate(glass, Vector3(r2.x, 6.2, 0), Vector3(14.0, 6.28, 0.06), true)
	h.flood(0.0, 1.5)
	for k in 5:
		_fin(h, -18.8 + k * 7.3, LOW)
	h.of(V.PAINT, YELLOW) # the slanting edge of the blank wall
	h.quad(Vector3(16.0, -2.0, -1.9), Vector3(J, LOW, -1.9), Vector3(J, LOW, 0.0), Vector3(16.0, -2.0, 0.0))
	h.bar(Vector3(16.1, -2.0, 0.03), Vector3(J - 0.05, LOW, 0.03), 0.16)
	# The porch and the yellow beam that carries the name.
	const PORCH := Rect2(2.6, -1.9, 9.4, 3.5)
	h.flood(0.0, 0.0)
	h.of(V.PAINT, WHITE)
	_shell(h, PORCH, 0.0, 3.2)
	var on := _sides(PORCH)
	for side: int in [0, 1, 3]:
		var half := _half(PORCH, side)
		_band(h, on[side], -half + 0.12, half - 0.12, 0.08, 2.86, 1.0, 1.17, WHITE, 0.04, true)
	_flat_roof(h, PORCH, 3.0, 0.12, WHITE, 0.24, 0.16)
	h.flood(0.0, 0.9)
	h.of(V.PAINT, YELLOW)
	h.crate(_front(), Vector3(2.3, 3.62, -0.1), Vector3(23.6, 3.86, 0.42), true)
	h.snow(_front(), Vector3(2.3, 3.86, 0.0), Vector3(14.6, 3.96, 0.42))
	_letters("ПОЛЮС", _front(19.1, 4.86, 0.30), Color(0.92, 0.96, 1.0), 2.35, 1.35)
	_letters("АРЕНА", _front(19.1, 2.66, 0.30), Color(1.0, 0.52, 0.02), 2.35, 1.25)
	# What lies behind: the right wing that steps back, the sides, the back, the roof.
	h.flood(0.0, 0.18)
	skin.call(0.85)
	_skin(h, [Vector3(E, -2.0, -5.0), Vector3(E, 11.6, -5.0), Vector3(R, 10.6, -5.2), Vector3(R, -2.0, -5.2)], 0.5)
	_skin(h, [Vector3(R, -2.0, -5.2), Vector3(R, 10.6, -5.2), Vector3(R, 9.4, BACK), Vector3(R, -2.0, BACK)])
	_skin(h, [Vector3(R, -2.0, BACK), Vector3(R, 9.4, BACK), Vector3(L, 10.0, BACK), Vector3(L, -2.0, BACK)])
	skin.call(0.74)
	_skin(h, [Vector3(E, -2.0, 0.0), Vector3(E, LOW, 0.0), Vector3(E, BAND, -4.0), Vector3(E, BAND, -5.3), Vector3(E, -2.0, -5.3)])
	_skin(h, [Vector3(E, HIGH, -3.2), Vector3(E, 16.8, -5.2), Vector3(E, 10.0, BACK), Vector3(E, 9.0, BACK), Vector3(E, BAND - 0.4, -5.0)])
	h.flood(0.0, 0.35)
	skin.call(0.82)
	_skin(h, [Vector3(L, -2.0, BACK), Vector3(L, 10.0, BACK), t0, l0])
	h.flood(0.0, 0.0)
	skin.call(0.9, 1.0)
	_skin(h, [t0, Vector3(L, 10.0, BACK), Vector3(t1.x, 10.0, BACK), t1])
	_skin(h, [t1, Vector3(t1.x, 10.0, BACK), Vector3(E, 10.0, BACK), Vector3(E, 16.8, -5.2)])
	_skin(h, [Vector3(E, 11.6, -5.0), Vector3(E, 9.4, BACK), Vector3(R, 9.4, BACK), Vector3(R, 10.6, -5.2)])
	# The windows of the left side, cut in on the slant and lined with yellow.
	var side := V.facing(Vector3(L, 0, 0), Vector3.LEFT)
	side.basis = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))
	for k in 3:
		var x := -47.0 + k * 13.5
		var hole := PackedVector2Array([Vector2(x, 0.4), Vector2(x + 1.8, 4.7), Vector2(x + 11.2, 5.1), Vector2(x + 10.4, 0.4)])
		h.flood(0.0, 1.1)
		h.of(V.PAINT, YELLOW)
		h.panel(side, hole, 0.06)
		h.of(V.HALL, DARK, 2.0 + (0.9 if k != 1 else 0.3), Vector2(1.5, 3.4))
		h.panel(side, PackedVector2Array([Vector2(x + 1.9, 0.6), Vector2(x + 2.9, 4.0), Vector2(x + 10.7, 4.0), Vector2(x + 10.1, 0.6)]), 0.09, true, Vector2(0, -0.6))
	_light(Vector3(-32.6, 3.4, 1.2), Color(1.0, 0.74, 0.30), 7.0, 15.0, 110.0)
	for k: Vector3 in [Vector3(-32.6, 3.4, -2.0)]:
		_glow(k, Color(1.0, 0.72, 0.28))


## The entrance at the left: a funnel of yellow plates that narrows to a door.
func _funnel(h: KitVillaHeap, a: Vector3, b: Vector3) -> void:
	const DEEP := -6.0
	var x0 := a.x + 2.7
	var x1 := x0 + 3.0
	const TALL := 2.9
	h.flood(0.0, 1.9)
	var low := Vector3(0, -2.0, 0)
	h.of(V.PANELS, YELLOW, 0.5, Vector2(1.2, 1.2))
	_skin(h, [Vector3(a.x, -2.0, 0.0), a, Vector3(x0, TALL, DEEP), Vector3(x0, -2.0, DEEP)], 0.4)
	_skin(h, [Vector3(x1, -2.0, DEEP), Vector3(x1, TALL, DEEP), b, Vector3(b.x, -2.0, 0.0)], -0.3)
	h.flood(-3.0, 3.2)
	_skin(h, [Vector3(x0, TALL, DEEP), a, Vector3((a.x + b.x) * 0.5, a.y, 0.0)], 0.5)
	_skin(h, [Vector3(x0, TALL, DEEP), Vector3((a.x + b.x) * 0.5, a.y, 0.0), b, Vector3(x1, TALL, DEEP)], -0.5)
	h.flood(0.0, 1.2)
	h.of(V.PAINT, YELLOW)
	for pair: Array in [[a + low + Vector3(0, -a.y, 0), a], [a, b], [b, Vector3(b.x, -2.0, 0.0)]]:
		h.bar(pair[0] + Vector3(0, 0, 0.03), pair[1] + Vector3(0, 0, 0.03), 0.20)
	h.flood(0.0, 0.0)
	h.of(V.PAINT, WHITE)
	h.face(_front(0, 0, DEEP), x0, -2.0, x1, TALL)
	_band(h, _front(0, 0, DEEP), x0 + 0.1, x1 - 0.1, 0.06, TALL - 0.1, 1.0, 1.4, WHITE, 0.03, true)


## A blade of yellow metal, wide and deep at the top, narrow at the foot, that leans to the right.
func _fin(h: KitVillaHeap, x: float, top: float) -> void:
	const LEAN := 0.95
	const THIN := Vector3(0.20, 0, 0)
	const THICK := Vector3(0.62, 0, 0)
	var a := Vector3(x, -1.8, -1.35) # the front edge
	var b := Vector3(x + LEAN, top, -0.03)
	var c := Vector3(x + LEAN, top, -1.95) # against the glass
	var d := Vector3(x, -1.8, -1.95)
	h.of(V.PAINT, YELLOW)
	_skin(h, [a - THIN, b - THICK, b + THICK, a + THIN])
	h.of(V.PAINT, YELLOW.darkened(0.16))
	_skin(h, [d - THIN, c - THICK, b - THICK, a - THIN])
	_skin(h, [a + THIN, b + THICK, c + THICK, d + THIN])


## The upper row of windows. Behind it lies the rink, so its light is cold.
func _ice_band(h: KitVillaHeap, rng: RandomNumberGenerator, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	h.flood(0.0, 0.0)
	var xs := _rows(x0, x1, 1.18)
	for k in xs.size() - 1:
		var bright := rng.randf_range(0.30, 0.62) if (k / 6) % 4 != 2 else rng.randf_range(0.03, 0.10)
		h.of(V.GLOW, ICE, bright)
		h.face(_front(0, 0, z), xs[k], y0, xs[k + 1], lerpf(y0, y1, 0.62))
		h.of(V.GLOW, ICE, bright * 1.7)
		h.face(_front(0, 0, z), xs[k], lerpf(y0, y1, 0.62), xs[k + 1], y1)
	h.of(V.PAINT, DARK)
	for k in xs.size():
		h.crate(_front(0, 0, z), Vector3(xs[k] - 0.05, y0, 0.0), Vector3(xs[k] + 0.05, y1, 0.08))
	h.crate(_front(0, 0, z), Vector3(x0, y0, 0.0), Vector3(x1, y0 + 0.12, 0.10))
	h.crate(_front(0, 0, z), Vector3(x0, lerpf(y0, y1, 0.62) - 0.04, 0.0), Vector3(x1, lerpf(y0, y1, 0.62) + 0.04, 0.07), true)
	h.flood(y0 - 2.0, 0.9)
	h.of(V.PAINT, YELLOW)
	for k in 6: # a yellow piece over each fin
		var x := -18.6 + k * 7.3
		h.crate(_front(0, 0, z), Vector3(x - 0.48, y0, 0.0), Vector3(x + 0.48, y1, 0.32))


func _rink_mast(h: KitVillaHeap, options: Dictionary) -> void:
	var text: String = options.get("text", "КАТОК")
	var gold: bool = options.get("yellow", text == "СЕКЦИИ")
	h.flood(0.0, 0.0)
	h.of(V.IRON, Color(0.20, 0.21, 0.23))
	h.post(Vector3(-0.45, -1.6, 0), 0.10, 0.075, 12.0, 8)
	for k in 5: # small spotlights, turned here and there
		var y := 10.0 - k * 0.62
		var s := -1.0 if k % 2 else 1.0
		h.of(V.IRON, Color(0.16, 0.16, 0.17))
		h.bar(Vector3(-0.45, y, 0), Vector3(-0.45 + s * 0.28, y, 0.06), 0.05)
		h.box(Vector3(-0.45 + s * 0.34, y - 0.02, 0.10), Vector3(0.17, 0.17, 0.24), Basis(Vector3.RIGHT, 0.6))
		h.of(V.GLOW, COOL, 5.0)
		h.box(Vector3(-0.45 + s * 0.34, y - 0.10, 0.22), Vector3(0.13, 0.13, 0.02), Basis(Vector3.RIGHT, 0.6))
	_glow(Vector3(-0.45, 9.4, 0.25), COOL.darkened(0.45))
	var high := 0.62 * text.length() + 0.5
	var top := 7.0
	h.of(V.IRON, Color(0.3, 0.31, 0.33))
	for y: float in [top + 0.03, top - high - 0.03]:
		h.bar(Vector3(-0.45, y, 0), Vector3(0.62, y, 0), 0.03)
	h.flood(top - high - 1.0, 0.75)
	h.of(V.PAINT, YELLOW if gold else Color(0.80, 0.80, 0.82))
	h.crate(_front(), Vector3(-0.33, top - high, -0.015), Vector3(0.57, top, 0.015), true, true)
	var column := "\n".join(PackedStringArray(Array(text.split(""))))
	for back: bool in [false, true]:
		var label := _painted(column, Transform3D(Basis(Vector3.UP, PI) if back else Basis.IDENTITY, Vector3(0.12, top - high * 0.5, -0.025 if back else 0.025)), Color(0.10, 0.10, 0.12), 0.62)
		label.line_spacing = -38.0


func _rink_board(h: KitVillaHeap, options: Dictionary) -> void:
	h.flood(0.0, 0.0)
	h.of(V.IRON, Color(0.30, 0.31, 0.33))
	for x: float in [-2.4, 0.0, 2.4]:
		h.crate(_front(), Vector3(x - 0.06, -1.6, -0.16), Vector3(x + 0.06, 3.0, -0.04), false, true)
	h.flood(0.2, 0.95)
	h.of(V.PAINT, YELLOW)
	h.crate(_front(), Vector3(-3.0, 1.3, -0.04), Vector3(3.0, 2.95, 0.05), true, true)
	h.snow(_front(), Vector3(-3.0, 2.95, -0.06), Vector3(3.0, 3.08, 0.07))
	_painted(options.get("text", "КАТОК.РУ"), _front(0, 2.12, 0.07), Color(0.05, 0.05, 0.055), 1.12)
	# Two lamps on arms light it from above.
	for x: float in [-1.5, 1.5]:
		h.flood(0.0, 0.0)
		h.of(V.IRON, IRON)
		h.bar(Vector3(x, 2.95, 0.0), Vector3(x, 3.18, 0.62), 0.04)
		h.of(V.GLOW, WARM, 4.0)
		h.crate(_front(), Vector3(x - 0.22, 3.10, 0.52), Vector3(x + 0.22, 3.16, 0.68), true, true)
		_glow(Vector3(x, 3.1, 0.6))


# --- Рублёвский Привоз ------------------------------------------------------------------

## The front bends a little inwards: z of the wall at x.
static func _bend(x: float) -> float:
	var k := 6 if x < G.PRIVOZ[6].x else (5 if x < G.PRIVOZ[5].x else 4)
	return remap(x, G.PRIVOZ[k + 1].x, G.PRIVOZ[k].x, G.PRIVOZ[k + 1].y, G.PRIVOZ[k].y)


## A frame at x0 of the wall, its x axis running to x1. Between two of its bends the wall is straight.
static func _stretch(x0: float, x1: float) -> Transform3D:
	var a := Vector3(x0, 0, _bend(x0))
	var b := Vector3(x1, 0, _bend(x1))
	return V.facing(a, (b - a).normalized().cross(Vector3.UP))


func _privoz(h: KitVillaHeap, _options: Dictionary) -> void:
	const HEAD := 3.7 # under the fascia
	h.flood(0.0, 0.22)
	# The body, whose walls stand behind the glass in front.
	var ring := PackedVector2Array(G.PRIVOZ)
	h.of(V.PANELS, TAUPE.darkened(0.12), 0.5, Vector2(3.0, 1.4))
	for k in ring.size():
		if k > 3 and k < 7:
			continue
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		h.quad(Vector3(b.x, -2.0, b.y), Vector3(b.x, 5.0, b.y), Vector3(a.x, 5.0, a.y), Vector3(a.x, -2.0, a.y))
	h.of(V.SNOW)
	h.plate(ring, 5.05)
	# From left to right: what the wall is made of.
	for part: Array in [[-34.2, -21.2, "glass"], [-21.2, -14.9, "glass"], [-14.9, -13.0, "rust"], [-13.0, -7.4, "door"], [-7.4, -5.2, "rust"],
			[-5.2, 8.3, "fins"], [8.3, 14.6, "fins"], [14.6, 16.2, "rust"], [16.2, 34.2, "orange"]]:
		var on := _stretch(part[0], part[1])
		var long := Vector2(part[0], _bend(part[0])).distance_to(Vector2(part[1], _bend(part[1])))
		h.flood(0.0, 0.45)
		match part[2]:
			"rust":
				h.of(V.PLANKS, RUST, 0.0, Vector2(0, -0.42))
				h.face(on, 0.0, -2.0, long, HEAD + 0.1)
			"orange":
				h.flood(0.0, 0.65)
				h.of(V.PANELS, ORANGE, 0.45, Vector2(0.92, 9.0))
				h.face(on, 0.0, -2.0, long, HEAD + 0.1, 0.0, Vector2(0, 4.0))
				_band(h, on, 0.5, long - 0.6, 2.55, 3.45, 0.8, 1.55, DARK, 0.04, true)
				_ledge(h, on, 0.4, long - 0.5, 2.45, 0.08, 0.14, Color(0.6, 0.6, 0.6))
			_:
				h.of(V.PAINT, DARK)
				h.face(on, 0.0, -2.0, long, 0.12)
				_band(h, on, 0.0, long, 0.10, HEAD, 0.95, 1.2 if part[2] != "door" else 1.4, DARK, 0.0)
				h.of(V.PAINT, DARK)
				h.crate(on, Vector3(0, 2.52, 0), Vector3(long, 2.62, 0.06), true)
				if part[2] == "fins":
					h.of(V.PAINT, RUST)
					for x in _rows(0.1, long - 0.1, 0.78):
						var here: float = part[0] + x
						if (here > 1.7 and here < 3.7) or (here > 9.3 and here < 11.3): # doors
							continue
						h.crate(on, Vector3(x - 0.055, -1.6, 0.02), Vector3(x + 0.055, HEAD + 0.1, 0.46))
	_privoz_doors(h)
	_privoz_porch(h)
	_fascia(h, HEAD)
	# Six sheds on the roof, each with a wedge of glass in front.
	h.flood(4.5, 0.55)
	for k in 6:
		_shed(h, -29.8 + k * 9.9, 9.9, 5.0, -9.9, -31.8, k)
	_light(Vector3(-10.2, 3.2, 1.1), WARM, 7.0, 13.0, 100.0)


func _privoz_doors(h: KitVillaHeap) -> void:
	for door: Array in [[-13.0, -7.4, "ПРИВОЗ", 0.92, 1.9], [1.7, 3.7, "ВИНОТЕКА", 0.52, 1.5], [9.3, 11.3, "ЦВЕТЫ", 0.56, 0.9]]:
		var on := _stretch(door[0], door[1])
		var middle: float = (door[1] - door[0]) * 0.5
		h.flood(0.0, 0.0)
		for s: float in [-1.0, 1.0]: # the leaves of the door in pale metal
			h.of(V.PAINT, Color(0.62, 0.63, 0.65))
			var x := middle + s * 0.5
			for rim: Array in [[x - 0.48, x - 0.42, 0.05, 2.5], [x + 0.42, x + 0.48, 0.05, 2.5], [x - 0.48, x + 0.48, 2.44, 2.5], [x - 0.48, x + 0.48, 0.05, 0.20]]:
				h.crate(on, Vector3(rim[0], rim[2], 0.0), Vector3(rim[1], rim[3], 0.09), true)
			h.of(V.GOLD, CHROME)
			h.bar(on * Vector3(middle + s * 0.10, 0.7, 0.16), on * Vector3(middle + s * 0.10, 1.7, 0.16), 0.03)
		var place := Transform3D(on.basis, on * Vector3(middle, 3.12, 0.50 if door[0] > 0.0 else 0.22))
		_letters(door[2], place, Color(1.0, 0.95, 0.88), door[3], 1.7, door[0] > 0.0)
		h.of(V.IRON, IRON)
		h.bar(on * Vector3(middle - door[4], 3.12, 0.05), on * Vector3(middle + door[4], 3.12, 0.05), 0.04)
	# Round bushes in rusty pots, with a string of lights in the branches.
	var green := KitMarkHeap.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	for x: float in [-13.6, -6.8, 1.0, 4.4, 8.6, 12.0]:
		var foot := Vector3(x, 0, _bend(x) + 1.0)
		h.flood(0.0, 0.2)
		h.of(V.PAINT, RUST.darkened(0.2))
		h.crate(_front(foot.x, 0, foot.z), Vector3(-0.26, -1.0, -0.26), Vector3(0.26, 0.62, 0.26), false, true)
		h.of(V.IRON, Color(0.24, 0.17, 0.12))
		h.bar(foot + Vector3(0, 0.6, 0), foot + Vector3(0, 1.2, 0), 0.05)
		KitHauntsGrowth.ragged(green, foot + Vector3(0, 1.0, 0), [0.08, 0.30, 0.40, 0.41, 0.31], 0.86, Color(0.21, 0.27, 0.13), Color(0.09, 0.12, 0.06), 0.55, 110, rng, 0.05)
		h.of(V.GLOW, Color(1.0, 0.66, 0.30), 5.0)
		for k in 12:
			var way := Vector2.from_angle(k * 2.4)
			var y := 0.12 + 0.06 * k
			var r := 0.43 * sqrt(maxf(0.1, 1.0 - pow((y - 0.42) / 0.5, 2.0)))
			h.box(foot + Vector3(way.x * r, 1.0 + y, way.y * r), Vector3.ONE * 0.028)
	_add_green(green)


## The glazed terrace of the restaurant that stands out at the left end.
func _privoz_porch(h: KitVillaHeap) -> void:
	const BOX := Rect2(-34.4, -1.3, 13.2, 4.9)
	const TALL := 3.25
	const FRAME := Color(0.20, 0.21, 0.23)
	h.flood(0.0, 0.0)
	h.of(V.PAINT, FRAME)
	_shell(h, BOX, 0.0, TALL)
	var on := _sides(BOX)
	for side: int in [0, 1, 3]:
		var half := _half(BOX, side)
		_panes(on[side], -half + 0.12, half - 0.12, 0.35, TALL - 0.28, 0.15, roundi(half * 1.23), FRAME, 0.04, side * 40.0)
		h.of(V.PAINT, FRAME)
		h.crate(on[side], Vector3(-half, 1.05, 0.0), Vector3(half, 1.12, 0.09), true)
		for x in _rows(-half + 0.08, half - 0.08, 3.24):
			h.crate(on[side], Vector3(x - 0.08, -1.0, 0.0), Vector3(x + 0.08, TALL, 0.13))
	_flat_roof(h, BOX, TALL, 0.18, FRAME, 0.16, 0.24)
	h.of(V.GARLAND, FRAME, 0.0)
	h.face(on[0], -6.6, TALL - 0.1, 6.6, TALL + 0.1, 0.21, Vector2(0, -TALL))
	h.face(on[1], -2.4, TALL - 0.1, 2.4, TALL + 0.1, 0.21, Vector2(0, -TALL))


## The long slanting band over the front. Right of the main door it leans out over the
## pavement, left of it back like a roof, and between them it twists.
func _fascia(h: KitVillaHeap, head: float) -> void:
	# x, foot (out, up), top (out, up); out is measured from the wall
	const LINE := [[-35.4, 2.3, 3.75, 1.2, 4.35], [-24.0, 2.3, 3.75, 0.2, 5.1], [-14.9, 2.2, 3.72, -0.6, 5.9], [-10.2, 2.0, 3.70, -0.7, 6.5], [-6.4, 0.9, 3.70, 2.1, 6.75], [8.3, 0.8, 3.70, 1.9, 6.35], [22.0, 0.8, 3.70, 1.8, 5.95], [35.6, 0.8, 3.70, 1.7, 5.6]]
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for p: Array in LINE:
		var z := _bend(clampf(p[0], -34.2, 34.2))
		low.append(Vector3(p[0], p[2], z + p[1]))
		high.append(Vector3(p[0], p[4], z + p[3]))
	high[-1].x -= 1.3 # its right end is cut on the slant
	for k in low.size() - 1:
		var leans_back := high[k].z < low[k].z and high[k + 1].z < low[k + 1].z
		h.flood(0.0, 0.0 if leans_back else 0.62)
		if leans_back:
			h.of(V.SEAM, TAUPE.lightened(0.2), 0.88)
		else:
			h.of(V.PANELS, TAUPE, 0.36, Vector2(2.45, 20.0))
		if k == 3: # the twist, two triangles
			_skin(h, [low[k], high[k], low[k + 1]], 0.0)
			_skin(h, [high[k], high[k + 1], low[k + 1]], 0.0)
		else:
			_skin(h, [low[k], high[k], high[k + 1], low[k + 1]])
		# A pale rim along the top with snow behind it, and the soffit with its small lamps.
		h.flood(0.0, 0.0)
		h.of(V.PAINT, Color(0.72, 0.72, 0.72))
		h.bar(high[k], high[k + 1], 0.10)
		h.of(V.SNOW)
		var up := Vector3(0, 0.10, 0)
		var a := Vector3(high[k].x, 5.0, _bend(clampf(high[k].x, -34.2, 34.2)) - 5.0)
		var b := Vector3(high[k + 1].x, 5.0, _bend(clampf(high[k + 1].x, -34.2, 34.2)) - 5.0)
		h.quad(high[k] + up, a, b, high[k + 1] + up)
		h.of(V.PAINT, Color(0.46, 0.44, 0.42))
		var wa := Vector3(low[k].x, head, _bend(clampf(low[k].x, -34.2, 34.2)) - 0.1)
		var wb := Vector3(low[k + 1].x, head, _bend(clampf(low[k + 1].x, -34.2, 34.2)) - 0.1)
		h.quad(wa, low[k], low[k + 1], wb)
		h.of(V.GLOW, WARM, 5.0)
		var steps := maxi(1, roundi((low[k + 1].x - low[k].x) / 1.9))
		for m in steps:
			var p := (wa.lerp(low[k], 0.62)).lerp(wb.lerp(low[k + 1], 0.62), (m + 0.5) / steps)
			h.crate(_front(p.x, p.y, p.z), Vector3(-0.06, -0.03, -0.06), Vector3(0.06, 0.0, 0.06), true)
	h.of(V.PANELS, TAUPE, 0.4, Vector2(2.4, 20.0)) # the two ends
	var z0 := _bend(-34.2)
	_skin(h, [Vector3(-35.4, 3.7, z0 - 5.0), Vector3(-35.4, 5.0, z0 - 5.0), high[0], low[0]])
	z0 = _bend(34.2)
	_skin(h, [low[-1], high[-1], Vector3(high[-1].x, 5.0, z0 - 5.0), Vector3(low[-1].x, 3.7, z0 - 5.0)])


## One tooth of the roof: high at the left, low at the right.
func _shed(h: KitVillaHeap, x: float, wide: float, y: float, front: float, back: float, n: int) -> void:
	const LEFT := 6.4
	const RIGHT := 3.5
	var x1 := x + wide
	h.of(V.PANELS, RUST.lightened(0.10 if n % 2 else 0.05), 0.5, Vector2(1.1, 14.0))
	_skin(h, [Vector3(x, y, front), Vector3(x, y + LEFT, front), Vector3(x1, y + RIGHT, front), Vector3(x1, y, front)])
	_skin(h, [Vector3(x, y, back), Vector3(x, y + LEFT, back), Vector3(x, y + LEFT, front), Vector3(x, y, front)])
	_skin(h, [Vector3(x1, y, front), Vector3(x1, y + RIGHT, front), Vector3(x1, y + RIGHT, back), Vector3(x1, y, back)])
	_skin(h, [Vector3(x1, y, back), Vector3(x1, y + RIGHT, back), Vector3(x, y + LEFT, back), Vector3(x, y, back)])
	h.of(V.SEAM, Color(0.4, 0.4, 0.41), 0.96)
	_skin(h, [Vector3(x, y + LEFT, front), Vector3(x, y + LEFT, back), Vector3(x1, y + RIGHT, back), Vector3(x1, y + RIGHT, front)])
	h.of(V.PAINT, Color(0.68, 0.66, 0.64))
	h.bar(Vector3(x, y + LEFT, front + 0.03), Vector3(x1, y + RIGHT, front + 0.03), 0.14)
	h.bar(Vector3(x, y, front + 0.03), Vector3(x, y + LEFT, front + 0.03), 0.10)
	h.of(V.HALL, DARK, 2.0 + (1.0 if n != 4 else 0.0), Vector2(1.2, 4.0))
	h.panel(_front(0, 0, front), PackedVector2Array([Vector2(x + 2.6, y + 1.3), Vector2(x1 - 0.4, y + 2.9), Vector2(x1 - 0.4, y + 0.3), Vector2(x + 2.6, y + 0.3)]), 0.06, true, Vector2(-x, -y))


func _privoz_sign(h: KitVillaHeap, _options: Dictionary) -> void:
	const BODY := Color(0.16, 0.16, 0.17)
	var outline := PackedVector2Array([Vector2(-2.45, 0.30), Vector2(-2.60, 1.95), Vector2(0.9, 3.05), Vector2(2.55, 2.45), Vector2(2.35, 0.20)])
	h.flood(0.0, 0.0)
	h.of(V.CONCRETE, Color(0.50, 0.50, 0.50)) # the slanting foot
	h.crate(_front(), Vector3(-1.9, -1.6, -0.34), Vector3(2.0, 0.42, 0.34), false, true)
	h.flood(0.0, 0.3)
	h.of(V.PANELS, BODY, 0.35, Vector2(9.0, 9.0))
	h.panel(_front(), outline, 0.24)
	h.panel(V.facing(Vector3.ZERO, Vector3.FORWARD), PackedVector2Array(Array(outline).map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y))), 0.24)
	for k in outline.size():
		var a := outline[k]
		var b := outline[(k + 1) % outline.size()]
		h.of(V.SNOW if k == 1 or k == 2 else V.PAINT, KitVillaHeap.ALL if k == 1 or k == 2 else BODY)
		h.quad(Vector3(a.x, a.y, 0.24), Vector3(a.x, a.y, -0.24), Vector3(b.x, b.y, -0.24), Vector3(b.x, b.y, 0.24))
	h.flood(0.0, 0.0)
	h.of(V.GLOW, Color(0.95, 0.30, 0.08), 0.9)
	h.box(Vector3(-0.15, 2.72, 0.0), Vector3(0.72, 0.72, 0.62), Basis(Vector3.BACK, 0.42))
	for back: bool in [false, true]:
		var turn := Basis(Vector3.UP, PI) if back else Basis.IDENTITY
		var z := -0.27 if back else 0.27
		_letters("ПРИВОЗ", Transform3D(turn, Vector3(0, 1.10, z)), Color(0.95, 0.96, 1.0), 0.98, 1.3)
		_letters("РУБЛЁВСКИЙ", Transform3D(turn, Vector3(0, 1.83, z)), Color(0.95, 0.96, 1.0), 0.33, 1.2)
	_glow(Vector3(0, 1.2, 0.4), Color(0.85, 0.90, 1.0))


# --- Test street ------------------------------------------------------------------------

func demo() -> Array:
	_along("marani", 1, 26, 8)
	_along("marani_sign", 1, 7.5, 28)
	_along("privoz", -1, 43.7, -62)
	_along("privoz_sign", -1, 12, -18)
	for k in 34:
		_along("thuja", -1, 11, -24 - k * 2.1)
	_along("polyus_arena", 1, 30, -128)
	for one: Array in [["КАТОК", -98], ["РЕСТОРАН", -122], ["СЕКЦИИ", -146]]:
		_along("rink_mast", 1, 13, one[1], {"text": one[0]})
	_along("rink_board", 1, 8, -76)
	return [
		["marani", Vector3(-1.8, 1.15, 26), Vector3(28, 4.0, 6)],
		["marani_near", Vector3(18.5, 1.15, 5.0), Vector3(29, 3.0, 10.5)],
		["marani_left", Vector3(19, 1.15, 14.5), Vector3(30, 3.6, 2)],
		["marani_far", Vector3(-15.0, 1.15, 16), Vector3(28, 5.0, 7)],
		["marani_sign", Vector3(-1.8, 1.15, 35), Vector3(7.5, 1.6, 28)],
		["privoz", Vector3(1.8, 1.15, -40), Vector3(-42, 4.5, -64)],
		["privoz_far", Vector3(6, 1.15, -62), Vector3(-42, 4.5, -62)],
		["privoz_near", Vector3(-26, 1.15, -62), Vector3(-44, 2.8, -76)],
		["privoz_door", Vector3(-27, 1.15, -60), Vector3(-46, 3.2, -45)],
		["privoz_sign", Vector3(1.8, 1.15, -8), Vector3(-12, 1.6, -19)],
		["arena", Vector3(1.0, 1.15, -112), Vector3(32, 7.0, -124)],
		["arena_left", Vector3(-3, 1.15, -76), Vector3(32, 6.5, -108)],
		["arena_name", Vector3(8, 1.15, -140), Vector3(30, 4.5, -154)],
		["arena_far", Vector3(-1.8, 1.15, -40), Vector3(34, 7.0, -110)],
		["arena_west", Vector3(-1.8, 1.15, -196), Vector3(34, 5.5, -162)],
		["thujas", Vector3(-6, 1.15, -42), Vector3(-11, 1.0, -48)],
		["board", Vector3(-1.8, 1.15, -62), Vector3(8, 2.0, -76)],
		["above", Vector3(-30, 45, -20), Vector3(40, 0, -110)],
	]
