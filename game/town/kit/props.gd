class_name KitProps
extends RefCounted
## The single things that stand along the streets: lamp posts, gates, signs, screens,
## shelters. Things of the same kind and options share one mesh, written out by finish().

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const CAST := Color(0.36, 0.365, 0.37, 0.30)
const IRON := Color(0.13, 0.13, 0.135, 0.24)
## What stands on a post, for the list of taken ground; the rest is "prop".
const POSTS := ["sign", "zebra_pair", "drum", "keep_right", "chevron", "chevron_board", "direction_board", "gantry", "traffic_light", "billboard", "totem", "metro_m", "street_clock", "flags"]
const LAMPS := ["lamp_led", "lamp_fat", "lamp_twin", "lamp_both", "lamp_mast", "lamp_lantern", "lamp_lantern_twin", "lamp_portal"]
## These come in several shapes or pictures; which one depends on where it stands.
const VARIED := {"snow_heap": 4, "totem": 10, "bus_stop": 10, "advert_column": 10, "billboard": 5}

var town: Town

var _picture: PropPrint
var _kinds := {} # what -> Callable(options) -> PropShape
var _made := {} # key -> [PropShape, places]


func _init(on: Town) -> void:
	town = on
	_picture = PropPrint.new(town)
	_picture.drawers = [PropYard.new(_picture), PropCourt.new(_picture), KitSigns.new(_picture), PropAdverts.new(_picture)]
	for group: Object in _picture.drawers:
		_kinds.merge(group.kinds())


## The place stands on the ground and the front of the thing looks along its +Z.
func put(what: String, place: Transform3D, options := {}) -> void:
	assert(_kinds.has(what), "no such thing: " + what)
	options = picked(what, place, options)
	_add(what + str(options), place, _kinds[what].bind(options))
	var whole := town.taken.whole()
	for part: Array in outlines(what, options):
		town.taken.note(kind_of(what), what, Taken.patch(place, part[0]), part[1], part[2], whole)


## The options of a thing at a place, with its look chosen.
static func picked(what: String, place: Transform3D, options: Dictionary) -> Dictionary:
	if VARIED.has(what) and not ["pick", "theme", "advert"].any(func(told: String) -> bool: return options.has(told)):
		options = options.duplicate()
		options["pick"] = absi(roundi(place.origin.x * 7.0) + roundi(place.origin.z * 13.0)) % int(VARIED[what])
	return options


static func kind_of(what: String) -> String:
	if what in ["arched_porch", "office_door", "wall_pipe"]: # these belong to a house
		return "porch"
	if what in ["wicket", "colour_rail"]: # and these to a fence
		return "wall"
	return "snow" if what == "snow_heap" else ("post" if what in POSTS else "prop")


## What a thing will cover, see PropShape.outlines().
func outlines(what: String, options := {}) -> Array:
	var key := what + str(options)
	if not _made.has(key):
		_made[key] = [_kinds[what].call(options), []]
	return _made[key][0].outlines()


## A street lamp whose arm reaches along -X. Returns where its real light belongs.
func lamp(kind: String, place: Transform3D, colour: Color, dead := false) -> Vector3:
	town.taken.note("lamp", kind, foot(place), 0.0, 9.0)
	return place * _add("%s %s %s" % [kind, colour, dead], place, _lamp.bind(kind, colour, dead)).bulb


## The ground under a lamp post.
static func foot(place: Transform3D, grow := 0.0) -> PackedVector2Array:
	return Taken.patch(place, Rect2(-0.3, -0.3, 0.6, 0.6).grow(grow))


func _add(key: String, place: Transform3D, make: Callable) -> PropShape:
	if not _made.has(key):
		_made[key] = [make.call(), []]
	_made[key][1].append(place)
	return _made[key][0]


