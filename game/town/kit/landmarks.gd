class_name KitLandmarks
extends RefCounted
## The silhouettes a local steers by: towers at the ends of the avenues, the
## gate of the cemetery, the house on legs, the station and its pylons.
## `place` is the middle of a landmark's front at the ground, +Z looks to the
## street. With a real outline (options.ring, flat world x/z) the walls follow that,
## at the height options.base; an empty place (IDENTITY) is then worked out from the
## outline, with its front towards options.front if that is given.

const CREAM := Color(0.75, 0.68, 0.54)
const WHITE := Color(0.74, 0.73, 0.69)
const BEIGE := Color(0.66, 0.58, 0.46)
const GREY := Color(0.42, 0.41, 0.39)
const CONCRETE := Color(0.40, 0.39, 0.37)
const IRON := Color(0.10, 0.10, 0.11)
const BRONZE := Color(0.17, 0.13, 0.09)
const GOLD := Color(0.72, 0.50, 0.16)
const ROOF_GREEN := Color(0.12, 0.30, 0.20)
const FLOOD := Color(1.0, 0.78, 0.50)
const RED := Color(1.0, 0.06, 0.03)

var town: Town
var _stone: ShaderMaterial
var _far_stone: ShaderMaterial
var _iron: ShaderMaterial
var _copies := {} # kind -> places of things that may stand in several spots
var _beacons := [[], []] # steady, blinking
var _glows: Array[Transform3D] = []
var _cold: Array[Transform3D] = []
var _far_iron: ShaderMaterial


func _init(on: Town) -> void:
	town = on
	_stone = _solid({})
	_iron = _solid({"gloss": 0.45, "metal": 0.4, "streaks": 0.2, "cover": 0.4})
	_far_stone = _solid({}, "_far")
	_far_iron = _solid({"gloss": 0.45, "streaks": 0.2, "cover": 0.4}, "_far")


## `reach` is "" for what drowns in the haze like everything else, "_far" for what
## looks out of it because it is tall.
func _solid(values: Dictionary, reach := "") -> ShaderMaterial:
	return _made("solid", values, reach)


func _wall(values: Dictionary, reach := "") -> ShaderMaterial:
	return _made("wall", values, reach)


func _made(what: String, values: Dictionary, reach: String) -> ShaderMaterial:
	var all := {"noise": town.noise}.merged(values)
	if reach == "_far":
		all.sight = town.plan.map.view()
	return town.shader("kit_mark_%s%s" % [what, reach], all)


## What stands on the ground, as x and z of the place and how tall.
const FEET := {"cemetery_gate": [[Rect2(-49, -9.4, 42, 12), 7.0], [Rect2(7, -9.4, 36, 12), 7.0], [Rect2(-6.9, -0.6, 1.2, 1.2), 5.0], [Rect2(-3.6, -0.6, 1.2, 1.2), 5.0], [Rect2(2.4, -0.6, 1.2, 1.2), 5.0], [Rect2(5.7, -0.6, 1.2, 1.2), 5.0], [Rect2(-13.9, -54.9, 21.8, 21.8), 20.0], [Rect2(8.8, -53.7, 7.4, 7.4), 30.0]], # with the church behind it
	"red_gate": [[Rect2(-3.6, -0.9, 1.7, 1.8), 7.4], [Rect2(1.9, -0.9, 1.7, 1.8), 7.4]], "light_mast": [[Rect2(-1.8, -1.8, 3.6, 3.6), 28.0]], "crane": [[Rect2(-2.5, -2.5, 5, 5), 46.0]],
	"pylon": [[Rect2(-2.5, -2.5, 5, 5), 20.0]], "vase_office": [[Rect2(-15, -15, 30, 30), 56.0]]}

const KINDS := ["nordstar", "spire_tower", "legs_house", "cemetery_gate", "hyatt", "vase_office", "twin_towers", "station", "yar", "azhur", "footbridge", "pylon", "light_mast", "crane", "red_gate", "horses"]


func put(what: String, place: Transform3D, options := {}) -> void:
	var whole := town.taken.whole()
	if options.has("ring"):
		town.taken.note("house", what, options.ring, 0.0, 99.0, whole)
	for foot: Array in FEET.get(what, []):
		town.taken.note("house", what, Taken.patch(place, foot[0]), 0.0, foot[1], whole)
	match what:
		"nordstar": _nordstar(place, options)
		"spire_tower": _spire_tower(place, options)
		"legs_house": _legs_house(place, options)
		"cemetery_gate": _cemetery_gate(place, options)
		"hyatt": _hyatt(place, options)
		"vase_office": _vase_office(place)
		"twin_towers": _twin_towers(place)
		"station": _station(place, options)
		"yar": _yar(place, options)
		"azhur": _azhur(place, options)
		"footbridge": _footbridge(place, options)
		"pylon", "light_mast", "crane", "red_gate": _copies.get_or_add(what, []).append(place)
		"horses":
			# The two groups are mirror images; a mirrored place would turn faces inside out.
			_copies.get_or_add("horse_left" if options.get("side", 1.0) < 0.0 else "horse_right", []).append(place)
		_: push_error("no landmark called " + what)


## Writes out what is repeated.
func finish() -> void:
	for what: String in _copies:
		var heap := KitMarkHeap.new()
		var glows := PackedVector3Array()
		match what:
			"pylon": glows = _pylon(heap)
			"light_mast": glows = _light_mast(heap)
			"crane": glows = _crane(heap)
			"red_gate":
				var trim := KitMarkHeap.new()
				glows = _red_gate(heap, trim)
				town.scatter(trim.mesh(), _stone, _copies[what], true, 400.0)
			"horse_left": _horse(heap, -1.0)
			"horse_right": _horse(heap, 1.0)
		var material: ShaderMaterial = {"light_mast": _iron, "crane": _far_iron, "red_gate": _solid({"joints": Vector2(0.26, 0.085)})}.get(what, _stone)
		town.scatter(heap.mesh(), material, _copies[what], what != "crane", {"light_mast": 700.0, "crane": 0.0}.get(what, 400.0))
		for place: Transform3D in _copies[what]:
			for glow in glows:
				if what == "crane":
					_beacon(place * glow)
				elif what == "light_mast":
					_cold.append(place * Transform3D(Basis.IDENTITY, glow))
				else:
					_glows.append(place * Transform3D(Basis.IDENTITY, glow))
					_light(place * (glow + Vector3(0, -0.6, 1.0)), FLOOD, 16.0, 16.0, 90.0)
	if _cold:
		_glow(_cold, Color(0.80, 0.90, 1.0), 7.0, 1.3)
	for blinks in 2:
		if _beacons[blinks]:
			_glow(_beacons[blinks], RED, 5.0, 1.6, 0.45 if blinks else 0.0)
	if _glows:
		town.halo(_glows, FLOOD, 3.0, 0.7)


## Lights that carry far. `size` is metres across, up close.
func _glow(places: Array, colour: Color, size: float, strength: float, blink := 0.0) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := town.shader("kit_mark_beacon", {"colour": colour, "strength": strength, "blink": blink})
	MeshKit.scatter(town, quad, material, places, false).extra_cull_margin = 16000.0


## Light on the ground and walls round about. Its own reflection in the windows is kept dim.
func _light(at: Vector3, colour: Color, energy: float, reach: float, seen_from: float) -> void:
	town.omni(at, colour, energy, reach, seen_from).light_specular = 0.15


func _beacon(at: Vector3, blinks := true) -> void:
	_beacons[int(blinks)].append(Transform3D(Basis.IDENTITY, at))


