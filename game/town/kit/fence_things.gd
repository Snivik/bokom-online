class_name FenceThings
extends RefCounted
## The single things that belong to KitFences: the railway crossing of Подушкинское шоссе, the timber
## bus stop, and what lies about where a road is being built. Things of the same kind and options share
## their meshes, written out by finish(). The front of a thing looks along its +Z, its width runs along X.

const Shape := KitEdges.Shape
const F := preload("res://town/kit/fence_stuff.gd") # a class name alone is no constant while its file is not loaded

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const IRON := Color(0.17, 0.17, 0.175, 0.26)
const BLACK := Color(0.12, 0.12, 0.125, 0.30)
const WHITE := Color(0.80, 0.80, 0.78, 0.26)
const RED := Color(0.70, 0.07, 0.05, 0.24)
const YELLOW := Color(0.88, 0.62, 0.05, 0.25)
const CONCRETE := Color(0.52, 0.51, 0.49, 0.45)
const WARM := Color(1.0, 0.72, 0.38)

const GAUGE := 1.52
const TOP := 0.02 # of the rubber plates above the road
const TRACK := 5.0 # metres of track in one piece
const LIFT := [0.0, 0.09, 0.17, 0.20] # how far the open track rises above the plates, piece by piece

## Width, depth and height of each kind with its usual options.
const SIZES := {"crossing_hut": Vector3(9.6, 8.0, 5.6), "crossing_boom": Vector3(7.0, 0.9, 7.0), "crossing_lights": Vector3(1.4, 0.7, 4.0), "height_portal": Vector3(0.7, 0.3, 3.2),
	"crossing_plates": Vector3(8.0, 3.4, 0.03), "wood_stop": Vector3(6.2, 2.6, 3.2), "info_board": Vector3(3.2, 0.5, 3.3), "earth_heap": Vector3(6.0, 4.0, 2.0), "concrete_blocks": Vector3(8.4, 0.9, 0.7)}


## One thing: what it is built of, and where its copies stand.
class Thing:
	var s := Shape.new() # wears the material of the fences
	var p := PropShape.new() # painted parts, signs and glass, as KitProps has them
	var flashes := [] # [place, colour, radius, strength, flashes a second, phase]
	var covers := [] # [x and z, from this height, to this one]
	var what := "prop"
	var shadows := true
	var places: Array[Transform3D] = []


var town: Town
var _fence: ShaderMaterial
var _picture: PropPrint
var _signs: KitSigns
var _made := {} # kind and options -> Thing


func _init(on: Town, fence: ShaderMaterial) -> void:
	town = on
	_fence = fence


static func ground(kind: String, options := {}) -> Vector3:
	assert(SIZES.has(kind), "no such thing: " + kind)
	var size: Vector3 = SIZES[kind]
	match kind:
		"crossing_plates":
			size.x = options.get("wide", 8.0) + 2.0 * options.get("long", 60.0)
		"crossing_boom":
			size.x = options.get("arm", 5.0) + 2.0
		"concrete_blocks":
			size.x = options.get("count", 4) * 2.1
	return size


func put(kind: String, place: Transform3D, options := {}) -> void:
	assert(SIZES.has(kind), "no such thing: " + kind)
	match kind:
		"concrete_blocks":
			_blocks(place, options)
		"crossing_plates":
			_crossing(place, options)
		_:
			_add(kind, place, options)


func _add(kind: String, place: Transform3D, options := {}, part_of := -1) -> void:
	var key := kind + _told(kind, options)
	if not _made.has(key):
		if not _picture:
			_picture = PropPrint.new(town)
			_signs = KitSigns.new(_picture)
			_picture.drawers = [self, _signs]
		_made[key] = call("_" + kind, options)
	var thing: Thing = _made[key]
	thing.places.append(place)
	var whole := town.taken.whole() if part_of < 0 else part_of
	for cover: Array in thing.covers:
		town.taken.note(thing.what, kind, Taken.patch(place, cover[0]), cover[1], cover[2], whole, options.get("level", 0))


## Only what a thing is built by, so that rows of a map with other words in them still share it.
static func _told(kind: String, options: Dictionary) -> String:
	var words: Array = {"crossing_boom": ["arm", "down"], "crossing_lights": ["blink"], "_plates": ["wide"], "_block": ["bare", "look"], "earth_heap": ["look"], "crossing_hut": ["dark"]}.get(kind, [])
	return " ".join(PackedStringArray(words.map(func(word: String) -> String: return "%s=%s" % [word, options.get(word, "")])))


func finish() -> void:
	if _made.is_empty():
		return
	var glass := Town.paint(Color(0.50, 0.60, 0.60, 0.20), 0.06)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var materials := {"solid": town.shader("kit_prop", {"noise": town.noise}), "print": town.shader("kit_print", {"noise": town.noise}), "glass": glass}
	for thing: Thing in _made.values():
		if thing.s._order:
			town.scatter(thing.s.mesh(), _fence, thing.places, thing.shadows, thing.p.seen, 0.0, false)
		var meshes := thing.p.meshes()
		for kind: String in meshes:
			town.scatter(meshes[kind], materials[kind], thing.places, thing.shadows and kind == "solid", thing.p.seen)
		for place in thing.places:
			for light: Array in thing.p.lights:
				town.omni(place * light[0], light[1], light[2], light[3], 85.0).light_volumetric_fog_energy = 0.15
		for halo: Array in thing.p.halos:
			town.halo(thing.places.map(func(place: Transform3D) -> Transform3D: return place * Transform3D(Basis.IDENTITY, halo[0])), halo[1], halo[2], halo[3], null, halo[4])
		for flash: Array in thing.flashes:
			_flash(thing.places, flash)
	_picture.show_on(materials.print, town)
	_made.clear()


## The lens and the glow round it.
func _flash(places: Array[Transform3D], flash: Array) -> void:
	for lens: bool in [true, false]:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * flash[2] * (2.0 if lens else 16.0)
		var material := town.shader("kit_fence_flash", {"colour": flash[1], "strength": flash[3] * (6.0 if lens else 1.0), "blink": flash[4], "phase": flash[5], "lens": lens})
		town.scatter(quad, material, places.map(func(place: Transform3D) -> Transform3D: return place * flash[0]), false, 0.0, 0.0, false)


# --- The railway crossing ---------------------------------------------------------------