func finish() -> void:
	var glass := Town.paint(Color(0.55, 0.66, 0.68, 0.16), 0.06)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var materials := {"solid": town.shader("kit_prop", {"noise": town.noise}), "print": town.shader("kit_print", {"noise": town.noise}), "glass": glass}
	var halos := {}
	for one: Array in _made.values():
		var shape: PropShape = one[0]
		if not one[1]: # only asked how much ground it takes
			continue
		var meshes := shape.meshes()
		for kind: String in meshes:
			town.scatter(meshes[kind], materials[kind], one[1], shape.shadows and kind == "solid", shape.seen)
		for place: Transform3D in one[1]:
			for halo: Array in shape.halos:
				halos.get_or_add(halo.slice(1), []).append(place * Transform3D(Basis.IDENTITY, halo[0]))
			for light: Array in shape.lights:
				# Without this the fog shows a bright ball around the lamp in front of the screen.
				town.omni(place * light[0], light[1], light[2], light[3], 85.0).light_volumetric_fog_energy = 0.15
	for how: Array in halos:
		town.halo(halos[how], how[0], how[1], how[2], null, how[3])
	_picture.show_on(materials.print, town)
	_made.clear()


# --- Street lamps ----------------------------------------------------------------------

func _lamp(kind: String, colour: Color, dead: bool) -> PropShape:
	var s := PropShape.new()
	s.seen = 260.0
	s.snow = 0.4
	s.metal = 0.2
	match kind:
		"lamp_led":
			s.lathe([0.17, 0.0, 0.17, 0.03, 0.095, 0.05, 0.09, 0.9], ZINC, 10)
			s.tube([Vector3(0, 0.05, 0), Vector3(0, 4.5, 0), Vector3(0, 8.35, 0), Vector3(-0.10, 8.72, 0), Vector3(-0.42, 8.93, 0), Vector3(-1.35, 8.99, 0)], [0.085, 0.07, 0.052, 0.042, 0.034, 0.03], ZINC, 10)
			s.box(Vector3(0.10, 0.34, 0.02), Vector3(0, 0.85, 0.085), CAST, 0.005)
			_flat_head(s, Vector3(-1.62, 8.99, 0), colour, dead)
		"lamp_fat", "lamp_twin", "lamp_both":
			_fat_post(s)
			if kind == "lamp_twin":
				for low: float in [0.0, 1.15]:
					_arm(s, 9.55 - low, 1.9 - low * 0.3)
					_flat_head(s, Vector3(-2.15 + low * 0.3, 10.13 - low, 0), colour, dead)
			else:
				for way in (2 if kind == "lamp_both" else 1):
					s.turned(PI * way, func() -> void:
						_arm(s, 9.6, 1.9)
						_cobra(s, Vector3(-2.3, 10.20, 0), colour, dead))
		"lamp_mast":
			_mast(s, colour, dead)
		"lamp_lantern", "lamp_lantern_twin":
			_lantern(s, colour, dead, kind == "lamp_lantern_twin")
		"lamp_portal":
			s.seen = 160.0
			s.box(Vector3(0.05, 0.26, 0.20), Vector3(-0.02, 0, 0), IRON)
			s.box(Vector3(0.20, 0.05, 0.05), Vector3(-0.12, 0.05, 0), IRON)
			s.moved(Transform3D(Basis(Vector3.BACK, 0.45), Vector3(-0.28, 0, 0)), func() -> void:
				s.box(Vector3(0.24, 0.15, 0.36), Vector3.ZERO, IRON, 0.03)
				_lens(s, Vector3(0.19, 0.012, 0.30), Vector3(0, -0.079, 0), colour, dead, 1.7, 0.45))
		_:
			assert(false, "no such lamp: " + kind)
	return s


## The glowing glass, and where the light comes from if it is the first.
func _lens(s: PropShape, size: Vector3, centre: Vector3, colour: Color, dead: bool, halo := 5.2, strength := 0.55) -> void:
	s.box(size, centre, Color(0.16, 0.17, 0.18, 0.05) if dead else PropShape.lit(colour, 26.0), minf(size.y * 0.45, 0.03))
	if s.bulb == Vector3.ZERO:
		s.bulb = s.at * (centre - Vector3(0, 0.12, 0))
	if not dead:
		s.halo(centre, colour, halo, strength)


func _flat_head(s: PropShape, centre: Vector3, colour: Color, dead: bool) -> void:
	s.moved(Transform3D(Basis(Vector3.BACK, -0.09), centre), func() -> void:
		s.box(Vector3(0.66, 0.07, 0.28), Vector3.ZERO, CAST, 0.03)
		s.box(Vector3(0.24, 0.05, 0.20), Vector3(0.12, 0.05, 0), CAST, 0.02)
		_lens(s, Vector3(0.44, 0.02, 0.21), Vector3(-0.07, -0.038, 0), colour, dead))