## One node of a landmark. Those seen from afar are never dropped.
func _show(heap: KitMarkHeap, material: Material, place: Transform3D, seen_from := 0.0) -> MeshInstance3D:
	var node := MeshKit.add(town.home(place.origin), heap.mesh(), material, place, 1, seen_from > 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if seen_from > 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = seen_from
	if seen_from == 0.0:
		node.extra_cull_margin = 16000.0
	return node


# --- Outlines ---------------------------------------------------------------------

## The smallest box round an outline: a place in the middle of its front side, and
## the size (width, depth). `front` is the way the front should look, if known.
static func fit(ring: PackedVector2Array, base: float, front := Vector2.ZERO) -> Array:
	var best := INF
	var found := []
	for i in ring.size():
		var along := (ring[(i + 1) % ring.size()] - ring[i]).normalized()
		if along == Vector2.ZERO:
			continue
		var side := Vector2(-along.y, along.x)
		var box := Rect2(Vector2(along.dot(ring[0]), side.dot(ring[0])), Vector2.ZERO)
		for p in ring:
			box = box.expand(Vector2(along.dot(p), side.dot(p)))
		if box.get_area() < best - 0.01:
			best = box.get_area()
			found = [along, side, box]
	var along: Vector2 = found[0]
	var side: Vector2 = found[1]
	var box: Rect2 = found[2]
	var middle := along * box.get_center().x + side * box.get_center().y
	var ways: Array[Vector2] = [side, -side, along, -along]
	var out := side
	if front != Vector2.ZERO:
		for way in ways:
			if way.dot(front) > out.dot(front):
				out = way
	elif box.size.x < box.size.y:
		out = along
	var size := box.size if absf(out.dot(side)) > 0.5 else Vector2(box.size.y, box.size.x)
	var at := middle + out * size.y * 0.5
	return [Transform3D(Basis.looking_at(Vector3(-out.x, 0, -out.y)), Vector3(at.x, base, at.y)), size]


func _stand(place: Transform3D, options: Dictionary) -> Transform3D:
	if place != Transform3D.IDENTITY:
		return place
	return fit(options.ring, options.get("base", 0.0), options.get("front", Vector2.ZERO))[0]


## An outline as seen from a place, with the right way round.
static func inside(ring: PackedVector2Array, place: Transform3D) -> PackedVector2Array:
	var back := place.affine_inverse()
	var out := PackedVector2Array()
	for p in ring:
		var q := back * Vector3(p.x, place.origin.y, p.y)
		out.append(Vector2(q.x, q.z))
	if Geometry2D.is_polygon_clockwise(out):
		out.reverse()
	return out


## Upright ribs against the walls over an outline, one at every bay.
func _ribs(heap: KitMarkHeap, ring: PackedVector2Array, low: float, high: float, bay: float, wide: float, deep: float) -> void:
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var long := a.distance_to(b)
		if long < bay * 0.7:
			continue
		var bays := int(maxf(1.0, roundf(long / bay)))
		var along := (b - a) / long
		var out := Vector2(along.y, -along.x)
		var turn := Basis.looking_at(Vector3(-out.x, 0, -out.y))
		for k in bays + 1:
			var at := a.lerp(b, float(k) / bays) + out * deep * 0.3
			heap.box(Vector3(at.x, (low + high) * 0.5, at.y), Vector3(wide, high - low, deep), turn)


# --- Towers -----------------------------------------------------------------------

## Nordstar Tower: a round glass drum between two slabs of different height, on a
## glass podium with slanted stone ribs. options: ring, base, front, text.
func _nordstar(place: Transform3D, options: Dictionary) -> void:
	var podium := KitMarkHeap.rect(78.0, 52.0, Vector2(0, -26.0))
	if options.has("ring"):
		place = _stand(place, options)
		podium = inside(options.ring, place)
	var tower: Vector2 = options.get("tower", _roomiest(podium))
	var shift := Transform3D(Basis.IDENTITY, Vector3(tower.x, 0, tower.y))
	var glass := KitMarkHeap.new()
	var stone := KitMarkHeap.new()
	glass.at = shift
	stone.at = shift
	const TOP := 172.0
	# The two slabs: white tiles and blue glass.
	glass.use(Color(0.60, 0.63, 0.66), 1.0)
	for slab: Array in [[-20.0, 20.0, 152.0], [19.5, 19.0, 138.0]]:
		var ring := KitMarkHeap.rect(slab[1], 25.0, Vector2(slab[0], -3.0))
		glass.flood(14.0, 1.0).walls(ring, 0.0, slab[2], 2.5)
		stone.use(Color(0.62, 0.64, 0.67)).flood(slab[2] - 9.0, 0.8).prism(ring, slab[2], slab[2] + 1.6, 0.25, true)
	var shaft := KitMarkHeap.rect(24.0, 20.0, Vector2(0, -8.0))
	glass.walls(shaft, 0.0, 162.0, 2.5)
	stone.prism(shaft, 162.0, 163.0, 0.2)
	_show(glass, _wall({"grid": Vector2(2.5, 4.0), "window": Vector4(0, 0.1, 0.92, 1.35), "frame_wide": 0.05, "frame": Color(0.5, 0.53, 0.56),
		"rib": Color(0.66, 0.68, 0.70), "rib_half": 0.34, "lit_share": 0.17, "lit_run": 4.0, "homes": 0.0, "lamps": 0.9, "panes": Vector2(1, 1),
		"flood_tint": Vector3(0.72, 0.84, 1.0), "flood_tall": 105.0, "sheen": 0.035, "glass": Vector3(0.018, 0.026, 0.038)}, "_far"), place)

	# The drum stands out in front of them.
	var drum := KitMarkHeap.new()
	drum.at = shift
	drum.use(Color(0.58, 0.64, 0.70), 1.0).flood(14.0, 1.1)
	const SIDES := 48
	var ring := KitMarkHeap.circle(13.4, SIDES, Vector2(0, 4.0))
	var arc := 13.4 * TAU / SIDES
	for i in SIDES:
		drum.wall(ring[i], ring[(i + 1) % SIDES], 0.0, TOP - 9.0, i * arc, (i + 1) * arc, 0.0)
	_show(drum, _wall({"grid": Vector2(arc, 4.0), "window": Vector4(0, 0.0, 0.70, 1.62), "frame_wide": 0.02, "frame": Color(0.4, 0.44, 0.5),
		"rib": Color(0.72, 0.76, 0.80), "rib_half": 0.15, "band": Color(0.50, 0.56, 0.62), "band_half": 0.36, "lit_share": 0.22, "lit_run": 6.0, "homes": 0.0, "panes": Vector2(1, 1),
		"flood_tint": Vector3(0.70, 0.84, 1.0), "flood_tall": 95.0, "sheen": 0.06, "glass": Vector3(0.018, 0.030, 0.045)}, "_far"), place)
	# The crown: a bright band behind fins, and a flat top.
	var middle := Vector3(0, 0, 4.0)
	stone.use(Color(0.60, 0.80, 1.0), 0.16).lathe(middle, PackedVector2Array([Vector2(12.7, TOP - 9.0), Vector2(12.7, TOP - 1.2)]), SIDES)
	stone.use(Color(0.62, 0.66, 0.70)).flood(TOP - 9.0, 2.0)
	stone.lathe(middle, PackedVector2Array([Vector2(13.4, TOP - 9.4), Vector2(14.3, TOP - 9.2), Vector2(14.3, TOP - 8.6), Vector2(12.6, TOP - 8.6)]), SIDES)
	stone.lathe(middle, PackedVector2Array([Vector2(12.7, TOP - 1.2), Vector2(14.4, TOP - 1.0), Vector2(14.4, TOP), Vector2(0, TOP)]), SIDES)
	for i in 24:
		var way := Vector2.from_angle(TAU * i / 24.0)
		stone.box(middle + Vector3(way.x * 13.6, TOP - 5.0, way.y * 13.6), Vector3(0.9, 8.4, 0.35), Basis(Vector3.UP, -TAU * i / 24.0))
	stone.use(IRON).flood(0, 0).block(Vector3(3, TOP, 2), Vector3(0.3, 9.0, 0.3))
	for top: Vector3 in [Vector3(3, TOP + 9.4, 2), Vector3(-29, 154.5, 8), Vector3(28.4, 140.5, 8)]:
		_beacon(place * (shift * top), false)
	_glow([place * shift * Transform3D(Basis.IDENTITY, Vector3(0, TOP - 5.0, 4.0))], Color(0.55, 0.78, 1.0), 46.0, 0.5)

	_podium(podium, place, options.get("text", "СЕВЕРНАЯ ЗВЕЗДА"))
	_show(stone, _far_stone, place)


## Three storeys of glass behind ribs of cream stone that lean out.
func _podium(ring: PackedVector2Array, place: Transform3D, text: String) -> void:
	const TALL := 13.5
	var glass := KitMarkHeap.new()
	glass.use(Color(0.40, 0.38, 0.35), 1.0).walls(ring, 0.0, TALL, 3.0)
	_show(glass, _wall({"grid": Vector2(3.0, 4.5), "window": Vector4(0, 0.0, 1.40, 2.05), "frame_wide": 0.04, "panes": Vector2(2, 1), "frame": Color(0.3, 0.3, 0.3),
		"lit_share": 0.72, "lit_run": 3.0, "homes": 0.0, "lamps": 0.95, "deep": 7.0, "hall": 0.35, "office_light": Vector3(1.0, 0.84, 0.62), "sheen": 0.03}), place, 700.0)
	var stone := KitMarkHeap.new()
	stone.use(CREAM).flood(0.0, 1.1)
	var longest := 0.0
	var sign_at := Transform3D.IDENTITY
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var long := a.distance_to(b)
		if long < 2.0:
			continue
		var along := (b - a) / long
		var out := Vector2(along.y, -along.x)
		var turn := Basis.looking_at(Vector3(-out.x, 0, -out.y))
		var many := maxi(1, roundi(long / 6.0))
		for k in many:
			var at := a.lerp(b, (k + 0.5) / many) + out * 0.9
			# Each leans out over the pavement and to one side.
			stone.box(Vector3(at.x, TALL * 0.5, at.y), Vector3(0.95, TALL + 1.4, 0.75), turn * Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, 0.13))
		if long * (1.0 + out.y) > longest:
			longest = long * (1.0 + out.y)
			var spot := (a + b) * 0.5 + out * 1.9
			sign_at = Transform3D(turn, Vector3(spot.x, TALL + 2.7, spot.y))
	stone.prism(ring, TALL, TALL + 1.7, 1.2, true)
	stone.prism(ring, 0.0, 0.8, 0.35)
	_show(stone, _solid({"flood_tall": 12.0, "joints": Vector2(1.4, 0.7)}), place, 700.0)
	if text:
		town.sign_text(text, place * sign_at, Color(0.80, 0.90, 1.0), 1.9)
	for x: float in [-1.0, 1.0]:
		_light(place * (sign_at * Vector3(x * 13.0, -10.3, 4.5)), Color(1.0, 0.86, 0.66), 26.0, 20.0, 90.0)


## The place in an outline with most room round it.
static func _roomiest(ring: PackedVector2Array) -> Vector2:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var best := 0.0
	var found := box.get_center()
	for x in 24:
		for y in 24:
			var at := box.position + box.size * Vector2(x + 0.5, y + 0.5) / 24.0
			if not Geometry2D.is_point_in_polygon(at, ring):
				continue
			var room := INF
			for i in ring.size():
				room = minf(room, at.distance_to(Geometry2D.get_closest_point_to_segment(at, ring[i], ring[(i + 1) % ring.size()])))
			if room > best:
				best = room
				found = at
	return found


## The beige tower like a wedding cake at Новая Башиловка. options: ring, base,
## front, tower (where the shaft stands in the outline).
func _spire_tower(place: Transform3D, options: Dictionary) -> void:
	var foot := KitMarkHeap.rect(84.0, 40.0, Vector2(0, -20.0))
	if options.has("ring"):
		place = _stand(place, options)
		foot = inside(options.ring, place)
	var box := Rect2(foot[0], Vector2.ZERO)
	for p in foot:
		box = box.expand(p)
	var tower: Vector2 = options.get("tower", Vector2(box.end.x - 24.0, box.end.y - 21.0))
	const LOW := 14.0
	const BAY := 3.1
	var shell := KitMarkHeap.new() # windows above the base
	var stone := KitMarkHeap.new()

	# An eight-storey office on the same base, stepping down from the tower.
	var side := -1.0 if tower.x > box.get_center().x else 1.0
	var reach := (tower.x - box.position.x if side < 0.0 else box.end.x - tower.x) - 19.0
	if reach > 14.0:
		for step: Array in [[1.0, 27.2, 27.0], [0.62, 33.8, 22.0]]:
			var wide: float = reach * step[0]
			var ring := KitMarkHeap.rect(wide, step[2], Vector2(tower.x + side * (16.0 + wide * 0.5), tower.y))
			shell.use(BEIGE, 1.0).flood(LOW, 0.8).walls(ring, LOW, step[1], BAY, LOW)
			stone.use(BEIGE).flood(LOW, 0.8)
			_ribs(stone, ring, LOW, step[1], BAY, 0.6, 0.4)
			stone.prism(ring, step[1], step[1] + 1.0, 0.5, true)

	# The shaft and its setbacks: [width, depth, from, to, cut corners].
	var tiers := [[37.0, 33.0, LOW, 63.5, 4.5], [31.0, 27.0, 63.5, 89.9, 3.5], [23.5, 20.5, 89.9, 106.4, 2.8], [16.5, 14.5, 106.4, 119.6, 2.2], [10.0, 9.0, 119.6, 128.0, 2.0]]
	for i in tiers.size():
		var t: Array = tiers[i]
		var ring := _notched(t[0], t[1], t[4], tower)
		var strength: float = [0.95, 1.25, 1.5, 1.8, 2.2][i]
		shell.use(BEIGE, 1.0).flood(t[2], strength).walls(ring, t[2], t[3], BAY, LOW)
		stone.use(BEIGE.lightened(0.12)).flood(t[2], strength)
		_ribs(stone, ring, t[2], t[3] + 1.6, BAY, 0.75, 0.55)
		stone.prism(ring, t[3] - 0.9, t[3], 0.75, true)
		stone.prism(ring, t[3], t[3] + 1.0, 0.35)
		# Small obelisks on the corners of every terrace.
		if i > 0:
			stone.use(WHITE)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var below: Array = tiers[i - 1]
					var at := Vector3(tower.x + x * (below[0] * 0.5 - 1.3 - below[4]), t[2] + 1.0, tower.y + z * (below[1] * 0.5 - 1.3))
					stone.block(at, Vector3(1.9, 2.6, 1.9))
					stone.lathe(at + Vector3(0, 2.6, 0), PackedVector2Array([Vector2(1.15, 0), Vector2(0.55, 4.6), Vector2(0, 5.6)]), 4, false, PI * 0.25)
	# The lantern and the needle.
	var top := Vector3(tower.x, 128.0, tower.y)
	stone.use(WHITE).flood(128.0, 2.4)
	stone.lathe(top, PackedVector2Array([Vector2(3.6, 0), Vector2(3.6, 1.2), Vector2(2.7, 1.2), Vector2(2.7, 5.4), Vector2(3.4, 5.5), Vector2(3.4, 6.2), Vector2(2.0, 7.4), Vector2(1.1, 11.0), Vector2(0.75, 11.2)]), 8, false, PI / 8.0)
	stone.use(GOLD).lathe(top + Vector3(0, 11.0, 0), PackedVector2Array([Vector2(0.7, 0), Vector2(0.95, 0.8), Vector2(0.5, 1.6), Vector2(0.06, 19.0)]), 8)
	_beacon(place * (top + Vector3(0, 30.4, 0)), false)
	_glow([place * Transform3D(Basis.IDENTITY, top + Vector3(0, 3.0, 0))], Color(1.0, 0.72, 0.42), 26.0, 0.35)
	_show(shell, _wall({"grid": Vector2(BAY, 3.3), "window": Vector4(0, 0.05, 0.72, 1.02), "frame": Color(0.50, 0.46, 0.40), "frame_wide": 0.05, "glass": Vector3(0.02, 0.018, 0.016),
		"band": Color(0.42, 0.34, 0.26), "band_half": 0.42, "lit_share": 0.20, "flood_tall": 15.0}, "_far"), place)
	_show(stone, _solid({"flood_tall": 15.0}, "_far"), place)

	# Three storeys of stone with tall narrow windows between pale pilasters.
	var hall := KitMarkHeap.new()
	hall.use(Color(0.50, 0.44, 0.36), 1.0).flood(0.0, 0.9).walls(foot, 0.0, LOW, 3.6)
	_show(hall, _wall({"grid": Vector2(3.6, 14.0), "window": Vector4(0, -0.2, 0.78, 5.2), "frame": Color(0.62, 0.57, 0.48), "frame_wide": 0.16, "panes": Vector2(2, 6), "weave": 1,
		"lit_share": 0.8, "lit_run": 2.0, "homes": 0.0, "deep": 9.0, "hall": 0.5, "lamps": 0.9, "office_light": Vector3(1.0, 0.76, 0.46), "flood_tall": 9.0}), place, 700.0)
	var trim := KitMarkHeap.new()
	trim.use(Color(0.70, 0.64, 0.53)).flood(0.0, 0.9)
	_ribs(trim, foot, 1.3, LOW - 1.2, 3.6, 0.95, 0.5)
	trim.prism(foot, LOW - 1.2, LOW, 0.85, true)
	trim.prism(foot, LOW, LOW + 1.1, 0.3)
	trim.use(Color(0.34, 0.28, 0.24)).prism(foot, 0.0, 1.3, 0.35)
	_show(trim, _solid({"joints": Vector2(1.5, 0.75), "flood_tall": 9.0}), place, 700.0)
	for x: float in [-0.25, 0.25]:
		_light(place * Vector3(box.get_center().x + box.size.x * x, 4.5, box.end.y + 4.0), Color(1.0, 0.80, 0.54), 30.0, 22.0, 90.0)