## The keeper's hut: white boards laid level, one red band all round, a grey roof under snow.
func _crossing_hut(o: Dictionary) -> Thing:
	var thing := Thing.new()
	var s := thing.s
	var p := thing.p
	p.seen = 320.0
	const W := 3.0
	const D := 2.5
	const FLOOR := 0.62 # the hump it stands on
	const WALL := 2.55
	thing.covers = [[Rect2(-W - 0.1, -D - 0.1, W * 2.0 + 0.2, D * 2.0 + 0.2), 0.0, 4.8], [Rect2(0.7, D, 1.5, 1.3), 0.0, 1.2]]
	# The hump.
	s.brush(F.WHITE, F.SNOW, 0.05)
	var rings := [[1.75, -0.35], [1.55, 0.05], [1.32, 0.42], [1.13, FLOOR - 0.03], [0.9, FLOOR]]
	var base := -1
	for ring: Array in rings:
		for k in 25:
			var a := TAU * k / 24.0
			var square := pow(pow(absf(cos(a)), 4.0) + pow(absf(sin(a)), 4.0), -0.25)
			var i := s.point(Vector3(cos(a) * square * (W * ring[0] + 0.2), ring[1], -sin(a) * square * (D * ring[0] + 0.4)), Vector3(cos(a) * 0.45, 1.0, -sin(a) * 0.45), 1.0)
			if base < 0:
				base = i
	for r in rings.size() - 1:
		for k in 24:
			var i := base + r * 25 + k
			s.corners(i, i + 25, i + 26, i + 1)
	s.brush(Color(0.47, 0.46, 0.44), F.MINERAL, FLOOR + 0.2)
	s.box(Vector3(-W - 0.05, -1.6, -D - 0.05), Vector3(W + 0.05, FLOOR + 0.18, D + 0.05), Shape.UPRIGHT | Shape.TOP)
	# Walls: white, a red band, white.
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, FLOOR + 0.18, 0))
	var bands := [[0.0, 0.95, Color(0.84, 0.84, 0.82)], [0.95, 1.33, Color(0.66, 0.12, 0.09)], [1.33, WALL, Color(0.84, 0.84, 0.82)]]
	for band: Array in bands:
		s.brush(band[2], F.SIDING, WALL)
		s.box(Vector3(-W, band[0], -D), Vector3(W, band[1], D), Shape.UPRIGHT)
	# The gables stand on the two short sides.
	const RISE := 1.25
	s.brush(Color(0.84, 0.84, 0.82), F.SIDING, WALL + RISE)
	s.triangle(Vector3(W, WALL, D), Vector3(W, WALL + RISE, 0), Vector3(W, WALL, -D))
	s.triangle(Vector3(-W, WALL, -D), Vector3(-W, WALL + RISE, 0), Vector3(-W, WALL, D))
	s.brush(Color(0.72, 0.72, 0.70), F.PAINTED)
	for x: float in [-W, W]:
		for z: float in [-D, D]:
			s.block(Vector3(x, 0, z), Vector3(0.12, WALL, 0.12), Shape.UPRIGHT)
	# Roof: grey sheet, snow on it that has slid a little, white boards along the edges.
	var slope := Vector2(D, RISE).length()
	var lean := atan2(RISE, D)
	for side: float in [1.0, -1.0]:
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		s.frame = Transform3D(turn, Vector3(0, FLOOR + 0.18, 0)) * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0, WALL + RISE + 0.03, 0))
		s.brush(Color(0.42, 0.44, 0.46), F.PAINTED)
		s.box(Vector3(-W - 0.35, 0.0, 0.0), Vector3(W + 0.35, 0.05, slope + 0.48), Shape.ALL)
		s.far = false
		for i in 16: # standing seams that show where the snow has gone
			var x := -W - 0.35 + 0.42 * i + 0.1
			s.box(Vector3(x, 0.05, slope - 0.05), Vector3(x + 0.025, 0.08, slope + 0.48), Shape.UPRIGHT | Shape.TOP)
		s.far = true
		s.snow(Vector3(-W - 0.33, 0.05, -0.12), Vector3(W + 0.33, 0.05, slope + 0.30), 0.21, 14)
		s.brush(Color(0.80, 0.80, 0.78), F.PAINTED)
		for x: float in [-W - 0.38, W + 0.35]:
			s.box(Vector3(x, -0.13, 0.0), Vector3(x + 0.03, 0.05, slope + 0.48), Shape.ALL)
		s.brush(Color(0.64, 0.70, 0.75), F.ICE)
		s.frame = Transform3D(turn, Vector3(0, FLOOR + 0.18, 0))
		var eaves := Vector3(0, WALL + RISE + 0.03, 0) + Basis(Vector3.RIGHT, lean) * Vector3(0, 0, slope + 0.46)
		for i in 15:
			F.icicle(s, eaves + Vector3(s.dice.randf_range(-W, W), 0, 0), pow(s.dice.randf(), 2.0) * 0.45 + 0.06, 0.013)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, FLOOR + 0.18, 0))
	# A stove pipe with its hat.
	s.brush(Color(0.33, 0.31, 0.30), F.STEEL)
	s.turned(Vector3(-1.4, WALL + 0.5, -0.9), PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.10, 1.55)]), 9)
	s.turned(Vector3(-1.4, WALL + 2.12, -0.9), PackedVector2Array([Vector2(0.19, 0.0), Vector2(0.02, 0.12)]), 9)
	# Two windows, on the front and towards the road on the left; the door on the right of the front.
	p.at = Transform3D(Basis.IDENTITY, Vector3(0, FLOOR + 0.18, 0))
	var dark: bool = o.get("dark", false)
	_window(thing, Transform3D(Basis.IDENTITY, Vector3(-1.1, 1.45, D)), Vector2(1.5, 1.05), dark)
	for side: float in [-1.0, 1.0]:
		_window(thing, Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * W, 1.45, 0.4)), Vector2(1.1, 1.05), dark)
	p.box(Vector3(0.98, 2.08, 0.06), Vector3(1.45, 1.04, D + 0.01), Color(0.74, 0.74, 0.72, 0.4), 0.01)
	p.box(Vector3(0.84, 1.96, 0.06), Vector3(1.45, 1.00, D + 0.03), Color(0.36, 0.38, 0.40, 0.3), 0.01)
	p.box(Vector3(0.03, 0.14, 0.05), Vector3(1.12, 1.0, D + 0.08), ZINC)
	p.box(Vector3(1.3, 0.05, 0.75), Vector3(1.45, 2.32, D + 0.36), Color(0.42, 0.44, 0.46, 0.3))
	p.drift(Vector2(1.28, 0.72), Vector3(1.45, 2.34, D + 0.36), 0.15)
	for x: float in [0.85, 2.05]:
		p.bar(Vector3(x, 1.95, D), Vector3(x, 2.30, D + 0.62), 0.03, IRON)
	for k in 3: # iron steps
		p.box(Vector3(1.2, 0.04, 0.30), Vector3(1.45, -0.03 - k * 0.19, D + 0.32 + k * 0.30), IRON)
		p.drift(Vector2(1.1, 0.26), Vector3(1.45, -0.01 - k * 0.19, D + 0.32 + k * 0.30), 0.05, 4)
	for x: float in [0.85, 2.05]: # and a rail beside them
		p.bar(Vector3(x, -0.05, D + 0.32), Vector3(x, 0.95, D + 0.32), 0.035, IRON)
		p.bar(Vector3(x, 0.95, D + 0.05), Vector3(x, 0.95, D + 0.32), 0.035, IRON)
		p.bar(Vector3(x, 0.95, D + 0.32), Vector3(x, 0.40, D + 1.15), 0.035, IRON)
		p.bar(Vector3(x, 0.40, D + 1.15), Vector3(x, -0.9, D + 1.15), 0.035, IRON)
	p.box(Vector3(0.16, 0.08, 0.13), Vector3(0.78, 2.12, D + 0.08), IRON, 0.02)
	p.box(Vector3(0.11, 0.05, 0.09), Vector3(0.78, 2.06, D + 0.09), PropShape.lit(WARM, 14.0), 0.02)
	p.halo(Vector3(0.78, 2.05, D + 0.12), WARM, 2.6, 0.35)
	var name := _picture.cell("hut", Vector2(360, 72), func(pen: PropPrint, size: Vector2) -> void:
		pen.plate(Rect2(Vector2.ZERO, size), Color(0.86, 0.86, 0.84), 4.0, Color(0.10, 0.12, 0.16), 4)
		pen.write("ПЕРЕЕЗД", Vector2(size.x * 0.5, 53), 48, Color(0.08, 0.10, 0.14), 0.5, size.x * 0.88))
	p.face(name, Vector2(1.25, 0.25), Vector3(-1.1, 2.26, D + 0.03))
	# The grey cupboard with the relays, and a fire board.
	p.at = Transform3D.IDENTITY
	p.box(Vector3(0.95, 1.55, 0.55), Vector3(W + 1.15, 0.95, 1.2), Color(0.44, 0.47, 0.48, 0.3), 0.02)
	p.box(Vector3(1.0, 1.2, 0.6), Vector3(W + 1.15, -0.4, 1.2), CONCRETE)
	p.drift(Vector2(0.95, 0.55), Vector3(W + 1.15, 1.73, 1.2), 0.17)
	p.box(Vector3(0.012, 1.4, 0.01), Vector3(W + 1.15, 0.97, 1.48), IRON)
	thing.covers.append([Rect2(W + 0.65, 0.9, 1.0, 0.6), 0.0, 1.9])
	if not dark:
		p.light(Vector3(0.0, 2.1, D + 1.5), WARM, 5.0, 9.0)
	return thing


