class_name KitVillage
extends RefCounted
## Barvikha Luxury Village: plain larch boxes with shop windows cut into them like pictures,
## the hotel behind its comb of fins, the round house, and what stands about them. All of it is
## baked into a few big lots, one mesh for each material, so that the whole village costs a few
## dozen draw calls. Heaps for shaders/kit_village_larch and kit_village_shop, whose heads tell
## what COLOR and UV2 mean; everything painted is a PropShape.
## The front of a thing is +Z. `boxes` and `hotel` stand on an outline (options.at, x and z from
## the place), `drum`, `cube`, `bridge` and the small things have the place in their middle.

const LARCH := Color(0.91, 0.625, 0.315)
const RUST := Color(0.50, 0.27, 0.15)
const STEEL := Color(0.105, 0.105, 0.11, 0.2)
const DARK_GLASS := Color(0.07, 0.075, 0.09, 0.04)
const WHITE := Color(0.80, 0.80, 0.78, 0.35)
const ZINC := Color(0.50, 0.51, 0.52, 0.25)
const COOL_SHOP := Color(1.0, 0.95, 0.87)
const GOLD_SHOP := Color(1.0, 0.78, 0.48)
const WASH := Color(1.0, 0.72, 0.42) # what the planks throw back
const PINK := Color(1.0, 0.22, 0.34)
const UNDER := -1.6 # how far walls go into the ground
const LOT := 105.0 # metres round the first thing of a lot that belong to it

const SILL := 0.3
const PANE_TALL := 3.0
const RECESS := 0.4
const FLOOR := 3.9 # of the first storey of the hotel

enum {THING, BACK, CEILING, FLOORING, POSTER, SIDE, ROOMS, BAR, WOOD, EVEN, HALL} # kinds of kit_village_shop

var town: Town

var _lots: Array[Lot] = []
var _halos := {} # [lot, colour, size, strength] -> places
var _pieces := {} # small things that are made once
var _figures: Array[Heap] = []
var _turn := 0 # counts the shops, so that neighbours never look the same


## A painted heap that can also hang sheets with UV in metres.
class Heap:
	extends KitMarkHeap

	var pane := Vector4.ZERO # the glass that things stand behind, see kit_village_shop: x and z of its front, how far out it is, 1
	var rim := Vector4.ZERO # where it ends: its middle along the wall, half its width, foot and top
	var _panes := PackedVector4Array()
	var _rims := PackedVector4Array()

	## `size` is that of the pane, whose lower left corner is the middle of `glass`.
	func behind(glass: Transform3D, size: Vector2) -> Heap:
		var out := glass.basis.z.normalized()
		pane = Vector4(out.x, out.z, out.dot(glass.origin), 1.0)
		rim = Vector4(Vector3(out.z, 0, -out.x).dot(glass * Vector3(size.x * 0.5, 0, 0)), size.x * 0.5, glass.origin.y, glass.origin.y + size.y)
		return self

	func free_standing() -> Heap:
		pane = Vector4.ZERO
		return self

	func _push(points: PackedVector3Array, normals: PackedVector3Array, uvs := PackedVector2Array()) -> void:
		super(points, normals, uvs)
		_mark(points.size())

	func _mark(many: int) -> void:
		var marks := PackedVector4Array()
		marks.resize(many)
		marks.fill(pane)
		_panes.append_array(marks)
		marks.fill(rim)
		_rims.append_array(marks)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colours
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_TEX_UV2] = _floods
		arrays[Mesh.ARRAY_CUSTOM0] = _panes.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = _rims.to_byte_array().to_float32_array()
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		return made

	func tell(kind: float, own := 0.0) -> Heap:
		lamp = kind
		lit = own
		return self

	## Seen from where `right` runs to the right and `up` upwards.
	func sheet(corner: Vector3, right: Vector3, up: Vector3, from := Vector2.ZERO, size := Vector2.ZERO) -> void:
		var wide := size if size else Vector2(right.length(), up.length())
		var tl := from + Vector2(0, wide.y)
		var br := from + Vector2(wide.x, 0)
		quad(corner, corner + up, corner + right + up, corner + right, PackedVector2Array([from, tl, from + wide, from, from + wide, br]))

	## A wall in the plane z = 0 with holes in it, without a crack anywhere.
	func pierced(wide: float, low: float, high: float, holes: Array[Rect2], run: float) -> void:
		var xs := PackedFloat32Array([0.0, wide])
		var ys := PackedFloat32Array([low, high])
		for hole in holes:
			xs.append_array([hole.position.x, hole.end.x])
			ys.append_array([hole.position.y, hole.end.y])
		xs.sort()
		ys.sort()
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		for i in xs.size() - 1:
			for k in ys.size() - 1:
				var a := Vector2(xs[i], ys[k])
				var c := Vector2(xs[i + 1], ys[k + 1])
				if c.x - a.x < 0.001 or c.y - a.y < 0.001:
					continue
				var middle := (a + c) * 0.5
				if holes.any(func(hole: Rect2) -> bool: return hole.has_point(middle)):
					continue
				for p: Vector2 in [a, Vector2(a.x, c.y), c, a, c, Vector2(c.x, a.y)]:
					points.append(Vector3(p.x, p.y, 0))
					normals.append(Vector3.BACK)
					uvs.append(Vector2(run + p.x, p.y))
		_push(points, normals, uvs)

	func join(from: Heap, place: Transform3D) -> void:
		var to := at * place
		_points.append_array(to * from._points)
		_normals.append_array(Transform3D(to.basis.orthonormalized(), Vector3.ZERO) * from._normals)
		_colours.append_array(from._colours)
		_uvs.append_array(from._uvs)
		_floods.append_array(from._floods)
		_mark(from._points.size())


## Everything of one end of the village.
class Lot:
	var middle: Vector3
	var larch := Heap.new()
	var shop := Heap.new()
	var setts := Heap.new()
	var shade := Heap.new() # never seen, only casts the shadows
	var solid := PropShape.new()
	var screens: Array[Transform3D] = []

	## What is added next stands here.
	func stand(at: Transform3D) -> void:
		shop.free_standing()
		for heap: Heap in [larch, shop, setts, shade]:
			heap.at = at
		solid.at = at


func _init(on: Town) -> void:
	town = on


## What a thing covers: width, depth, height.
static func ground(kind: String, options := {}) -> Vector3:
	match kind:
		"boxes", "hotel":
			var box := Rect2()
			var ring := _turned(options.at, options.get("front", Vector2(0, 1)))
			for i in ring.size():
				box = box.expand(ring[i]) if i else Rect2(ring[i], Vector2.ZERO)
			return Vector3(box.size.x, box.size.y, options.get("tall", 8.5 if kind == "boxes" else 11.0))
		"drum": return Vector3(options.get("wide", 15.0), options.get("deep", 21.0), 9.4)
		"cube": return Vector3(8.0, 8.0, 7.6 + options.get("step", 0.12))
		"bridge": return Vector3(options.get("long", 14.0), 2.8, 7.6)
		"flagpole": return Vector3(0.4, 0.4, 9.0)
		"flood_pole": return Vector3(0.5, 0.5, 9.0)
		"video_screen": return Vector3(3.3, 0.9, 7.9)
		"board": return Vector3(2.8, 0.5, 3.5)
		"round_bed": return Vector3(3.0, 3.0, 0.8)
		"ball": return Vector3(0.45, 0.45, 0.5)
		"setts": return Vector3(options.get("wide", 10.0), options.get("deep", 10.0), 0.05)
		"poster_stand": return Vector3(1.4, 0.4, 2.6)
	push_error("the village has no " + kind)
	return Vector3.ZERO


func put(kind: String, place: Transform3D, options := {}) -> void:
	var lot := _lot(place.origin)
	var here := Transform3D(place.basis, place.origin - lot.middle)
	lot.stand(here)
	match kind:
		"boxes": _boxes(lot, here, options)
		"hotel": _hotel(lot, here, options)
		"drum": _drum(lot, options)
		"cube": _cube(lot, options)
		"bridge": _bridge(lot, options)
		"video_screen": _video_screen(lot, options)
		"board": _board(lot, options)
		"poster_stand": _poster_stand(lot, options)
		"setts":
			var size := Vector2(options.get("wide", 10.0), options.get("deep", 10.0))
			lot.setts.tell(size.x * 0.5, size.y * 0.5).sheet(Vector3(-size.x * 0.5, options.get("lift", 0.05), size.y * 0.5), Vector3(size.x, 0, 0), Vector3(0, 0, -size.y), -size * 0.5)
		"flagpole", "flood_pole", "round_bed", "ball":
			_join(lot.solid, _piece(kind), here)
			if kind == "flagpole": # in the larch heap, for the floodlights reach it there
				lot.larch.use(Color(0.93, 0.93, 0.92), 0.36).tell(-2.0, 0.0)
				lot.larch.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.065, 0.0), Vector2(0.060, 3.0), Vector2(0.034, 8.9), Vector2(0.07, 8.94), Vector2(0.07, 9.0), Vector2(0.0, 9.06)]), 9)
			if kind == "flagpole" or kind == "flood_pole":
				lot.shade.block(Vector3(0, UNDER * 0.2, 0), Vector3(0.12, 9.0, 0.12))
			if kind == "flood_pole":
				for x: float in [-0.75, -0.25, 0.25, 0.75]:
					_halo(lot, here * Vector3(x, 8.76, 0.30), Color(1.0, 0.80, 0.52), 1.5, 0.75)
		_:
			push_error("the village has no " + kind)
			return
	_note(kind, place, options)


## Tells the town which ground is taken.
func _note(kind: String, place: Transform3D, options: Dictionary) -> void:
	if kind in ["boxes", "hotel", "setts"]: # these note their own boxes, or nothing
		return
	var size := ground(kind, options)
	var what: String = {"drum": "house", "cube": "house", "bridge": "deck", "flagpole": "post", "flood_pole": "post", "video_screen": "post", "board": "post"}.get(kind, "prop")
	town.taken.note(what, "village_" + kind, Taken.patch(place, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y)), 4.3 if kind == "bridge" else 0.0, size.z)


func finish() -> void:
	var larch := town.shader("kit_village_larch", {"noise": town.noise})
	var shop := town.shader("kit_village_shop", {"noise": town.noise})
	var solid := town.shader("kit_prop", {"noise": town.noise})
	var setts := town.shader("kit_village_setts", {"noise": town.noise})
	var screen := town.shader("kit_village_screen")
	for lot in _lots:
		var place := [Transform3D(Basis.IDENTITY, lot.middle)]
		for pair: Array in [[lot.larch, larch], [lot.shop, shop], [lot.setts, setts]]:
			if not pair[0].is_empty():
				town.scatter(pair[0].mesh(), pair[1], place, false)
		if lot.solid.parts:
			town.scatter(lot.solid.meshes().solid, solid, place, false)
		if not lot.shade.is_empty():
			town.cast(lot.shade.mesh(), solid, place, 170.0)
		if lot.screens:
			var pane := Heap.new()
			for one in lot.screens:
				pane.at = one
				pane.sheet(Vector3(-1.5, -2.5, 0), Vector3(3, 0, 0), Vector3(0, 5, 0), Vector2.ZERO, Vector2.ONE)
			town.scatter(pane.mesh(), screen, place, false)
	for how: Array in _halos:
		town.halo(_halos[how], how[1], how[2], how[3], town.home(how[0]))
	_lots.clear()
	_halos.clear()