## A box whose corners are cut back in steps.
static func _notched(wide: float, deep: float, cut: float, middle: Vector2) -> PackedVector2Array:
	var x := wide * 0.5
	var z := deep * 0.5
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(-x, -z + cut), Vector2(-x + cut, -z + cut), Vector2(-x + cut, -z), Vector2(x - cut, -z), Vector2(x - cut, -z + cut), Vector2(x, -z + cut),
			Vector2(x, z - cut), Vector2(x - cut, z - cut), Vector2(x - cut, z), Vector2(-x + cut, z), Vector2(-x + cut, z - cut), Vector2(-x, z - cut)]:
		out.append(p + middle)
	return out


# --- The house on legs --------------------------------------------------------------

## A slab of flats on slanted concrete feet, with four round stair towers in front.
## options: ring, base, front (the side of the stair towers).
func _legs_house(place: Transform3D, options: Dictionary) -> void:
	var long := 132.0
	if options.has("ring"):
		var ring: PackedVector2Array = options.ring
		var fitted := fit(ring, options.get("base", 0.0), options.get("front", Vector2.ZERO))
		if not options.has("front"):
			# The stair towers stick out, so the middle of the mass lies away from them.
			var mass := Vector2.ZERO
			var area := 0.0
			for i in ring.size():
				var a := ring[i] - ring[0]
				var b := ring[(i + 1) % ring.size()] - ring[0]
				area += a.cross(b) * 0.5
				mass += (a + b) / 3.0 * a.cross(b) * 0.5
			mass = ring[0] + mass / area
			var front: Transform3D = fitted[0]
			var middle: Vector3 = front * Vector3(0, 0, -fitted[1].y * 0.5)
			fitted = fit(ring, options.get("base", 0.0), Vector2(middle.x, middle.z) - mass)
		place = fitted[0]
		long = fitted[1].x
	const FEET := 6.0
	const FLOORS := 13
	const STOREY := 2.85
	const DEEP := 12.4
	const BAY := 3.3
	var top := FEET + FLOORS * STOREY
	var z := -5.8 - DEEP * 0.5 # the stair towers stand before the front
	var panel := Color(0.46, 0.50, 0.46)
	var shell := KitMarkHeap.new()
	var body := KitMarkHeap.rect(long, DEEP, Vector2(0, z))
	shell.use(panel, 1.0).flood(0.0, 0.5).walls(body, FEET, top, BAY, FEET)
	_show(shell, _wall({"grid": Vector2(BAY, STOREY), "window": Vector4(0, 0.10, 1.0, 0.74), "frame": Color(0.66, 0.66, 0.64), "frame_wide": 0.07, "weave": 4, "lit_share": 0.24, "flood_tall": 16.0}), place, 1100.0)

	var stone := KitMarkHeap.new()
	stone.use(CONCRETE.lightened(0.08)).flood(0.0, 0.6)
	# The belly, its beams, and forty feet that get thinner downwards.
	stone.prism(body, FEET - 0.5, FEET, 0.3, true)
	stone.use(CONCRETE.lightened(0.12))
	var pairs := roundi(long / 6.6)
	for k in pairs:
		var x := (k + 0.5) * long / pairs - long * 0.5
		stone.box(Vector3(x, FEET - 0.75, z), Vector3(0.9, 0.7, DEEP - 0.6))
		for s: float in [-1.0, 1.0]:
			_foot(stone, Vector3(x, 0, z + s * 2.9), Vector3(x, FEET - 0.45, z + s * (DEEP * 0.5 - 0.7)))
	stone.use(panel.darkened(0.15)).prism(body, top, top + 0.9, 0.12)
	stone.use(GREY)
	for k in 5:
		stone.block(Vector3((k - 2) * long * 0.22 + 5.0, top + 0.9, z), Vector3(7.0, 2.6, 4.6))
	# The stair towers, as white as the balconies, each tied to the house by a bridge on every second floor.
	var towers: Array[float] = []
	for k in 4:
		var x := (k - 1.5) * long * 0.245
		towers.append(x)
		stone.use(WHITE).flood(0.0, 0.9)
		stone.lathe(Vector3(x, 0, -2.9), PackedVector2Array([Vector2(2.75, 0), Vector2(2.75, top + 3.0), Vector2(2.95, top + 3.0), Vector2(2.95, top + 3.5), Vector2(0, top + 3.5)]), 22)
		stone.box(Vector3(x, FEET + (top - FEET) * 0.5, -5.0), Vector3(2.6, top - FEET, 3.4))
		stone.use(Color(1.0, 0.80, 0.52), 0.10)
		for floor in FLOORS:
			# Slits of light up the stairs.
			for turn: float in [0.5, 1.15]:
				var way := Vector2.from_angle(PI * turn * 0.5 + 0.25)
				if (floor * 7 + k * 3 + int(turn * 2.0)) % 5:
					stone.box(Vector3(x + way.x * 2.74, FEET + (floor + 0.6) * STOREY, -2.9 + way.y * 2.74), Vector3(0.45, 1.3, 0.12), Basis(Vector3.UP, PI * 0.5 - way.angle()))
	_show(stone, _solid({"flood_tall": 13.0, "streaks": 0.14}), place, 1100.0)

	# White balconies in columns, one mesh for all floors.
	var rail := KitMarkHeap.new()
	rail.use(WHITE).flood(-FEET, 0.45)
	for floor in FLOORS:
		var y := floor * STOREY
		rail.box(Vector3(0, y + 0.06, 0.65), Vector3(BAY * 2.0 - 0.3, 0.14, 1.3))
		rail.box(Vector3(0, y + 0.60, 1.26), Vector3(BAY * 2.0 - 0.3, 0.92, 0.07))
		for s: float in [-1.0, 1.0]:
			rail.box(Vector3(s * (BAY - 0.18), y + 0.60, 0.65), Vector3(0.06, 0.92, 1.2))
	var columns := []
	var bays := roundi(long / BAY)
	for k in range(1, bays - 1, 3):
		var x := (k + 1.0) * long / bays - long * 0.5
		columns.append(place * Transform3D(Basis(Vector3.UP, PI), Vector3(x, FEET, z - DEEP * 0.5)))
		if towers.all(func(t: float) -> bool: return absf(t - x) > 5.4):
			columns.append(place * Transform3D(Basis.IDENTITY, Vector3(x, FEET, z + DEEP * 0.5)))
	town.scatter(rail.mesh(), _solid({"flood_tall": 13.0, "streaks": 0.14}), columns, false, 500.0)
	# Lamps in the passage under the house.
	var bulbs := KitMarkHeap.new()
	bulbs.use(Color(1.0, 0.82, 0.55), 0.6)
	for k in range(1, pairs, 3):
		var x := k * long / pairs - long * 0.5
		bulbs.box(Vector3(x, FEET - 0.62, z), Vector3(0.9, 0.12, 0.3))
		_glows.append(place * Transform3D(Basis.IDENTITY, Vector3(x, FEET - 0.8, z)))
		if k % 6 == 1:
			_light(place * Vector3(x, FEET - 1.6, z), Color(1.0, 0.80, 0.55), 22.0, 17.0, 90.0)
	_show(bulbs, _stone, place, 400.0)


## A concrete foot: wide at the top, thin at the ground, leaning outwards.
func _foot(heap: KitMarkHeap, low: Vector3, high: Vector3) -> void:
	var a := Vector2(0.42, 0.34)
	var b := Vector2(0.95, 0.75)
	var corners: Array[Vector2] = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var p := corners[i]
		var q := corners[(i + 1) % 4]
		heap.quad(low + Vector3(p.x * a.x, 0, p.y * a.y), high + Vector3(p.x * b.x, 0, p.y * b.y), high + Vector3(q.x * b.x, 0, q.y * b.y), low + Vector3(q.x * a.x, 0, q.y * a.y))


# --- The cemetery gate --------------------------------------------------------------

## The end of a street by the cemetery: cream one-storey houses with arched windows on
## both sides, black gates between cream pillars, and the church behind them.
## options: left, right (lengths of the houses, 42 and 36 m), church (default true).
func _cemetery_gate(place: Transform3D, options: Dictionary) -> void:
	var plaster := KitMarkHeap.new()
	var windows := KitMarkHeap.new()
	var iron := KitMarkHeap.new()
	plaster.use(CREAM).flood(0.0, 0.95)
	# Four pillars make a wide gate and two narrow ones.
	for x: float in [-6.3, -3.0, 3.0, 6.3]:
		_gate_pillar(plaster, Vector3(x, 0, 0), 5.2 if absf(x) < 4.0 else 4.5)
	for s: float in [-1.0, 1.0]:
		_leaf(iron, Vector3(s * 3.0 - s * 0.6, 0.12, 0.05), -s, 2.35, 3.5)
		_leaf(iron, Vector3(s * 3.0 + s * 0.6, 0.12, 0.05), s, 2.1, 2.7)
	for s: float in [-1.0, 1.0]:
		_gate_house(plaster, windows, Vector3(s * 7.0, 0, 0), s, options.get("left" if s < 0.0 else "right", 42.0 if s < 0.0 else 36.0))
	if options.get("church", true):
		_church(plaster, windows, Vector3(-3.0, 0, -44.0))
	_show(plaster, _solid({"flood_tall": 7.0}, "_far"), place)
	_show(windows, _wall({"grid": Vector2(3.0, 5.2), "window": Vector4(0, -0.15, 0.62, 1.35), "arched": true, "frame": WHITE, "frame_wide": 0.24, "panes": Vector2(2, 4), "homes": 0.0, "lit_share": 0.22,
		"lamps": 0.8, "hall": 0.4, "office_light": Vector3(1.0, 0.72, 0.40), "flood_tall": 7.0}, "_far"), place)
	_show(iron, _iron, place, 400.0)
	for s: float in [-1.0, 1.0]:
		_light(place * Vector3(s * 9.0, 2.2, 4.5), FLOOD, 14.0, 17.0, 90.0)


## A square pillar with a plinth, a cornice, a white cap like a tent, and a ball.
func _gate_pillar(heap: KitMarkHeap, foot: Vector3, tall: float) -> void:
	heap.use(GREY.lightened(0.1)).block(foot, Vector3(1.45, 0.7, 1.45))
	heap.use(CREAM).block(foot + Vector3(0, 0.7, 0), Vector3(1.15, tall - 1.5, 1.15))
	heap.use(WHITE)
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI * 0.5)
		heap.box(foot + turn * Vector3(0, tall * 0.48, 0.585), Vector3(0.66, tall - 2.6, 0.06), turn)
	heap.block(foot + Vector3(0, tall - 0.8, 0), Vector3(1.4, 0.22, 1.4))
	heap.block(foot + Vector3(0, tall - 0.58, 0), Vector3(1.6, 0.2, 1.6))
	heap.lathe(foot + Vector3(0, tall - 0.38, 0), PackedVector2Array([Vector2(1.05, 0), Vector2(0.22, 0.75), Vector2(0.2, 0.85)]), 4, false, PI * 0.25)
	heap.lathe(foot + Vector3(0, tall + 0.42, 0), PackedVector2Array([Vector2(0.1, 0), Vector2(0.27, 0.14), Vector2(0.32, 0.32), Vector2(0.25, 0.5), Vector2(0, 0.62)]), 10)