## A white frame, a lit pane with half a curtain, light falling out.
static func _window(thing: Thing, place: Transform3D, size: Vector2, dark: bool) -> void:
	var s := thing.s
	var before := s.frame
	s.frame = before * place
	var half := size * 0.5
	if dark:
		s.brush(Color(0.10, 0.11, 0.13), F.PAINTED)
	else:
		s.brush(Color(1.0, 0.74, 0.42), F.GLOW)
		s.ledge = 1.5
	s.box(Vector3(-half.x, -half.y, 0.0), Vector3(half.x, half.y, 0.012), Shape.FRONT) # brighter towards the sill
	if not dark:
		s.brush(Color(0.92, 0.60, 0.36), F.GLOW) # the curtains
		s.ledge = 0.75
		for side: float in [-1.0, 1.0]:
			for k in 3:
				var x := side * (half.x - 0.07 - k * 0.085)
				s.box(Vector3(x - 0.035, -half.y, 0.012), Vector3(x + 0.035, half.y, 0.018), Shape.FRONT)
	thing.p.moved(place, func() -> void:
		var p := thing.p
		const FRAME := Color(0.78, 0.78, 0.76, 0.36)
		for side: float in [-1.0, 1.0]:
			p.box(Vector3(0.09, size.y + 0.18, 0.07), Vector3(side * (half.x + 0.04), 0, 0.025), FRAME)
			p.box(Vector3(size.x + 0.18, 0.09, 0.07), Vector3(0, side * (half.y + 0.04), 0.025), FRAME)
		p.box(Vector3(0.05, size.y, 0.05), Vector3(size.x * 0.12, 0, 0.025), FRAME)
		p.box(Vector3(size.x + 0.26, 0.04, 0.16), Vector3(0, -half.y - 0.10, 0.07), FRAME)
		p.drift(Vector2(size.x + 0.22, 0.13), Vector3(0, -half.y - 0.08, 0.08), 0.07, 4)
		if not dark:
			p.halo(Vector3(0, 0, 0.25), WARM, 4.2, 0.22))
	s.frame = before