func _lot(at: Vector3) -> Lot:
	for lot in _lots:
		if Vector2(lot.middle.x - at.x, lot.middle.z - at.z).length() < LOT:
			return lot
	var made := Lot.new()
	made.middle = at
	_lots.append(made)
	return made


func _halo(lot: Lot, at: Vector3, colour: Color, size: float, strength: float) -> void:
	_halos.get_or_add([lot.middle, colour, size, strength], []).append(Transform3D(Basis.IDENTITY, lot.middle + at))


## Light on snow, cars and walls round about.
func _light(lot: Lot, at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var lamp := town.omni(lot.middle + at, colour, energy, reach, 130.0)
	lamp.light_specular = 0.2
	lamp.light_volumetric_fog_energy = 0.2


static func _join(to: PropShape, from: PropShape, place: Transform3D) -> void:
	var a: PropShape.Part = from.parts.solid
	var b: PropShape.Part = to.parts.get_or_add("solid", PropShape.Part.new())
	var base := b.points.size()
	b.points.append_array(place * a.points)
	b.normals.append_array(Transform3D(place.basis, Vector3.ZERO) * a.normals)
	b.colours.append_array(a.colours)
	b.uvs.append_array(a.uvs)
	for k in a.order:
		b.order.append(base + k)


# --- Outlines -------------------------------------------------------------------

## An outline as seen by somebody who stands before its front.
static func _turned(ring: PackedVector2Array, front: Vector2) -> PackedVector2Array:
	front = front.normalized()
	var out := PackedVector2Array()
	for p in ring:
		out.append(Vector2(p.dot(Vector2(front.y, -front.x)), p.dot(front)))
	return out


## Plain boxes side by side that fill an outline, about `wide` metres each: x and z.
## They end where the outline jumps, or it would look like one long shed.
static func _cut(ring: PackedVector2Array, wide: float, dice: RandomNumberGenerator) -> Array[Rect2]:
	var low := INF
	var high := -INF
	var jumps := PackedFloat32Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		low = minf(low, a.x)
		high = maxf(high, a.x)
		if absf(b.x - a.x) < 1.2 and absf(b.y - a.y) > 2.5:
			jumps.append((a.x + b.x) * 0.5)
	jumps.sort()
	var cuts := PackedFloat32Array([low])
	for x in jumps:
		if x - cuts[-1] > 9.0 and high - x > 9.0:
			cuts.append(x)
	cuts.append(high)
	var out: Array[Rect2] = []
	for i in cuts.size() - 1:
		var parts := maxi(1, roundi((cuts[i + 1] - cuts[i]) / wide))
		var from := cuts[i]
		for k in parts:
			var to := cuts[i + 1] if k == parts - 1 else lerpf(cuts[i], cuts[i + 1], (k + 1.0 + dice.randf_range(-0.16, 0.16)) / parts)
			var fronts := PackedFloat32Array()
			var backs := PackedFloat32Array()
			for step in 7:
				var x := lerpf(from, to, (step + 0.5) / 7.0)
				var first := INF
				var last := -INF
				for n in ring.size():
					var a := ring[n]
					var b := ring[(n + 1) % ring.size()]
					if (a.x <= x) != (b.x <= x):
						var z := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
						first = minf(first, z)
						last = maxf(last, z)
				if last > first:
					fronts.append(last)
					backs.append(first)
			if fronts:
				fronts.sort()
				backs.sort()
				var back := backs[backs.size() / 2]
				out.append(Rect2(from, back, to - from, fronts[fronts.size() / 2] - back))
			from = to
	return out


## The frame of a wall: x along it to the right as seen from outside, y up, z outwards.
static func _wall_at(box: Rect2, side: int) -> Transform3D:
	match side:
		0: return Transform3D(Basis.IDENTITY, Vector3(box.position.x, 0, box.end.y)) # front
		1: return Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), Vector3(box.end.x, 0, box.end.y)) # right
		2: return Transform3D(Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1)), Vector3(box.end.x, 0, box.position.y)) # back
	return Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(box.position.x, 0, box.position.y)) # left


# --- Boxes of larch -------------------------------------------------------------