## Half of an iron gate, from its hinge towards `way`.
func _leaf(heap: KitMarkHeap, hinge: Vector3, way: float, wide: float, tall: float) -> void:
	heap.use(IRON)
	var bars := int(wide / 0.16)
	for y: float in [0.1, 0.95, tall - 0.75]:
		heap.box(hinge + Vector3(way * wide * 0.5, y, 0), Vector3(wide, 0.07, 0.05))
	for k in bars + 1:
		var u := float(k) / bars
		var end := tall - 0.35 + 0.55 * u * u # the leaves rise towards the middle
		var edge := k == 0 or k == bars
		heap.box(hinge + Vector3(way * wide * u, end * 0.5, 0), Vector3(0.07 if edge else 0.028, end, 0.07 if edge else 0.028))
		heap.lathe(hinge + Vector3(way * wide * u, end, 0), PackedVector2Array([Vector2(0.045, 0), Vector2(0, 0.16)]), 4, false)
	# Rings along the middle, and a panel of sheet below.
	for k in int(wide / 0.42):
		var at := hinge + Vector3(way * (0.3 + k * 0.42), 1.16, 0)
		for side in 8:
			var a := Vector2.from_angle(TAU * side / 8.0) * 0.17
			var b := Vector2.from_angle(TAU * (side + 1) / 8.0) * 0.17
			heap.bar(at + Vector3(a.x, a.y, 0), at + Vector3(b.x, b.y, 0), 0.03)
	heap.box(hinge + Vector3(way * wide * 0.5, 0.5, 0), Vector3(wide - 0.1, 0.7, 0.02))


## A long low house beside the gate, with a portico of four columns.
func _gate_house(plaster: KitMarkHeap, windows: KitMarkHeap, corner: Vector3, way: float, long: float) -> void:
	const TALL := 5.2
	const DEEP := 10.0
	var middle := Vector2(corner.x + way * long * 0.5, corner.z - DEEP * 0.5 + 0.6)
	var ring := KitMarkHeap.rect(long, DEEP, middle)
	windows.use(CREAM, 1.0).flood(0.0, 0.95).walls(ring, 0.0, TALL, 3.0)
	plaster.use(GREY.lightened(0.05)).prism(ring, 0.0, 0.75, 0.12)
	plaster.use(WHITE).prism(ring, TALL - 0.75, TALL - 0.55, 0.12, true)
	plaster.prism(ring, TALL - 0.2, TALL + 0.15, 0.5, true)
	_hip_roof(plaster, middle, long + 0.9, DEEP + 0.9, TALL + 0.15, 2.4)
	# The portico
	var x := middle.x + way * long * 0.08
	var front := middle.y + DEEP * 0.5
	plaster.use(CREAM).box(Vector3(x, TALL * 0.5 + 0.2, front + 0.35), Vector3(9.6, TALL + 0.3, 0.8))
	plaster.use(WHITE)
	for k in 4:
		var at := Vector3(x + (k - 1.5) * 2.7, 0.45, front + 1.45)
		plaster.block(at, Vector3(0.95, 0.25, 0.95))
		plaster.lathe(at, PackedVector2Array([Vector2(0.42, 0.25), Vector2(0.40, 1.6), Vector2(0.34, TALL - 0.75), Vector2(0.48, TALL - 0.6), Vector2(0.48, TALL - 0.45)]), 14)
	plaster.block(Vector3(x, 0, front + 1.3), Vector3(10.2, 0.45, 2.4))
	plaster.block(Vector3(x, TALL, front + 1.05), Vector3(10.0, 0.75, 2.0))
	_gable(plaster, Vector3(x, TALL + 0.75, front + 1.05), 10.6, 2.3, 1.75)
	plaster.use(Color(1.0, 0.72, 0.40), 0.12).box(Vector3(x, 1.9, front + 0.77), Vector3(1.5, 2.6, 0.04))