func _cobra(s: PropShape, tip: Vector3, colour: Color, dead: bool) -> void:
	s.moved(Transform3D(Basis(Vector3.BACK, -0.06) * Basis.from_scale(Vector3(1.0, 0.62, 1.0)), tip),
		s.tube.bind([Vector3(0.45, 0, 0), Vector3(0.28, 0.01, 0), Vector3(0.02, 0.02, 0), Vector3(-0.26, 0.01, 0), Vector3(-0.42, -0.01, 0), Vector3(-0.46, -0.01, 0)], [0.05, 0.12, 0.175, 0.17, 0.09, 0.01], CAST, 10))
	_lens(s, Vector3(0.40, 0.09, 0.22), tip + Vector3(-0.08, -0.08, 0), colour, dead)


func _arm(s: PropShape, from: float, reach: float) -> void:
	s.tube([Vector3(0, from - 0.2, 0), Vector3(-0.05, from + 0.05, 0), Vector3(-0.35, from + 0.38, 0), Vector3(-0.95, from + 0.55, 0), Vector3(-reach, from + 0.60, 0)], [0.05, 0.047, 0.042, 0.036, 0.03], CAST, 8)
	s.tube([Vector3(0, from - 0.55, 0), Vector3(-0.7, from + 0.49, 0)], [0.015], CAST, 5)


## Grey tapered post on a fat ribbed foot, as on all the big streets.
func _fat_post(s: PropShape) -> void:
	s.lathe([0.33, 0.0, 0.33, 0.14, 0.29, 0.17, 0.27, 0.24], CAST, 16)
	s.lathe([0.255, 0.24, 0.235, 1.05], CAST, 20, Vector3.ZERO, false, true, 0.13)
	s.lathe([0.27, 1.05, 0.29, 1.09, 0.29, 1.16, 0.25, 1.19, 0.19, 1.28, 0.17, 1.55, 0.195, 1.58, 0.195, 1.66, 0.14, 1.70, 0.12, 2.0, 0.10, 6.0, 0.072, 9.65, 0.085, 9.67, 0.085, 9.78, 0.001, 9.86], CAST, 14)


func _mast(s: PropShape, colour: Color, dead: bool) -> void:
	s.seen = 480.0
	s.box(Vector3(1.6, 0.5, 1.6), Vector3(0, 0.15, 0), Color(0.52, 0.51, 0.49, 0.45), 0.04)
	s.lathe([0.42, 0.4, 0.42, 0.46, 0.31, 0.48, 0.27, 6.0, 0.265, 6.0, 0.21, 14.0, 0.20, 14.0, 0.13, 24.6, 0.16, 24.6, 0.16, 25.1, 0.03, 25.15, 0.02, 26.2], ZINC, 12)
	var ring := PackedVector3Array()
	for k in 17:
		ring.append(Vector3(cos(k * TAU / 16.0) * 1.05, 24.4, sin(k * TAU / 16.0) * 1.05))
	s.tube(ring, [0.05], ZINC, 5)
	s.bulb = Vector3(0, 23.9, 0)
	for k in 8:
		s.turned(k * TAU / 8.0, func() -> void:
			s.bar(Vector3(0, 24.4, 0), Vector3(-1.05, 24.4, 0), 0.05, ZINC)
			s.moved(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-1.38, 24.28, 0)), func() -> void:
				s.box(Vector3(0.62, 0.20, 0.44), Vector3.ZERO, CAST, 0.05)
				s.box(Vector3(0.50, 0.02, 0.36), Vector3(0, -0.105, 0), Color(0.16, 0.17, 0.18, 0.05) if dead else PropShape.lit(colour, 26.0))))
	if not dead:
		for k in 4:
			s.halo(Vector3(0, 24.2, 0) + Vector3(1.3, 0, 0).rotated(Vector3.UP, k * TAU / 4.0), colour, 7.5, 0.5)