func _boxes(lot: Lot, place: Transform3D, options: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", 1)
	var front: Vector2 = options.get("front", Vector2(0, 1)).normalized()
	var tall: float = options.get("tall", 8.5)
	var share: float = options.get("lit", 0.9)
	var quiet: bool = options.get("quiet", false) # behind the others: fewer windows, no light of its own
	var stand := place * Transform3D(Basis(Vector3(front.y, 0, -front.x), Vector3.UP, Vector3(front.x, 0, front.y)), Vector3.ZERO)
	var cut := _cut(_turned(options.at, front), 17.0 if not quiet else 21.0, dice)
	var from := cut[0].position.x
	var long := cut[-1].end.x - from
	var doors := {}
	for k in maxi(1, roundi(long / 40.0)):
		var wanted := from + long * (k + 0.5) / maxi(1, roundi(long / 40.0))
		var best := 0
		for i in cut.size():
			if absf(cut[i].get_center().x - wanted) < absf(cut[best].get_center().x - wanted):
				best = i
		doors[best] = true
	var odd := dice.randi() % 2
	var whole := town.taken.whole()
	for i in cut.size():
		var box := cut[i]
		var high := (i + odd) % 2 == 0
		# No two in one line: every other one is lower and stands back.
		var roof := tall + (dice.randf_range(0.2, 0.5) if high else dice.randf_range(-0.6, -0.35))
		box.size.y -= 0.0 if high else dice.randf_range(0.7, 1.0)
		var corners := PackedVector2Array()
		for p: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
			var there := stand * Vector3(p.x, 0, p.y) + lot.middle
			corners.append(Vector2(there.x, there.z))
		town.taken.note("house", "village", corners, 0.0, roof, whole)
		_box_house(lot, stand, box, roof, doors.has(i), Vector2i(int(i == 0), int(i == cut.size() - 1)), share, quiet, dice)


func _box_house(lot: Lot, stand: Transform3D, box: Rect2, roof: float, door: bool, ends: Vector2i, share: float, quiet: bool, dice: RandomNumberGenerator) -> void:
	var own := dice.randf()
	var paint := LARCH.lightened(dice.randf_range(0.0, 0.05)).darkened(dice.randf_range(0.0, 0.05))
	var middle := box.get_center()
	lot.stand(stand)
	lot.shade.box(Vector3(middle.x, (roof + UNDER) * 0.5 - 0.03, middle.y), Vector3(box.size.x - 0.12, roof - UNDER, box.size.y - 0.12))
	lot.solid.snow = 1.0
	lot.solid.box(Vector3(box.size.x - 0.10, 0.10, box.size.y - 0.10), Vector3(middle.x, roof + 0.05, middle.y), PropShape.SNOW, 0.035)
	# front
	var frame := stand * _wall_at(box, 0)
	var holes: Array[Rect2] = []
	var wide := box.size.x
	var spans := [Vector2(0.0, wide)]
	var warm := dice.randf() < 0.55
	if door:
		var x := wide * dice.randf_range(0.22, 0.30) if dice.randf() < 0.5 else wide * dice.randf_range(0.70, 0.78)
		x = clampf(x, 3.0, wide - 3.0)
		holes.append(_door(lot, frame, x, quiet))
		spans = [Vector2(0.0, x - 2.0), Vector2(x + 2.0, wide)]
	for span: Vector2 in spans:
		var room := span.y - span.x
		if room < 5.0:
			continue
		var parts := 2 if room > 17.5 or (room > 14.5 and dice.randf() < 0.4) else 1
		var cut := span.x + room * (dice.randf_range(0.36, 0.64) if parts == 2 else 1.0)
		for part: Vector2 in ([Vector2(span.x, cut), Vector2(cut, span.y)] if parts == 2 else [span]):
			if quiet and dice.randf() < 0.35:
				continue
			var a := part.x + dice.randf_range(0.9, 1.0 + (part.y - part.x) * 0.10)
			var b := part.y - dice.randf_range(0.9, 1.0 + (part.y - part.x) * 0.10)
			var hole := Rect2(a, SILL, minf(b - a, 15.0), PANE_TALL)
			holes.append(hole)
			_window(lot, frame, hole, minf(4.4, box.size.y - 1.5), warm != (dice.randf() < 0.25), dice.randf() < share, quiet, dice)
	for k in maxi(1, roundi(wide / 10.0)):
		if dice.randf() < 0.24:
			continue
		var slot := wide / maxi(1, roundi(wide / 10.0))
		holes.append(_slit(lot, frame, slot * k + dice.randf_range(0.8, maxf(0.9, slot - 3.8)), roof - dice.randf_range(2.5, 3.0), dice))
	_wall(lot, frame, wide, roof, holes, paint, 1.0 if not quiet else 0.85, own)
	if quiet and not door: # so much light on the planks has to reach the snow before them too
		_light(lot, frame * Vector3(wide * 0.5, 2.8, 3.2), WASH, 7.0, 13.0)
	if door:
		_drift(lot, frame, 0.0, spans[0].y - 0.9, dice)
		_drift(lot, frame, spans[1].x + 0.9, wide, dice)
	else:
		_drift(lot, frame, 0.0, wide, dice)
	# sides
	for side: int in [1, 3]:
		frame = stand * _wall_at(box, side)
		holes = []
		var deep := box.size.y
		if ends[0 if side == 3 else 1]:
			for k in maxi(1, int(deep / 17.0)):
				var x := 6.4 + 15.0 * k # from the front corner
				if not quiet and deep > x + 8.0:
					var hole := Rect2(x if side == 1 else deep - x - 6.0, SILL, 6.0, PANE_TALL)
					holes.append(hole)
					_window(lot, frame, hole, 4.0, warm, dice.randf() < share, quiet, dice)
				x += dice.randf_range(-3.5, 0.5)
				holes.append(_slit(lot, frame, x if side == 1 else deep - x - 3.0, roof - 2.8, dice))
			_drift(lot, frame, 0.0, deep, dice, 1.3)
		_wall(lot, frame, deep, roof, holes, paint, 0.72, own + 0.3)
	# back
	frame = stand * _wall_at(box, 2)
	holes = [_slit(lot, frame, wide * dice.randf_range(0.1, 0.5), roof - 2.8, dice)]
	var gate := Vector3(wide * 0.8, 1.1, 0.0)
	lot.solid.at = frame
	lot.solid.snow = 0.2
	lot.solid.box(Vector3(1.3, 2.3, 0.10), gate, Color(0.28, 0.29, 0.30, 0.3), 0.01)
	lot.solid.box(Vector3(0.24, 0.16, 0.14), gate + Vector3(0, 1.45, 0.06), PropShape.lit(GOLD_SHOP, 5.0))
	_wall(lot, frame, wide, roof, holes, paint, 0.62, own + 0.6)
	if not quiet:
		_light(lot, frame * Vector3(wide * 0.5, 2.8, 3.2), WASH, 7.0, 13.0)
	_drift(lot, frame, 0.0, gate.x - 0.9, dice, 1.6)


func _wall(lot: Lot, frame: Transform3D, wide: float, roof: float, holes: Array[Rect2], paint: Color, washed: float, own: float) -> void:
	lot.larch.at = frame
	lot.larch.use(paint, washed)
	lot.larch.tell(roof, fposmod(own, 1.0)).pierced(wide, UNDER, roof, holes, floorf(own * 40.0) * 1.7)


## The planks go round the corner into a window, and shine in its light.
func _reveal(lot: Lot, frame: Transform3D, hole: Rect2, deep: float, washed: float) -> void:
	lot.larch.at = frame
	lot.larch.use(LARCH, washed).flood(99.0, 0.4)
	var a := Vector3(hole.position.x, hole.position.y, 0)
	var wide := Vector3(hole.size.x, 0, 0)
	var high := Vector3(0, hole.size.y, 0)
	var back := Vector3(0, 0, -deep)
	var from := Vector2(a.x, a.y + 3.0) # clear of the snow at the foot
	lot.larch.sheet(a, wide, back, from)
	lot.larch.sheet(a + high + back, wide, -back, from)
	lot.larch.sheet(a, back, high, from)
	lot.larch.sheet(a + wide + back, -back, high, from)


## A long flat window under the roof, dark, or somebody is still in the office.
func _slit(lot: Lot, frame: Transform3D, x: float, y: float, dice: RandomNumberGenerator) -> Rect2:
	var hole := Rect2(x, y, 3.0, 0.8)
	_reveal(lot, frame, hole, 0.16, 0.7)
	lot.solid.at = frame
	lot.solid.snow = 0.0
	var middle := Vector3(hole.get_center().x, hole.get_center().y, -0.17)
	lot.solid.box(Vector3(3.0, 0.8, 0.02), middle, DARK_GLASS)
	if dice.randf() < 0.22:
		lot.shop.at = frame
		lot.shop.use(GOLD_SHOP, 0.13).tell(EVEN).sheet(Vector3(x + 0.05, y + 0.05, -0.15), Vector3(2.9, 0, 0), Vector3(0, 0.7, 0))
	for bar: Array in [[Vector3(3.0, 0.05, 0.05), Vector3(0, 0.375, 0.02)], [Vector3(3.0, 0.05, 0.05), Vector3(0, -0.375, 0.02)], [Vector3(0.05, 0.8, 0.05), Vector3(-1.475, 0, 0.02)], [Vector3(0.05, 0.8, 0.05), Vector3(1.475, 0, 0.02)], [Vector3(0.04, 0.8, 0.05), Vector3(0.45, 0, 0.02)]]:
		lot.solid.box(bar[0], middle + bar[1], STEEL)
	return hole


## A shop window with what is behind it.
func _window(lot: Lot, frame: Transform3D, hole: Rect2, deep: float, warm: bool, lit: bool, quiet: bool, dice: RandomNumberGenerator) -> void:
	_reveal(lot, frame, hole, RECESS, 1.5 if lit else 0.6)
	var wide := hole.size.x
	var glass := frame * Transform3D(Basis.IDENTITY, Vector3(hole.position.x, hole.position.y, -RECESS))
	_bars(lot, glass, wide, hole.size.y, maxi(1, roundi(wide / 3.4)))
	var tint := GOLD_SHOP if warm else COOL_SHOP
	var power := dice.randf_range(1.7, 2.2) if lit else 0.12
	if quiet:
		power *= 0.8
	var look := _next_look()
	_room(lot, glass, wide, hole.size.y, deep, tint, power, look)
	if not lit:
		return
	lot.shop.behind(glass, Vector2(wide, hole.size.y))
	# What stands in it: one or two figures on a low step, or a poster close to the glass.
	var shop := lot.shop
	var poster := dice.randf() < 0.34
	var picture := _turn % 5 if int(look * 4.99) != 2 else (int(look * 97.0) + 4) % 5 # not one that hangs on the back wall
	var spots := 1 if wide < 9.0 else 2
	for k in spots:
		var x := wide * (dice.randf_range(0.28, 0.72) if spots == 1 else (0.24 + 0.5 * k + dice.randf_range(-0.07, 0.07)))
		if poster and k == 0:
			shop.at = glass
			shop.use(Color(0.03, 0.03, 0.03), 0.2).tell(THING).box(Vector3(x, 1.42, -0.62), Vector3(1.72, 2.72, 0.08))
			shop.use(Color(1, 0.93, 0.90), 0.30).tell(POSTER, picture).sheet(Vector3(x - 0.78, 0.13, -0.57), Vector3(1.56, 0, 0), Vector3(0, 2.6, 0), Vector2.ZERO, Vector2.ONE)
			continue
		shop.at = glass
		shop.use(Color(0.86, 0.83, 0.78) if not warm else Color(0.80, 0.64, 0.42), power * 0.24).tell(THING).box(Vector3(x, 0.07, -1.05), Vector3(2.3, 0.14, 1.2))
		for n in (2 if wide > 7.0 and dice.randf() < 0.55 else 1):
			var turn := Basis(Vector3.UP, dice.randf_range(-0.6, 0.6))
			shop.join(_figure(dice.randi() % 6), Transform3D(turn, Vector3(x + (0.0 if n == 0 else 0.78), 0.14, -1.0 - 0.3 * n)))
	if wide > 8.0 and dice.randf() < 0.7: # a table with bags further in
		var x := wide * 0.5 + dice.randf_range(-0.6, 0.6)
		shop.at = glass
		shop.use(Color(0.22, 0.17, 0.13), 0.26).tell(THING).block(Vector3(x, 0.0, -2.5), Vector3(2.0, 0.72, 0.8))
		for n in 3:
			shop.use([Color(0.08, 0.07, 0.07), Color(0.62, 0.10, 0.09), Color(0.70, 0.50, 0.30)][n], 0.28).block(Vector3(x - 0.6 + 0.6 * n, 0.72, -2.45), Vector3(0.34, 0.26, 0.16))
	shop.free_standing()
	if not quiet:
		_light(lot, glass * Vector3(wide * 0.5, 1.7, RECESS + 1.9), tint, 7.0 + wide * 0.7, 6.0 + wide * 0.5)


## The thin black frame of a pane, with `parts` lights side by side.
func _bars(lot: Lot, glass: Transform3D, wide: float, tall: float, parts: int) -> void:
	lot.solid.at = glass
	lot.solid.snow = 0.0
	const T := 0.06
	for y: float in [T * 0.5, tall - T * 0.5]:
		lot.solid.box(Vector3(wide, T, 0.10), Vector3(wide * 0.5, y, 0.02), STEEL)
	for k in parts + 1:
		var edge := k == 0 or k == parts
		var x := clampf(wide * k / parts, T * 0.5, wide - T * 0.5)
		lot.solid.box(Vector3(T if edge else 0.045, tall, 0.10), Vector3(x, tall * 0.5, 0.02), STEEL)


func _room(lot: Lot, glass: Transform3D, wide: float, tall: float, deep: float, tint: Color, power: float, own: float) -> void:
	const MORE := 0.55 # it is a little wider than its window
	var shop := lot.shop
	shop.at = glass
	shop.behind(glass, Vector2(wide, tall)).use(tint, power * 0.25)
	var x := Vector3(wide + MORE * 2.0, 0, 0)
	var y := Vector3(0, tall + 0.12, 0)
	var z := Vector3(0, 0, deep)
	var a := Vector3(-MORE, 0, 0)
	shop.tell(BACK, own).sheet(a - z, x, y)
	shop.tell(FLOORING, own).sheet(a, x, -z)
	shop.tell(CEILING, own).sheet(a + y - z, x, z)
	shop.tell(BACK, fposmod(own + 0.41, 1.0)).sheet(a, -z, y, Vector2(1.0, 0))
	shop.sheet(a + x - z, z, y, Vector2(2.0, 0))
	shop.free_standing()


func _next_look() -> float:
	_turn += 1
	return (_turn * 2 % 5 + 0.1 + 0.08 * (_turn % 10)) / 5.0


## An entrance: glass doors in a black frame under a flat white slab.
func _door(lot: Lot, frame: Transform3D, x: float, quiet: bool) -> Rect2:
	const WIDE := 3.2
	const DEEP := 0.55
	var hole := Rect2(x - WIDE * 0.5, 0.16, WIDE, 2.98)
	_reveal(lot, frame, hole, DEEP, 1.4)
	var glass := frame * Transform3D(Basis.IDENTITY, Vector3(hole.position.x, hole.position.y, -DEEP))
	_bars(lot, glass, WIDE, hole.size.y, 1)
	var solid := lot.solid
	for bar: Array in [[Vector3(WIDE, 0.07, 0.10), Vector3(WIDE * 0.5, 2.42, 0.02)], [Vector3(0.09, 2.4, 0.10), Vector3(0.62, 1.2, 0.02)], [Vector3(0.09, 2.4, 0.10), Vector3(WIDE - 0.62, 1.2, 0.02)],
			[Vector3(0.11, 2.4, 0.08), Vector3(WIDE * 0.5, 1.2, 0.02)], [Vector3(WIDE - 1.3, 0.16, 0.07), Vector3(WIDE * 0.5, 0.10, 0.02)]]:
		solid.box(bar[0], bar[1], STEEL)
	solid.metal = 0.8
	for side: float in [-0.16, 0.16]:
		solid.box(Vector3(0.035, 1.3, 0.035), Vector3(WIDE * 0.5 + side, 1.25, 0.13), Color(0.7, 0.7, 0.7, 0.12))
	solid.metal = 0.0
	_room(lot, glass, WIDE, hole.size.y, 4.0, GOLD_SHOP, 1.8, _next_look())
	# the porch
	solid.at = frame
	solid.snow = 0.25
	solid.box(Vector3(5.4, 0.18, 2.6), Vector3(x, 0.08, 1.3), Color(0.42, 0.41, 0.39, 0.3), 0.02)
	solid.box(Vector3(5.4, 1.4, 2.5), Vector3(x, -0.8, 1.25), Color(0.36, 0.35, 0.34, 0.4))
	solid.snow = 0.0
	solid.box(Vector3(2.0, 0.02, 1.2), Vector3(x, 0.18, 0.9), Color(0.10, 0.10, 0.10, 0.45))
	_slab(lot, frame, Vector3(x, 3.40, 1.2), Vector3(5.4, 0.30, 2.4))
	for side: float in [-1.5, 0.0, 1.5]:
		solid.box(Vector3(0.16, 0.02, 0.16), Vector3(x + side, 3.245, 1.5), PropShape.lit(GOLD_SHOP, 14.0))
	solid.snow = 1.0
	solid.box(Vector3(5.3, 0.09, 2.3), Vector3(x, 3.59, 1.2), PropShape.SNOW, 0.03)
	lot.shade.at = frame
	lot.shade.box(Vector3(x, 3.40, 1.2), Vector3(5.4, 0.3, 2.4))
	_light(lot, frame * Vector3(x, 2.7, 1.9), GOLD_SHOP, 9.0 if not quiet else 14.0, 8.5 if not quiet else 13.0)
	return hole


## A flat white slab over an entrance, white even at night: the snow and its own lamps light it.
func _slab(lot: Lot, frame: Transform3D, middle: Vector3, size: Vector3) -> void:
	var shop := lot.shop
	shop.at = frame
	shop.use(Color(1.0, 0.93, 0.83), 0.19).tell(THING).box(middle, size)
	shop.use(Color(1.0, 0.86, 0.68), 0.17).tell(HALL, -1.0).sheet(middle + Vector3(-size.x * 0.5, -size.y * 0.5 - 0.004, -size.z * 0.5), Vector3(size.x, 0, 0), Vector3(0, 0, size.z), Vector2(-size.x * 0.5, -size.z * 0.5))


## Snow blown against the foot of a wall between two points along it.
func _drift(lot: Lot, frame: Transform3D, from: float, to: float, dice: RandomNumberGenerator, step := 0.9) -> void:
	var count := maxi(3, ceili((to - from) / step))
	var rows := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var high := dice.randf_range(0.06, 0.2)
	for i in count + 1:
		var x := lerpf(from, to, float(i) / count)
		high = clampf(high + dice.randf_range(-0.07, 0.07), 0.05, 0.25)
		var here := high * smoothstep(0.0, 0.8, minf(x - from, to - x) + 0.1)
		var reach := 0.35 + here * 2.6
		rows[0].append(Vector3(x, here, -0.02))
		rows[1].append(Vector3(x, here * 0.86, reach * 0.22))
		rows[2].append(Vector3(x, here * 0.34, reach * 0.62))
		rows[3].append(Vector3(x, -0.06, reach))
	lot.solid.at = frame
	lot.solid.snow = 1.0
	lot.solid.skin(rows, PropShape.SNOW)


# --- Figures in the windows -------------------------------------------------------

## A dressed figure 1.8 m tall, lit by the shop. Six of them.
func _figure(which: int) -> Heap:
	if _figures.is_empty():
		for i in 6:
			_figures.append(_dress(i))
	return _figures[which]


static func _dress(which: int) -> Heap:
	const BRIGHT := 0.42
	var h := Heap.new()
	h.tell(THING)
	var pale := Color(0.87, 0.82, 0.76) if which % 2 else Color(0.12, 0.11, 0.11)
	var cloth: Color = [Color(0.10, 0.10, 0.11), Color(0.74, 0.07, 0.10), Color(0.76, 0.55, 0.34), Color(0.90, 0.87, 0.82), Color(0.16, 0.19, 0.32), Color(0.72, 0.68, 0.62)][which]
	h.use(Color(0.5, 0.48, 0.45), BRIGHT).post(Vector3.ZERO, 0.17, 0.17, 0.015, 10)
	# legs
	var trousers := which == 4
	h.use(cloth if trousers else pale, BRIGHT)
	for side: float in [-1.0, 1.0]:
		h.limb(PackedVector3Array([Vector3(side * 0.085, 0.02, 0.02 * side), Vector3(side * 0.09, 0.48, 0.03 * side), Vector3(side * 0.09, 0.92, 0)]), PackedFloat32Array([0.075, 0.085, 0.10]) if trousers else PackedFloat32Array([0.036, 0.052, 0.078]), 6)
		h.box(Vector3(side * 0.085, 0.035, 0.05), Vector3(0.075, 0.06, 0.21))
	# coat, dress, jacket or gown, flat from front to back
	var hem: Vector2 = [Vector2(0.27, 0.38), Vector2(0.23, 0.80), Vector2(0.25, 0.45), Vector2(0.44, 0.03), Vector2(0.20, 0.80), Vector2(0.33, 0.62)][which]
	var waist: float = [0.185, 0.135, 0.165, 0.135, 0.17, 0.25][which]
	var chest: float = [0.215, 0.18, 0.205, 0.17, 0.215, 0.27][which]
	h.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.64)), Vector3.ZERO)
	h.use(cloth, BRIGHT)
	h.lathe(Vector3.ZERO, PackedVector2Array([Vector2(hem.x - 0.03, hem.y), hem + Vector2(0, 0.01), Vector2(lerpf(hem.x, waist, 0.62), lerpf(hem.y, 1.08, 0.55)), Vector2(waist, 1.08), Vector2(chest, 1.29), Vector2(chest * 0.95, 1.41), Vector2(0.09, 1.49), Vector2(0.055, 1.50)]), 11)
	h.at = Transform3D.IDENTITY
	# arms, one hand at the hip on some
	var sleeves := which not in [1, 3]
	for side: float in [-1.0, 1.0]:
		h.use(cloth if sleeves else pale, BRIGHT)
		var bent := side > 0.0 and which in [1, 2, 5]
		var hand := Vector3(side * 0.17, 1.03, 0.10) if bent else Vector3(side * (chest + 0.045), 0.86, 0.08)
		var thick := 0.055 if sleeves else 0.036
		h.limb(PackedVector3Array([Vector3(side * (chest - 0.035), 1.41, 0), Vector3(side * (chest + (0.15 if bent else 0.05)), 1.14, -0.02), hand]), PackedFloat32Array([thick * 1.1, thick, thick * 0.8]), 6)
	# a bag on the arm, a belt, a scarf
	if which in [0, 2]:
		h.use(Color(0.55, 0.12, 0.08) if which == 0 else Color(0.10, 0.08, 0.07), BRIGHT).box(Vector3(-0.29, 0.70, 0.09), Vector3(0.13, 0.22, 0.30))
	if which in [1, 2]:
		h.use(Color(0.08, 0.07, 0.07), BRIGHT)
		h.at = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.68)), Vector3.ZERO)
		h.lathe(Vector3.ZERO, PackedVector2Array([Vector2(waist + 0.012, 1.05), Vector2(waist + 0.012, 1.11)]), 10)
		h.at = Transform3D.IDENTITY
	# neck and head
	h.use(pale, BRIGHT)
	h.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.05, 1.45), Vector2(0.045, 1.55), Vector2(0.066, 1.585), Vector2(0.088, 1.66), Vector2(0.083, 1.73), Vector2(0.05, 1.79), Vector2(0.0, 1.805)]), 9)
	if which in [0, 3, 5]:
		h.use(Color(0.10, 0.07, 0.05) if which != 5 else Color(0.80, 0.76, 0.70), BRIGHT)
		h.lathe(Vector3(0, 0, -0.012), PackedVector2Array([Vector2(0.10, 1.64), Vector2(0.105, 1.73), Vector2(0.07, 1.81), Vector2(0.0, 1.83)]) if which != 5 else PackedVector2Array([Vector2(0.13, 1.70), Vector2(0.14, 1.77), Vector2(0.10, 1.86), Vector2(0.0, 1.88)]), 9)
	return h


