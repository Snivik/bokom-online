class_name KitVillas
extends RefCounted
## The houses of Рублёвка: villas raised on the outlines of the map (`raise`, KitVillaHouse) and
## the buildings one steers by (`put`, KitVillaMarks). All are made of one material
## (shaders/kit_villa.gdshader), and the villas of a cell of the map are one mesh.

const WARM := Color(1.0, 0.72, 0.42)

var town: Town
var _material: ShaderMaterial
var _cells := {} # cell -> [heap, its origin]
var _marks: KitVillaMarks
var _porches: Array[Transform3D] = []
var _road_bits := {} # cell -> [Vector3(x, z, half the width of the road)]


func _init(on: Town) -> void:
	town = on
	_material = town.shader("kit_villa", {"noise": town.noise})
	_marks = KitVillaMarks.new(town, _material)


## Raises a house on an outline of the map (x and z, 80 to 900 m2, any number of corners) and
## returns its height over `base`. Options, all of which may be left out:
## style   castle, hip, gable, modern or old             floors  1 to 3
## lit     share of lit windows, 0 to 1                  seed    makes it differ from the next one
## near    metres to the road: up to 45 the sills are real, up to 40 the porch lamp gives light
## front   the way its front looks (Vector2); without it the kit looks for the nearest road
## base    height of its ground; without it the plan is asked
## paint, roof   colours         flood   strength of floodlights on the walls, 0 for none
## tower   of a castle: round or square
func raise(outline: PackedVector2Array, options := {}) -> float:
	var ring := outline.duplicate()
	if ring.size() > 3 and ring[0].distance_to(ring[-1]) < 0.05:
		ring.remove_at(ring.size() - 1)
	if ring.size() < 3:
		return 0.0
	var middle := Vector2.ZERO
	var highest := -INF
	var sum := 0.0
	for p in ring:
		middle += p / ring.size()
		var high := town.plan.height(p)
		highest = maxf(highest, high)
		sum += high / ring.size()
	var look := options.duplicate()
	if not look.has("front") or not look.has("near"):
		var road := _road_from(middle)
		if not look.has("near"):
			look.near = maxf(road.z - sqrt(absf(RealCity._area(ring))) * 0.5, 0.0)
		if not look.has("front"):
			look.front = Vector2(road.x, road.y) - middle if road.z < INF else Vector2.DOWN
	# The floor lies nearer to the high side of a slope than to the low one.
	var base: float = look.get("base", lerpf(sum, highest, 0.6))
	var stand := KitVillaHouse.stand(ring, base, look.front)
	var back := stand.affine_inverse()
	var own := PackedVector2Array()
	for p in ring:
		var q := back * Vector3(p.x, base, p.y)
		own.append(Vector2(q.x, q.z))
	var cell := Vector2i((middle / Town.CELL).floor())
	if not _cells.has(cell):
		var origin := Vector3((cell.x + 0.5) * Town.CELL, base, (cell.y + 0.5) * Town.CELL)
		var heap := KitVillaHeap.new()
		heap.ground = func(p: Vector3) -> float: return town.plan.height(Vector2(p.x + origin.x, p.z + origin.z)) - origin.y
		_cells[cell] = [heap, origin]
	var house := KitVillaHouse.new()
	house.raise(_cells[cell][0], Transform3D(stand.basis, stand.origin - _cells[cell][1]), own, look)
	town.taken.note("house", "villa", ring, 0.0, house.tall)
	for at in house.glows:
		_porches.append(Transform3D(Basis.IDENTITY, stand * at))
	if house.glows and look.near < 40.0:
		town.omni(stand * (house.glows[0] + Vector3(0, 0.2, 0.9)), WARM, 5.0, 9.0, 70.0).light_specular = 0.2
	return house.tall


## The nearest road within some 90 m of a place: its nearest point and how far its edge is.
func _road_from(p: Vector2) -> Vector3:
	if _road_bits.is_empty():
		for road in town.plan.roads:
			if not road.paving:
				for k in range(0, road.track.points.size(), 4):
					var at := road.track.points[k]
					_road_bits.get_or_add(Vector2i((at / Town.CELL).floor()), []).append(Vector3(at.x, at.y, road.half))
	var cell := Vector2i((p / Town.CELL).floor())
	var found := Vector3(0, 0, INF)
	for y in range(-1, 2):
		for x in range(-1, 2):
			for bit: Vector3 in _road_bits.get(cell + Vector2i(x, y), []):
				var away := p.distance_to(Vector2(bit.x, bit.y)) - bit.z
				if away < found.z:
					found = Vector3(bit.x, bit.y, away)
	return found


## One of the buildings of KitVillaMarks. `place` is the middle of its front on the ground.
func put(kind: String, place: Transform3D, options := {}) -> void:
	_marks.put(kind, place, options)