## Short black post in the old manner, with one lantern or two.
func _lantern(s: PropShape, colour: Color, dead: bool, two: bool) -> void:
	s.seen = 170.0
	s.lathe([0.22, 0.0, 0.22, 0.10, 0.17, 0.13, 0.15, 0.42, 0.18, 0.45, 0.18, 0.50, 0.09, 0.58, 0.075, 0.92, 0.10, 0.95, 0.10, 1.0, 0.055, 1.05, 0.045, 2.45, 0.075, 2.48, 0.075, 2.54, 0.04, 2.58], IRON, 10)
	var spots := [Vector3(0, 2.62, 0)]
	if two:
		spots = [Vector3(-0.48, 2.62, 0), Vector3(0.48, 2.62, 0)]
		s.tube([Vector3(-0.48, 2.60, 0), Vector3(-0.44, 2.42, 0), Vector3(-0.2, 2.40, 0), Vector3(0, 2.56, 0), Vector3(0.2, 2.40, 0), Vector3(0.44, 2.42, 0), Vector3(0.48, 2.60, 0)], [0.022], IRON, 6)
	for spot: Vector3 in spots:
		s.moved(Transform3D(Basis.IDENTITY, spot), func() -> void:
			s.lathe([0.03, 0.0, 0.11, 0.05, 0.12, 0.08], IRON, 6, Vector3.ZERO, false, true)
			s.lathe([0.105, 0.08, 0.165, 0.46], Color(0.22, 0.23, 0.24, 0.06) if dead else PropShape.lit(colour, 5.0), 6, Vector3.ZERO, false, true)
			for k in 6:
				var f := Vector3(cos(k * TAU / 6.0), 0, -sin(k * TAU / 6.0))
				s.bar(f * 0.112 + Vector3(0, 0.07, 0), f * 0.172 + Vector3(0, 0.47, 0), 0.016, IRON)
			s.lathe([0.21, 0.45, 0.215, 0.49, 0.12, 0.60, 0.06, 0.65, 0.06, 0.71, 0.025, 0.73, 0.001, 0.86], IRON, 6, Vector3.ZERO, false, true)
			s.lathe([0.205, 0.49, 0.17, 0.58, 0.08, 0.66, 0.05, 0.69], PropShape.SNOW, 10, Vector3.ZERO, true)
			if not dead:
				s.halo(Vector3(0, 0.28, 0), colour, 2.6, 0.42))
	s.bulb = Vector3(spots[0].x, 2.60, 0)


# --- For looking at --------------------------------------------------------------------------