# --- The hotel --------------------------------------------------------------------

func _hotel(lot: Lot, place: Transform3D, options: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", 1)
	var front: Vector2 = options.get("front", Vector2(0, 1)).normalized()
	var tall: float = options.get("tall", 11.0)
	var stand := place * Transform3D(Basis(Vector3(front.y, 0, -front.x), Vector3.UP, Vector3(front.x, 0, front.y)), Vector3.ZERO)
	var cut := _cut(_turned(options.at, front), 60.0, dice)
	# Parts that stand in one line by the road are one front.
	var whole := town.taken.whole()
	var middle := 0
	for i in cut.size():
		if absf(cut[i].get_center().x - (cut[0].position.x + cut[-1].end.x) * 0.5) < absf(cut[middle].get_center().x - (cut[0].position.x + cut[-1].end.x) * 0.5):
			middle = i
	for i in cut.size():
		var box := cut[i]
		var centre := box.get_center()
		lot.stand(stand)
		lot.shade.box(Vector3(centre.x, (tall + FLOOR) * 0.5, centre.y), Vector3(box.size.x - 0.1, tall - FLOOR, box.size.y - 0.1))
		lot.shade.box(Vector3(centre.x, (FLOOR + UNDER) * 0.5, centre.y - 1.0), Vector3(box.size.x - 0.1, FLOOR - UNDER, box.size.y - 2.2))
		lot.solid.snow = 1.0
		lot.solid.box(Vector3(box.size.x - 0.06, 0.12, box.size.y - 0.10), Vector3(centre.x, tall + 0.10, centre.y), PropShape.SNOW, 0.04)
		var corners := PackedVector2Array()
		for p: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
			var there := stand * Vector3(p.x, 0, p.y) + lot.middle
			corners.append(Vector2(there.x, there.z))
		town.taken.note("house", "village_hotel", corners, 0.0, tall, whole)
		_comb(lot, stand * _wall_at(box, 0), box.size.x, tall, true, i == middle, dice)
		for side: int in [1, 3]:
			var beside := i + 1 if side == 1 else i - 1
			var frame := stand * _wall_at(box, side)
			if beside < 0 or beside >= cut.size():
				_comb(lot, frame, box.size.y, tall, false, false, dice)
				continue
			# Only what looks out beside the neighbour.
			var other := cut[beside]
			var before := box.end.y - other.end.y
			var behind := other.position.y - box.position.y
			for bit: Vector2 in [Vector2(0.0 if side == 1 else box.size.y - before, before), Vector2(box.size.y - behind if side == 1 else 0.0, behind)]:
				if bit.y > 0.3:
					var none: Array[Rect2] = []
					_wall(lot, frame * Transform3D(Basis.IDENTITY, Vector3(bit.x, 0, 0)), bit.y, tall, none, LARCH, 0.7, 0.4)
		var back := stand * _wall_at(box, 2)
		var holes: Array[Rect2] = []
		for k in int(box.size.x / 6.0):
			for y: float in [4.9, 8.4]:
				holes.append(_slit(lot, back, 1.5 + k * 6.0, y, dice))
		_wall(lot, back, box.size.x, tall, holes, LARCH, 0.6, 0.2)


## One side of the hotel: glass and rooms behind upright fins, a glass hall below.
func _comb(lot: Lot, frame: Transform3D, wide: float, tall: float, front: bool, door: bool, dice: RandomNumberGenerator) -> void:
	const STEP := 0.6
	const FIN := 0.40
	const THICK := 0.06
	const GLASS := -0.46
	const BACK_OFF := 2.0 # of the ground floor
	const STEP_UP := 0.42 # and it stands on a step, clear of the snow
	var larch := lot.larch
	var shop := lot.shop
	var solid := lot.solid
	lot.stand(frame)
	var top := tall - 0.30
	shop.use(Color(1.0, 0.80, 0.55), 0.29).tell(ROOMS, dice.randf()).sheet(Vector3(0, FLOOR, GLASS), Vector3(wide, 0, 0), Vector3(0, top - FLOOR, 0))
	# the comb
	var count := int(wide / STEP)
	var first := (wide - (count - 1) * STEP) * 0.5
	var high := Vector3(0, top - FLOOR, 0)
	for k in count:
		var x := first + k * STEP
		larch.use(LARCH.darkened(dice.randf_range(0.0, 0.16)), 1.0).tell(-1.0, 0.55)
		larch.sheet(Vector3(x - THICK * 0.5, FLOOR, 0), Vector3(THICK, 0, 0), high, Vector2(FIN, FLOOR), Vector2(0.01, high.y))
		larch.quad(Vector3(x + THICK * 0.5, FLOOR, 0), Vector3(x + THICK * 0.5, top, 0), Vector3(x + THICK * 0.5, top, -FIN), Vector3(x + THICK * 0.5, FLOOR, -FIN), _fin_uv(FIN, 0.0, FLOOR, top))
		larch.quad(Vector3(x - THICK * 0.5, FLOOR, -FIN), Vector3(x - THICK * 0.5, top, -FIN), Vector3(x - THICK * 0.5, top, 0), Vector3(x - THICK * 0.5, FLOOR, 0), _fin_uv(0.0, FIN, FLOOR, top))
	# bands at the floors
	for band: Vector2 in [Vector2(FLOOR - 0.38, FLOOR), Vector2(FLOOR + 3.38, FLOOR + 3.62), Vector2(top, tall + 0.04)]:
		larch.use(LARCH.darkened(0.06), 0.95).tell(99.0, 0.3 + band.x * 0.01)
		larch.sheet(Vector3(0, band.x, 0.05), Vector3(wide, 0, 0), Vector3(0, band.y - band.x, 0), Vector2(0, band.x))
		larch.sheet(Vector3(0, band.x, GLASS), Vector3(wide, 0, 0), Vector3(0, 0, 0.05 - GLASS), Vector2(0, band.x))
		larch.sheet(Vector3(0, band.y, 0.05), Vector3(wide, 0, 0), Vector3(0, 0, GLASS - 0.05), Vector2(0, band.x))
	# the hall: all glass, set back, with round pillars before it
	var low := FLOOR - 0.38
	shop.use(GOLD_SHOP, 0.30).tell(CEILING).sheet(Vector3(0, low, -BACK_OFF), Vector3(wide, 0, 0), Vector3(0, 0, BACK_OFF))
	solid.snow = 0.12
	solid.box(Vector3(wide, STEP_UP + 1.6, BACK_OFF + 0.3), Vector3(wide * 0.5, (STEP_UP - 1.6) * 0.5, -BACK_OFF * 0.5 + 0.15), Color(0.40, 0.38, 0.35, 0.3))
	var from := BACK_OFF if not front else 0.4
	var hall := frame * Transform3D(Basis.IDENTITY, Vector3(from, STEP_UP, -BACK_OFF))
	var up := low - STEP_UP
	var hall_wide := wide - from * 2.0
	_bars(lot, hall, hall_wide, up, maxi(1, roundi(hall_wide / 3.0)))
	shop.at = hall
	shop.behind(hall, Vector2(hall_wide, up)).use(GOLD_SHOP, 0.34)
	const DEEP := 5.0
	shop.tell(WOOD, dice.randf()).sheet(Vector3(0, 0, -DEEP), Vector3(hall_wide, 0, 0), Vector3(0, up, 0))
	shop.tell(FLOORING).sheet(Vector3.ZERO, Vector3(hall_wide, 0, 0), Vector3(0, 0, -DEEP))
	shop.tell(CEILING).sheet(Vector3(0, up, -DEEP), Vector3(hall_wide, 0, 0), Vector3(0, 0, DEEP))
	shop.tell(SIDE).sheet(Vector3.ZERO, Vector3(0, 0, -DEEP), Vector3(0, up, 0))
	shop.sheet(Vector3(hall_wide, 0, -DEEP), Vector3(0, 0, DEEP), Vector3(0, up, 0))
	var x := 3.0
	while x < hall_wide - 2.0: # lamps, armchairs, somebody waiting
		shop.at = hall
		shop.use(Color(0.24, 0.13, 0.08), 0.26).tell(THING)
		for side: float in [-0.75, 0.75]:
			shop.block(Vector3(x + side, 0, -2.0), Vector3(0.8, 0.42, 0.8))
			shop.block(Vector3(x + side * 1.45, 0, -2.0), Vector3(0.16, 0.82, 0.85))
		shop.use(Color(0.10, 0.09, 0.08), 0.25).box(Vector3(x, 1.0, -2.7), Vector3(0.03, 2.0, 0.03))
		shop.use(Color(1.0, 0.82, 0.58), 0.62).tell(EVEN).lathe(Vector3(x, 1.45, -2.7), PackedVector2Array([Vector2(0.26, 0.0), Vector2(0.17, 0.36)]), 10)
		if dice.randf() < 0.5:
			shop.join(_figure(dice.randi() % 6), Transform3D(Basis(Vector3.UP, dice.randf_range(0, TAU)), Vector3(x + 1.7, 0, -1.6)))
		x += dice.randf_range(5.5, 8.0)
	shop.free_standing()
	solid.at = frame
	x = 1.0 if front else 6.0
	while x < wide - 0.5:
		solid.lathe([0.17, -0.2, 0.17, low], Color(0.72, 0.71, 0.68, 0.3), 12, Vector3(x, 0, -0.55), true)
		x += 6.0
	if front:
		var lamps := maxi(1, roundi(wide / 13.0))
		for k in lamps:
			_light(lot, frame * Vector3(wide * (k + 0.5) / lamps, 2.3, 0.7), GOLD_SHOP, 16.0, 14.0)
	if door:
		var c := roundf(wide * 0.5)
		solid.snow = 0.0
		_slab(lot, frame, Vector3(c, low - 0.17, 1.4), Vector3(9.0, 0.34, 3.6))
		for side: float in [-3.0, -1.0, 1.0, 3.0]:
			solid.box(Vector3(0.2, 0.02, 0.2), Vector3(c + side, low - 0.345, 1.9), PropShape.lit(GOLD_SHOP, 14.0))
		solid.snow = 1.0
		solid.box(Vector3(8.9, 0.10, 3.4), Vector3(c, low + 0.05, 1.45), PropShape.SNOW, 0.03)
		solid.snow = 0.0
		solid.box(Vector3(3.4, 2.75, 0.14), Vector3(c, STEP_UP + 1.37, -BACK_OFF + 0.04), STEEL)
		solid.box(Vector3(6.0, 1.6 + STEP_UP * 0.5, 0.45), Vector3(c, (STEP_UP * 0.5 - 1.6) * 0.5, 0.50), Color(0.40, 0.38, 0.35, 0.3))
		shop.at = frame
		shop.use(GOLD_SHOP, 0.42).tell(WOOD, 0.5)
		for side: float in [-0.78, 0.78]:
			shop.sheet(Vector3(c + side - 0.70, STEP_UP + 0.08, -BACK_OFF + 0.13), Vector3(1.4, 0, 0), Vector3(0, 2.5, 0))
		lot.shade.at = frame
		lot.shade.box(Vector3(c, low - 0.17, 1.4), Vector3(9.0, 0.3, 3.6))


static func _fin_uv(a: float, b: float, low: float, high: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(a, low), Vector2(a, high), Vector2(b, high), Vector2(a, low), Vector2(b, high), Vector2(b, low)])