## A triangular roof with its end to the front.
func _gable(heap: KitMarkHeap, foot: Vector3, wide: float, deep: float, tall: float) -> void:
	var l := foot + Vector3(-wide * 0.5, 0, deep * 0.5)
	var r := foot + Vector3(wide * 0.5, 0, deep * 0.5)
	var t := foot + Vector3(0, tall, deep * 0.5)
	var back := Vector3(0, 0, -deep)
	heap.quad(l + Vector3(0, 0, -0.25), t + Vector3(0, -0.2, -0.25), t + Vector3(0, -0.2, -0.25), r + Vector3(0, 0, -0.25))
	for pair: Array in [[l, t], [t, r]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		heap.quad(a, a + back, b + back, b)
		heap.box((a + b) * 0.5 + Vector3(0, -0.12, -0.12), Vector3(a.distance_to(b), 0.26, 0.3), Basis(Vector3.BACK, atan2(b.y - a.y, b.x - a.x)))


## A roof of green sheet iron, sloping to all four sides.
func _hip_roof(heap: KitMarkHeap, middle: Vector2, wide: float, deep: float, y: float, tall: float, paint := ROOF_GREEN) -> void:
	heap.use(paint)
	var x := wide * 0.5
	var z := deep * 0.5
	var ridge := maxf(x - z, 0.0)
	var c := Vector3(middle.x, y, middle.y)
	var l := c + Vector3(-ridge, tall, 0)
	var r := c + Vector3(ridge, tall, 0)
	heap.quad(c + Vector3(-x, 0, z), l, r, c + Vector3(x, 0, z))
	heap.quad(c + Vector3(x, 0, -z), r, l, c + Vector3(-x, 0, -z))
	heap.quad(c + Vector3(x, 0, z), r, r, c + Vector3(x, 0, -z))
	heap.quad(c + Vector3(-x, 0, -z), l, l, c + Vector3(-x, 0, z))


## The church: a wide green dome on a white drum, two small ones, and a bell tower
## with a thin gold spire.
func _church(plaster: KitMarkHeap, windows: KitMarkHeap, foot: Vector3) -> void:
	var middle := Vector2(foot.x, foot.z)
	plaster.flood(0.0, 1.0)
	windows.use(CREAM, 1.0).flood(0.0, 1.0).walls(KitMarkHeap.rect(18.0, 18.0, middle), 0.0, 10.4, 3.0)
	plaster.use(WHITE).prism(KitMarkHeap.rect(18.0, 18.0, middle), 9.6, 10.4, 0.6, true)
	_hip_roof(plaster, middle, 19.0, 19.0, 10.4, 2.0)
	for face in 4:
		var turn := Transform3D(Basis(Vector3.UP, face * PI * 0.5), foot)
		var had := plaster.at
		plaster.at = had * turn
		plaster.use(WHITE)
		for k in 4:
			plaster.lathe(Vector3((k - 1.5) * 2.9, 0.6, 10.6), PackedVector2Array([Vector2(0.55, 0), Vector2(0.45, 7.8), Vector2(0.65, 8.0), Vector2(0.65, 8.4)]), 12)
		plaster.block(Vector3(0, 9.0, 10.0), Vector3(11.4, 1.1, 2.6))
		_gable(plaster, Vector3(0, 10.1, 10.0), 12.0, 2.8, 2.3)
		plaster.at = had
	plaster.flood(11.0, 1.5)
	_cupola(plaster, foot + Vector3(0, 11.4, 0), 6.0, 4.6, true)
	for s: float in [-1.0, 1.0]:
		_cupola(plaster, foot + Vector3(s * 6.6, 10.8, 6.2), 1.7, 3.0, false)
	# The bell tower, a little to the right and behind
	var bells := foot + Vector3(15.5, 0, -6.0)
	plaster.flood(0.0, 1.0)
	var y := 0.0
	for tier: Array in [[7.4, 10.5], [6.0, 7.5], [4.8, 6.0]]:
		var wide: float = tier[0]
		var tall: float = tier[1]
		plaster.use(CREAM).flood(y, 1.0).block(bells + Vector3(0, y, 0), Vector3(wide, tall, wide))
		plaster.use(WHITE).block(bells + Vector3(0, y + tall - 0.7, 0), Vector3(wide + 0.9, 0.7, wide + 0.9))
		for face in 4:
			var turn := Basis(Vector3.UP, face * PI * 0.5)
			for s: float in [-1.0, 1.0]:
				plaster.box(bells + turn * Vector3(s * (wide * 0.5 - 0.5), y + tall * 0.45, wide * 0.5 + 0.1), Vector3(0.7, tall * 0.9, 0.3), turn)
			plaster.use(Color(0.05, 0.045, 0.04)).box(bells + turn * Vector3(0, y + tall * 0.45, wide * 0.5), Vector3(wide * 0.30, tall * 0.55, 0.12), turn)
			plaster.use(WHITE)
		y += tall
	_cupola(plaster.flood(y, 1.5), bells + Vector3(0, y, 0), 2.0, 2.4, false, 9.0)


## A drum, a green dome and a thin gold cross. `spire` stretches what is under the cross.
func _cupola(heap: KitMarkHeap, foot: Vector3, radius: float, drum: float, wide: bool, spire := 0.0) -> void:
	heap.use(WHITE)
	heap.lathe(foot, PackedVector2Array([Vector2(radius * 1.06, 0), Vector2(radius * 1.06, 0.4), Vector2(radius, 0.4), Vector2(radius, drum - 0.5), Vector2(radius * 1.12, drum - 0.4), Vector2(radius * 1.12, drum), Vector2(radius, drum)]), 24)
	var windows := 12 if wide else 6
	heap.use(Color(0.07, 0.06, 0.055))
	for k in windows:
		var way := Vector2.from_angle(TAU * (k + 0.5) / windows)
		heap.box(foot + Vector3(way.x * radius, drum * 0.48, way.y * radius), Vector3(radius * 0.17, drum * 0.55, 0.12), Basis(Vector3.UP, PI * 0.5 - way.angle()))
	heap.use(ROOF_GREEN.lightened(0.06))
	var profile := PackedVector2Array()
	if wide: # low, as on a Roman church
		for k in 9:
			var a := k * PI * 0.5 / 8.0
			profile.append(Vector2(maxf(cos(a) * radius * 1.04, radius * 0.17), drum + sin(a) * radius * 0.80))
	else:
		for pair: Array in [[1.0, 0.0], [1.22, 0.35], [1.26, 0.7], [1.08, 1.15], [0.68, 1.65], [0.3, 2.1], [0.12, 2.5]]:
			profile.append(Vector2(pair[0], pair[1]) * radius + Vector2(0, drum))
	heap.lathe(foot, profile, 24)
	var top := foot + Vector3(0, profile[-1].y, 0)
	if wide:
		heap.use(WHITE).lathe(top, PackedVector2Array([Vector2(radius * 0.17, -0.1), Vector2(radius * 0.17, 1.7), Vector2(radius * 0.21, 1.8)]), 12)
		heap.use(ROOF_GREEN.lightened(0.06)).lathe(top + Vector3(0, 1.8, 0), PackedVector2Array([Vector2(1.15, 0), Vector2(1.3, 0.45), Vector2(0.95, 1.0), Vector2(0.35, 1.7), Vector2(0.1, 2.2)]), 14)
		top.y += 3.9
	heap.use(GOLD)
	if spire > 0.0:
		heap.lathe(top - Vector3(0, 0.4, 0), PackedVector2Array([Vector2(0.42, 0), Vector2(0.06, spire)]), 8)
		top.y += spire - 0.5
	heap.lathe(top, PackedVector2Array([Vector2(0.05, 0), Vector2(0.24, 0.16), Vector2(0.24, 0.34), Vector2(0.05, 0.5)]), 8)
	heap.box(top + Vector3(0, 1.45, 0), Vector3(0.10, 2.1, 0.10))
	heap.box(top + Vector3(0, 1.75, 0), Vector3(1.0, 0.10, 0.09))
	heap.box(top + Vector3(0, 2.15, 0), Vector3(0.5, 0.08, 0.09))
	heap.box(top + Vector3(0, 1.0, 0), Vector3(0.6, 0.08, 0.09), Basis(Vector3.BACK, -0.35))


# --- Offices ------------------------------------------------------------------------

## The hotel: dark glazed podium with ribs lying round it, and a white grid above.
## options: ring, base, front, text.
func _hyatt(place: Transform3D, options: Dictionary) -> void:
	var ring := KitMarkHeap.rect(66.0, 44.0, Vector2(0, -22.0))
	if options.has("ring"):
		place = _stand(place, options)
		ring = inside(options.ring, place)
	const LOW := 11.4
	const FLOORS := 10
	const STOREY := 3.5
	const BAY := 3.6
	var top := LOW + FLOORS * STOREY
	var hall := KitMarkHeap.new()
	hall.use(Color(0.13, 0.12, 0.12), 1.0).walls(ring, 0.0, LOW, BAY)
	_show(hall, _wall({"grid": Vector2(BAY, LOW / 3.0), "window": Vector4(0, 0, 1.68, 1.72), "frame_wide": 0.03, "frame": Color(0.1, 0.1, 0.1), "panes": Vector2(3, 1), "homes": 0.0, "lit_share": 0.55, "lit_run": 4.0,
		"deep": 6.0, "hall": 0.45, "lamps": 1.3, "office_light": Vector3(1.0, 0.62, 0.30), "sheen": 0.02}), place, 700.0)
	var shell := KitMarkHeap.new()
	shell.use(Color(0.70, 0.70, 0.69), 1.0).flood(LOW, 0.55).walls(ring, LOW, top, BAY, LOW)
	_show(shell, _wall({"grid": Vector2(BAY, STOREY), "window": Vector4(0, 0, 1.45, 1.42), "frame_wide": 0.06, "frame": Color(0.12, 0.11, 0.10), "lit_share": 0.26, "homes": 0.6, "deep": 5.0,
		"flood_tint": Vector3(0.92, 0.94, 1.0), "flood_tall": 26.0, "sheen": 0.02}), place, 1000.0)
	var trim := KitMarkHeap.new()
	trim.use(Color(0.11, 0.10, 0.10))
	for k in 12:
		trim.prism(ring, 0.6 + k * 0.92, 0.72 + k * 0.92, 0.42, true)
	trim.use(Color(0.72, 0.72, 0.71)).flood(LOW, 0.55)
	for k in FLOORS + 1:
		trim.prism(ring, LOW + k * STOREY - 0.24, LOW + k * STOREY + 0.24, 0.42, true)
	_ribs(trim, ring, LOW, top, BAY, 0.46, 0.62)
	trim.prism(ring, top + 0.2, top + 1.3, 0.42)
	trim.use(GREY).prism(ring, top + 1.3, top + 4.2, -8.0)
	_show(trim, _solid({"flood_tint": Vector3(0.92, 0.94, 1.0), "flood_tall": 26.0, "streaks": 0.12}), place, 1000.0)
	var text: String = options.get("text", "ОТЕЛЬ")
	if text:
		town.sign_text(text, place * Transform3D(Basis.IDENTITY, Vector3(-18.0, LOW - 1.6, 0.9)), Color(1.0, 0.86, 0.62), 1.6)
	_light(place * Vector3(-10.0, 3.6, 4.0), Color(1.0, 0.74, 0.46), 30.0, 22.0, 90.0)
	_light(place * Vector3(16.0, 3.6, 4.0), Color(1.0, 0.74, 0.46), 30.0, 22.0, 90.0)


## A round office tower, narrow at the foot, in a net of steel diamonds.
func _vase_office(place: Transform3D) -> void:
	const TALL := 56.0
	const NET := 22
	const ROWS := 14
	var radius := func(t: float) -> float: return 14.0 + 7.5 * smoothstep(0.0, 0.92, t) - 1.2 * sin(t * PI)
	var glass := KitMarkHeap.new()
	glass.use(Color(0.10, 0.13, 0.18), 1.0).flood(0.0, 0.4)
	var net := KitMarkHeap.new()
	net.use(Color(0.50, 0.56, 0.64)).flood(0.0, 0.8)
	for i in ROWS:
		var low: float = radius.call(float(i) / ROWS)
		var high: float = radius.call(float(i + 1) / ROWS)
		var y0 := i * TALL / ROWS
		var y1 := (i + 1) * TALL / ROWS
		for k in NET * 2:
			var a := Vector2.from_angle(PI * k / NET)
			var b := Vector2.from_angle(PI * (k + 1) / NET)
			glass.quad(Vector3(b.x * low, y0, b.y * low), Vector3(b.x * high, y1, b.y * high), Vector3(a.x * high, y1, a.y * high), Vector3(a.x * low, y0, a.y * low),
					PackedVector2Array([Vector2(k + 1, y0), Vector2(k + 1, y1), Vector2(k, y1), Vector2(k + 1, y0), Vector2(k, y1), Vector2(k, y0)]))
			# Every other corner is where four bars meet.
			if (i + k) % 2 == 0:
				for way in [-1, 1]:
					var c := Vector2.from_angle(PI * (k + way) / NET)
					net.bar(Vector3(a.x * (low + 0.2), y0, a.y * (low + 0.2)), Vector3(c.x * (high + 0.2), y1, c.y * (high + 0.2)), 0.42)
	_show(glass, _wall({"grid": Vector2(1.0, 4.0), "window": Vector4(0, 0, 0.47, 1.6), "frame_wide": 0.0, "frame": Color(0.1, 0.12, 0.16), "panes": Vector2(1, 1), "homes": 0.0, "lit_share": 0.20, "lit_run": 5.0,
		"glass": Vector3(0.012, 0.022, 0.045), "sheen": 0.05, "flood_tint": Vector3(0.6, 0.78, 1.0)}, "_far"), place)
	net.use(Color(0.30, 0.34, 0.40))
	var wide: float = radius.call(1.0)
	net.lathe(Vector3.ZERO, PackedVector2Array([Vector2(wide, TALL - 0.6), Vector2(wide + 0.7, TALL - 0.5), Vector2(wide + 0.7, TALL + 1.4), Vector2(wide - 1.0, TALL + 1.4), Vector2(wide - 1.0, TALL + 0.3), Vector2(0, TALL + 0.3)]), 44)
	net.use(Color(0.55, 0.75, 1.0), 0.10).lathe(Vector3.ZERO, PackedVector2Array([Vector2(wide + 0.72, TALL + 0.1), Vector2(wide + 0.72, TALL + 0.6)]), 44)
	net.use(GREY).lathe(Vector3.ZERO, PackedVector2Array([Vector2(16.5, 0), Vector2(16.5, 4.2), Vector2(0, 4.2)]), 30)
	_show(net, _solid({"flood_tint": Vector3(0.75, 0.86, 1.0), "flood_tall": 45.0, "gloss": 0.5}, "_far"), place)
	_beacon(place * Vector3(0, TALL + 4.0, 0), false)


## Two black towers with fins from top to bottom, one lower than the other.
func _twin_towers(place: Transform3D) -> void:
	var glass := KitMarkHeap.new()
	var fins := KitMarkHeap.new()
	for tower: Array in [[-23.0, 0.0, 142.0], [21.0, -9.0, 126.0]]:
		var ring := KitMarkHeap.rect(29.0, 27.0, Vector2(tower[0], tower[1] - 13.5))
		var tall: float = tower[2]
		glass.use(Color(0.13, 0.13, 0.14), 1.0).walls(ring, 0.0, tall, 3.0)
		fins.use(Color(0.24, 0.24, 0.26)).flood(tall, 0.0)
		_ribs(fins, ring, 0.0, tall + 3.0, 3.0, 0.4, 0.9)
		fins.prism(ring, tall, tall + 0.6, 0.0)
		fins.use(Color(0.80, 0.88, 1.0), 0.06)
		fins.prism(ring, tall + 0.6, tall + 1.4, -0.6)
		_beacon(place * Vector3(tower[0] - 13.0, tall + 4.6, tower[1] - 1.0))
		_beacon(place * Vector3(tower[0] + 13.0, tall + 4.6, tower[1] - 26.0))
	_show(glass, _wall({"grid": Vector2(3.0, 3.4), "window": Vector4(0, 0.1, 1.15, 1.25), "frame_wide": 0.02, "frame": Color(0.16, 0.16, 0.17), "lit_share": 0.17, "homes": 0.8, "sheen": 0.03}, "_far"), place)
	_show(fins, _solid({"gloss": 0.5}, "_far"), place)


# --- Palaces ------------------------------------------------------------------------

## The front of Белорусский вокзал: pale green and white, long and low, arched
## windows full of light and a low dome over the middle.
## options: ring, base, front, long (120 m).
func _station(place: Transform3D, options: Dictionary) -> void:
	var long: float = options.get("long", 120.0)
	var green := Color(0.52, 0.64, 0.55)
	var walls := KitMarkHeap.new()
	var stone := KitMarkHeap.new()
	const TALL := 11.5
	const BAY := 4.6
	var wings: PackedVector2Array
	if options.has("ring"):
		place = _stand(place, options)
		wings = inside(options.ring, place)
	else:
		wings = KitMarkHeap.rect(long, 22.0, Vector2(0, -11.0))
	walls.use(green, 1.0).flood(0.0, 1.0).walls(wings, 0.0, TALL, BAY)
	stone.flood(0.0, 1.0).use(GREY.lightened(0.08)).prism(wings, 0.0, 1.0, 0.2)
	stone.use(WHITE)
	_ribs(stone, wings, 1.0, TALL, BAY, 0.7, 0.35)
	stone.prism(wings, TALL - 1.5, TALL - 1.2, 0.25, true)
	stone.prism(wings, TALL - 0.4, TALL + 0.1, 0.8, true)
	stone.prism(wings, TALL + 0.1, TALL + 1.1, 0.1)
	# Blocks that stand out: the middle with the dome, and one at each end.
	for part: Array in [[0.0, 32.0, 15.5, 3.0], [-long * 0.5 + 8.0, 16.0, 14.0, 1.6], [long * 0.5 - 8.0, 16.0, 14.0, 1.6]]:
		var x: float = part[0]
		var wide: float = part[1]
		var tall: float = part[2]
		var out: float = part[3]
		var ring := KitMarkHeap.rect(wide, 18.0 + out, Vector2(x, out * 0.5 - 9.0))
		walls.use(green, 1.0).walls(ring, 0.0, tall, wide / 3.0 if wide < 20.0 else BAY)
		stone.use(GREY.lightened(0.08)).prism(ring, 0.0, 1.0, 0.25)
		stone.use(WHITE)
		_ribs(stone, ring, 1.0, tall, BAY, 0.9, 0.5)
		stone.prism(ring, tall - 1.7, tall - 1.3, 0.35, true)
		stone.prism(ring, tall - 0.4, tall + 0.2, 1.0, true)
		stone.prism(ring, tall + 0.2, tall + 1.5, 0.15)
		if wide < 20.0:
			_hip_roof(stone.flood(tall, 0.7), Vector2(x, out * 0.5 - 9.0), 13.5, 16.0, tall + 1.5, 7.5, Color(0.26, 0.34, 0.30))
			stone.flood(0.0, 1.0)
		for sx: float in [-1.0, 1.0]:
			# Turrets on the corners
			var foot := Vector3(x + sx * (wide * 0.5 - 1.1), tall + 0.2, out - 1.1)
			stone.flood(tall, 1.3).use(WHITE).block(foot, Vector3(2.4, 2.6, 2.4))
			stone.block(foot + Vector3(0, 2.6, 0), Vector3(2.8, 0.3, 2.8))
			stone.use(Color(0.26, 0.34, 0.30)).lathe(foot + Vector3(0, 2.9, 0), PackedVector2Array([Vector2(1.7, 0), Vector2(0.7, 1.9), Vector2(0.12, 4.2)]), 4, false, PI * 0.25)
			stone.flood(0.0, 1.0)
	stone.flood(15.0, 1.5).use(WHITE).lathe(Vector3(0, 15.7, -9.0), PackedVector2Array([Vector2(10.6, 0), Vector2(10.6, 2.6), Vector2(11.2, 2.7), Vector2(11.2, 3.2), Vector2(10.4, 3.2)]), 32)
	var dome := PackedVector2Array()
	for k in 9:
		dome.append(Vector2(maxf(cos(k * PI / 16.0) * 10.4, 1.5), 18.9 + sin(k * PI / 16.0) * 5.6))
	stone.use(Color(0.34, 0.46, 0.40)).lathe(Vector3(0, 0, -9.0), dome, 32)
	stone.use(WHITE).lathe(Vector3(0, 24.3, -9.0), PackedVector2Array([Vector2(1.5, 0), Vector2(1.5, 2.2), Vector2(1.8, 2.3), Vector2(0.9, 3.4), Vector2(0.1, 4.0), Vector2(0.06, 9.0)]), 10)
	_show(walls, _wall({"grid": Vector2(BAY, 12.0), "window": Vector4(0, -0.7, 1.25, 3.6), "arched": true, "frame": WHITE, "frame_wide": 0.34, "panes": Vector2(3, 5), "homes": 0.0, "lit_share": 0.88, "deep": 14.0, "hall": 0.7, "lamps": 1.1,
		"office_light": Vector3(1.0, 0.80, 0.52), "flood_tint": Vector3(0.96, 0.96, 0.88), "flood_tall": 10.0}), place, 900.0)
	_show(stone, _solid({"flood_tint": Vector3(0.98, 0.95, 0.86), "flood_tall": 10.0}), place, 900.0)
	# A clock over the middle door, and light on the square.
	var clock := KitMarkHeap.new()
	clock.use(Color(1.0, 0.92, 0.75), 0.10).lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.25, 0), Vector2(1.25, 0.12), Vector2(0, 0.12)]), 24)
	clock.use(IRON).bar(Vector3(0, 0.16, 0), Vector3(0.55, 0.16, -0.35), 0.10)
	clock.bar(Vector3(0, 0.16, 0), Vector3(-0.2, 0.16, -0.95), 0.07)
	_show(clock, _stone, place * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 14.9, 4.0)), 400.0)
	for x: float in [-0.3, 0.0, 0.3]:
		_light(place * Vector3(x * long, 4.5, 6.0), Color(1.0, 0.86, 0.62), 30.0, 22.0, 90.0)