static func ground(kind: String, options := {}) -> Vector3:
	return KitVillaMarks.ground(kind, options)


func finish() -> void:
	for cell: Vector2i in _cells:
		var heap: KitVillaHeap = _cells[cell][0]
		var node := MeshInstance3D.new()
		node.mesh = heap.mesh()
		node.material_override = _material
		node.position = _cells[cell][1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # they stand too far from the lamps
		town.home(_cells[cell][1]).add_child(node)
	_cells.clear()
	if _porches:
		town.halo(_porches, WARM, 1.6, 0.6)
		_porches = []
	_marks.finish()


# --- Test street --------------------------------------------------------------------

## A rectangle or an L with a few small corners, `away` from the middle of the road.
static func _outline(side: float, away: float, z: float, wide: float, deep: float, shape := 0) -> PackedVector2Array:
	var points: Array[Vector2] = [Vector2(0, 0), Vector2(0, -wide), Vector2(deep, -wide), Vector2(deep, 0)]
	match shape:
		1: points = [Vector2(0, 0), Vector2(0, -wide * 0.42), Vector2(deep * 0.45, -wide * 0.42), Vector2(deep * 0.45, -wide), Vector2(deep, -wide), Vector2(deep, 0)]
		2: points = [Vector2(1.6, 0), Vector2(1.6, -wide * 0.3), Vector2(0, -wide * 0.3), Vector2(0, -wide * 0.62), Vector2(1.6, -wide * 0.62), Vector2(1.6, -wide), Vector2(deep * 0.6, -wide), Vector2(deep * 0.6, -wide - 4.0), Vector2(deep, -wide - 4.0), Vector2(deep, 0)]
	var ring := PackedVector2Array()
	for p in points:
		ring.append(Vector2(side * (away + p.x), z + p.y).rotated(0.05 * side))
	return ring


func demo() -> Array:
	# Behind a wall 3 m high: 20 m from the road on both sides.
	var wall := BoxMesh.new()
	wall.size = Vector3(0.2, 4.0, 122)
	for side: float in [-1.0, 1.0]:
		MeshKit.add(town.home(Vector3(side * 14.0, 0, 0)), wall, Town.paint(Color(0.05, 0.045, 0.04)), Transform3D(Basis.IDENTITY, Vector3(side * 14.0, 1.0, 0)))
	var row := [
		[1.0, 22, 56, 17, 13, 2, {"style": "castle", "seed": 3, "floors": 2, "lit": 0.25, "tower": "round"}],
		[1.0, 24, 28, 15, 12, 0, {"style": "gable", "seed": 5, "lit": 0.2}],
		[1.0, 22, 4, 20, 14, 1, {"style": "hip", "seed": 8, "lit": 0.2}],
		[1.0, 25, -28, 22, 13, 2, {"style": "modern", "seed": 9, "lit": 0.55, "flood": 0.7}],
		[-1.0, 24, 54, 19, 14, 1, {"style": "hip", "seed": 2, "lit": 0.15}],
		[-1.0, 22, 24, 9, 8, 0, {"style": "old", "seed": 6, "lit": 0.4}],
		[-1.0, 24, 4, 18, 16, 2, {"style": "castle", "seed": 12, "floors": 3, "tower": "square", "lit": 0.15}],
		[-1.0, 23, -28, 13, 15, 0, {"style": "gable", "seed": 14, "lit": 0.25}],
	]
	for one: Array in row:
		var look: Dictionary = one[6].merged({"front": Vector2(-one[0], 0), "near": one[1] - 4.0, "base": 0.0})
		raise(_outline(one[0], one[1], one[2], one[3], one[4], one[5]), look)
	var shots := [
		["villas_right", Vector3(-1.5, 1.15, 62), Vector3(22, 5.5, 32)],
		["castle", Vector3(-3, 1.15, 57), Vector3(24, 6.5, 47)],
		["gable", Vector3(-3, 1.15, 30), Vector3(24, 6, 20)],
		["hip", Vector3(-3, 1.15, 6), Vector3(24, 5.5, -6)],
		["modern", Vector3(-3, 1.15, -26), Vector3(24, 5, -40)],
		["villas_left", Vector3(1.5, 1.15, 60), Vector3(-22, 5.5, 30)],
		["old", Vector3(3, 1.15, 27), Vector3(-24, 4, 19)],
		["castle_square", Vector3(3, 1.15, 8), Vector3(-24, 6.5, -6)],
		["gable_front", Vector3(3, 1.15, -24), Vector3(-24, 6, -34)],
		["roofs", Vector3(-6, 24, 70), Vector3(4, 3, 0)],
		["villas_above", Vector3(4, 9, 60), Vector3(30, 5, 30)],
	]
	shots.append_array(_marks.shots())
	return shots