# --- The round one ------------------------------------------------------------------

## A drum of lit glass behind tall rusty fins that lean and twist like a curtain in the wind.
func _drum(lot: Lot, options: Dictionary) -> void:
	const TALL := 9.2
	const STEPS := 9
	const BLADE := 0.56
	const THICK := 0.07
	var size := Vector2(options.get("wide", 15.0), options.get("deep", 21.0)) * 0.5 - Vector2.ONE * 0.45
	var about := PI * (size.x + size.y)
	var count := roundi(about / 0.62)
	var shop := lot.shop
	var solid := lot.solid
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	# glass, two storeys, with the floor between them
	const SIDES := 44
	var glass := size - Vector2.ONE * 0.75
	var ring := PackedVector2Array()
	for k in SIDES + 1:
		ring.append(Vector2.from_angle(-TAU * k / SIDES) * glass) # to the right as seen from outside
	var run := 0.0
	for k in SIDES:
		var a := ring[k]
		var b := ring[k + 1]
		var step := Vector3(b.x - a.x, 0, b.y - a.y)
		shop.use(GOLD_SHOP, 0.42)
		shop.tell(HALL, 0.3).sheet(Vector3(a.x, 0.25, a.y), step, Vector3(0, 3.85, 0), Vector2(run, 0.0))
		shop.tell(HALL, 0.7).sheet(Vector3(a.x, 4.55, a.y), step, Vector3(0, 4.25, 0), Vector2(run, 0.0))
		run += step.length()
	var stretch := Transform3D(Basis.from_scale(Vector3(size.x, 1.0, size.y)), Vector3.ZERO)
	var had := solid.at
	solid.at = had * stretch
	solid.snow = 0.0
	var inner := glass.x / size.x + 0.012
	solid.lathe([inner, 4.05, inner, 4.60], STEEL, SIDES)
	solid.lathe([inner, 8.75, inner, 9.05], STEEL, SIDES)
	solid.snow = 0.4
	solid.lathe([1.05, UNDER, 1.05, 0.14, 0.80, 0.18], Color(0.30, 0.29, 0.28, 0.35), SIDES)
	solid.snow = 1.0
	solid.lathe([inner + 0.02, 9.05, inner, 9.16, 0.001, 9.22], PropShape.SNOW, SIDES)
	solid.at = had
	lot.shade.at = lot.shade.at * stretch
	lot.shade.post(Vector3(0, UNDER, 0), 0.97, 0.97, 9.0 - UNDER, 20)
	# the curtain
	var larch := lot.larch
	for k in count:
		var angle := TAU * k / count
		var lean := (0.75 * sin(angle * 3.0 + 0.6) + 0.45 * sin(angle * 7.0 + 2.0)) / ((size.x + size.y) * 0.5)
		var low_turn := 0.55 * sin(angle * 4.0 + 1.0)
		var high_turn := low_turn + 1.05 * sin(angle * 3.0 + 2.4) + 0.35 * sin(angle * 8.0)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var before := []
		for j in STEPS + 1:
			var t := float(j) / STEPS
			var sway := lean * (t * t * 1.3 - 0.3 * t) + 0.018 * sin(t * 5.0 + angle * 5.0)
			var out := Vector2.from_angle(angle + sway)
			var way := out.rotated(lerpf(low_turn, high_turn, smoothstep(0.0, 1.0, t)))
			var blade := Vector3(way.x, 0, way.y)
			var flat := Vector3(-way.y, 0, way.x)
			var centre := Vector3(out.x * size.x, 0.16 + t * (TALL - 0.16), out.y * size.y)
			var here := [centre - blade * BLADE * 0.5, centre + blade * BLADE * 0.5, flat, blade]
			if before:
				for side: float in [-1.0, 1.0]:
					var off := Vector3.ONE * THICK * 0.5 * side
					var p: Array = [before[0] + before[2] * off, here[0] + here[2] * off, here[1] + here[2] * off, before[1] + before[2] * off]
					var n: Array = [before[2] * side, here[2] * side, here[2] * side, before[2] * side]
					var uv := [Vector2(0, before[0].y), Vector2(0, here[0].y), Vector2(BLADE, here[0].y), Vector2(BLADE, before[0].y)]
					for q: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
						points.append(p[q])
						normals.append(n[q])
						uvs.append(uv[q])
				var w: Vector3 = before[2] * THICK * 0.5
				var v: Vector3 = here[2] * THICK * 0.5
				var edge := [before[1] - w, here[1] - v, here[1] + v, before[1] + w]
				for q: int in [0, 2, 1, 0, 3, 2]:
					points.append(edge[q])
					normals.append(before[3])
					uvs.append(Vector2(BLADE, (edge[q] as Vector3).y))
			before = here
		larch.use(RUST.lightened(dice.randf_range(0.0, 0.10)).darkened(dice.randf_range(0.0, 0.15)), 1.0).tell(-1.0, 1.0)
		larch._push(points, normals, uvs)
	var here := lot.solid.at
	for angle: float in [0.3, 1.2, 1.94, 2.84]:
		var out := Vector2.from_angle(angle)
		_light(lot, here * Vector3(out.x * (size.x + 2.0), 2.6, out.y * (size.y + 2.0)), GOLD_SHOP, 3.0, 9.0)