## The old restaurant beside the yard: brownish grey, two bays under onion domes, a
## bigger dome in the middle, and dark red columns between them, 52 m wide. options: ring, base, front.
func _yar(place: Transform3D, options: Dictionary) -> void:
	const TALL := 14.0
	const LONG := 64.0
	var paint := Color(0.50, 0.44, 0.38)
	var walls := KitMarkHeap.new()
	var stone := KitMarkHeap.new()
	var ring := KitMarkHeap.rect(LONG, 18.0, Vector2(0, -9.0))
	if options.has("ring"):
		place = _stand(place, options)
		ring = inside(options.ring, place)
	walls.use(paint, 1.0).flood(0.0, 0.85).walls(ring, 0.0, TALL, 3.6)
	stone.flood(0.0, 0.85).use(paint.darkened(0.35)).prism(ring, 0.0, 1.0, 0.15)
	stone.use(WHITE.darkened(0.12)).prism(ring, 4.5, 4.8, 0.25, true)
	stone.prism(ring, TALL - 0.6, TALL, 0.7, true)
	stone.use(paint.lightened(0.1)).prism(ring, TALL, TALL + 1.0, 0.15)
	var roof := Color(0.30, 0.31, 0.30)
	for x: float in [-21.0, 21.0]:
		var round_bay := KitMarkHeap.circle(4.6, 20, Vector2(x, 0.4))
		walls.walls(round_bay, 0.0, TALL + 1.6, 1.445, 0.0, 0.5)
		stone.use(WHITE.darkened(0.12))
		for y: float in [4.5, TALL + 1.2]:
			stone.lathe(Vector3(x, y, 0.4), PackedVector2Array([Vector2(4.6, 0), Vector2(5.1, 0.15), Vector2(5.1, 0.45), Vector2(4.6, 0.5)]), 20)
		stone.flood(TALL, 1.2).use(roof).lathe(Vector3(x, TALL + 1.6, 0.4), PackedVector2Array([Vector2(4.7, 0), Vector2(5.0, 0.9), Vector2(4.8, 2.0), Vector2(3.9, 3.4), Vector2(2.3, 4.9), Vector2(0.9, 6.2), Vector2(0.35, 7.4), Vector2(0.08, 9.2)]), 12, false)
		stone.flood(0.0, 0.85)
	# The middle
	var hall := KitMarkHeap.rect(17.0, 14.0, Vector2(0, -5.0))
	walls.use(paint, 1.0).walls(hall, 0.0, TALL + 3.2, 3.4)
	stone.use(WHITE.darkened(0.12)).prism(hall, TALL + 2.6, TALL + 3.2, 0.7, true)
	stone.flood(TALL + 3.0, 1.2).use(paint.lightened(0.15)).lathe(Vector3(0, TALL + 3.2, -5.0), PackedVector2Array([Vector2(6.8, 0), Vector2(6.8, 2.0), Vector2(7.3, 2.1), Vector2(7.3, 2.5), Vector2(6.8, 2.5)]), 16, false)
	stone.use(roof).lathe(Vector3(0, TALL + 5.7, -5.0), PackedVector2Array([Vector2(6.8, 0), Vector2(7.1, 1.2), Vector2(6.7, 3.0), Vector2(5.5, 5.0), Vector2(3.4, 6.9), Vector2(1.5, 8.4), Vector2(0.6, 10.0), Vector2(0.1, 13.0)]), 16, false)
	stone.flood(0.0, 0.85).use(Color(0.33, 0.13, 0.10))
	for x: float in [-13.5, -11.0, 11.0, 13.5, -6.3, -2.1, 2.1, 6.3]:
		var z := 1.0 if absf(x) > 9.0 else 3.2
		stone.lathe(Vector3(x, 0.6, z), PackedVector2Array([Vector2(0.62, 0), Vector2(0.62, 0.35), Vector2(0.48, 0.5), Vector2(0.42, 8.0), Vector2(0.66, 8.3), Vector2(0.66, 8.7)]), 14)
	stone.use(WHITE.darkened(0.12)).block(Vector3(0, 9.3, 2.6), Vector3(14.6, 1.1, 2.4))
	for x: float in [-12.25, 12.25]:
		stone.block(Vector3(x, 9.3, 0.8), Vector3(4.2, 0.8, 1.6))
	stone.block(Vector3(0, 0, 2.6), Vector3(16.0, 0.6, 3.6))
	_show(walls, _wall({"grid": Vector2(3.6, 4.65), "window": Vector4(0, 0.1, 0.80, 1.45), "arched": true, "frame": Color(0.62, 0.58, 0.50), "frame_wide": 0.18, "panes": Vector2(2, 3), "homes": 0.2, "lit_share": 0.42, "lit_run": 2.0,
		"office_light": Vector3(1.0, 0.68, 0.36), "flood_tall": 10.0}), place, 700.0)
	_show(stone, _solid({"flood_tall": 10.0}), place, 700.0)
	_light(place * Vector3(0, 4.0, 6.0), FLOOD, 26.0, 20.0, 90.0)
	if not options.has("ring"):
		_light(place * Vector3(-21, 3.5, 7.5), FLOOD, 20.0, 18.0, 90.0)


## Ажурный дом: six storeys of marbled blocks with lace screens before the kitchens.
## options: ring, base, front.
func _azhur(place: Transform3D, options: Dictionary) -> void:
	var ring := KitMarkHeap.rect(46.0, 16.0, Vector2(0, -8.0))
	if options.has("ring"):
		place = _stand(place, options)
		ring = inside(options.ring, place)
	const LOW := 4.8
	const STOREY := 3.45
	const BAY := 3.4
	var top := LOW + 5.0 * STOREY
	var paint := Color(0.63, 0.63, 0.60)
	var low := KitMarkHeap.new()
	low.use(paint.darkened(0.12), 1.0).walls(ring, 0.0, LOW, BAY)
	_show(low, _wall({"grid": Vector2(BAY, LOW), "window": Vector4(0, -0.35, 1.15, 1.75), "arched": true, "frame": paint, "frame_wide": 0.2, "panes": Vector2(2, 1), "homes": 0.0, "lit_share": 0.6, "lit_run": 2.0, "deep": 6.0, "hall": 0.5,
		"office_light": Vector3(1.0, 0.86, 0.64), "weave": 1}), place, 500.0)
	var high := KitMarkHeap.new()
	high.use(paint, 1.0).flood(LOW, 0.7).walls(ring, LOW, top, BAY, LOW)
	_show(high, _wall({"grid": Vector2(BAY, STOREY), "window": Vector4(0, 0.05, 0.82, 1.12), "frame": Color(0.66, 0.65, 0.62), "frame_wide": 0.22, "panes": Vector2(2, 2), "weave": 2, "lit_share": 0.3, "flood_tall": 13.0,
		"flood_tint": Vector3(1.0, 0.82, 0.58)}), place, 700.0)
	var trim := KitMarkHeap.new()
	trim.use(paint.lightened(0.12)).flood(LOW, 0.7)
	for k in 6:
		trim.prism(ring, LOW + k * STOREY - 0.16, LOW + k * STOREY + 0.16, 0.3 if k else 0.5, true)
	trim.prism(ring, top + 0.2, top + 0.7, 0.8, true)
	trim.prism(ring, top + 0.7, top + 1.3, 1.5, true)
	_ribs(trim, ring, top - 0.5, top + 0.7, BAY * 0.25, 0.28, 1.5)
	trim.prism(ring, top + 1.3, top + 1.6, 1.2)
	_show(trim, _solid({"flood_tall": 13.0, "flood_tint": Vector3(1.0, 0.82, 0.58)}), place, 700.0)
	_light(place * Vector3(10, 3.4, 3.0), Color(1.0, 0.84, 0.60), 18.0, 16.0, 90.0)


# --- Things that stand in more than one place -----------------------------------------
# Each fills a heap once, and returns where its lights are.

## One of four at the corners of the bridge by the station: white stone, 10.6 m, with
## a black iron lantern on it.
func _pylon(heap: KitMarkHeap) -> PackedVector3Array:
	var pale := WHITE.lightened(0.2)
	heap.flood(0.0, 0.8).use(GREY.lightened(0.15)).block(Vector3.ZERO, Vector3(3.9, 1.0, 3.9))
	heap.use(pale).block(Vector3(0, 1.0, 0), Vector3(3.2, 0.5, 3.2))
	heap.lathe(Vector3(0, 1.5, 0), PackedVector2Array([Vector2(1.75, 0), Vector2(1.52, 7.6), Vector2(1.72, 7.7), Vector2(1.72, 8.0), Vector2(2.05, 8.3), Vector2(2.05, 8.7), Vector2(1.5, 8.7), Vector2(1.4, 9.1), Vector2(0, 9.1)]), 4, false, PI * 0.25)
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI * 0.5)
		heap.use(pale.darkened(0.12)).box(turn * Vector3(0, 5.2, 1.13), Vector3(1.25, 5.6, 0.12), turn * Basis(Vector3.RIGHT, -0.021))
		heap.use(pale)
		for y: float in [2.55, 7.85]:
			heap.box(turn * Vector3(0, y, 1.20), Vector3(1.55, 0.16, 0.22), turn)
	# The lantern
	const LOW := 10.6
	heap.flood(0.0, 0.0).use(IRON).block(Vector3(0, LOW, 0), Vector3(1.7, 0.18, 1.7))
	heap.use(Color(1.0, 0.72, 0.38), 0.22).lathe(Vector3(0, LOW + 0.35, 0), PackedVector2Array([Vector2(0.52, 0), Vector2(0.78, 1.7)]), 4, false, PI * 0.25)
	heap.use(IRON)
	for k in 4:
		var way := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
		heap.bar(Vector3(way.x * 0.60, LOW + 0.15, way.y * 0.60), Vector3(way.x * 0.88, LOW + 2.15, way.y * 0.88), 0.11)
		heap.limb(PackedVector3Array([Vector3(way.x * 1.1, LOW + 0.1, way.y * 1.1), Vector3(way.x * 1.35, LOW + 0.8, way.y * 1.35), Vector3(way.x * 0.95, LOW + 1.5, way.y * 0.95)]), PackedFloat32Array([0.05]) + PackedFloat32Array([0.06, 0.03]), 5)
		var u := way.rotated(PI * 0.25)
		heap.bar(Vector3(u.x * 0.42, LOW + 0.3, u.y * 0.42), Vector3(u.x * 0.60, LOW + 2.1, u.y * 0.60), 0.05)
	heap.lathe(Vector3(0, LOW + 2.1, 0), PackedVector2Array([Vector2(1.02, 0), Vector2(1.02, 0.12), Vector2(0.5, 0.7), Vector2(0.34, 1.0), Vector2(0.42, 1.15), Vector2(0.10, 1.5), Vector2(0.04, 2.1)]), 8, false, PI / 8.0)
	return PackedVector3Array([Vector3(0, LOW + 1.2, 0)])