## Boom on a post with its counterweight; the arm reaches along -X, over the lane of whoever comes
## towards its front. `down` 0 to 1, `arm` in metres.
func _crossing_boom(o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.what = "post"
	var p := thing.p
	p.seen = 220.0
	var arm: float = o.get("arm", 5.0)
	var down: float = o.get("down", 0.0)
	thing.covers = [[Rect2(-0.35, -0.45, 1.0, 0.9), 0.0, 1.6]]
	if down > 0.6:
		thing.covers.append([Rect2(-arm - 0.4, 0.2, arm, 0.2), 0.7, 1.4])
	p.box(Vector3(0.85, 1.7, 0.75), Vector3(0, -0.72, 0), CONCRETE, 0.02)
	p.drift(Vector2(0.84, 0.74), Vector3(0, 0.12, 0), 0.10)
	# The box with the drive, its door and its handle.
	p.box(Vector3(0.50, 0.92, 0.42), Vector3(0, 0.60, -0.02), Color(0.46, 0.49, 0.50, 0.28), 0.025)
	p.box(Vector3(0.40, 0.70, 0.012), Vector3(0, 0.60, 0.196), Color(0.40, 0.43, 0.44, 0.28), 0.004)
	p.box(Vector3(0.04, 0.10, 0.03), Vector3(0.14, 0.62, 0.21), IRON)
	p.box(Vector3(0.56, 0.05, 0.48), Vector3(0, 1.08, -0.02), Color(0.40, 0.43, 0.44, 0.28), 0.01)
	p.drift(Vector2(0.54, 0.46), Vector3(0, 1.10, -0.02), 0.13)
	p.tube([Vector3(0, 0.92, 0.10), Vector3(0, 0.92, 0.36)], [0.055], IRON, 10)
	var bands := maxi(roundi(arm / 0.5), 2)
	var stripes := _picture.cell("boom %d" % bands, Vector2(bands * 40, 16), func(pen: PropPrint, size: Vector2) -> void:
		for k in bands: # slanted, as on the real ones
			pen.draw_rect(Rect2(k * 40.0, 0, 40, size.y), Color(0.76, 0.05, 0.04) if k % 2 == 0 else Color(0.88, 0.88, 0.86)))
	p.moved(Transform3D(Basis(Vector3.BACK, deg_to_rad(lerpf(-84.0, 0.0, down))), Vector3(0, 0.92, 0.30)), func() -> void:
		p.snow = 0.5
		p.box(Vector3(0.9, 0.16, 0.05), Vector3(0.05, 0, 0), Color(0.60, 0.61, 0.60, 0.28), 0.01)
		# Two irons on the short end, with the weights between them.
		for z: float in [-0.09, 0.09]:
			p.box(Vector3(0.95, 0.07, 0.02), Vector3(0.60, 0, z), IRON)
		for k in 3:
			p.box(Vector3(0.14, 0.34 - k * 0.03, 0.15), Vector3(0.62 + k * 0.155, 0, 0), Color(0.30, 0.30, 0.31, 0.32), 0.012)
		var from := -0.40
		for part in 2: # it gets thinner towards its end
			var long: float = arm * [0.55, 0.45][part]
			var high: float = [0.16, 0.115][part]
			var centre := Vector3(from - long * 0.5, 0, 0)
			p.box(Vector3(long, high, 0.05), centre, WHITE, 0.008)
			var cut := roundi(bands * [0.55, 0.45][part])
			var start := 0 if part == 1 else bands - cut
			for turn: float in [0.0, PI]:
				p.turned(turn, p.face.bind(Rect2(stripes.position + Vector2(start * 40.0, 0), Vector2(cut * 40.0, 16)), Vector2(long, high * 0.92), Vector3(0, 0, 0.027)), centre)
			from -= long
		p.box(Vector3(0.03, 0.14, 0.07), Vector3(from, 0, 0), RED)
		p.snow = 0.0
		for k in 3: # small red lamps along it, burning only when it is down
			var x: float = -0.4 - arm * [0.30, 0.62, 0.97][k]
			p.box(Vector3(0.10, 0.10, 0.10), Vector3(x, 0.12, 0), BLACK, 0.02)
			var on := down > 0.6
			for z: float in [-0.052, 0.052]:
				p.box(Vector3(0.07, 0.07, 0.01), Vector3(x, 0.12, z), PropShape.lit(Color(1.0, 0.07, 0.03), 12.0) if on else Color(0.30, 0.02, 0.02, 0.10), 0.004)
			if on:
				p.halo(Vector3(x, 0.12, 0.10), Color(1.0, 0.08, 0.03), 1.6, 0.45))
	p.snow = 0.45
	return thing


## Two round lamps on a black plate, the moon-white one below them, and the white cross with its red edge.
## `blink`: the train is coming, the red ones take turns.
func _crossing_lights(o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.what = "post"
	thing.covers = [[Rect2(-0.25, -0.25, 0.5, 0.5), 0.0, 4.0]]
	var p := thing.p
	p.seen = 260.0
	p.box(Vector3(0.6, 1.3, 0.6), Vector3(0, -0.55, 0), CONCRETE, 0.02)
	p.drift(Vector2(0.58, 0.58), Vector3(0, 0.10, 0), 0.08)
	for k in 7: # the post is ringed black and white
		p.lathe([0.055, 0.1 + k * 0.3, 0.055, 0.4 + k * 0.3], WHITE if k % 2 else BLACK, 10)
	p.lathe([0.055, 2.2, 0.055, 3.85, 0.001, 3.88], ZINC, 10)
	# The plate has a white rim, and every lamp a hood.
	p.moved(Transform3D(Basis.IDENTITY, Vector3(0, 2.62, 0.09)), func() -> void:
		p.box(Vector3(1.10, 0.46, 0.03), Vector3.ZERO, WHITE, 0.012)
		p.box(Vector3(1.03, 0.39, 0.035), Vector3(0, 0, 0.003), BLACK, 0.012)
		p.box(Vector3(0.40, 0.40, 0.03), Vector3(0, -0.40, 0), WHITE, 0.012)
		p.box(Vector3(0.34, 0.35, 0.035), Vector3(0, -0.40, 0.003), BLACK, 0.012)
		p.drift(Vector2(1.08, 0.07), Vector3(0, 0.23, 0), 0.06, 4)
		p.snow = 0.7
		for spot: Array in [[Vector3(-0.31, 0, 0), 0.115, Color(0.25, 0.015, 0.015, 0.08)], [Vector3(0.31, 0, 0), 0.115, Color(0.25, 0.015, 0.015, 0.08)], [Vector3(0, -0.40, 0), 0.10, Color(0.42, 0.44, 0.46, 0.08)]]:
			var r: float = spot[1]
			p.moved(Transform3D(Basis.IDENTITY, spot[0]), func() -> void:
				p.box(Vector3(r * 1.9, r * 1.9, 0.16), Vector3(0, 0, -0.08), BLACK, 0.03)
				p.disc(r, Vector3(0, 0, 0.026), spot[2], 0.02, 16)
				var rows := []
				for z: float in [0.02, 0.24]:
					var row := PackedVector3Array()
					for k in 11:
						var a := PI * (1.12 - 1.24 * k / 10.0)
						row.append(Vector3(cos(a) * r * 1.10, sin(a) * r * 1.10 - (z - 0.02) * 0.18, z))
					rows.append(row)
				p.skin(rows, BLACK))
		p.snow = 0.45)
	var blinks: bool = o.get("blink", false)
	if blinks:
		for k in 2:
			thing.flashes.append([Transform3D(Basis.IDENTITY, Vector3([-0.31, 0.31][k], 2.62, 0.135)), Color(1.0, 0.07, 0.03), 0.11, 1.0, 0.75, k * 0.5])
	else:
		thing.flashes.append([Transform3D(Basis.IDENTITY, Vector3(0, 2.22, 0.135)), Color(0.72, 0.84, 1.0), 0.095, 0.55, 0.5, 0.0])
	# One track: one cross.
	var cross := _picture.cell("cross", Vector2(300, 48), func(pen: PropPrint, size: Vector2) -> void:
		pen.plate(Rect2(Vector2.ZERO, size), Color(0.76, 0.05, 0.04), 3.0)
		pen.plate(Rect2(Vector2.ONE * 9.0, size - Vector2.ONE * 18.0), Color(0.90, 0.90, 0.88), 1.0))
	for k in 2:
		var turn := Transform3D(Basis(Vector3.BACK, [0.48, -0.48][k]), Vector3(0, 3.32, 0.085 + k * 0.012))
		p.moved(turn, func() -> void:
			p.box(Vector3(1.20, 0.185, 0.010), Vector3.ZERO, ZINC)
			p.face(cross, Vector2(1.20, 0.19), Vector3(0, 0, 0.0065)))
	var stop := _picture.cell("stop", Vector2(256, 90), func(pen: PropPrint, size: Vector2) -> void:
		pen.plate(Rect2(Vector2.ZERO, size), Color(0.90, 0.90, 0.88), 6.0, Color(0.03, 0.03, 0.035), 5)
		pen.write("СТОП", Vector2(size.x * 0.5, 70), 70, Color(0.03, 0.03, 0.035), 0.5, size.x * 0.84, true))
	p.box(Vector3(0.70, 0.25, 0.012), Vector3(0, 1.72, 0.07), ZINC)
	p.face(stop, Vector2(0.70, 0.25), Vector3(0, 1.72, 0.079))
	p.drift(Vector2(0.68, 0.05), Vector3(0, 1.845, 0.07), 0.04, 4)
	return thing


## Not higher than this: the wires of the railway hang over the road.
func _height_portal(_o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.what = "post"
	thing.covers = [[Rect2(-0.15, -0.15, 0.3, 0.3), 0.0, 3.2]]
	var p := thing.p
	p.seen = 200.0
	p.tube([Vector3(0, -0.8, 0), Vector3(0, 3.18, 0)], [0.036], ZINC, 8)
	var face := _picture.cell("height", Vector2(190, 190), func(pen: PropPrint, size: Vector2) -> void:
		var c := size * 0.5
		_signs._round(pen, c, c.x, KitSigns.WHITE, KitSigns.RED, 0.15)
		pen.write("4,5", c + Vector2(-9, 24), 70, KitSigns.INK, 0.5, 0.0, true)
		pen.write("м", c + Vector2(57, 24), 36, KitSigns.INK, 0.5, 0.0, true)
		for way: float in [-1.0, 1.0]: # two black wedges that press on the number
			pen.shape([-0.17, -0.66 * way, 0.17, -0.66 * way, 0.0, -0.45 * way] if way > 0.0 else [0.17, 0.66, -0.17, 0.66, 0.0, 0.45], KitSigns.INK, c, c.x))
	p.moved(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.80, 0.05)), p.lathe.bind([0.001, -0.01, 0.345, -0.01, 0.345, 0.01], ZINC, 18))
	p.face(face, Vector2(0.70, 0.70), Vector3(0, 2.80, 0.063))
	p.drift(Vector2(0.30, 0.05), Vector3(0, 3.13, 0.045), 0.05, 4)
	return thing


## The whole way across: plates on the road, then the open track to both sides.
func _crossing(place: Transform3D, options: Dictionary) -> void:
	var whole := town.taken.whole()
	var wide: float = options.get("wide", 8.0)
	_add("_plates", place, {"wide": wide}, whole)
	# On the road the rails lie as deep as its surface, beside it on top of their gravel.
	for side: float in [-1.0, 1.0]:
		for i in ceili(options.get("long", 60.0) / TRACK):
			var from := wide * 0.5 + 0.9 + i * TRACK
			var a := Vector3(side * from, LIFT[mini(i, 3)] * options.get("lift", 1.0), 0)
			var b := Vector3(side * (from + TRACK), LIFT[mini(i + 1, 3)] * options.get("lift", 1.0), 0)
			_add("_track", place * KitEdges._between(a, b, TRACK), {}, whole)


static func _rail(s: Shape, from: float, to: float) -> void:
	for z: float in [-GAUGE * 0.5 - 0.036, GAUGE * 0.5 + 0.036]:
		s.brush(Color(0.4, 0.4, 0.4), F.RAIL)
		s.extrude(PackedVector2Array([Vector2(z + 0.010, -0.13), Vector2(z + 0.010, -0.035), Vector2(z + 0.036, -0.028), Vector2(z + 0.036, -0.006), Vector2(z + 0.028, 0.0), Vector2(z - 0.028, 0.0), Vector2(z - 0.036, -0.006), Vector2(z - 0.036, -0.028), Vector2(z - 0.010, -0.035), Vector2(z - 0.010, -0.13)]), from, to)


func __plates(o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.shadows = false
	var s := thing.s
	var half: float = o.wide * 0.5 + 0.9
	thing.p.seen = 160.0
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.008, 0))
	_rail(s, -half, half)
	s.frame = Transform3D.IDENTITY
	const HEAD := 0.036
	var inner := GAUGE * 0.5 - 0.065 # room for the flanges of the wheels
	var outer := GAUGE * 0.5 + 2.0 * HEAD + 0.012
	s.brush(Color(0.20, 0.20, 0.205), F.RUBBER)
	for field: Array in [[-inner, inner], [outer, outer + 0.72], [-outer - 0.72, -outer]]:
		s.box(Vector3(-half, -0.2, field[0]), Vector3(half, TOP, field[1]), Shape.TOP | Shape.UPRIGHT)
	# The grooves: black, wet, with packed snow in them here and there.
	s.brush(Color(0.10, 0.10, 0.10), F.RUBBER)
	for z: float in [-GAUGE * 0.5 - 0.09, GAUGE * 0.5 - 0.07]:
		s.box(Vector3(-half, -0.05, z), Vector3(half, -0.045 + TOP, z + 0.16), Shape.TOP)
	# Steel edges, and a strip of worn concrete where the asphalt begins.
	s.brush(Color(0.36, 0.31, 0.28), F.RUBBER + F.HALF_MORE)
	for side: float in [-1.0, 1.0]:
		var z := side * (outer + 0.72)
		s.box(Vector3(-half, -0.1, minf(z, z + side * 0.03)), Vector3(half, TOP + 0.002, maxf(z, z + side * 0.03)), Shape.TOP | Shape.UPRIGHT)
		s.brush(Color(0.44, 0.43, 0.41), F.RUBBER + F.HALF_MORE)
		s.box(Vector3(-half + 0.5, -0.1, minf(z + side * 0.03, z + side * 0.38)), Vector3(half - 0.5, 0.012, maxf(z + side * 0.03, z + side * 0.38)), Shape.TOP)
		s.brush(Color(0.36, 0.31, 0.28), F.RUBBER + F.HALF_MORE)
	# A bar of trodden snow at both ends says where the plates stop.
	for x: float in [-half + 0.12, half - 0.12]:
		s.brush(F.GREY_SNOW, F.SNOW, 0.02)
		s.box(Vector3(x - 0.12, -0.1, -inner), Vector3(x + 0.12, TOP + 0.035, inner), Shape.TOP | Shape.UPRIGHT)
	return thing