# --- The black cube with the bar ------------------------------------------------------

func _cube(lot: Lot, options: Dictionary) -> void:
	const HALF := 4.0
	const TALL := 7.5
	const MID := 3.7
	var solid := lot.solid
	var shop := lot.shop
	var step: float = options.get("step", 0.12) # deep snow lies about it where nobody drives
	var stand := solid.at * Transform3D(Basis.IDENTITY, Vector3(0, step - 0.12, 0))
	lot.stand(stand)
	solid.snow = 0.0
	solid.box(Vector3(HALF * 2.0, 1.8, HALF * 2.0), Vector3(0, -0.78, 0), Color(0.12, 0.12, 0.12, 0.3))
	solid.box(Vector3(HALF * 2.0, 0.42, HALF * 2.0), Vector3(0, MID, 0), STEEL)
	solid.box(Vector3(HALF * 2.0, 0.40, HALF * 2.0), Vector3(0, TALL - 0.2, 0), STEEL)
	solid.snow = 1.0
	solid.box(Vector3(HALF * 2.0 - 0.1, 0.10, HALF * 2.0 - 0.1), Vector3(0, TALL + 0.05, 0), PropShape.SNOW, 0.035)
	solid.snow = 0.0
	for side in 4:
		solid.at = stand * Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3.ZERO)
		solid.box(Vector3(0.26, TALL - 0.1, 0.26), Vector3(HALF - 0.13, TALL * 0.5, HALF - 0.13), STEEL)
		for x: float in [-2.0, 0.0, 2.0]:
			solid.box(Vector3(0.07, TALL - 0.2, 0.12), Vector3(x, TALL * 0.5, HALF - 0.07), STEEL)
		for y: float in [0.16, 2.75, MID + 2.75]:
			solid.box(Vector3(HALF * 2.0 - 0.3, 0.06, 0.10), Vector3(0, y, HALF - 0.07), STEEL)
	solid.at = stand
	for level in 2:
		var y := 0.13 + (MID + 0.09) * level
		var tall := MID - 0.35 if level == 0 else TALL - 0.4 - y
		shop.at = stand
		shop.use(Color(1.0, 0.72, 0.42), 0.20)
		shop.tell(FLOORING).sheet(Vector3(-HALF + 0.1, y, HALF - 0.1), Vector3(HALF * 2.0 - 0.2, 0, 0), Vector3(0, 0, 0.2 - HALF * 2.0))
		shop.tell(CEILING).sheet(Vector3(-HALF + 0.1, y + tall, 0.1 - HALF), Vector3(HALF * 2.0 - 0.2, 0, 0), Vector3(0, 0, HALF * 2.0 - 0.2))
		# a core with bottles in front and lit wood on the other sides
		var core := Rect2(-2.6, -2.6, 5.2, 1.5)
		for side in 4:
			var frame := _wall_at(core, side)
			shop.at = stand * frame * Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
			var bottles: bool = side == 0 and level == 0
			shop.use(Color(1.0, 0.76, 0.46), 0.30).tell(WOOD, 0.4 + 0.1 * side).sheet(Vector3.ZERO, Vector3(core.size.x if side % 2 == 0 else core.size.y, 0, 0), Vector3(0, tall, 0))
			if bottles:
				shop.use(Color(1.0, 0.78, 0.48), 0.40).tell(BAR, 0.3).sheet(Vector3(0.3, 1.05, 0.03), Vector3(4.6, 0, 0), Vector3(0, 1.84, 0))
		shop.at = stand
		if level == 0:
			shop.use(Color(0.62, 0.36, 0.16), 0.34).tell(WOOD, 0.8)
			shop.sheet(Vector3(-2.6, y, 0.75), Vector3(5.2, 0, 0), Vector3(0, 1.05, 0))
			shop.use(Color(0.10, 0.08, 0.07), 0.3).tell(THING).box(Vector3(0, y + 1.08, 0.45), Vector3(5.4, 0.07, 0.75))
			for k in 5:
				var x := -2.0 + k
				shop.use(Color(0.07, 0.06, 0.06), 0.25).block(Vector3(x, y, 1.35), Vector3(0.05, 0.72, 0.05))
				shop.block(Vector3(x, y + 0.72, 1.35), Vector3(0.36, 0.08, 0.36))
			shop.join(_figure(0), Transform3D(Basis(Vector3.UP, PI * 0.9), Vector3(1.55, y, 1.55)))
			shop.join(_figure(4), Transform3D(Basis(Vector3.UP, -PI * 0.7), Vector3(-0.5, y, 1.6)))
			shop.join(_figure(3), Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.9, y, -0.35)))
		else:
			for x: float in [-2.4, 0.0, 2.4]:
				shop.use(Color(0.12, 0.09, 0.08), 0.25).tell(THING).block(Vector3(x, y, 2.2), Vector3(0.9, 0.74, 0.9))
			shop.join(_figure(2), Transform3D(Basis(Vector3.UP, 1.4), Vector3(-1.3, y, 2.3)))
			shop.join(_figure(4), Transform3D(Basis(Vector3.UP, -1.6), Vector3(1.2, y, 2.4)))
		for k in 4: # lamps on long cords
			var x := -2.1 + 1.4 * k
			solid.box(Vector3(0.015, 1.1, 0.015), Vector3(x, y + tall - 0.55, 1.0 + level), STEEL)
			shop.use(Color(1.0, 0.70, 0.36), 0.95).tell(EVEN).lathe(Vector3(x, y + tall - 1.32, 1.0 + level), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.05), Vector2(0.15, 0.13), Vector2(0.05, 0.26)]), 9)
			_halo(lot, stand * Vector3(x, y + tall - 1.2, 1.0 + level), GOLD_SHOP, 0.9, 0.35)
	lot.shade.box(Vector3(0, TALL * 0.5, 0), Vector3(HALF * 2.0 - 0.1, TALL, HALF * 2.0 - 0.1))
	if options.get("door", true):
		solid.at = stand
		solid.box(Vector3(5.0, 1.6, 1.6), Vector3(0, -0.72, HALF + 0.75), Color(0.35, 0.34, 0.33, 0.35), 0.02)
		for k in int(step / 0.16):
			solid.box(Vector3(5.0, 1.5, 0.34), Vector3(0, -0.83 - 0.16 * k, HALF + 1.7 + 0.32 * k), Color(0.33, 0.32, 0.31, 0.35), 0.02)
		solid.metal = 0.8
		for x: float in [-0.14, 0.14]:
			solid.box(Vector3(0.035, 1.3, 0.035), Vector3(x, 1.3, HALF + 0.09), Color(0.7, 0.7, 0.7, 0.12))
		solid.metal = 0.0
	_light(lot, stand * Vector3(0, 2.0, HALF + 1.6), Color(1.0, 0.70, 0.40), 3.5, 9.0)


# --- The glass bridge -------------------------------------------------------------------

## Runs along X at the height of the first floor.
func _bridge(lot: Lot, options: Dictionary) -> void:
	const LOW := 4.35
	const HIGH := 7.35
	const HALF := 1.35
	var long: float = options.get("long", 14.0)
	var solid := lot.solid
	var shop := lot.shop
	solid.snow = 0.0
	solid.box(Vector3(long, 0.34, HALF * 2.0), Vector3(0, LOW + 0.17, 0), STEEL)
	solid.box(Vector3(long, 0.26, HALF * 2.0), Vector3(0, HIGH - 0.13, 0), STEEL)
	solid.snow = 1.0
	solid.box(Vector3(long, 0.10, HALF * 2.0 - 0.1), Vector3(0, HIGH + 0.05, 0), PropShape.SNOW, 0.035)
	solid.snow = 0.0
	var bays := maxi(2, roundi(long / 2.3))
	for side: float in [-1.0, 1.0]:
		for k in bays + 1:
			solid.box(Vector3(0.07, HIGH - LOW, 0.09), Vector3((float(k) / bays - 0.5) * (long - 0.07), (LOW + HIGH) * 0.5, side * (HALF - 0.05)), STEEL)
		solid.box(Vector3(long, 0.05, 0.05), Vector3(0, LOW + 1.4, side * (HALF - 0.14)), Color(0.6, 0.6, 0.6, 0.15))
		shop.use(Color(1.0, 0.78, 0.50), 0.50).tell(EVEN).box(Vector3(0, HIGH - 0.30, side * (HALF - 0.28)), Vector3(long - 0.1, 0.05, 0.07))
	shop.use(GOLD_SHOP, 0.34)
	shop.tell(CEILING).sheet(Vector3(-long * 0.5, HIGH - 0.27, -HALF + 0.1), Vector3(long, 0, 0), Vector3(0, 0, HALF * 2.0 - 0.2))
	shop.tell(FLOORING).sheet(Vector3(-long * 0.5, LOW + 0.35, HALF - 0.1), Vector3(long, 0, 0), Vector3(0, 0, 0.2 - HALF * 2.0))
	shop.use(Color(1.0, 0.74, 0.44), 0.20).tell(EVEN).sheet(Vector3(-long * 0.5, LOW - 0.005, -0.05), Vector3(long, 0, 0), Vector3(0, 0, 0.1))
	shop.join(_figure(2), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(long * 0.12, LOW + 0.35, 0.2)))
	lot.shade.box(Vector3(0, (LOW + HIGH) * 0.5, 0), Vector3(long, HIGH - LOW, HALF * 2.0 - 0.1))


# --- Small things -------------------------------------------------------------------------