## A bronze horse that rears and a man who holds it, on a pylon in stripes of stone.
## `side` is which of the pair: they are mirror images.
func _horse(heap: KitMarkHeap, side: float) -> void:
	heap.flood(0.0, 0.7).use(GREY).block(Vector3.ZERO, Vector3(4.6, 0.6, 3.2))
	for k in 9:
		heap.use(WHITE.darkened(0.08) if k % 2 else Color(0.47, 0.44, 0.41)).block(Vector3(0, 0.6 + k * 0.48, 0), Vector3(3.9 if k % 2 else 3.8, 0.48, 2.5 if k % 2 else 2.4))
	heap.use(WHITE).block(Vector3(0, 4.92, 0), Vector3(4.5, 0.35, 3.1))
	heap.block(Vector3(0, 5.27, 0), Vector3(3.8, 0.3, 2.4))
	heap.use(BRONZE).flood(4.9, 1.6)
	heap.at = Transform3D(Basis.from_scale(Vector3.ONE * 1.22), Vector3(-0.2 * side, 5.57, 0))
	var limb := func(points: Array, radii: Array, sides := 8) -> void:
		var path := PackedVector3Array()
		for p: Vector3 in points:
			path.append(Vector3(p.x * side, p.y, p.z))
		heap.limb(path, PackedFloat32Array(radii), sides)
	var v := func(x: float, y: float, z := 0.0) -> Vector3: return Vector3(x, y, z)
	limb.call([v.call(-1.0, 1.28), v.call(-0.86, 1.32), v.call(-0.55, 1.42), v.call(0.0, 1.70), v.call(0.45, 2.08), v.call(0.76, 2.42), v.call(0.86, 2.56)], [0.02, 0.27, 0.41, 0.37, 0.43, 0.29, 0.1], 12)
	limb.call([v.call(0.50, 2.25), v.call(0.80, 2.72), v.call(0.95, 3.12), v.call(1.12, 3.38), v.call(1.2, 3.42)], [0.36, 0.27, 0.19, 0.15, 0.03], 10)
	limb.call([v.call(1.0, 3.42), v.call(1.12, 3.38), v.call(1.36, 3.18), v.call(1.60, 2.90), v.call(1.65, 2.84)], [0.03, 0.17, 0.155, 0.09, 0.02], 9) # head
	limb.call([v.call(0.36, 2.52), v.call(0.62, 2.98), v.call(0.86, 3.36), v.call(1.08, 3.60)], [0.05, 0.13, 0.13, 0.03], 5) # mane
	limb.call([v.call(-0.92, 1.42), v.call(-1.22, 1.42), v.call(-1.42, 1.0), v.call(-1.36, 0.45), v.call(-1.2, 0.15)], [0.07, 0.12, 0.16, 0.12, 0.02], 7) # tail
	for z: float in [-1.0, 1.0]:
		limb.call([v.call(1.04, 3.45, z * 0.08), v.call(1.02, 3.66, z * 0.11)], [0.05, 0.01], 5)
		limb.call([v.call(-0.62, 1.38, z * 0.16), v.call(-0.36, 0.92, z * 0.27), v.call(-0.80, 0.52, z * 0.25), v.call(-0.66, 0.14, z * 0.25), v.call(-0.55, 0.0, z * 0.25)], [0.30, 0.19, 0.09, 0.07, 0.11])
	limb.call([v.call(0.58, 2.05, -0.2), v.call(1.10, 2.10, -0.26), v.call(1.22, 1.62, -0.25), v.call(1.08, 1.46, -0.25)], [0.22, 0.11, 0.065, 0.09])
	limb.call([v.call(0.55, 1.98, 0.2), v.call(1.02, 1.72, 0.25), v.call(0.86, 1.24, 0.24), v.call(0.98, 1.10, 0.24)], [0.22, 0.11, 0.065, 0.09])
	# The man, leaning back against the pull
	limb.call([v.call(0.66, 1.00, 0.80), v.call(0.62, 1.28, 0.78), v.call(0.66, 1.56, 0.74), v.call(0.72, 1.74, 0.70), v.call(0.76, 1.84, 0.68)], [0.19, 0.165, 0.23, 0.15, 0.07], 9)
	limb.call([v.call(0.76, 1.80, 0.68), v.call(0.80, 1.92, 0.66), v.call(0.82, 2.05, 0.65), v.call(0.82, 2.14, 0.65)], [0.07, 0.125, 0.12, 0.02], 9)
	limb.call([v.call(0.68, 1.04, 0.88), v.call(1.00, 0.62, 0.92), v.call(1.02, 0.12, 0.90), v.call(1.16, 0.04, 0.92)], [0.16, 0.105, 0.065, 0.05])
	limb.call([v.call(0.62, 1.04, 0.74), v.call(0.36, 0.58, 0.72), v.call(0.02, 0.14, 0.76), v.call(0.08, 0.02, 0.78)], [0.16, 0.105, 0.065, 0.05])
	limb.call([v.call(0.72, 1.70, 0.52), v.call(1.02, 2.02, 0.42), v.call(1.36, 2.60, 0.16), v.call(1.42, 2.84, 0.06)], [0.10, 0.075, 0.055, 0.05])
	limb.call([v.call(0.64, 1.68, 0.92), v.call(0.92, 1.42, 1.08), v.call(1.22, 1.62, 0.92)], [0.10, 0.07, 0.05])
	limb.call([v.call(0.55, 1.55, 0.95), v.call(0.34, 1.1, 1.0), v.call(0.22, 0.5, 0.96), v.call(0.16, 0.05, 0.92)], [0.08, 0.17, 0.2, 0.1], 6) # cloak
	limb.call([v.call(-0.6, 0.0, 0.0), v.call(-0.1, 0.18, 0.1), v.call(0.5, 0.12, 0.4), v.call(1.2, 0.0, 0.7)], [0.3, 0.32, 0.34, 0.2], 8) # rock
	heap.at = Transform3D.IDENTITY


## Four legs with braces between them, from one height to another.
func _lattice(heap: KitMarkHeap, low: float, high: float, foot: float, head: float, parts: int, thick: float) -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k in 4:
		var c := corners[k]
		var d := corners[(k + 1) % 4]
		heap.bar(Vector3(c.x * foot, low, c.y * foot), Vector3(c.x * head, high, c.y * head), thick)
		for i in parts:
			var r0 := lerpf(foot, head, float(i) / parts)
			var r1 := lerpf(foot, head, float(i + 1) / parts)
			var y0 := lerpf(low, high, float(i) / parts)
			var y1 := lerpf(low, high, float(i + 1) / parts)
			var from := c if i % 2 else d
			var to := d if i % 2 else c
			heap.bar(Vector3(from.x * r0, y0, from.y * r0), Vector3(to.x * r1, y1, to.y * r1), thick * 0.6)
			heap.bar(Vector3(c.x * r1, y1, c.y * r1), Vector3(d.x * r1, y1, d.y * r1), thick * 0.6)


## A floodlight mast of the rail yard, 31 m. The lamps look along +Z.
func _light_mast(heap: KitMarkHeap) -> PackedVector3Array:
	heap.use(CONCRETE).block(Vector3.ZERO, Vector3(3.6, 0.5, 3.6))
	heap.use(Color(0.24, 0.25, 0.26))
	_lattice(heap, 0.5, 27.0, 1.35, 0.5, 9, 0.14)
	heap.block(Vector3(0, 27.0, 0), Vector3(5.0, 0.12, 1.9))
	for y: float in [27.7, 28.4]:
		for z: float in [-0.9, 0.9]:
			heap.box(Vector3(0, y, z), Vector3(5.0, 0.05, 0.05))
	for x: float in [-2.45, -1.2, 1.2, 2.45]:
		heap.box(Vector3(x, 29.0, 0.9), Vector3(0.08, 4.0, 0.08))
	var glows := PackedVector3Array()
	for row in 2:
		for k in 5:
			var at := Vector3((k - 2) * 1.05, 29.2 + row * 1.2, 1.1)
			var tip := Basis(Vector3.RIGHT, 0.5)
			heap.use(IRON).box(at, Vector3(0.78, 0.72, 0.4), tip)
			heap.use(Color(0.86, 0.93, 1.0), 0.95).box(at + tip * Vector3(0, 0, 0.21), Vector3(0.66, 0.6, 0.04), tip)
		glows.append(Vector3(0, 29.2 + row * 1.2, 1.6))
	return glows


## A tower crane, 52 m high; its arm reaches 46 m along +X.
func _crane(heap: KitMarkHeap) -> PackedVector3Array:
	const TOP := 46.0
	heap.use(CONCRETE).block(Vector3.ZERO, Vector3(5.0, 1.0, 5.0))
	heap.use(Color(0.62, 0.44, 0.12)).flood(0.0, 0.9)
	_lattice(heap, 1.0, TOP, 0.9, 0.9, 18, 0.2)
	heap.block(Vector3(0, TOP, 0), Vector3(2.6, 0.8, 2.6))
	var peak := Vector3(0, TOP + 8.0, 0)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.8, 0.8]:
			heap.bar(Vector3(x, TOP + 0.8, z), peak, 0.16)
	# The arm, a triangle of lattice, and the short one with its weights
	var y := TOP + 1.2
	for arm: Array in [[46.0, 20], [-14.0, 6]]:
		var reach: float = arm[0]
		var parts: int = arm[1]
		for z: float in [-0.7, 0.7]:
			heap.bar(Vector3(0, y, z), Vector3(reach, y, z), 0.15)
		heap.bar(Vector3(0, y + 1.3, 0), Vector3(reach, y + 1.3, 0), 0.16)
		for i in parts:
			var a := reach * i / parts
			var b := reach * (i + 1) / parts
			for z: float in [-0.7, 0.7]:
				heap.bar(Vector3(a, y, z), Vector3((a + b) * 0.5, y + 1.3, 0), 0.08)
				heap.bar(Vector3((a + b) * 0.5, y + 1.3, 0), Vector3(b, y, z), 0.08)
			heap.bar(Vector3(a, y, -0.7), Vector3(b, y, 0.7), 0.08)
	for x: float in [16.0, 34.0, -12.0]:
		heap.bar(peak, Vector3(x, y + 1.3, 0), 0.07)
	heap.use(CONCRETE).box(Vector3(-12.0, y - 1.2, 0), Vector3(3.0, 2.6, 1.3))
	heap.use(WHITE).box(Vector3(1.6, y - 1.0, 1.4), Vector3(1.6, 2.0, 1.4))
	heap.use(Color(1.0, 0.85, 0.6), 0.10).box(Vector3(2.42, y - 0.8, 1.4), Vector3(0.05, 1.1, 1.2))
	heap.use(IRON).bar(Vector3(27, y, 0), Vector3(27, y - 20.0, 0), 0.06)
	heap.box(Vector3(27, y - 20.4, 0), Vector3(0.5, 0.9, 0.3))
	# In December the arms carry strings of lamps.
	heap.use(Color(1.0, 0.86, 0.62), 0.16)
	for k in 15:
		heap.box(Vector3(2.0 + k * 3.1, y - 0.12, 0.75), Vector3(0.35, 0.16, 0.16))
	return PackedVector3Array([peak + Vector3(0, 0.6, 0), Vector3(46.0, y + 1.8, 0), Vector3(-14.0, y + 1.8, 0)])