## Five metres of single track: a bank of gravel under snow, sleepers that show here and there.
func __track(_o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.shadows = false
	thing.covers = [[Rect2(-TRACK * 0.5, -1.4, TRACK, 2.8), 0.0, 0.25]]
	var s := thing.s
	thing.p.seen = 260.0
	var half := TRACK * 0.5
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, TOP + 0.008, 0))
	_rail(s, -half, half)
	s.frame = Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0))
	s.brush(Color(0.35, 0.33, 0.31), F.GROUND)
	s.extrude(PackedVector2Array([Vector2(3.6, -1.9), Vector2(1.75, -0.16), Vector2(1.45, -0.09), Vector2(1.0, -0.075), Vector2(0.0, -0.085), Vector2(-1.0, -0.075), Vector2(-1.45, -0.09), Vector2(-1.75, -0.16), Vector2(-3.6, -1.9)]), -half, half, 8, true, PackedFloat32Array(), PackedFloat32Array([0.7, 0.62, 0.55, 0.50, 0.58, 0.50, 0.55, 0.62, 0.7]))
	for i in 9:
		var x := -half + (i + 0.5) * TRACK / 9.0 + s.dice.randf_range(-0.02, 0.02)
		s.brush(Color(0.55, 0.54, 0.51).darkened(s.dice.randf_range(0.0, 0.2)), F.MINERAL, 0.0)
		s.box(Vector3(x - 0.13, -0.2, -1.35), Vector3(x + 0.13, -0.052 + s.dice.randf_range(-0.008, 0.008), 1.35), Shape.TOP | Shape.UPRIGHT)
		s.brush(Color(0.36, 0.30, 0.26), F.RUSTY)
		for z: float in [-GAUGE * 0.5 - 0.036, GAUGE * 0.5 + 0.036]:
			s.box(Vector3(x - 0.09, -0.1, z - 0.15), Vector3(x + 0.09, -0.035, z + 0.15), Shape.TOP | Shape.UPRIGHT)
	return thing