func demo() -> Array:
	var stand := func(x: float, z: float, turn := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z))
	var left := PI * 0.5 # looks at the road from its left side
	var right := -PI * 0.5
	var side_lamps := ["lamp_led", "lamp_fat", "lamp_twin", "lamp_lantern", "lamp_lantern_twin"]
	for i in side_lamps.size():
		lamp(side_lamps[i], stand.call(6.0 + i * 0.4, 30.0 - i * 7.0), Town.SODIUM if i % 2 else Town.WHITE_LED)
	lamp("lamp_both", stand.call(-9.0, 8.0), Town.SODIUM)
	lamp("lamp_mast", stand.call(-30.0, -30.0), Town.WHITE_LED)
	lamp("lamp_portal", stand.call(6.0, 40.0), Town.SODIUM)
	put("boom_gate", stand.call(6.0, -20.0), {"open": true, "arm": 4.2, "stripe": "grey"})
	put("gate_leaves", stand.call(9.6, -22.0), {"width": 5.0})
	put("boom_gate", stand.call(-5.0, -22.0), {"arm": 4.0})
	put("playground", stand.call(-13.0, -32.0, left))
	for spot: Vector2 in [Vector2(-7.5, -26.0), Vector2(-7.0, -36.5), Vector2(6.2, -26.5), Vector2(6.0, -31.0)]:
		town.omni(lamp("lamp_lantern", stand.call(spot.x, spot.y), Town.WHITE_LED.lerp(Town.SODIUM, 0.35)), Color(1.0, 0.85, 0.66), 14.0, 13.0)
	put("bench", stand.call(-6.0, -29.0, left))
	put("carpet_bar", stand.call(-7.0, -40.0, left))
	put("clothes_line", stand.call(-9.0, -44.0, left))
	put("bin_shelter", stand.call(7.0, -36.0, right))
	put("skip", stand.call(6.5, -44.0, right))
	put("manhole", stand.call(2.4, -28.0))
	put("drum", stand.call(-4.6, -60.0))
	put("chevron", stand.call(-6.0, -61.0), {"way": "both"})
	put("chevron_board", stand.call(-8.0, -62.0), {"way": "left"})
	put("keep_right", stand.call(5.0, -60.0))
	put("direction_board", stand.call(8.0, -64.0))
	var faces := ["speed_60", "no_stopping", "main_road", "give_way", "bus_stop", "parking", "no_entry", "zebra"]
	for i in faces.size():
		put("sign", stand.call(5.2 + 1.3 * (i % 4), -72.0 - 5.0 * (i / 4)), {"face": faces[i]})
	for i in 4:
		put("sign", stand.call(-5.2 - 1.3 * i, -74.0), {"face": ["children", "hump", "slippery", "speed_20"][i], "more": ["keep_both", "one_way", "right_only", "straight_only"].slice(i, i + 1)})
	put("zebra_pair", stand.call(0.0, -88.0))
	put("traffic_light", stand.call(5.0, -94.0), {"arm": 6.0, "zebra": true})
	put("traffic_light", stand.call(-5.0, -92.0), {"state": "red", "board": true})
	put("traffic_light", stand.call(-7.5, -92.0), {"state": "green", "count": "07"})
	put("gantry", stand.call(0.0, -125.0), {"width": 16.0})
	put("billboard", stand.call(9.0, -165.0, -0.25), {"theme": "red"})
	put("billboard", stand.call(-12.0, -180.0, 0.25), {"theme": "blue", "legs": 2})
	put("totem", stand.call(6.0, -150.0))
	put("advert_column", stand.call(-6.5, -150.0))
	put("street_clock", stand.call(5.6, -156.0, 0.2))
	put("bus_stop", stand.call(6.6, -205.0, right))
	put("kiosk", stand.call(-9.0, -208.0, 0.9))
	put("metro_m", stand.call(-6.0, -216.0, 0.4))
	put("parapet_stair", stand.call(-9.0, -224.0))
	put("petrol", stand.call(18.0, -245.0, right * 0.7), {"theme": "red"})
	put("petrol", stand.call(-20.0, -262.0, left * 0.7), {"theme": "green"})
	put("bollards", stand.call(-6.0, -290.0, left), {"count": 7})
	put("planter", stand.call(6.0, -286.0, right))
	put("flags", stand.call(9.0, -296.0, right * 0.5))
	for i in 4:
		put("snow_heap", stand.call(-6.4 if i % 2 else 6.4, -300.0 - i * 5.0, left), {"pick": i})
	return [["lamps", Vector3(0, 1.15, 44), Vector3(4, 4.2, 20)], ["lamp_feet", Vector3(2, 1.15, 27), Vector3(7.5, 1.6, 14)],
		["gate", Vector3(1.8, 1.15, -11), Vector3(8.2, 1.9, -21)], ["boom_shut", Vector3(1.0, 1.15, -14), Vector3(-6, 1.0, -24)],
		["playground", Vector3(1.0, 1.15, -28), Vector3(-12, 1.5, -32)], ["bins", Vector3(-1.5, 1.15, -30), Vector3(6.5, 1.0, -40)],
		["drum", Vector3(-1.8, 1.15, -50), Vector3(-4.6, 1.2, -60)], ["signs", Vector3(1.8, 1.15, -62), Vector3(6.5, 2.0, -73)],
		["more_signs", Vector3(-1.8, 1.15, -62), Vector3(-7.0, 2.4, -74)],
		["lights", Vector3(1.8, 1.15, -78), Vector3(-0.5, 3.4, -94)], ["gantry", Vector3(1.8, 1.15, -100), Vector3(0, 5.2, -125)],
		["screens", Vector3(1.8, 1.15, -138), Vector3(0, 4.0, -170)], ["posters", Vector3(1.8, 1.15, -141), Vector3(3.0, 1.8, -156)],
		["bus_stop", Vector3(1.8, 1.15, -194), Vector3(5.6, 1.5, -205)], ["kiosk", Vector3(1.8, 1.15, -199), Vector3(-8.5, 1.8, -212)],
		["stair", Vector3(-1.8, 1.15, -213), Vector3(-9, 0.8, -222)], ["petrol", Vector3(1.8, 1.15, -224), Vector3(16, 3.0, -247)], ["petrol_green", Vector3(1.8, 1.15, -236), Vector3(-19, 3.0, -262)],
		["square", Vector3(1.8, 1.15, -280), Vector3(0, 1.5, -302)], ["heaps", Vector3(1.8, 1.15, -292), Vector3(1.0, 1.0, -306)], ["mast", Vector3(1.8, 1.15, 4), Vector3(-26, 13, -30)]]