func _video_screen(lot: Lot, options: Dictionary) -> void:
	var solid := lot.solid
	var black := Color(0.09, 0.09, 0.095, 0.22)
	solid.snow = 0.5
	solid.box(Vector3(1.5, 2.0, 0.95), Vector3(0, -0.78, 0), Color(0.42, 0.41, 0.40, 0.4), 0.03)
	solid.box(Vector3(0.60, 2.5, 0.42), Vector3(0, 1.35, 0), black, 0.02)
	solid.box(Vector3(3.36, 5.36, 0.40), Vector3(0, 5.18, 0), black, 0.03)
	solid.snow = 1.0
	solid.box(Vector3(3.26, 0.09, 0.34), Vector3(0, 7.90, 0), PropShape.SNOW, 0.03)
	lot.shade.box(Vector3(0, 5.18, 0), Vector3(3.3, 5.3, 0.34))
	for turn: float in ([0.0, PI] if options.get("both", true) else [0.0]):
		var face := solid.at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		lot.screens.append(face * Transform3D(Basis.IDENTITY, Vector3(0, 5.18, 0.215)))
		_light(lot, face * Vector3(0, 3.0, 2.6), PINK, 7.0, 13.0)


func _board(lot: Lot, options: Dictionary) -> void:
	var solid := lot.solid
	solid.snow = 0.5
	solid.box(Vector3(0.14, 2.7, 0.14), Vector3(0, 0.5, 0), STEEL)
	solid.box(Vector3(2.80, 1.66, 0.12), Vector3(0, 2.65, 0), STEEL, 0.012)
	solid.snow = 1.0
	solid.box(Vector3(2.74, 0.07, 0.11), Vector3(0, 3.51, 0), PropShape.SNOW, 0.025)
	var stand := solid.at
	for turn: float in ([0.0, PI] if options.get("both", true) else [0.0]):
		var face := stand * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		lot.shop.at = face
		lot.shop.use(Color(0.96, 0.93, 0.88), 0.10).tell(EVEN).sheet(Vector3(-1.32, 1.90, 0.066), Vector3(2.64, 0, 0), Vector3(0, 1.50, 0))
		var rows := [["BARVIKHA", 0.42, 3.06], ["LUXURY VILLAGE", 0.215, 2.60]]
		for row: Array in rows:
			var text := town.sign_text(row[0], Transform3D(face.basis, lot.middle + face * Vector3(0, row[2], 0.075)), Color(0.05, 0.045, 0.04), row[1], false)
			text.visibility_range_end = 110.0
		solid.at = face
		solid.snow = 0.0
		solid.box(Vector3(1.5, 0.012, 0.012), Vector3(0, 2.33, 0.07), Color(0.62, 0.42, 0.18, 0.2))


func _poster_stand(lot: Lot, options: Dictionary) -> void:
	var solid := lot.solid
	solid.snow = 0.4
	solid.box(Vector3(1.30, 1.2, 0.34), Vector3(0, -0.45, 0), Color(0.20, 0.20, 0.20, 0.35), 0.02)
	solid.box(Vector3(1.40, 2.42, 0.20), Vector3(0, 1.36, 0), STEEL, 0.02)
	solid.snow = 1.0
	solid.box(Vector3(1.34, 0.06, 0.17), Vector3(0, 2.60, 0), PropShape.SNOW, 0.02)
	var stand := solid.at
	for turn: float in [0.0, PI]:
		lot.shop.at = stand * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		var picture: int = options.get("pick", absi(roundi((stand.origin.x + lot.middle.x) * 3.0 + stand.origin.z + lot.middle.z)))
		lot.shop.use(Color(1.0, 0.95, 0.92), 0.38).tell(POSTER, (picture + (1 if turn > 0.0 else 0)) % 5).sheet(Vector3(-0.62, 0.30, 0.105), Vector3(1.24, 0, 0), Vector3(0, 2.12, 0), Vector2.ZERO, Vector2.ONE)
	_light(lot, stand * Vector3(0, 1.4, 1.2), Color(1.0, 0.80, 0.74), 1.0, 4.5)


func _piece(kind: String) -> PropShape:
	if _pieces.has(kind):
		return _pieces[kind]
	var s := PropShape.new()
	match kind:
		"flagpole":
			s.snow = 0.3
			s.lathe([0.20, -0.5, 0.20, 0.05, 0.0, 0.05], ZINC, 10)
			s.box(Vector3(0.03, 0.16, 0.05), Vector3(0, 1.3, 0.075), ZINC)
			s.bar(Vector3(0, 1.3, 0.085), Vector3(0, 8.8, 0.06), 0.010, Color(0.7, 0.7, 0.7, 0.45))
		"flood_pole":
			s.snow = 0.3
			s.lathe([0.17, -0.5, 0.17, 0.04, 0.0, 0.05], ZINC, 10)
			s.lathe([0.085, 0.0, 0.080, 1.2, 0.050, 8.95, 0.0, 8.97], ZINC, 10)
			s.box(Vector3(1.9, 0.07, 0.07), Vector3(0, 8.85, 0.0), ZINC)
			for x: float in [-0.75, -0.25, 0.25, 0.75]:
				s.snow = 0.7
				s.moved(Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(x, 8.74, 0.16)), func() -> void:
					s.box(Vector3(0.36, 0.27, 0.13), Vector3.ZERO, Color(0.07, 0.07, 0.075, 0.25))
					s.snow = 0.0
					s.box(Vector3(0.29, 0.20, 0.01), Vector3(0, 0, 0.066), PropShape.lit(Color(1.0, 0.85, 0.62), 12.0)))
				s.box(Vector3(0.04, 0.12, 0.10), Vector3(x, 8.80, 0.06), STEEL)
		"ball":
			s.snow = 0.62
			s.lathe([0.11, -0.4, 0.11, 0.07], ZINC, 8)
			s.lathe([0.10, 0.055, 0.19, 0.13, 0.23, 0.26, 0.19, 0.39, 0.10, 0.465, 0.001, 0.49], WHITE, 10, Vector3.ZERO, true)
		"round_bed":
			s.snow = 0.35
			s.lathe([1.50, -1.0, 1.50, 0.27, 1.47, 0.30, 1.24, 0.30, 1.22, 0.05], Color(0.66, 0.65, 0.62, 0.4), 20)
			s.snow = 1.0
			s.lathe([1.48, 0.29, 1.40, 0.345, 1.27, 0.34, 1.23, 0.27], PropShape.SNOW, 20, Vector3.ZERO, true)
			s.lathe([1.23, 0.20, 0.95, 0.31, 0.5, 0.40, 0.001, 0.42], PropShape.SNOW, 12, Vector3.ZERO, true)
			var dice := RandomNumberGenerator.new()
			dice.seed = 3
			for k in 6: # low junipers, spread out, with snow on them
				var way := Vector2.from_angle(TAU * k / 6.0 + dice.randf_range(-0.2, 0.2)) * dice.randf_range(0.50, 0.92)
				var foot := Vector3(way.x, 0.30, way.y)
				for n in 5:
					var side := Vector2.from_angle(TAU * n / 5.0 + dice.randf_range(-0.3, 0.3)) * dice.randf_range(0.14, 0.30)
					var tip := foot + Vector3(side.x, dice.randf_range(0.14, 0.40), side.y)
					var bend := foot.lerp(tip, 0.55) + Vector3(0, 0.07, 0)
					s.snow = 0.35
					s.tube(PackedVector3Array([foot, bend, tip]), PackedFloat32Array([0.05, 0.085, 0.012]), Color(0.17, 0.22, 0.15, 0.48), 3)
					s.snow = 1.0
					s.tube(PackedVector3Array([foot.lerp(bend, 0.5) + Vector3(0, 0.07, 0), bend + Vector3(0, 0.055, 0), bend.lerp(tip, 0.7) + Vector3(0, 0.03, 0)]), PackedFloat32Array([0.02, 0.065, 0.01]), PropShape.SNOW, 3)
	_pieces[kind] = s
	return s


# --- The real place ---------------------------------------------------------------------------

## Measured along the road from the west corner of the hotel (A), and away from the front row's
## line: y grows towards the road, whose service lane begins at 3.5 to 5.
const CORNER := Vector2(1980, -2668)
const EAST := Vector2(0.97014, -0.24254)
const SOUTH := Vector2(0.24254, 0.97014)

## Outlines of the front row on the map, x and z by turns.
const FRONT_ROW := {
	"A": [2020, -2678, 2019, -2679, 1980, -2669, 1980, -2672, 1978, -2672, 1977, -2679, 1978, -2680, 1975, -2690, 1980, -2692, 1980, -2693, 1984, -2694, 1985, -2693, 1996, -2697, 1995, -2698, 2000, -2700, 2000, -2699, 2007, -2701, 2009, -2694, 2018, -2697, 2018, -2698, 2023, -2699, 2023, -2698, 2041, -2702, 2045, -2685, 2022, -2680, 2022, -2678],
	"B": [2089, -2700, 2090, -2697, 2076, -2693, 2072, -2710, 2076, -2711, 2075, -2712, 2080, -2713, 2081, -2712, 2086, -2713, 2087, -2707, 2089, -2708, 2091, -2700],
	"C": [2179, -2719, 2095, -2698, 2095, -2701, 2094, -2700, 2092, -2708, 2093, -2708, 2089, -2723, 2096, -2724, 2096, -2725, 2101, -2726, 2101, -2725, 2111, -2726, 2111, -2728, 2115, -2728, 2116, -2727, 2123, -2728, 2124, -2723, 2130, -2724, 2129, -2729, 2134, -2729, 2134, -2731, 2137, -2731, 2137, -2730, 2142, -2731, 2143, -2728, 2152, -2730, 2152, -2731, 2155, -2732, 2155, -2731, 2162, -2733, 2162, -2734, 2165, -2735, 2165, -2733, 2175, -2736, 2177, -2729, 2178, -2729, 2180, -2722, 2178, -2722],
	"D": [2294, -2751, 2294, -2748, 2211, -2727, 2210, -2729, 2209, -2729, 2207, -2737, 2208, -2737, 2206, -2743, 2215, -2747, 2215, -2748, 2218, -2749, 2218, -2748, 2228, -2751, 2227, -2752, 2229, -2753, 2229, -2752, 2238, -2755, 2239, -2751, 2250, -2754, 2249, -2756, 2254, -2757, 2254, -2756, 2257, -2756, 2256, -2761, 2264, -2764, 2264, -2765, 2268, -2767, 2269, -2766, 2277, -2768, 2276, -2770, 2278, -2770, 2279, -2769, 2288, -2772, 2292, -2758, 2293, -2758, 2295, -2751],
	"E": [2312, -2757, 2313, -2752, 2300, -2749, 2299, -2752, 2298, -2751, 2296, -2759, 2298, -2759, 2294, -2774, 2296, -2775, 2296, -2776, 2300, -2778, 2300, -2777, 2307, -2779, 2312, -2758, 2314, -2759, 2314, -2757],
	"F": [2345, -2760, 2344, -2763, 2343, -2763, 2341, -2770, 2342, -2770, 2341, -2777, 2344, -2778, 2344, -2779, 2349, -2780, 2349, -2779, 2360, -2782, 2358, -2790, 2365, -2791, 2365, -2792, 2369, -2793, 2370, -2791, 2378, -2793, 2380, -2787, 2384, -2788, 2384, -2789, 2389, -2790, 2389, -2789, 2392, -2790, 2396, -2773],
	"H": [2423, -2796, 2426, -2796, 2427, -2795, 2432, -2796, 2435, -2783, 2422, -2779, 2419, -2793, 2424, -2794]}