## An old gateway of dark red brick, 22 m wide; its pillars have white pointed caps.
## Bricks and white stone are apart, for only bricks have joints.
func _red_gate(bricks: KitMarkHeap, trim: KitMarkHeap) -> PackedVector3Array:
	bricks.flood(0.0, 0.55).use(Color(0.40, 0.13, 0.10))
	trim.flood(0.0, 0.55).use(WHITE)
	var through: Array[Transform3D] = [Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.8)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.8))]
	bricks.sweep(through, _arch(4.0, 7.2, 1.9, 3.4), true)
	_gable(bricks, Vector3(0, 7.45, 0), 7.0, 1.4, 2.6)
	# A frame round the arch, a cornice, and a lit niche in the gable.
	for k in 13:
		var a := PI * k / 12.0
		trim.box(Vector3(cos(a) * 2.1, 3.4 + sin(a) * 2.1, 0.84), Vector3(0.42, 0.34, 0.12), Basis(Vector3.BACK, a))
	trim.block(Vector3(0, 7.2, 0), Vector3(8.4, 0.25, 2.0))
	for s: float in [-1.0, 1.0]:
		bricks.at = Transform3D(Basis.IDENTITY, Vector3(s * 7.4, 0, 0))
		bricks.sweep(through, _arch(2.2, 4.6, 0.75, 2.1), true)
		bricks.at = Transform3D.IDENTITY
		bricks.block(Vector3(s * 10.8, 0, 0), Vector3(1.4, 2.8, 0.7))
		trim.use(WHITE).block(Vector3(s * 7.4, 4.6, 0), Vector3(4.6, 0.18, 1.9))
		trim.use(IRON).block(Vector3(s * 7.4, 0.05, 0), Vector3(1.4, 2.7, 0.06))
		trim.use(WHITE)
		for pillar: Array in [[4.6, 7.0, 1.3], [9.9, 4.6, 1.1]]:
			var foot := Vector3(s * pillar[0], 0, 0.1)
			var tall: float = pillar[1]
			var wide: float = pillar[2]
			trim.block(foot, Vector3(wide + 0.25, 0.6, 2.0))
			bricks.block(foot + Vector3(0, 0.6, 0), Vector3(wide, tall - 0.6, 1.8))
			for y: float in [tall * 0.55, tall]:
				trim.block(foot + Vector3(0, y, 0), Vector3(wide + 0.3, 0.22, 2.1))
			trim.lathe(foot + Vector3(0, tall + 0.22, 0), PackedVector2Array([Vector2(0.95, 0), Vector2(0.55, 1.1), Vector2(0.05, 2.6)]), 4, false, PI * 0.25)
	trim.use(Color(1.0, 0.75, 0.42), 0.14).box(Vector3(0, 8.4, 0.72), Vector3(0.6, 0.9, 0.05))
	trim.flood(0.0, 0.0)
	_leaf(trim, Vector3(-1.85, 0.1, 0.2), 1.0, 1.8, 3.3)
	_leaf(trim, Vector3(1.85, 0.1, 0.2), -1.0, 1.8, 3.3)
	return PackedVector3Array([Vector3(0, 4.2, 1.4)])


## The outline of a wall `half` metres to each side with a round-headed way through it,
## clockwise as seen from the front.
static func _arch(half: float, tall: float, way: float, spring: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-half, 0), Vector2(-half, tall), Vector2(half, tall), Vector2(half, 0), Vector2(way, 0)])
	for k in 13:
		out.append(Vector2(cos(PI * k / 12.0) * way, spring + sin(PI * k / 12.0) * way))
	out.append(Vector2(-way, 0))
	out.append(Vector2(-half, 0))
	return out


## A covered footbridge of brown steel across the road, along X. options: span (52),
## clear (5.6, the height under it), columns (their places along it), drop (how far
## the columns go down below the road, 0).
func _footbridge(place: Transform3D, options: Dictionary) -> void:
	var span: float = options.get("span", 52.0)
	var low: float = options.get("clear", 5.6)
	var drop: float = options.get("drop", 0.0)
	var brown := Color(0.24, 0.15, 0.10)
	const WIDE := 3.6
	const TALL := 3.0
	var steel := KitMarkHeap.new()
	steel.use(brown)
	steel.box(Vector3(0, low - 0.35, 0), Vector3(span, 0.7, WIDE - 0.5))
	steel.box(Vector3(0, low + 0.05, 0), Vector3(span, 0.18, WIDE + 0.2))
	steel.box(Vector3(0, low + TALL - 0.2, 0), Vector3(span, 0.45, WIDE + 0.1))
	var parts := roundi(span / 3.0)
	for s: float in [-1.0, 1.0]:
		var z := s * WIDE * 0.5
		steel.use(brown.lightened(0.08)).box(Vector3(0, low + 0.6, z), Vector3(span, 1.05, 0.08))
		steel.use(brown.darkened(0.2))
		for k in parts * 5:
			steel.box(Vector3((k + 0.5) * span / parts / 5.0 - span * 0.5, low + 0.6, z + s * 0.06), Vector3(0.10, 0.98, 0.05))
		steel.use(brown)
		steel.box(Vector3(0, low + 1.16, z), Vector3(span, 0.10, 0.2))
		for k in parts + 1:
			steel.box(Vector3(k * span / parts - span * 0.5, low + TALL * 0.5, z), Vector3(0.18, TALL, 0.26))
	# A round roof under snow
	var hoops := PackedVector2Array()
	for k in 9:
		var a := PI * (1.0 - k / 8.0)
		hoops.append(Vector2(cos(a) * (WIDE * 0.5 + 0.25), low + TALL + sin(a) * 0.75))
	var along: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-span * 0.5, 0, 0)), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(span * 0.5, 0, 0))]
	steel.sweep(along, hoops)
	for x: float in options.get("columns", [-span * 0.5 + 1.5, span * 0.5 - 1.5]):
		for z: float in [-1.2, 1.2]:
			steel.use(brown).block(Vector3(x, -drop, z), Vector3(0.45, low + drop - 0.6, 0.45))
		steel.box(Vector3(x, low - 0.85, 0), Vector3(0.5, 0.35, WIDE + 0.4))
	# The stair houses at both ends
	var glass := KitMarkHeap.new()
	glass.use(brown.lightened(0.06), 1.0)
	for s: float in [-1.0, 1.0]:
		var tower := KitMarkHeap.rect(4.4, 7.5, Vector2(s * (span * 0.5 + 2.2), 0))
		steel.use(brown.lightened(0.05)).prism(tower, 0.0, low + TALL + 0.4)
		steel.use(brown).prism(tower, low + TALL + 0.2, low + TALL + 0.7, 0.25, true)
		for y: float in [0.0, 1.3, low]:
			steel.prism(tower, y, y + 0.16, 0.08)
		var x := s * (span * 0.5 + 2.2)
		for z: float in [-3.78, 3.78]: # a strip of glass up the stairs
			glass.wall(Vector2(x - signf(z) * -0.75, z), Vector2(x - signf(z) * 0.75, z), 1.45, low + TALL - 0.2, 0.0, 1.5, 0.0)
	for s: float in [-1.0, 1.0]:
		var z := s * WIDE * 0.5
		var a := Vector2(-span * 0.5 * s, z)
		glass.wall(Vector2(-a.x, z), a, low + 1.2, low + TALL - 0.4, 0.0, span, 0.0)
	_show(steel, _solid({"gloss": 0.5, "streaks": 0.35}), place, 500.0)
	_show(glass, _wall({"grid": Vector2(1.5, 1.45), "window": Vector4(0, 0, 0.68, 0.60), "frame_wide": 0.06, "frame": brown, "panes": Vector2(1, 1), "homes": 0.0, "lit_share": 0.97, "lit_run": 9.0, "deep": 3.4, "lamps": 0.24, "hall": 0.6,
		"office_light": Vector3(1.0, 0.86, 0.62), "sheen": 0.02}), place, 500.0)
	for s: float in [-1.0, 1.0]:
		_light(place * Vector3(s * (span * 0.5 - 1.0), 2.6, 4.6), Color(0.95, 0.95, 0.85), 12.0, 14.0, 80.0)


# --- Pictures -----------------------------------------------------------------------

func demo() -> Array:
	var from_left := Basis(Vector3.UP, PI * 0.5) # stands on the left of the road, looks to +X
	var from_right := Basis(Vector3.UP, -PI * 0.5)
	put("cemetery_gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -250)))
	put("nordstar", Transform3D(Basis(Vector3.UP, PI + 0.2), Vector3(0, 0, 420)))
	put("spire_tower", Transform3D(from_left, Vector3(-12, 0, -150)))
	put("legs_house", Transform3D(from_left, Vector3(-14, 0, 20)))
	put("hyatt", Transform3D(from_right, Vector3(14, 0, 40)))
	put("azhur", Transform3D(from_right, Vector3(13, 0, -50)))
	put("yar", Transform3D(from_right, Vector3(14, 0, -120)))
	put("red_gate", Transform3D(from_right, Vector3(10, 0, -174)))
	put("station", Transform3D(from_right, Vector3(24, 0, 190)))
	put("horses", Transform3D(Basis.IDENTITY, Vector3(-8.5, 0, -70)), {"side": 1})
	put("horses", Transform3D(Basis.IDENTITY, Vector3(8.5, 0, -77)), {"side": -1})
	put("pylon", Transform3D(from_left, Vector3(-8.5, 0, 150)))
	put("pylon", Transform3D(from_right, Vector3(8.5, 0, 112)))
	put("footbridge", Transform3D(Basis.IDENTITY, Vector3(0, 0, 250)), {"span": 52.0})
	for z: float in [122.0, 160.0, 214.0, 262.0]: # the test street has no lamps out here
		town.omni(Vector3(-5, 8.5, z), Town.SODIUM, 60.0, 34.0, 400.0)
	put("vase_office", Transform3D(Basis.IDENTITY, Vector3(-190, 0, 160)))
	put("twin_towers", Transform3D(Basis(Vector3.UP, 0.9), Vector3(-330, 0, 330)))
	put("light_mast", Transform3D(Basis(Vector3.UP, 1.2), Vector3(-70, 0, 200)))
	put("crane", Transform3D(Basis(Vector3.UP, 0.5), Vector3(-130, 0, 260)))
	return [
		["gate_300m", Vector3(1.8, 1.15, 40), Vector3(0, 6, -250)],
		["gate_120m", Vector3(1.8, 1.15, -130), Vector3(0, 6, -250)],
		["gate_35m", Vector3(1.8, 1.15, -213), Vector3(0, 5.5, -250)],
		["nordstar_550m", Vector3(-1.8, 1.15, -130), Vector3(0, 46, 420)],
		["nordstar_150m", Vector3(-1.8, 1.15, 270), Vector3(6, 66, 420)],
		["nordstar_60m", Vector3(-1.8, 1.15, 356), Vector3(4, 26, 420)],
		["spire_60m", Vector3(1.8, 1.15, -90), Vector3(-30, 40, -160)],
		["spire_250m", Vector3(1.8, 1.15, 98), Vector3(-6, 52, -150)],
		["legs_side", Vector3(2.0, 1.15, 88), Vector3(-14, 14, 10)],
		["legs_under", Vector3(2.0, 1.15, 32), Vector3(-20, 6, 8)],
		["hyatt", Vector3(-1.8, 1.15, 84), Vector3(16, 14, 40)],
		["azhur", Vector3(-1.8, 1.15, -18), Vector3(14, 9, -52)],
		["yar", Vector3(-1.8, 1.15, -84), Vector3(14, 9, -122)],
		["horses", Vector3(1.8, 1.15, -54), Vector3(0, 5.5, -74)],
		["red_gate", Vector3(-1.8, 1.15, -158), Vector3(10, 4, -174)],
		["station", Vector3(-1.8, 1.15, 122), Vector3(24, 9, 186)],
		["pylon", Vector3(1.8, 1.15, 130), Vector3(-6, 6.0, 150)],
		["footbridge", Vector3(1.8, 1.15, 214), Vector3(0, 6, 250)],
		["bridge_view", Vector3(0, 7.0, 90), Vector3(-190, 40, 262)],
	]