# --- Beside the road ------------------------------------------------------------------------

## Brown posts and rafters, a lean-to roof, glass at the back: the stop of the villages.
func _wood_stop(_o: Dictionary) -> Thing:
	var thing := Thing.new()
	var s := thing.s
	var p := thing.p
	p.seen = 260.0
	const W := 2.1
	const BACK := -0.85
	const FRONT := 0.75
	thing.covers = [[Rect2(-W - 0.2, BACK - 0.2, W * 2.0 + 0.4, FRONT - BACK + 0.4), 0.0, 2.9], [Rect2(W + 0.75, 0.75, 0.2, 0.2), 0.0, 3.0]]
	var brown := Color(0.42, 0.26, 0.16)
	s.brush(Color(0.52, 0.51, 0.49), F.MINERAL, 0.15)
	s.box(Vector3(-W - 0.25, -1.6, BACK - 0.25), Vector3(W + 0.25, 0.12, FRONT + 0.45), Shape.UPRIGHT | Shape.TOP)
	s.brush(F.WHITE, F.SNOW, 0.03)
	s.snow(Vector3(-W - 0.2, 0.12, FRONT + 0.05), Vector3(W + 0.2, 0.12, FRONT + 0.42), 0.07, 8, F.GREY_SNOW)
	var high := func(z: float) -> float: return lerpf(2.25, 2.62, (z - BACK) / (FRONT - BACK)) # the roof falls to the back
	for x: float in [-W, -W / 3.0, W / 3.0, W]:
		for z: float in [BACK, FRONT]:
			if z == FRONT and absf(x) < W:
				continue
			s.brush(brown.darkened(s.dice.randf_range(0.0, 0.12)), F.TIMBER + F.HALF_MORE, 2.3)
			s.block(Vector3(x, 0.12, z), Vector3(0.14, high.call(z) - 0.12, 0.14), Shape.UPRIGHT)
	s.brush(brown.darkened(0.1), F.TIMBER, 0.3)
	for z: float in [BACK, FRONT]:
		s.box(Vector3(-W - 0.3, high.call(z) - 0.02, z - 0.07), Vector3(W + 0.3, high.call(z) + 0.14, z + 0.07))
	for side: float in [-1.0, 1.0]: # braces under the front beam
		s.rod(PackedVector3Array([Vector3(side * W, 1.95, FRONT), Vector3(side * (W - 0.55), 2.62, FRONT)]), 0.055, 4)
	# Rafters, the boards on them, and the snow.
	var slope := atan2(high.call(FRONT) - high.call(BACK), FRONT - BACK)
	s.frame = Transform3D(Basis(Vector3.RIGHT, -slope), Vector3(0, high.call(0.0) + 0.15, 0))
	for i in 6:
		var x := -W + i * W * 0.4
		s.brush(brown.darkened(0.15), F.TIMBER + F.HALF_MORE, 0.3)
		s.box(Vector3(x - 0.035, 0.0, BACK - 0.35), Vector3(x + 0.035, 0.11, FRONT + 0.5), Shape.ALL - Shape.TOP)
	for i in 9:
		s.brush(brown.lerp(Color(0.52, 0.33, 0.20), s.dice.randf()), F.TIMBER)
		var z := BACK - 0.4 + i * 0.283
		s.box(Vector3(-W - 0.4, 0.11, z), Vector3(W + 0.4, 0.135, z + 0.272), Shape.ALL - Shape.TOP)
	s.brush(Color(0.36, 0.23, 0.17), F.PAINTED)
	s.box(Vector3(-W - 0.42, 0.135, BACK - 0.42), Vector3(W + 0.42, 0.165, FRONT + 0.57))
	s.box(Vector3(-W - 0.42, 0.02, FRONT + 0.545), Vector3(W + 0.42, 0.165, FRONT + 0.575))
	s.snow(Vector3(-W - 0.40, 0.165, BACK - 0.40), Vector3(W + 0.40, 0.165, FRONT + 0.55), 0.24, 11)
	s.frame = Transform3D.IDENTITY
	s.brush(Color(0.64, 0.70, 0.75), F.ICE)
	for i in 9:
		F.icicle(s, Vector3(s.dice.randf_range(-W, W), high.call(FRONT + 0.57) + 0.15, FRONT + 0.60), s.dice.randf_range(0.06, 0.26))
	# Boards to the knee, glass above them; the ends are half closed.
	for k in 3:
		s.brush(brown.lerp(Color(0.50, 0.32, 0.19), s.dice.randf()), F.TIMBER, 0.6)
		var y := 0.20 + k * 0.17
		s.box(Vector3(-W, y, BACK - 0.02), Vector3(W, y + 0.155, BACK + 0.015), Shape.FRONT | Shape.BACK | Shape.TOP)
		for side: float in [-1.0, 1.0]:
			s.box(Vector3(side * W - 0.018, y, BACK), Vector3(side * W + 0.018, y + 0.155, FRONT), Shape.ENDS | Shape.TOP)
	s.brush(brown, F.TIMBER, 2.0)
	for y: float in [0.72, 2.12]:
		s.box(Vector3(-W, y, BACK - 0.04), Vector3(W, y + 0.07, BACK + 0.04))
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(side * W - 0.04, 0.72, BACK), Vector3(side * W + 0.04, 0.79, FRONT))
	for k in 3:
		p.glass(Vector2(W * 2.0 / 3.0 - 0.14, 1.33), Vector3((k - 1) * W * 2.0 / 3.0, 1.455, BACK))
	for side: float in [-1.0, 1.0]:
		p.turned(PI * 0.5, p.glass.bind(Vector2(FRONT - BACK - 0.14, 1.45), Vector3.ZERO), Vector3(side * W, 1.52, (FRONT + BACK) * 0.5))
	# The bench, worn pale.
	for k in 3:
		s.brush(Color(0.55, 0.37, 0.23), F.TIMBER)
		s.box(Vector3(-1.75, 0.55, BACK + 0.14 + k * 0.13), Vector3(1.15, 0.59, BACK + 0.255 + k * 0.13))
	s.brush(brown.darkened(0.2), F.TIMBER + F.HALF_MORE)
	for x: float in [-1.55, -0.3, 0.95]:
		s.box(Vector3(x - 0.05, 0.12, BACK + 0.16), Vector3(x + 0.05, 0.55, BACK + 0.48), Shape.UPRIGHT)
	p.lathe([0.16, 0.12, 0.19, 0.78, 0.15, 0.78, 0.14, 0.60, 0.001, 0.60], Color(0.22, 0.25, 0.22, 0.32), 10, Vector3(1.62, 0, BACK + 0.42))
	p.cap(0.15, Vector3(1.62, 0.62, BACK + 0.42), 0.12, 8)
	# A lamp under the roof that somebody has not changed for years.
	const DIM := Color(1.0, 0.80, 0.52)
	p.box(Vector3(0.62, 0.06, 0.12), Vector3(0, 2.36, -0.1), Color(0.5, 0.5, 0.48, 0.3), 0.01)
	p.box(Vector3(0.56, 0.03, 0.09), Vector3(0, 2.325, -0.1), PropShape.lit(DIM, 7.0), 0.01)
	p.halo(Vector3(0, 2.3, 0.0), DIM, 3.4, 0.22)
	p.light(Vector3(0, 1.95, 0.1), DIM, 5.0, 7.0)
	# The timetable inside, and the yellow sign with the bus on it.
	var table := _picture.cell("hours", Vector2(120, 160), func(pen: PropPrint, size: Vector2) -> void:
		pen.plate(Rect2(Vector2.ZERO, size), Color(0.84, 0.84, 0.81))
		pen.draw_rect(Rect2(8, 8, size.x - 16, 24), Color(0.10, 0.25, 0.55))
		for k in 12:
			for i in 4:
				pen.draw_rect(Rect2(10 + i * 26, 42 + k * 9, 16 + (k * 7 + i * 5) % 7, 3), Color(0.25, 0.25, 0.28)))
	p.face(table, Vector2(0.42, 0.56), Vector3(1.40, 1.50, BACK + 0.03))
	p.box(Vector3(0.44, 0.58, 0.012), Vector3(1.40, 1.50, BACK + 0.02), ZINC)
	p.tube([Vector3(W + 0.85, -0.8, 0.85), Vector3(W + 0.85, 3.0, 0.85)], [0.034], ZINC, 8)
	var bus := _picture.cell("bus", Vector2(128, 190), _draw_bus)
	for turn: float in [0.0, PI]:
		p.turned(turn, p.face.bind(bus, Vector2(0.50, 0.74), Vector3(0, 0, 0.012)), Vector3(W + 0.85, 2.60, 0.90 if turn == 0.0 else 0.89))
	p.drift(Vector2(0.48, 0.05), Vector3(W + 0.85, 2.97, 0.895), 0.05, 4)
	return thing