## The back row along the same line, simplified from the one long outline of the data: from, to,
## front and back of each piece.
const BACK_ROW := [[[-88, -17, 0.8, -58]], [[-17, 40, -38, -61]], [[40, 88, -42.5, -66]], [[88, 128, -43.5, -61]], [[128, 165, -44, -61]], [[165, 199, -36, -66]], [[199, 251, -42.8, -61]],
	[[251, 284, -41, -61], [284, 311, -44, -66]], [[311, 344, -42.6, -61], [344, 364, -45, -66]], [[364, 395, -43, -64], [395, 423, -43.5, -66]], [[423, 456, -38, -62], [456, 482, -33.5, -61]]]
const EAST_END := [482, -32, 482, -61, 500, -66, 516.7, -61, 521.8, -55.6, 528, -47, 531, -33.7, 524.4, -12, 510, -5, 491.6, -7.4, 486.3, -23.7]
## Where the bank of the main road begins, every 100 m from -100 on.
const ROADSIDE := [19.2, 22.0, 24.0, 25.5, 27.0, 28.0, 25.0]


static func spot(along: float, off: float) -> Vector2:
	return CORNER + EAST * along + SOUTH * off


## All of it as [{kind, at, facing, options, name}]: `at` on the map, where the ground's height is
## asked for, `facing` where the front (+Z) looks.
static func blocks() -> Array:
	var rows := []
	var add := func(kind: String, along: float, off: float, facing: Vector2, options := {}, name := "") -> void:
		rows.append({"kind": kind, "at": spot(along, off), "facing": facing.normalized(), "options": options, "name": name if name else kind})
	var number := 0
	for name: String in FRONT_ROW:
		var ring := PackedVector2Array()
		for i in range(0, FRONT_ROW[name].size(), 2):
			var p := Vector2(FRONT_ROW[name][i], FRONT_ROW[name][i + 1]) - CORNER
			ring.append(Vector2(p.dot(EAST), p.dot(SOUTH)))
		number += 1
		var options := {"tall": 11.0 if name == "A" else [8.5, 8.7, 8.4, 8.9, 8.5, 8.7, 8.3][number - 1], "lit": 0.92, "seed": 40 + number}
		_add_ring(add, "hotel" if name == "A" else "boxes", ring, options, name)
	for i in BACK_ROW.size():
		var ring := PackedVector2Array()
		for piece: Array in BACK_ROW[i]:
			ring.append_array([Vector2(piece[0], piece[2]), Vector2(piece[1], piece[2])])
		for k in range(BACK_ROW[i].size() - 1, -1, -1):
			var piece: Array = BACK_ROW[i][k]
			ring.append_array([Vector2(piece[1], piece[3]), Vector2(piece[0], piece[3])])
		_add_ring(add, "boxes", ring, {"tall": 8.6 if i % 2 else 8.2, "lit": 0.75 if i else 0.9, "seed": 70 + i, "quiet": i > 0}, "back %d" % i if i else "west")
	var end := PackedVector2Array()
	for i in range(0, EAST_END.size(), 2):
		end.append(Vector2(EAST_END[i], EAST_END[i + 1]))
	_add_ring(add, "boxes", end, {"tall": 8.8, "lit": 0.8, "seed": 90}, "east")
	add.call("drum", 442.4, -11.6, SOUTH)
	add.call("cube", 227.0, -11.0, SOUTH, {"step": 0.76})
	add.call("bridge", 178.0, -27.5, EAST, {"long": 19.0})
	add.call("bridge", 337.5, -35.6, EAST, {"long": 16.4})
	for i in 37:
		var along := -12.0 + 12.0 * i
		add.call("flagpole", along, _roadside(along) - 3.4, SOUTH)
	for i in 20:
		add.call("flood_pole", -30.0 + 24.5 * i, 12.4 - 0.0025 * (24.5 * i), -SOUTH)
	add.call("video_screen", 412.0, _roadside(412.0) - 4.6, -EAST * 0.9 + SOUTH * 0.42)
	add.call("board", 233.0, _roadside(233.0) - 4.6, -EAST * 0.8 + SOUTH * 0.6)
	for at: Vector2 in [Vector2(73.5, -1.4), Vector2(94, -1.4), Vector2(212, -0.8), Vector2(351, -1.0), Vector2(362, -1.0), Vector2(370.8, -1.4), Vector2(76.5, -16), Vector2(91, -22), Vector2(112, -31.5), Vector2(134, -31),
			Vector2(192, -25.2), Vector2(243, -27.8), Vector2(262, -27.4), Vector2(280, -27.2), Vector2(354, -31.2), Vector2(384, -31.4), Vector2(413, -31), Vector2(446, -26.6), Vector2(472.6, -8)]:
		add.call("round_bed", at.x, at.y, SOUTH)
	for run: Array in [[71.0, 78.0, 2.3, 0.9], [90.5, 95.5, 2.4, 0.9], [215.0, 222.5, 2.5, -0.2], [354.0, 359.5, 2.6, -0.6], [364.8, 368.0, 2.2, -0.6], [115.0, 131.0, 4.0, -32.2], [137.0, 153.0, 4.0, -32.0], [225.0, 240.0, 5.0, -29.0], [246.0, 259.0, 4.3, -28.4], [265.0, 277.0, 4.0, -28.3], [357.0, 381.0, 6.0, -32.6]]:
		for i in int((run[1] - run[0]) / run[2]) + 1:
			add.call("ball", run[0] + run[2] * i, run[3], SOUTH)
	for at: Vector2 in [Vector2(120, -42.2), Vector2(148, -42.4), Vector2(228, -40.6), Vector2(270, -39.4), Vector2(353, -43.4), Vector2(385, -42.2), Vector2(410, -42.2)]:
		add.call("setts", at.x, at.y, SOUTH, {"wide": 16.0, "deep": 3.4, "lift": 0.14})
	for at: Vector2 in [Vector2(97.6, 0.9), Vector2(209.2, 0.2), Vector2(346.6, 0.0), Vector2(376.0, -0.2), Vector2(145, -31), Vector2(252, -26.6), Vector2(402, -31.2)]:
		add.call("poster_stand", at.x, at.y, SOUTH, {"pick": int(at.x)})
	return rows


## An outline measured along the road becomes a row that stands at the middle of its front.
static func _add_ring(add: Callable, kind: String, ring: PackedVector2Array, options: Dictionary, name: String) -> void:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var middle := Vector2(box.get_center().x, box.end.y)
	var here := PackedVector2Array()
	for p in ring:
		here.append(p - middle)
	add.call(kind, middle.x, middle.y, SOUTH, options.merged({"at": here}), name)


## The middle of a lane 6 m wide through the inner street, clear of everything in blocks(): in at the
## gap beside the hotel, out again at the east end. Where no road runs the ground carries half a
## metre of snow, so beds, balls and setts only show along one.
static func inner_street() -> PackedVector2Array:
	var line := PackedVector2Array()
	for at: Vector2 in [Vector2(84.5, 8), Vector2(84.5, -20), Vector2(88, -31), Vector2(98, -36.5), Vector2(110, -37), Vector2(156, -37), Vector2(168, -31.5), Vector2(200, -31), Vector2(212, -34.5), Vector2(280, -34), Vector2(292, -36.8), Vector2(416, -36.8),
			Vector2(430, -32), Vector2(452, -31), Vector2(466, -26.5), Vector2(477, -19), Vector2(479, -8), Vector2(479, 7)]:
		line.append(spot(at.x, at.y))
	return line


static func _roadside(along: float) -> float:
	var step := clampf((along + 100.0) / 100.0, 0.0, 5.99)
	return lerpf(ROADSIDE[int(step)], ROADSIDE[int(step) + 1], step - int(step))


func demo() -> Array:
	var from_left := Basis(Vector3.UP, PI * 0.5) # stands on the left of the road, looks to +X
	var from_right := Basis(Vector3.UP, -PI * 0.5)
	var real := {}
	for row: Dictionary in blocks():
		real[row.name] = row.options
	put("boxes", Transform3D(from_left, Vector3(-16, 0, -62)), real.D)
	put("hotel", Transform3D(from_right, Vector3(16, 0, -52)), real.A)
	put("drum", Transform3D(from_left, Vector3(-27, 0, -124)))
	put("cube", Transform3D(from_left, Vector3(-21, 0, -8)))
	put("bridge", Transform3D(Basis.IDENTITY, Vector3(23.5, 0, -96)), {"long": 15.0})
	for i in 9:
		put("flagpole", Transform3D(from_left, Vector3(-6.4, 0, 2.0 - 12.0 * i)))
	for i in 4:
		put("flood_pole", Transform3D(from_right, Vector3(-9.5, 0, -20.0 - 24.0 * i)))
	put("video_screen", Transform3D(Basis(Vector3.UP, -0.42), Vector3(8.0, 0, -96)))
	put("board", Transform3D(Basis(Vector3.UP, 0.5), Vector3(-7.6, 0, -5)))
	put("round_bed", Transform3D(from_left, Vector3(-14.5, 0, 3.5)))
	put("setts", Transform3D(from_left, Vector3(-15, 0, 4)), {"wide": 12.0, "deep": 12.0})
	for i in 5:
		put("ball", Transform3D(from_left, Vector3(-10.0, 0, 9.0 - 2.4 * i)))
	put("poster_stand", Transform3D(Basis(Vector3.UP, 0.7), Vector3(-9.5, 0, -111)))
	return [
		["passing_left", Vector3(1.8, 1.15, 2), Vector3(-15, 3.4, -34)],
		["passing_left_2", Vector3(1.8, 1.15, -52), Vector3(-16, 3.2, -80)],
		["from_60m", Vector3(1.8, 1.15, 52), Vector3(-6, 3.0, -30)],
		["passing_hotel", Vector3(1.8, 1.15, -2), Vector3(16, 4.6, -36)],
		["hotel_close", Vector3(3.0, 1.15, -34), Vector3(16, 4.2, -50)],
		["planks_close", Vector3(-6.0, 1.6, -44), Vector3(-16, 2.8, -52)],
		["window_close", Vector3(-5.0, 1.15, -76), Vector3(-16, 1.9, -82)],
		["drum", Vector3(1.8, 1.15, -98), Vector3(-19, 4.2, -122)],
		["cube", Vector3(1.8, 1.15, 4), Vector3(-19, 3.4, -9)],
		["screen_bridge", Vector3(-1.8, 1.15, -76), Vector3(10, 4.0, -97)],
		["small", Vector3(-3.0, 1.15, 13), Vector3(-13, 1.6, 1)],
	]