func _draw_bus(pen: PropPrint, size: Vector2) -> void:
	const INK := Color(0.03, 0.03, 0.035)
	pen.plate(Rect2(Vector2.ZERO, size), Color(0.90, 0.66, 0.05), 6.0, INK, 3)
	var c := Vector2(size.x * 0.5, 62)
	pen.plate(Rect2(c - Vector2(46, 32), Vector2(92, 56)), INK, 8.0)
	for k in 3:
		pen.draw_rect(Rect2(c + Vector2(-40 + k * 27, -24), Vector2(23, 22)), Color(0.90, 0.66, 0.05))
	for x: float in [-24.0, 24.0]:
		pen.draw_circle(c + Vector2(x, 24), 11, INK)
		pen.draw_circle(c + Vector2(x, 24), 4, Color(0.90, 0.66, 0.05))
	pen.write("АВТОБУС", Vector2(size.x * 0.5, 126), 24, INK, 0.5, size.x * 0.86, true)
	for k in 3:
		pen.draw_rect(Rect2(16, 142 + k * 13, size.x - 32 - k * 14, 5), INK)


## What is being built here, for whom and until when, on yellow.
func _info_board(_o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.what = "post"
	thing.covers = [[Rect2(-1.25, -0.2, 0.2, 0.4), 0.0, 3.2], [Rect2(1.05, -0.2, 0.2, 0.4), 0.0, 3.2], [Rect2(-1.6, -0.1, 3.2, 0.2), 1.0, 3.2]]
	var p := thing.p
	p.seen = 260.0
	for x: float in [-1.15, 1.15]:
		p.box(Vector3(0.09, 4.0, 0.09), Vector3(x, 1.2, -0.07), ZINC)
		p.box(Vector3(0.45, 1.0, 0.45), Vector3(x, -0.35, -0.07), CONCRETE, 0.03)
		p.drift(Vector2(0.44, 0.44), Vector3(x, 0.15, -0.07), 0.10)
		p.bar(Vector3(x, 1.7, -0.1), Vector3(x, -0.3, -1.2), 0.06, ZINC)
	p.box(Vector3(3.1, 2.05, 0.03), Vector3(0, 2.15, -0.005), Color(0.42, 0.42, 0.41, 0.3))
	for y: float in [1.45, 2.85]:
		p.box(Vector3(3.0, 0.06, 0.05), Vector3(0, y, -0.045), ZINC)
	p.face(_picture.cell("works", Vector2(620, 410), _draw_works), Vector2(3.1, 2.05), Vector3(0, 2.15, 0.014))
	p.drift(Vector2(3.08, 0.09), Vector3(0, 3.175, -0.005), 0.09, 6)
	return thing


func _draw_works(pen: PropPrint, size: Vector2) -> void:
	const INK := Color(0.03, 0.03, 0.035)
	pen.plate(Rect2(Vector2.ZERO, size), Color(0.90, 0.68, 0.06), 6.0, INK, 5)
	pen.write("ИНФОРМАЦИОННЫЙ ЩИТ", Vector2(size.x * 0.5, 50), 38, INK, 0.5, size.x * 0.9, true)
	pen.draw_rect(Rect2(24, 64, size.x - 48, 4), INK)
	pen.write("СТРОИТЕЛЬСТВО ПУТЕПРОВОДА", Vector2(size.x * 0.5, 112), 33, INK, 0.5, size.x * 0.9, true)
	pen.write("и подъездов к нему", Vector2(size.x * 0.5, 146), 28, INK, 0.5)
	var rows := [["Заказчик:", "Дирекция дорог"], ["Подрядчик:", "СМУ «Дорожник»"], ["Начало работ:", "март 2025"], ["Окончание:", "декабрь 2027"]]
	for i in rows.size():
		pen.write(rows[i][0], Vector2(30, 196 + i * 40), 27, INK)
		pen.write(rows[i][1], Vector2(250, 196 + i * 40), 27, INK, 0.0, 340.0, true)
	pen.write("ПРИНОСИМ ИЗВИНЕНИЯ ЗА НЕУДОБСТВА", Vector2(size.x * 0.5, 378), 30, INK, 0.5, size.x * 0.9, true)


## Dug up, tipped out and frozen. The snow has only stayed where it is not too steep.
func _earth_heap(o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.p.seen = 260.0
	thing.covers = [[Rect2(-2.6, -1.6, 5.2, 3.2), 0.0, 1.4]]
	var s := thing.s
	var look: int = o.get("look", 0)
	s.dice.seed = 31 + look
	var rough := FastNoiseLite.new()
	rough.seed = 40 + look
	rough.frequency = 0.55
	const N := 34
	const M := 24
	var points := PackedVector3Array()
	var tips := [Vector3(-0.9 + look * 0.4, 2.05, 0.1), Vector3(1.1, 1.55, -0.2), Vector3(-2.0, 0.75, 0.3)] # two lorry loads, and what rolled off
	for j in M + 1:
		for i in N + 1:
			var p := Vector2(lerpf(-3.3, 3.3, float(i) / N), lerpf(-2.4, 2.4, float(j) / M))
			var y := -0.25
			for tip: Vector3 in tips:
				y = maxf(y, tip.y - (p - Vector2(tip.x, tip.z)).length() * 0.92 + 0.16 * rough.get_noise_2d(p.x * 1.3, p.y * 1.3))
			y += (rough.get_noise_2d(p.x * 3.1, p.y * 3.1) * 0.17 + absf(rough.get_noise_2d(p.x * 7.0, p.y * 7.0)) * 0.11) * clampf(y + 0.35, 0.0, 1.0)
			if i in [0, N] or j in [0, M]:
				y = -1.2
			points.append(Vector3(p.x, y, p.y))
	s.brush(Color(0.42, 0.35, 0.29), F.GROUND)
	var base := -1
	for j in M + 1:
		for i in N + 1:
			var here := j * (N + 1) + i
			var across := points[j * (N + 1) + mini(i + 1, N)] - points[j * (N + 1) + maxi(i - 1, 0)]
			var along := points[mini(j + 1, M) * (N + 1) + i] - points[maxi(j - 1, 0) * (N + 1) + i]
			# The wind came from behind: there it is white, and the front is bare.
			var k := s.point(points[here], along.cross(across), clampf(0.62 - points[here].z * 0.13, 0.0, 1.0))
			if base < 0:
				base = k
	for j in M:
		for i in N:
			var k := base + j * (N + 1) + i
			s.corners(k, k + 1, k + N + 2, k + N + 1)
	for i in 26: # lumps that lie where they rolled
		var a := s.dice.randf() * TAU
		var at := Vector2(cos(a) * s.dice.randf_range(1.6, 3.1), sin(a) * s.dice.randf_range(1.2, 2.2))
		var r := s.dice.randf_range(0.06, 0.21)
		var y := -0.02
		for tip: Vector3 in tips:
			y = maxf(y, tip.y - (at - Vector2(tip.x, tip.z)).length() * 0.92)
		s.frame = Transform3D(Basis.from_euler(Vector3(s.dice.randf(), s.dice.randf() * TAU, s.dice.randf())).scaled(Vector3(1.0, 0.75, 1.0)), Vector3(at.x, y + r * 0.35, at.y))
		s.colour = Color(0.40, 0.34, 0.29).lerp(Color(0.52, 0.50, 0.48), s.dice.randf())
		s.open = 0.45
		s.turned(Vector3.ZERO, PackedVector2Array([Vector2(r * 0.4, -r * 0.8), Vector2(r, -r * 0.2), Vector2(r * 0.85, r * 0.5), Vector2(0.0, r * 0.8)]), 5)
	s.frame = Transform3D.IDENTITY
	return thing


## A row of low blocks along X. count; bare, without the paint; slope, metres up for each metre along X.
func _blocks(place: Transform3D, options: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([roundi(place.origin.x), roundi(place.origin.z), options.get("seed", 1)])
	var count: int = options.get("count", 4)
	var whole := town.taken.whole()
	for i in count:
		var x := (i - (count - 1) * 0.5) * 2.1
		var lean := atan(options.get("slope", 0.0))
		var at := Transform3D(Basis(Vector3.UP, dice.randfn(0.0, 0.025)) * Basis(Vector3.BACK, lean), Vector3(x, x * tan(lean) + dice.randf_range(-0.03, 0.0), dice.randfn(0.0, 0.03)))
		var red: bool = i % 2 == 0
		_add("_block", place * at, {"bare": options.get("bare", false), "look": int(red), "level": options.get("level", 0)}, whole)


func __block(o: Dictionary) -> Thing:
	var thing := Thing.new()
	thing.covers = [[Rect2(-1.0, -0.25, 2.0, 0.5), 0.0, 0.62]]
	var s := thing.s
	thing.p.seen = 200.0
	s.dice.seed = 60 + o.look
	const HIGH := 0.60
	const HALF := 1.0
	var profile := PackedVector2Array([Vector2(0.24, -0.3), Vector2(0.24, 0.16), Vector2(0.17, 0.30), Vector2(0.14, HIGH - 0.02), Vector2(0.12, HIGH), Vector2(-0.12, HIGH), Vector2(-0.14, HIGH - 0.02), Vector2(-0.17, 0.30), Vector2(-0.24, 0.16), Vector2(-0.24, -0.3)])
	var paints := [Color(0.60, 0.59, 0.57), Color(0.55, 0.55, 0.53)]
	if not o.bare:
		paints = [Color(0.76, 0.75, 0.73), Color(0.64, 0.13, 0.10)]
	s.brush(paints[o.look], F.PAINTED + F.HALF_MORE if not o.bare else F.MINERAL, HIGH)
	if not o.bare: # chips show concrete, not rust
		s.stuff = F.MINERAL
	s.extrude(profile, -HALF, HALF)
	for side: float in [-1.0, 1.0]: # its ends, in three strips
		for k in 4:
			var low := profile[k]
			var up := profile[k + 1]
			var x := side * HALF
			if side > 0.0:
				s.quad(Vector3(x, low.y, low.x), Vector3(x, up.y, up.x), Vector3(x, up.y, -up.x), Vector3(x, low.y, -low.x))
			else:
				s.quad(Vector3(x, low.y, -low.x), Vector3(x, up.y, -up.x), Vector3(x, up.y, up.x), Vector3(x, low.y, low.x))
	s.brush(Color(0.36, 0.30, 0.27), F.RUSTY)
	for x: float in [-0.55, 0.55]: # the loops a crane takes them by
		s.rod(PackedVector3Array([Vector3(x - 0.07, HIGH - 0.02, 0), Vector3(x - 0.05, HIGH + 0.09, 0), Vector3(x + 0.05, HIGH + 0.09, 0), Vector3(x + 0.07, HIGH - 0.02, 0)]), 0.008, 4)
	s.snow(Vector3(-HALF, HIGH, -0.125), Vector3(HALF, HIGH, 0.125), 0.10, 7)
	s.drift(-HALF - 0.05, HALF + 0.05, 0.22, 0.20, 5, F.GREY_SNOW)
	return thing
