class_name KitHouses
extends RefCounted
## Raises houses from their real outlines. Each becomes one mesh (walls, ledges,
## roof; shaders/kit_house.gdshader draws windows, rooms and dirt into it) and
## copies of shared pieces: balconies, doors, pipes (HousePieces).
## Houses away from the roads get flat balconies drawn by the shader.

const PANEL := 0.0
const PLASTER := 1.0
const BRICK := 2.0
const GLASS := 3.0
const GRID := 4.0
const SHEET := 5.0
## What the shader is told about a column of windows, a ground floor, a ledge.
enum {WINDOWS, BALCONY, LOGGIA, STAIRS, BLANK, _FREE, NARROW, SHAFT}
enum {PLAIN, SHOP, ARCHED, DOOR, LOBBY, PASSAGE, SHUT, _NONE, CAT}
enum {STONE = 16, SNOW, DENTILS, ROOF, FIRST, SECOND, CONCRETE, SOFFIT, RED_BRICK, LIGHT}

const REAL_WITHIN := 45.0 # metres from a road: real balconies up to here
const SHOP_FLOOR := 4.3

## bay, storey, plinth: metres. pane: half width, half height, middle above the floor, depth.
## finish; mould 0..2: frames and ledges round the windows; frames 0..4: see the shader;
## second: what takes the second paint; edge: the cornice; crown: blank wall above the last windows.
const KINDS := {
	"stalin": {"bay": 3.4, "storey": 3.3, "plinth": 0.9, "pane": [0.74, 0.98, 1.80, 0.24], "finish": PLASTER, "mould": 2.0, "edge": "heavy", "crown": 1.7, "columns": "stalin", "ac": 0.045, "guards": 0.3},
	"yard_house": {"bay": 3.3, "storey": 3.2, "plinth": 0.95, "pane": [0.74, 0.92, 1.72, 0.22], "finish": PLASTER, "mould": 1.0, "edge": "medium", "crown": 1.2, "columns": "yard", "ac": 0.05, "guards": 0.9},
	"brick5": {"bay": 3.1, "storey": 2.85, "plinth": 0.75, "pane": [0.74, 0.72, 1.56, 0.13], "finish": BRICK, "edge": "thin", "crown": 0.7, "columns": "brick", "ac": 0.035, "guards": 0.45},
	"brick9": {"bay": 3.2, "storey": 2.9, "plinth": 0.9, "pane": [0.78, 0.74, 1.58, 0.13], "finish": BRICK, "edge": "thin", "crown": 1.1, "columns": "glazed", "ac": 0.03, "guards": 0.35},
	"tower22": {"bay": 3.1, "storey": 2.9, "plinth": 1.2, "pane": [0.78, 0.76, 1.60, 0.13], "finish": BRICK, "second": 3.0, "edge": "rim", "crown": 1.3, "columns": "even", "ac": 0.06, "guards": 0.2}, # see KitRoundTower
	"panel": {"bay": 3.2, "storey": 2.8, "plinth": 0.9, "pane": [0.80, 0.72, 1.54, 0.10], "finish": PANEL, "edge": "rim", "crown": 1.0, "columns": "panel", "ac": 0.025, "guards": 0.35},
	"panel17": {"bay": 3.2, "storey": 2.8, "plinth": 1.2, "pane": [0.82, 0.72, 1.54, 0.10], "finish": PANEL, "edge": "rim", "crown": 1.2, "columns": "tower", "ac": 0.02, "guards": 0.2},
	"modern_grid": {"bay": 3.0, "storey": 3.5, "plinth": 1.3, "pane": [1.18, 1.42, 1.75, 0.55], "finish": GRID, "frames": 2.0, "edge": "rim", "crown": 0.9, "columns": "even", "lobby": true},
	"modern_glass": {"bay": 1.5, "storey": 3.7, "plinth": 1.3, "pane": [0.715, 1.62, 1.90, 0.05], "finish": GLASS, "frames": 2.0, "edge": "rim", "crown": 1.3, "columns": "even", "lobby": true},
	"institute": {"bay": 3.4, "storey": 3.9, "plinth": 1.2, "pane": [0.98, 1.28, 2.15, 0.24], "finish": PLASTER, "mould": 0.6, "frames": 1.0, "second": 5.0, "edge": "medium", "crown": 0.9, "columns": "even", "pilasters": true, "ac": 0.05, "guards": 0.25},
	"school": {"bay": 3.2, "storey": 3.5, "plinth": 0.8, "pane": [1.22, 1.0, 1.95, 0.15], "finish": PLASTER, "frames": 1.0, "second": 2.0, "edge": "thin", "crown": 0.8, "columns": "even"},
	"factory": {"bay": 3.6, "storey": 4.3, "plinth": 0.7, "pane": [0.90, 1.35, 2.25, 0.32], "finish": BRICK, "frames": 3.0, "edge": "brick", "crown": 1.2, "columns": "even", "gables": true},
	"low": {"bay": 2.9, "storey": 3.1, "plinth": 0.5, "pane": [0.56, 0.82, 1.62, 0.16], "finish": PLASTER, "mould": 1.0, "edge": "eaves", "crown": 0.45, "columns": "even", "guards": 0.3},
	"shed": {"bay": 5.0, "storey": 4.2, "plinth": 0.4, "pane": [1.25, 0.42, 3.1, 0.06], "finish": SHEET, "edge": "rim", "crown": 0.6, "columns": "shed"},
	"festive": {"bay": 3.6, "storey": 3.8, "plinth": 0.9, "pane": [0.80, 1.12, 2.0, 0.24], "finish": PLASTER, "mould": 1.0, "edge": "medium", "crown": 1.3, "columns": "even", "pilasters": true},
	"wrapped": {"bay": 3.4, "storey": 3.5, "plinth": 0.9, "pane": [0.74, 1.0, 1.85, 0.24], "finish": PLASTER, "mould": 1.0, "edge": "medium", "crown": 1.2, "columns": "even"},
	"church": {"bay": 4.4, "storey": 7.0, "plinth": 0.9, "pane": [0.62, 2.0, 3.5, 0.45], "finish": PLASTER, "mould": 1.0, "frames": 3.0, "edge": "medium", "crown": 1.0, "columns": "even"},
}

const CREAMS: Array[Color] = [Color(0.70, 0.60, 0.42), Color(0.72, 0.63, 0.47), Color(0.67, 0.54, 0.33), Color(0.60, 0.55, 0.46), Color(0.68, 0.56, 0.47), Color(0.63, 0.58, 0.50), Color(0.70, 0.57, 0.36)]
const PINKS: Array[Color] = [Color(0.68, 0.50, 0.43), Color(0.66, 0.55, 0.48), Color(0.62, 0.45, 0.38)]
const OCHRES: Array[Color] = [Color(0.62, 0.50, 0.30), Color(0.66, 0.56, 0.37), Color(0.58, 0.50, 0.38), Color(0.55, 0.42, 0.26)]
const RED_BRICKS: Array[Color] = [Color(0.42, 0.22, 0.15), Color(0.46, 0.27, 0.18), Color(0.38, 0.20, 0.15)]
const WHITES: Array[Color] = [Color(0.66, 0.66, 0.65), Color(0.60, 0.61, 0.62), Color(0.64, 0.62, 0.57), Color(0.56, 0.58, 0.57)]
const ORANGE := Color(0.53, 0.29, 0.17)
const TERRACOTTA := Color(0.52, 0.29, 0.21)
const BASE_STONE := Color(0.47, 0.42, 0.36)
## What balconies and loggias are faced with.
const FRONTS: Array[Color] = [Color(0.62, 0.62, 0.60), Color(0.62, 0.62, 0.60), Color(0.55, 0.56, 0.55), Color(0.36, 0.45, 0.50), Color(0.42, 0.48, 0.40), Color(0.60, 0.50, 0.34), Color(0.48, 0.33, 0.24), Color(0.66, 0.60, 0.48)]
const DOORS: Array[Color] = [Color(0.27, 0.16, 0.11), Color(0.22, 0.24, 0.26), Color(0.30, 0.13, 0.10), Color(0.20, 0.26, 0.22)]


## One outline being raised.
class House:
	var ring := PackedVector2Array()
	var along := PackedVector2Array()
	var out := PackedVector2Array()
	var wide := PackedFloat32Array()
	var miter := PackedVector2Array() # from a corner to where both walls have moved out by 1 m
	var fronts := PackedFloat32Array()
	var roads := PackedFloat32Array() # from each wall to the nearest road
	var real := PackedByteArray() # 1 where the wall gets real balconies
	var start := PackedFloat32Array() # UV.x where each wall begins
	var bays := PackedInt32Array()
	var look: Dictionary
	var kind: Dictionary
	var name: String
	var rng := RandomNumberGenerator.new()
	var middle := Vector2.ZERO
	var longest := 0.0
	var base: float
	var near: float # metres to the nearest road
	var bay: float
	var storey: float
	var low: float # height of the ground floor
	var tall: float # height of the walls
	var rows: int # storeys above the ground floor
	var tint: Color
	var tint2: Color
	var flood: float
	var second: float


var town: Town
var whole := 0 # the house being raised, in the list of taken ground
var cat_windows: Array[Transform3D] = [] # middles of the panes, +z leads out of the house

var _wall: ShaderMaterial
var _piece: ShaderMaterial
var _meshes := {} # piece -> ArrayMesh
var _many := {} # piece -> {cell: PackedFloat32Array}
var _road_bits := {} # cell -> [Vector3(x, z, half the width of the road)]
var _glows := [] # places of the lamps over doors
var _stars := []
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uvs := PackedVector2Array()
var _spans := PackedVector2Array()
var _colours := PackedColorArray()
var _order := PackedInt32Array()


func _init(on: Town) -> void:
	town = on
	_wall = town.shader("kit_house", {"noise": town.noise})
	_piece = town.shader("kit_house_piece", {"noise": town.noise})


## Raise one house and return the height of its roof above `base`.
## look: kind, floors, paint (Color), seed, near (metres from the nearest road), fronts
## (per wall, above 0 where there are shops), flood, lit; all but kind may be left out. More:
## tall     height of the walls, metres           lift     raise the whole house, metres (house on legs)
## paint2   second paint: ground floor, stripes, end walls, plinth, frame of a roof
## base     "stone", "paint2" or "plain": the ground floor of "stalin"
## bays     columns of bays instead of some balconies           arched   round-topped shop windows
## arch     passages to the yard (their number; -1 lets the kit decide)
## doors    "yard" (default), "street", "all", "none"           roads    per wall, metres to the nearest road
## ends     end walls: "brick", "paint2" or "plain"             caps     pointed roofs on the corners of a tower
## shafts   glazed stair shafts added outside                   garland  a fringe of warm lamps over the ground floor
## sign     letters on the roof     stripes  cream bands on brick     cats   cats in ground-floor windows
## shops    how likely a wall on the road has shops, 0 for never          sign_colour  of the letters on the roof
## finish   "brick", "plaster" or "panel", if not that of the kind   balconies  colour of their fronts
## foot, sparse, gables, net, roof   see where they are asked for, below
func raise(ring: PackedVector2Array, base: float, look: Dictionary) -> float:
	var h := _survey(ring, base, look)
	if h.ring.size() < 3:
		return 0.0
	whole = town.taken.whole()
	town.taken.note("house", h.name, ring, look.get("lift", 0.0), 99.0, whole)
	for list: Variant in [_points, _normals, _uvs, _spans, _colours, _order]:
		list.clear()
	if h.name == "frame":
		_raise_frame(h)
	else:
		_raise_walls(h)
		_ledges(h)
		_top(h)
	_hang(h)
	_stand(h)
	return h.tall + float(look.get("lift", 0.0))


## Metres from an outline to the nearest road, as `near` wants it. (TownPlan.edge knows only the first 30.)
func near_road(ring: PackedVector2Array) -> float:
	var least := INF
	for i in ring.size():
		least = minf(least, minf(road_from(ring[i]), road_from((ring[i] + ring[(i + 1) % ring.size()]) * 0.5)))
	return least


## TownPlan.edge says this of every place that is further from a road than it looks.
static func _unsure(away: float) -> bool:
	return absf(away - TownPlan.FAR) < 0.01


## Metres from a place to the edge of the nearest road, or INF beyond some 64 m.
func road_from(p: Vector2) -> float:
	if _road_bits.is_empty():
		for road in town.plan.roads:
			if not road.paving:
				for k in range(0, road.track.points.size(), 4):
					var at := road.track.points[k]
					_road_bits.get_or_add(Vector2i((at / Town.CELL).floor()), []).append(Vector3(at.x, at.y, road.half))
	var cell := Vector2i((p / Town.CELL).floor())
	var least := INF
	for y in range(-1, 2):
		for x in range(-1, 2):
			for bit: Vector3 in _road_bits.get(cell + Vector2i(x, y), []):
				least = minf(least, sqrt((bit.x - p.x) * (bit.x - p.x) + (bit.y - p.y) * (bit.y - p.y)) - bit.z)
	return least


## Write out all the pieces that were hung on the houses.
func finish() -> void:
	for what: String in _many:
		if not _meshes.has(what):
			_meshes[what] = HousePieces.make(what)
		var seen: float = HousePieces.SEEN.get(what, 100.0)
		for cell: Vector2i in _many[what]:
			var buffer: PackedFloat32Array = _many[what][cell]
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.mesh = _meshes[what]
			many.instance_count = buffer.size() / 16
			many.buffer = buffer
			var node := MultiMeshInstance3D.new()
			node.multimesh = many
			node.material_override = _piece
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(seen) % 10 == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = seen + 25.0
			town.home(Vector3((cell.x + 0.5) * Town.CELL, 0, (cell.y + 0.5) * Town.CELL)).add_child(node)
	_many.clear()
	if _glows:
		town.halo(_glows, Color(1.0, 0.72, 0.42), 1.5, 0.5)
	if _stars:
		town.halo(_stars, Color(1.0, 0.52, 0.14), 7.0, 0.55)
	_glows = []
	_stars = []


# --- Measuring --------------------------------------------------------------------

func _survey(given: PackedVector2Array, base: float, look: Dictionary) -> House:
	var h := House.new()
	h.look = look
	h.name = look.get("kind", "stalin")
	h.kind = KINDS.get(h.name, KINDS.stalin)
	h.base = base + float(look.get("lift", 0.0))
	h.rng.seed = hash(int(look.get("seed", 1)))
	var ring := given
	var fronts: PackedFloat32Array = look.get("fronts", PackedFloat32Array())
	var roads: PackedFloat32Array = look.get("roads", PackedFloat32Array())
	if Geometry2D.is_polygon_clockwise(ring):
		ring = ring.duplicate()
		ring.reverse()
	# Leave out corners that are none.
	var n := ring.size()
	for i in n:
		var before := h.ring[-1] if h.ring else ring[i - 1]
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var gap := a.distance_to(before)
		if (b - a).length() < 0.05:
			continue
		if gap < 0.25 and h.ring:
			# The wall that begins here is the one that is left, with its shops.
			h.fronts[-1] = fronts[i] if i < fronts.size() else 0.0
			h.roads[-1] = roads[i] if i < roads.size() else -1.0
			continue
		if absf((a - before).normalized().cross((b - a).normalized())) < 0.02 and (a - before).dot(b - a) > 0.0 and h.ring:
			h.fronts[-1] = maxf(h.fronts[-1], fronts[i] if i < fronts.size() else 0.0)
			continue
		h.ring.append(a)
		h.fronts.append(fronts[i] if i < fronts.size() else 0.0)
		h.roads.append(roads[i] if i < roads.size() else -1.0)
	while h.ring.size() > 3 and h.ring[-1].distance_to(h.ring[0]) < 0.25:
		for list: Variant in [h.ring, h.fronts, h.roads]:
			list.remove_at(list.size() - 1)
	n = h.ring.size()
	if n < 3:
		return h
	var floors := maxi(int(look.get("floors", 5)), 1)
	h.bay = h.kind.bay
	h.storey = h.kind.storey
	h.rows = floors - 1
	var crown: float = h.kind.crown
	var shops := false
	for i in n:
		var a := h.ring[i]
		var b := h.ring[(i + 1) % n]
		var wide := a.distance_to(b)
		var along := (b - a) / wide
		h.along.append(along)
		h.out.append(Vector2(along.y, -along.x))
		h.wide.append(wide)
		h.longest = maxf(h.longest, wide)
		h.middle += a / n
		shops = shops or h.fronts[i] > 0.0
	h.low = SHOP_FLOOR if shops or h.kind.get("lobby", false) else h.storey + float(h.kind.plinth)
	if h.name == "shed":
		h.low = h.storey
	h.tall = h.low + h.rows * h.storey + crown
	if look.has("tall"):
		h.tall = maxf(look.tall, 2.6)
		if h.rows == 0:
			h.low = maxf(h.tall - crown, 2.2)
			h.storey = minf(h.storey, h.low - 0.1)
		else:
			h.low = minf(h.low, h.tall * 0.6)
			h.storey = (h.tall - crown - h.low) / h.rows
	h.near = look.get("near", 1000.0)
	if _unsure(h.near):
		h.near = near_road(h.ring)
	var run := 0
	for i in n:
		var before := h.out[i - 1]
		h.miter.append((before + h.out[i]) / maxf(0.4, 1.0 + before.dot(h.out[i])))
		if h.roads[i] < 0.0 or _unsure(h.roads[i]):
			h.roads[i] = INF
			if h.near < REAL_WITHIN:
				for share: float in ([0.5] if h.wide[i] < 24.0 else [0.12, 0.5, 0.88]):
					h.roads[i] = minf(h.roads[i], road_from(h.ring[i] + h.along[i] * h.wide[i] * share + h.out[i] * 1.5))
		h.real.append(1 if h.near < REAL_WITHIN and h.roads[i] < REAL_WITHIN + 10.0 else 0)
		var bays := maxi(1, roundi(h.wide[i] / h.bay))
		h.bays.append(bays)
		h.start.append(run * h.bay)
		run += (bays / 3 + 4) * 3
	h.tint = look.get("paint", CREAMS[0])
	h.tint2 = look.get("paint2", _second_paint(h))
	h.second = _second_use(h)
	h.flood = look.get("flood", 0.0)
	return h


func _second_paint(h: House) -> Color:
	match h.name:
		"stalin", "festive": return BASE_STONE
		"institute": return Color(0.36, 0.13, 0.11)
		"school": return Color(0.56, 0.24, 0.15)
		"factory": return Color(0.62, 0.56, 0.45)
		"low": return Color(0.22, 0.12, 0.10)
		"panel17": return ORANGE
		"panel": return ORANGE
	return h.tint.darkened(0.3)


func _second_use(h: House) -> float:
	if h.name == "stalin":
		return 0.0 if h.look.get("base", "stone") == "plain" else (4.0 if h.rows >= 5 and h.rng.randf() < 0.45 else 1.0)
	if h.name == "factory":
		return 3.0 if h.look.get("stripes", false) else 0.0
	if h.look.get("foot", false): # the foot of the walls in the second paint
		return 5.0
	if h.look.get("ends", "") == "brick":
		return 6.0
	return h.kind.get("second", 0.0)


# --- One mesh -----------------------------------------------------------------------

func _point(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## An upright or sloping face; a and b below (b further along), c and d above.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, from: Vector2, to: Vector2, span: Vector2, length: float, colour: Color) -> void:
	var i := _points.size()
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_points.append(d)
	_uvs.append(from)
	_uvs.append(Vector2(to.x, from.y))
	_uvs.append(to)
	_uvs.append(Vector2(from.x, to.y))
	var one := Vector2(span.x, length)
	var two := Vector2(span.y, length)
	_spans.append(one)
	_spans.append(two)
	_spans.append(two)
	_spans.append(one)
	for k in 4:
		_normals.append(normal)
		_colours.append(colour)
	_order.append(i)
	_order.append(i + 2)
	_order.append(i + 3)
	_order.append(i)
	_order.append(i + 1)
	_order.append(i + 2)


## A band along the whole outline. Each step of the profile is (metres out, height, what the
## face up to the next step is), from below, outwards, up and back.
func _sweep(h: House, profile: PackedVector3Array, shade := 1.0) -> void:
	var n := h.ring.size()
	var last := PackedVector2Array()
	for k in profile.size():
		var step := profile[k]
		var now := PackedVector2Array()
		for i in n:
			now.append(h.ring[i] + h.miter[i] * step.x)
		if k > 0:
			var before := profile[k - 1]
			var lean := Vector2(step.y - before.y, before.x - step.x).normalized()
			var colour := Color(before.z / 255.0, 0, 0, shade)
			for i in n:
				var j := (i + 1) % n
				_face(_point(last[i], before.y), _point(last[j], before.y), _point(now[j], step.y), _point(now[i], step.y),
						Vector3(h.out[i].x * lean.x, lean.y, h.out[i].y * lean.x), Vector2(h.start[i], before.y), Vector2(h.start[i] + h.wide[i], step.y), Vector2(0, h.wide[i]), h.wide[i], colour)
		last = now


## A flat lid over an outline.
func _lid(ring: PackedVector2Array, y: float, what: int, shade := 1.0, up := true) -> void:
	var order := Geometry2D.triangulate_polygon(ring)
	var i := _points.size()
	for p in ring:
		_points.append(_point(p, y))
		_normals.append(Vector3.UP if up else Vector3.DOWN)
		_uvs.append(p)
		_spans.append(p)
		_colours.append(Color(what / 255.0, 0, 0, shade))
	for k in range(0, order.size(), 3):
		# Which way the triangles run depends on the outline; turn each to face its side.
		var a := ring[order[k]]
		var turned := (ring[order[k + 1]] - a).cross(ring[order[k + 2]] - a) > 0.0
		if turned == up:
			_order.append_array([i + order[k], i + order[k + 1], i + order[k + 2]])
		else:
			_order.append_array([i + order[k], i + order[k + 2], i + order[k + 1]])


## A block on wall i between u0 and u1 metres along it, from `back` to `front` metres out.
func _block(h: House, i: int, u0: float, u1: float, back: float, front: float, low: float, high: float, what: int, top := SNOW, shade := 1.0) -> void:
	var out := h.out[i]
	var a := h.ring[i] + h.along[i] * u0
	var b := h.ring[i] + h.along[i] * u1
	var corners := [a + out * back, a + out * front, b + out * front, b + out * back]
	var normals := [-h.along[i], out, h.along[i], -out]
	var colour := Color(what / 255.0, 0, 0, shade)
	var u := h.start[i] + u0
	for k in 4 if back > 0.01 or back < -0.6 else 3:
		var p: Vector2 = corners[k]
		var q: Vector2 = corners[(k + 1) % 4]
		var wide := p.distance_to(q)
		var normal: Vector2 = normals[k]
		_face(_point(p, low), _point(q, low), _point(q, high), _point(p, high), Vector3(normal.x, 0, normal.y), Vector2(u, low), Vector2(u + wide, high), Vector2(0, wide), wide, colour)
	_face(_point(corners[1], high), _point(corners[2], high), _point(corners[3], high), _point(corners[0], high), Vector3.UP, Vector2(u, 0), Vector2(u + u1 - u0, front - back), Vector2.ZERO, 1.0, Color(top / 255.0, 0, 0, 1))
	if low > 0.5:
		_face(_point(corners[0], low), _point(corners[3], low), _point(corners[2], low), _point(corners[1], low), Vector3.DOWN, Vector2(u, 0), Vector2(u + u1 - u0, front - back), Vector2.ZERO, 1.0, Color(SOFFIT / 255.0, 0, 0, 1))


## Put the finished mesh into the town.
func _stand(h: House) -> void:
	if _points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var centre := Vector3(h.middle.x, h.base, h.middle.y)
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3(-centre.x, 0, -centre.z)) * _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _spans
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_INDEX] = _order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _wall
	node.position = centre
	node.visibility_range_end = 300.0 + h.tall * 13.0
	var pane: Array = h.kind.pane
	var squeeze := minf(1.0, h.storey / float(h.kind.storey))
	node.set_instance_shader_parameter("tint", h.tint)
	node.set_instance_shader_parameter("tint2", h.tint2)
	node.set_instance_shader_parameter("grid", Vector4(h.bay, h.storey, h.low, h.tall))
	node.set_instance_shader_parameter("pane", Vector4(pane[0], pane[1] * squeeze, pane[2] * squeeze, pane[3]))
	node.set_instance_shader_parameter("how", Vector4(h.rng.randf() * 90.0, h.look.get("lit", 0.16), h.flood, h.kind.finish if not h.look.has("finish") else h.look.finish))
	node.set_instance_shader_parameter("more", Vector4(h.kind.get("mould", 0.0), h.kind.get("frames", 0.0), h.second, 1.0 if h.name == "festive" else (-1.0 if h.look.get("garland", false) else 0.0)))
	town.home(centre).add_child(node)


# --- Walls ----------------------------------------------------------------------------

func _raise_walls(h: House) -> void:
	for i in h.ring.size():
		_plan_wall(h, i)


## Give every bay of a wall its column of windows and its ground floor, then hang things on them.
func _plan_wall(h: House, i: int) -> void:
	var n := h.bays[i]
	var wide := h.wide[i]
	var columns := PackedByteArray()
	var ground := PackedByteArray()
	var painted := PackedByteArray()
	columns.resize(n)
	ground.resize(n)
	painted.resize(n)
	var end := wide < 20.0 and wide < h.longest * 0.45 and n >= 2 and h.fronts[i] <= 0.0
	var first := 0
	var every := 1
	if wide < h.bay * 0.62:
		columns.fill(BLANK)
	else:
		match h.kind.columns:
			"stalin", "yard":
				first = 0 if h.name == "yard_house" else h.rng.randi() % 2
				every = 2 if h.name == "stalin" and h.look.get("sparse", false) else 1
				_every(columns, 3 if h.look.get("seed", 0) % 3 else 4, 1, BALCONY, 4)
			"brick": _pattern(columns, [WINDOWS, BALCONY, NARROW, NARROW, BALCONY, WINDOWS] if int(h.look.get("seed", 0)) % 2 else [WINDOWS, BALCONY, WINDOWS, NARROW])
			"glazed": _pattern(columns, [WINDOWS, LOGGIA, NARROW, WINDOWS, LOGGIA] if int(h.look.get("seed", 0)) % 2 else [LOGGIA, WINDOWS, WINDOWS, LOGGIA, NARROW, NARROW])
			"panel": _pattern(columns, [WINDOWS, LOGGIA, NARROW, WINDOWS, LOGGIA, WINDOWS] if int(h.look.get("seed", 0)) % 2 else [LOGGIA, WINDOWS, WINDOWS, LOGGIA])
			"tower":
				for b in n:
					var m := mini(b, n - 1 - b)
					columns[b] = [WINDOWS, LOGGIA, WINDOWS][m % 3] if n > 2 else WINDOWS
					painted[b] = 1 if m % 3 == 0 else 0
		if end:
			var ends: String = h.look.get("ends", "plain")
			if h.kind.columns in ["panel", "glazed", "brick"]:
				columns.fill(BLANK)
				if n >= 3 and h.rng.randf() < 0.4:
					columns[n / 2] = WINDOWS
			if ends != "plain":
				painted.fill(1)
	var doors := _doors_on(h, i, columns, end)
	for b: int in doors:
		if h.kind.columns in ["stalin", "yard", "brick", "glazed", "panel"]:
			columns[b] = STAIRS
		ground[b] = DOOR
	var shop := h.fronts[i] > 0.0
	if h.kind.get("lobby", false):
		ground.fill(LOBBY if wide > 6.0 else SHUT)
	elif shop:
		for b in n:
			if columns[b] == BALCONY or columns[b] == LOGGIA or ground[b] == PLAIN:
				ground[b] = ARCHED if h.look.get("arched", false) else SHOP
	elif h.kind.columns == "shed":
		for b in n:
			ground[b] = SHUT if h.rng.randf() < 0.5 else PLAIN
	for b in _arches(h, i, doors):
		ground[b] = PASSAGE
	if h.look.get("cats", 0) > 0 and h.real[i] and not shop:
		_let_cats_in(h, i, columns, ground)
	var bays := PackedInt32Array()
	if h.look.get("bays", false) and h.name == "stalin" and n >= 6 and h.rows >= 3:
		for b in n:
			var m := mini(b, n - 1 - b)
			if columns[b] == BALCONY and m % 2 == 1 and ground[b] != PASSAGE:
				columns[b] = WINDOWS
				bays.append(b)
	if h.look.get("shafts", false) and n >= 5 and not end:
		for b: int in doors:
			columns[b] = BLANK
			_bay_window(h, i, b, -1, h.rows, 1.7, SHAFT)
	# Runs of equal bays become one face each.
	var step := wide / n
	var from := 0
	for b in range(1, n + 1):
		if b < n and columns[b] == columns[from] and ground[b] == ground[from] and painted[b] == painted[from]:
			continue
		var a := h.ring[i] + h.along[i] * step * from
		var c := h.ring[i] + h.along[i] * step * b
		var out := Vector3(h.out[i].x, 0, h.out[i].y)
		var foot := -1.5 if not h.look.has("lift") else 0.0
		_face(_point(a, foot), _point(c, foot), _point(c, h.tall), _point(a, h.tall), out, Vector2(h.start[i] + from * h.bay, foot), Vector2(h.start[i] + b * h.bay, h.tall),
				Vector2(step * from, step * b), wide, Color(columns[from] / 255.0, ground[from] / 255.0, (painted[from] + 2 * h.real[i]) / 255.0, (first + 16 * every) / 255.0))
		from = b
	for b in bays:
		_bay_window(h, i, b, 1 if shop else 0, h.rows - 1, 0.95, WINDOWS)
	if h.real[i]:
		_hang_on_wall(h, i, columns, ground, doors, first, every)
	elif h.name == "panel17" and h.look.get("caps", true):
		for b in n:
			if columns[b] == LOGGIA:
				_put(h, "cap", i, (b + 0.5) * step, h.tall + 0.3, -0.6, h.look.get("roof", Color(0.13, 0.10, 0.09)), Vector3(step * 1.05, 3.2, 3.4))


static func _pattern(columns: PackedByteArray, tile: Array) -> void:
	var n := columns.size()
	for b in n:
		columns[b] = tile[mini(b, n - 1 - b) % tile.size()]


## The same on both halves of the wall, from bay `from` on.
static func _every(columns: PackedByteArray, step: int, from: int, what: int, least: int) -> void:
	var n := columns.size()
	if n < least:
		return
	for b in n:
		if mini(b, n - 1 - b) % step == from:
			columns[b] = what


## The bays with an entrance.
func _doors_on(h: House, i: int, columns: PackedByteArray, end: bool) -> Array[int]:
	var found: Array[int] = []
	var where: String = h.look.get("doors", "yard")
	if where == "none" or h.wide[i] < 11.0 or end or h.name in ["shed", "modern_grid", "modern_glass", "wrapped", "church"]:
		return found
	if h.fronts[i] > 0.0 and where != "all":
		return found
	if where == "yard" and h.near < REAL_WITHIN and h.roads[i] < 9.0:
		return found
	if where == "street" and h.roads[i] > 25.0:
		return found
	var n := columns.size()
	var homes: bool = h.kind.columns in ["stalin", "yard", "brick", "glazed", "panel", "tower"]
	var parts := maxi(1, roundi(n / 7.0)) if homes else 1
	for k in parts:
		found.append(int((k + 0.5) * n / parts))
	return found


func _arches(h: House, i: int, doors: Array[int]) -> Array[int]:
	var found: Array[int] = []
	var count: int = h.look.get("arch", 0)
	var n := h.bays[i]
	if count == 0 or h.wide[i] < 24.0 or h.low < 3.8:
		return found
	for k in absi(count):
		var b := int((k + 0.5) * n / absi(count))
		if not b in doors:
			found.append(b)
	return found


func _let_cats_in(h: House, i: int, columns: PackedByteArray, ground: PackedByteArray) -> void:
	var left := int(h.look.cats)
	for k in columns.size():
		var b := (k * 5 + 2) % columns.size()
		if left > 0 and columns[b] != STAIRS and columns[b] != BLANK and ground[b] == PLAIN and h.rng.randf() < 0.6:
			ground[b] = CAT
			left -= 1
			var at := h.ring[i] + h.along[i] * (b + 0.5) * h.wide[i] / columns.size()
			cat_windows.append(Transform3D(Basis.looking_at(Vector3(-h.out[i].x, 0, -h.out[i].y)), Vector3(at.x, h.base + h.low - h.storey + float(h.kind.pane[2]), at.y)))
	h.look = h.look.merged({"cats": left}, true)


## A bay standing out from the wall through storeys `from`..`to`, with slim windows in its sides.
func _bay_window(h: House, i: int, b: int, from: int, to: int, deep: float, what: int) -> void:
	var step := h.wide[i] / h.bays[i]
	var u := (b + 0.5) * step
	var square := what == SHAFT
	var half := step * (0.46 if square else 0.38)
	var foot := half if square else half + 0.38
	var low := h.low + from * h.storey if from >= 0 else -0.5
	var high := h.low + (to + 1) * h.storey if to < h.rows else h.tall + 0.5
	var out := h.out[i]
	var along := h.along[i]
	var at := h.ring[i] + along * u
	var corners := [at - along * foot, at - along * half + out * deep, at + along * half + out * deep, at + along * foot]
	var cell := h.start[i] + b * h.bay
	for k in 3:
		var p: Vector2 = corners[k]
		var q: Vector2 = corners[k + 1]
		var way := (q - p).normalized()
		var normal := Vector3(way.y, 0, -way.x)
		var colour := Color((what if k == 1 or square else NARROW) / 255.0, 0, 0, 0)
		_face(_point(p, low), _point(q, low), _point(q, high), _point(p, high), normal, Vector2(cell + (k - 1) * h.bay * 40.0, low), Vector2(cell + (k - 1) * h.bay * 40.0 + h.bay, high), Vector2(2, 4), 6.0, colour)
		if not square:
			# It rests on a moulded foot.
			var p2 := p.lerp(at, 0.55)
			var q2 := q.lerp(at, 0.55)
			_face(_point(p2, low - 0.9), _point(q2, low - 0.9), _point(q, low), _point(p, low), (normal + Vector3.DOWN).normalized(), Vector2(cell, low - 0.9), Vector2(cell + 1.0, low), Vector2(0, 1), 1.0, Color(STONE / 255.0, 0, 0, 0.8))
		var p3 := p + (p - at).normalized() * 0.14
		var q3 := q + (q - at).normalized() * 0.14
		_face(_point(p3, high), _point(q3, high), _point(q3, high + 0.16), _point(p3, high + 0.16), normal, Vector2(cell, high), Vector2(cell + 1.0, high + 0.16), Vector2(0, 1), 1.0, Color(STONE / 255.0, 0, 0, 1))
		_face(_point(p3, high + 0.16), _point(q3, high + 0.16), _point(at, high + 0.75), _point(at, high + 0.75), (normal + Vector3.UP).normalized(), Vector2(cell, 0), Vector2(cell + 1.0, 1), Vector2(0, 1), 1.0, Color(SNOW / 255.0, 0, 0, 1))


# --- Ledges and roofs -------------------------------------------------------------------

func _ledges(h: House) -> void:
	var t := h.tall
	var close: bool = h.near < 90.0
	match h.kind.edge:
		"heavy":
			if close:
				_sweep(h, PackedVector3Array([Vector3(0, t - 1.45, STONE), Vector3(0.14, t - 1.33, STONE), Vector3(0.14, t - 1.02, DENTILS), Vector3(0.18, t - 0.62, SOFFIT), Vector3(0.82, t - 0.55, STONE),
						Vector3(0.86, t - 0.20, STONE), Vector3(0.97, t - 0.06, SNOW), Vector3(0.95, t + 0.10, SNOW), Vector3(0.75, t + 0.20, SNOW), Vector3(0.0, t + 0.26, FIRST), Vector3(0.0, t + 0.85, SNOW), Vector3(-0.03, t + 0.97, SNOW), Vector3(-0.4, t + 0.99, SNOW), Vector3(-0.4, t + 0.2, SNOW)]))
			else:
				_sweep(h, PackedVector3Array([Vector3(0, t - 0.9, DENTILS), Vector3(0.12, t - 0.55, SOFFIT), Vector3(0.85, t - 0.5, STONE), Vector3(0.95, t, SNOW), Vector3(0.8, t + 0.24, SNOW), Vector3(0, t + 0.3, SNOW)]))
		"medium":
			if close:
				_sweep(h, PackedVector3Array([Vector3(0, t - 0.80, STONE), Vector3(0.10, t - 0.70, STONE), Vector3(0.10, t - 0.48, SOFFIT), Vector3(0.50, t - 0.42, STONE), Vector3(0.58, t - 0.06, SNOW), Vector3(0.56, t + 0.10, SNOW), Vector3(0.40, t + 0.20, SNOW), Vector3(-0.2, t + 0.28, SNOW)]))
			else:
				_sweep(h, PackedVector3Array([Vector3(0, t - 0.5, SOFFIT), Vector3(0.52, t - 0.42, STONE), Vector3(0.58, t, SNOW), Vector3(0.4, t + 0.2, SNOW), Vector3(-0.2, t + 0.28, SNOW)]))
		"thin":
			_sweep(h, PackedVector3Array([Vector3(0, t - 0.26, SOFFIT), Vector3(0.34, t - 0.22, STONE), Vector3(0.36, t - 0.04, SNOW), Vector3(0.33, t + 0.12, SNOW), Vector3(0.15, t + 0.2, SNOW), Vector3(-0.2, t + 0.22, SNOW)]))
		"brick":
			_sweep(h, PackedVector3Array([Vector3(0, t - 0.75, FIRST), Vector3(0.10, t - 0.72, FIRST), Vector3(0.10, t - 0.50, FIRST), Vector3(0.20, t - 0.47, DENTILS), Vector3(0.22, t - 0.22, FIRST), Vector3(0.34, t - 0.18, FIRST), Vector3(0.34, t, SNOW), Vector3(0.30, t + 0.15, SNOW), Vector3(-0.2, t + 0.22, SNOW)]))
		"rim":
			_sweep(h, PackedVector3Array([Vector3(0.0, t - 0.22, SECOND if h.name == "panel17" else SOFFIT), Vector3(0.09, t - 0.20, STONE), Vector3(0.09, t, SNOW), Vector3(0.07, t + 0.10, SNOW), Vector3(-0.3, t + 0.13, SNOW), Vector3(-0.3, t - 0.1, SNOW)]))
	# String courses: over the ground floor, and where the storeys change.
	if h.kind.edge in ["heavy", "medium"]:
		var levels := [h.low]
		if h.name == "stalin":
			levels.append_array([h.low + h.storey * (1.0 if h.second == 4.0 else 2.0), h.low + h.storey * (h.rows - 1)] if h.rows >= 4 else [])
		for y: float in levels if close else [h.low]:
			if y < t - 1.6:
				_sweep(h, PackedVector3Array([Vector3(0, y - 0.24, STONE), Vector3(0.10, y - 0.20, STONE), Vector3(0.15, y - 0.03, SNOW), Vector3(0.13, y + 0.05, SNOW), Vector3(0, y + 0.09, SNOW)]))
	if h.kind.get("pilasters", false) and close:
		for i in h.ring.size():
			if h.wide[i] < 7.0 or not h.real[i]:
				continue
			var step := h.wide[i] / h.bays[i]
			for b in h.bays[i] + 1:
				var u := clampf(b * step, 0.32, h.wide[i] - 0.32)
				_block(h, i, u - 0.30, u + 0.30, 0.0, 0.16, h.low + 0.10, t - 0.62, FIRST)
				_block(h, i, u - 0.38, u + 0.38, 0.0, 0.24, t - 1.10, t - 0.72, STONE)


func _top(h: House) -> void:
	if h.kind.edge == "eaves":
		_hipped(h)
		return
	_lid(h.ring, h.tall + (0.24 if h.kind.edge != "rim" else -0.08), SNOW)
	if h.look.has("lift"):
		_lid(h.ring, 0.0, CONCRETE, 1.0, false)
	if h.kind.get("gables", false) and h.look.get("gables", true) and h.near < 90.0:
		for i in h.ring.size():
			if h.wide[i] < 7.0 or h.wide[i] > 22.0:
				continue
			var steps := 4
			for k in steps:
				var u := h.wide[i] * 0.5 * k / steps
				_block(h, i, u, h.wide[i] * 0.5 * (k + 1) / steps, -0.45, 0.10, h.tall - 0.1, h.tall + 0.75 * (k + 1), RED_BRICK if h.second != 3.0 else FIRST)
				_block(h, i, h.wide[i] - h.wide[i] * 0.5 * (k + 1) / steps, h.wide[i] - u, -0.45, 0.10, h.tall - 0.1, h.tall + 0.75 * (k + 1), RED_BRICK if h.second != 3.0 else FIRST)


## A low metal roof with eaves, sloping up from all walls.
func _hipped(h: House) -> void:
	var t := h.tall
	var n := h.ring.size()
	_sweep(h, PackedVector3Array([Vector3(0, t - 0.16, SOFFIT), Vector3(0.42, t - 0.10, SECOND), Vector3(0.44, t + 0.02, SNOW), Vector3(0.40, t + 0.14, SNOW)]))
	var area := 0.0
	var round_it := 0.0
	for i in n:
		area += h.ring[i].cross(h.ring[(i + 1) % n]) * 0.5
		round_it += h.wide[i]
	var half := absf(area) / round_it * (1.0 if n > 4 else 2.0)
	var into := PackedVector2Array()
	var rise := 0.0
	if n == 4:
		# A true ridge: the short sides lean in as far as half the house is deep.
		var k := 0 if h.wide[0] + h.wide[2] > h.wide[1] + h.wide[3] else 1
		var deep := (h.wide[(k + 1) % 4] + h.wide[(k + 3) % 4]) * 0.25
		var one := (h.ring[(k + 1) % 4] + h.ring[(k + 2) % 4]) * 0.5
		var two := (h.ring[k] + h.ring[(k + 3) % 4]) * 0.5
		var lean := minf(deep, one.distance_to(two) * 0.45)
		var way := (two - one).normalized()
		into.resize(4)
		into[(k + 1) % 4] = one + way * lean
		into[(k + 2) % 4] = into[(k + 1) % 4]
		into[k] = two - way * lean
		into[(k + 3) % 4] = into[k]
		rise = deep * 0.5
	else:
		var lean := minf(half * 0.8, 3.5)
		for i in n:
			into.append(h.ring[i] - h.miter[i] * lean)
		rise = lean * 0.5
	for i in n:
		var j := (i + 1) % n
		var a := _point(h.ring[i] + h.miter[i] * 0.42, t + 0.08)
		var b := _point(h.ring[j] + h.miter[j] * 0.42, t + 0.08)
		var normal := Vector3(h.out[i].x * 0.45, 0.9, h.out[i].y * 0.45)
		_face(a, b, _point(into[j], t + 0.1 + rise), _point(into[i], t + 0.1 + rise), normal, Vector2(h.start[i], 0), Vector2(h.start[i] + h.wide[i], half * 1.1), Vector2.ZERO, 1.0, Color(ROOF / 255.0, 0, 0, 0.93))
	if n > 4:
		_lid(into, t + 0.1 + rise, SNOW)


# --- Things that hang on the walls ----------------------------------------------------------

## A copy of a piece at `u` metres along wall i, `y` up and `z` out from it.
func _put(h: House, what: String, i: int, u: float, y: float, z: float, tint := Color.WHITE, size := Vector3.ONE, own := -1.0) -> void:
	var out := h.out[i]
	var at := h.ring[i] + h.along[i] * u + out * z
	var cells: Dictionary = _many.get_or_add(what, {})
	var cell := Vector2i(floori(at.x / Town.CELL), floori(at.y / Town.CELL))
	if not cells.has(cell):
		cells[cell] = PackedFloat32Array()
	if not _note(h, what, y, Transform3D(Basis(Vector3(out.y, 0, -out.x), Vector3.UP, Vector3(out.x, 0, out.y)), Vector3(at.x, 0, at.y)), size):
		return
	var c := tint.srgb_to_linear()
	var glow := floorf(h.flood * 10.0 * (0.22 + 0.78 * exp(-maxf(y - 4.0, 0.0) / 15.0)))
	# Its x runs against the wall's direction, so that z leads outwards.
	cells[cell].append_array([out.y * size.x, 0.0, out.x * size.z, at.x, 0.0, size.y, 0.0, h.base + y, -out.x * size.x, 0.0, out.y * size.z, at.y,
			c.r, c.g, c.b, glow + (own if own >= 0.0 else h.rng.randf() * 0.98)])


## Doorsteps, porches and scaffolds stand on the pavement; balconies hang over it. False if
## the house next door has something there already.
func _note(_h: House, what: String, y: float, place: Transform3D, size: Vector3) -> bool:
	if y > 9.0 or not (what in ["door_yard", "door_grand", "scaffold", "awning"] or what.begins_with("balcony")):
		return true
	if not _meshes.has(what):
		_meshes[what] = HousePieces.make(what)
	var box: AABB = _meshes[what].get_aabb()
	if box.end.z * size.z > 0.3:
		var ring := Taken.patch(place, Rect2(box.position.x * size.x, 0.0, box.size.x * size.x, box.end.z * size.z))
		var low := maxf(y + box.position.y * size.y, 0.0)
		var high := y + box.end.y * size.y
		if town.taken.in_the_way("porch", ring, low, high, whole) or low < Taken.CLEAR and Taken.on_road(town.plan, ring) > -0.1:
			return false
		town.taken.note("porch", what, ring, low, high, whole)
	return true


func _hang_on_wall(h: House, i: int, columns: PackedByteArray, ground: PackedByteArray, doors: Array[int], first: int, every: int) -> void:
	var n := columns.size()
	var wide := h.wide[i]
	var step := wide / n
	var fit := step / h.bay
	var pane: Array = h.kind.pane
	var sill: float = pane[2] - pane[1]
	var rng := h.rng
	var ac: float = h.kind.get("ac", 0.0)
	var guards: float = h.kind.get("guards", 0.0)
	var close := h.roads[i] < 28.0
	var glazed := [0.35, 0.55, 0.2][int(h.look.get("seed", 0)) % 3] as float
	var stone_ones := h.name == "stalin" and int(h.look.get("seed", 0)) % 5 < 2
	for b in n:
		var u := (b + 0.5) * step
		var code := columns[b]
		var front := FRONTS[rng.randi() % FRONTS.size()]
		front = h.look.get("balconies", front)
		for row in range(-1, h.rows):
			var y := h.low + row * h.storey
			if code == BALCONY and row >= first and (row - first) % every == 0:
				var pick := rng.randf()
				var what := "balcony_iron"
				if h.kind.columns == "brick":
					what = "balcony_glazed" if pick < glazed * 0.7 else ("balcony_wood" if pick < glazed else ("balcony_sheet" if pick < 0.93 else "balcony_iron"))
				elif stone_ones and row - first < 2:
					what = "balcony_stone"
				elif pick < glazed * 0.4:
					what = "balcony_glazed"
				elif pick < glazed * 0.7:
					what = "balcony_wood"
				elif pick < glazed * 0.7 + 0.25:
					what = "balcony_board"
				_put(h, what, i, u, y, 0.0, FRONTS[rng.randi() % FRONTS.size()] if rng.randf() < 0.5 else (h.tint if what != "balcony_sheet" else front), Vector3(fit, 1, 1))
				if rng.randf() < 0.12:
					_put(h, "icicles", i, u + rng.randf_range(-0.4, 0.4), y - 0.12, 0.93)
			elif code == LOGGIA and row >= 0:
				_put(h, "loggia", i, u, y, 0.0, front if rng.randf() < 0.85 else FRONTS[rng.randi() % FRONTS.size()], Vector3(fit, h.storey / 2.8, 1))
			elif row < 0 and ground[b] != PLAIN and ground[b] != CAT:
				continue
			elif (code == WINDOWS or code == NARROW) and row < 3:
				var narrow := 0.66 if code == NARROW else 1.0
				if close and h.kind.finish != GRID and h.kind.finish != SHEET:
					_put(h, "sill", i, u, y + sill, 0.0, Color.WHITE, Vector3((pane[0] * narrow + 0.09) / 0.86 * fit, 1, 1))
				if row < 0 and rng.randf() < guards:
					_put(h, "guard", i, u, y + sill + 0.02, 0.0, Color.WHITE, Vector3((pane[0] * narrow + 0.04) / 0.8 * fit, (pane[1] * 2.0 + 0.02) / 1.75, 1))
			if row >= 0 and code != STAIRS and code != LOGGIA:
				if rng.randf() < ac:
					_put(h, "ac", i, b * step + (0.6 if b == 0 else 0.0), y + sill + 0.1, 0.0)
				elif rng.randf() < ac * 0.35:
					_put(h, "dish", i, u + pane[0] + 0.55, y + sill + 0.2, 0.0)
	if h.name == "panel17" and h.look.get("caps", true):
		for b in n:
			if columns[b] == LOGGIA:
				_put(h, "cap", i, (b + 0.5) * step, h.tall + 0.3, -0.6, h.look.get("roof", Color(0.13, 0.10, 0.09)), Vector3(step * 1.05, 3.2, 3.4))
	_pipes(h, i, doors)
	_entrances(h, i, doors, step)
	if h.fronts[i] > 0.0:
		_shops(h, i, ground, step)
	if close:
		_ice(h, i)
	if h.name in ["brick5", "yard_house"] and h.fronts[i] <= 0.0 and wide > 9.0:
		# The gas pipe, and the cables somebody once hung beside it.
		_put(h, "bar", i, wide * 0.5, h.low + 0.18, 0.0, Color(0.62, 0.48, 0.12), Vector3(wide - 0.6, 1, 1))
		var u := 0.4
		while u < wide - 5.0:
			var long := rng.randf_range(3.5, 7.0)
			_put(h, "cable", i, u + long * 0.5, h.low - 0.08 + rng.randf() * 0.1, 0.10, Color.WHITE, Vector3(long, long * 0.28, 1))
			u += long


func _pipes(h: House, i: int, doors: Array[int]) -> void:
	if h.wide[i] < 6.0 or h.kind.edge in ["rim", "none"]:
		return
	var step := h.wide[i] / h.bays[i]
	var grey := Color(0.40, 0.40, 0.39) if h.rng.randf() < 0.7 else h.tint.darkened(0.15)
	var top := h.tall - (1.75 if h.kind.edge == "heavy" else 0.95)
	var places := [0.38]
	var b := 5
	while b < h.bays[i] - 3:
		if not b in doors and not b - 1 in doors:
			places.append(b * step)
		b += 6
	for u: float in places:
		_put(h, "pipe", i, u, 0.6, 0.0, grey, Vector3(1, top - 0.6, 1))
		_put(h, "pipe_foot", i, u, 0.0, 0.0, grey)
		_put(h, "pipe_head", i, u, top, 0.0, grey)


func _entrances(h: House, i: int, doors: Array[int], step: float) -> void:
	for b in doors:
		var u := (b + 0.5) * step
		var grand: bool = h.kind.columns in ["even", "stalin"] and h.roads[i] < 16.0
		_put(h, "door_grand" if grand else "door_yard", i, u, 0.0, 0.0, DOORS[h.rng.randi() % DOORS.size()])
		var at := h.ring[i] + h.along[i] * u + h.out[i] * (0.9 if grand else 0.5)
		if not grand:
			_glows.append(Transform3D(Basis.IDENTITY, Vector3(at.x, h.base + 2.8, at.y)))
		town.omni(Vector3(at.x, h.base + 2.6, at.y) + Vector3(h.out[i].x, 0, h.out[i].y) * 0.5, Color(1.0, 0.76, 0.48), 5.0, 8.5, 60.0)


func _ice(h: House, i: int) -> void:
	var reach: float = {"heavy": 0.93, "medium": 0.55, "thin": 0.34, "brick": 0.32, "eaves": 0.42}.get(h.kind.edge, 0.0)
	if reach == 0.0:
		return
	var u := h.rng.randf_range(1.0, 5.0)
	while u < h.wide[i] - 1.0:
		_put(h, "icicles", i, u, h.tall - 0.04, reach, Color.WHITE, Vector3(h.rng.randf_range(0.7, 1.2), h.rng.randf_range(0.7, 1.7), 1))
		u += h.rng.randf_range(1.8, 9.0)


## Boards with names, awnings, and the light the windows throw on the pavement.
func _shops(h: House, i: int, ground: PackedByteArray, step: float) -> void:
	var n := ground.size()
	var out := h.out[i]
	var facing := Basis.looking_at(Vector3(-out.x, 0, -out.y))
	for b in range(0, n, 3):
		var last := mini(b + 3, n)
		if PASSAGE in ground.slice(b, last):
			continue
		var u := (b + last) * 0.5 * step
		var room := (last - b) * step
		var spot := h.ring[i] + h.along[i] * u
		var text: String = RealCity.SIGNS[h.rng.randi() % RealCity.SIGNS.size()]
		var tall := minf(0.52, (room - 0.8) / (text.length() * 0.82))
		var pick := h.rng.randf()
		var tone := Color(0.95, 0.85, 0.66)
		if pick < 0.45:
			# On a board: most are nearly black, some light boxes in the colour of a chain.
			var paint := Color(0.10, 0.10, 0.11) if pick < 0.3 else ([Color(0.10, 0.36, 0.18), Color(0.50, 0.07, 0.06), Color(0.10, 0.18, 0.42)][h.rng.randi() % 3] as Color)
			_put(h, "board", i, u, 3.74, 0.0, paint, Vector3(room * h.rng.randf_range(0.75, 0.94), 1, 1))
		else:
			tone = [Color(0.95, 0.85, 0.66), Color(0.8, 0.85, 0.9), Color(1.0, 0.10, 0.05), Color(0.08, 0.75, 0.20), Color(1.0, 0.62, 0.12)][h.rng.randi() % 5]
		if tall > 0.2 and h.rng.randf() < 0.85:
			var at := spot + out * 0.23
			town.sign_text(text, Transform3D(facing, Vector3(at.x, h.base + 3.74, at.y)), tone, tall)
		if h.rng.randf() < 0.2 and not h.look.get("arched", false):
			_put(h, "awning", i, (b + 0.5) * step, 0.0, 0.0, Color.from_hsv([0.0, 0.35, 0.6, 0.08][h.rng.randi() % 4], 0.7, 0.35), Vector3(step / 3.0, 1, 1))
		if (b / 3) % 2 == 0:
			var foot := spot + out * 2.2
			town.omni(Vector3(foot.x, h.base + 2.4, foot.y), Color(1.0, 0.78, 0.52) if h.rng.randf() < 0.65 else Color(0.82, 0.92, 1.0), 13.0, 15.0, 85.0)


## What belongs to the house as a whole: chimneys, lift huts, caps, stars, nets, letters.
func _hang(h: House) -> void:
	var near := h.near
	for i in h.ring.size():
		var wide := h.wide[i]
		if h.name == "wrapped" and wide > 4.0:
			_wrap(h, i)
		if h.name == "festive" and wide > 9.0 and h.roads[i] < 40.0:
			_dress(h, i)
		if h.name == "shed" and wide > 7.0 and h.real[i]:
			for k in int(wide / 9.0) + 1:
				if h.rng.randf() < 0.6:
					_put(h, "gate", i, (k + 0.5) * wide / (int(wide / 9.0) + 1), 0.0, 0.0, [Color(0.22, 0.28, 0.24), Color(0.30, 0.18, 0.13), Color(0.33, 0.34, 0.35)][h.rng.randi() % 3])
		if near > 90.0 or wide < 14.0 or h.kind.edge in ["eaves", "none"] or h.name == "frame":
			continue
		var y := h.tall + 0.3
		if h.kind.finish == PLASTER or h.name in ["brick5", "factory"]:
			var u := h.rng.randf_range(3.0, 7.0)
			while u < wide - 2.0:
				if Geometry2D.is_point_in_polygon(h.ring[i] + h.along[i] * u - h.out[i] * 3.2, h.ring):
					_put(h, "chimney", i, u, y, -2.4, h.tint.lerp(Color(0.45, 0.28, 0.2), 0.5), Vector3(1, h.rng.randf_range(0.8, 1.3), 1))
				u += h.rng.randf_range(6.0, 12.0)
		else:
			for k in int(wide / 9.0):
				_put(h, "vent", i, (k + 0.5) * 9.0, y, -2.5)
		if h.rows > 2 and h.name not in ["modern_grid", "modern_glass"] and h.rng.randf() < 0.7:
			_put(h, "antenna", i, h.rng.randf_range(4.0, wide - 4.0), y, -1.4)
		if h.rows >= 7:
			for k in maxi(1, int(wide / 26.0)):
				var u := (k + 0.5) * wide / maxi(1, int(wide / 26.0))
				if Geometry2D.is_point_in_polygon(h.ring[i] + h.along[i] * u - h.out[i] * 7.0, h.ring):
					_put(h, "hut", i, u, y, -5.2, h.tint.darkened(0.1))
	if h.look.get("sign", "") != "":
		_letters(h, h.look.sign)


## Scaffolding in front of a wall with a torn net over it.
func _wrap(h: House, i: int) -> void:
	var wide := h.wide[i]
	var fields := maxi(1, roundi(wide / 2.5))
	if h.real[i]:
		for k in fields:
			for level in ceili((h.tall + 1.0) / 2.0):
				_put(h, "scaffold", i, (k + 0.5) * wide / fields, level * 2.0, 0.0, Color.WHITE, Vector3(wide / fields / 2.5, 1, 1))
	_put(h, "net", i, wide * 0.5, 0.35, 1.42, h.look.get("net", Color(0.50, 0.47, 0.41)), Vector3(wide + 2.6, h.tall + 0.7, 1))


## Golden stars between the strings of lamps.
func _dress(h: House, i: int) -> void:
	var step := h.wide[i] / h.bays[i]
	for b in range(1, h.bays[i], 2):
		var size := 1.45 if (b / 2) % 2 else 1.05
		var y := h.low + h.storey * minf(h.rows * 0.5, 1.4) + (0.7 if (b / 2) % 2 else -0.6)
		_put(h, "star", i, b * step, y, 0.28, Color.WHITE, Vector3.ONE * size)
		var at := h.ring[i] + h.along[i] * b * step + h.out[i] * 0.8
		_stars.append(Transform3D(Basis.IDENTITY, Vector3(at.x, h.base + y, at.y)))
	for k in maxi(1, int(h.wide[i] / 20.0)):
		var at := h.ring[i] + h.along[i] * h.wide[i] * (k + 0.5) / maxi(1, int(h.wide[i] / 20.0)) + h.out[i] * 4.0
		town.omni(Vector3(at.x, h.base + 5.0, at.y), Color(1.0, 0.42, 0.14), 42.0, 24.0, 90.0)


## Letters on the roof, over the two longest walls that face a road.
func _letters(h: House, text: String) -> void:
	for i in h.ring.size():
		if h.wide[i] < maxf(9.0, h.longest * 0.5) or h.roads[i] > 200.0:
			continue
		var at := h.ring[i] + h.along[i] * h.wide[i] * 0.5 - h.out[i] * 0.4
		var size := clampf(h.wide[i] * 0.8 / text.length(), 1.2, 3.4)
		town.sign_text(text, Transform3D(Basis.looking_at(Vector3(-h.out[i].x, 0, -h.out[i].y)), Vector3(at.x, h.base + h.tall + 0.5 + size * 0.5, at.y)), h.look.get("sign_colour", Color(0.35, 0.6, 1.0)), size)


# --- The unfinished house --------------------------------------------------------------------

## Bare floors on columns, some bays bricked up, reinforcing bars sticking out on top.
func _raise_frame(h: House) -> void:
	var storey := 3.6
	var floors := h.rows + 1
	h.tall = storey * floors
	h.tint2 = h.look.get("paint2", Color(0.44, 0.36, 0.30))
	var edge := PackedVector2Array()
	for i in h.ring.size():
		edge.append(h.ring[i] - h.miter[i] * 0.05)
	for level in range(1, floors + 1):
		var y := level * storey
		_sweep(h, PackedVector3Array([Vector3(-0.3, y - 0.55, CONCRETE), Vector3(-0.05, y - 0.55, CONCRETE), Vector3(-0.05, y, SNOW), Vector3(-0.10, y + 0.10, SNOW), Vector3(-1.1, y + 0.14, CONCRETE)]), 0.9)
		_lid(edge, y, SNOW if level == floors else CONCRETE, 0.7)
		_lid(edge, y - 0.28, CONCRETE, 0.45, false)
	for i in h.ring.size():
		var n := maxi(1, roundi(h.wide[i] / 6.0))
		var step := h.wide[i] / n
		for b in n:
			_block(h, i, b * step, b * step + 0.45, -0.52, -0.06, -1.0, h.tall, CONCRETE, SNOW, 0.95)
			if n > 2 and h.wide[i] > 14.0:
				_block(h, i, b * step, b * step + 0.4, -6.4, -6.0, -1.0, h.tall - 0.3, CONCRETE, CONCRETE, 0.35)
			for k in 3:
				_put(h, "pipe", i, b * step + 0.08 + 0.13 * k, h.tall, -0.42 - 0.1 * (k % 2), Color(0.20, 0.11, 0.07), Vector3(0.16, h.rng.randf_range(0.5, 1.1), 0.16))
			for level in floors:
				var pick := h.rng.randf()
				var y := level * storey
				if pick < 0.30:
					_block(h, i, b * step + 0.45, (b + 1) * step, -0.40, -0.18, y, y + storey - 0.55, RED_BRICK, SNOW, 0.9)
				elif pick < 0.62:
					_block(h, i, b * step + 0.45, (b + 1) * step, -0.40, -0.18, y, y + h.rng.randf_range(0.5, 1.7), RED_BRICK, SNOW, 0.9)
				elif pick < 0.75:
					_block(h, i, b * step + 0.45, b * step + step * 0.45, -0.40, -0.18, y, y + storey - 0.55, RED_BRICK, SNOW, 0.9)


# --- Guessing ---------------------------------------------------------------------------------

## A likely look for a row of buildings.json that nobody has described by hand. The caller
## still adds near and fronts. Petrol stations ("canopy") get no kind: they are not houses.
static func kind_for(row: Dictionary, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed)
	var ring := GameMap.line(row.at)
	var area := absf(RealCity._area(ring))
	var longest := 0.0
	for i in ring.size():
		longest = maxf(longest, ring[i].distance_to(ring[(i + 1) % ring.size()]))
	var floors := int(row.floors)
	var given := Color(row.paint[0], row.paint[1], row.paint[2])
	var red := given.r > given.g * 1.7
	var look := {"floors": floors, "seed": seed, "lit": rng.randf_range(0.10, 0.24)}
	for what: String in ["tall", "flood"]:
		if row.has(what):
			look[what] = row[what]
	match row.style:
		"canopy":
			return {}
		"church":
			look.merge({"kind": "church", "paint": Color(0.66, 0.60, 0.48), "lit": 0.5}, true)
			if not look.has("tall"):
				look.tall = clampf(sqrt(area) * 0.55, 5.0, 11.0)
		"glass":
			look.merge({"kind": "modern_glass", "paint": given, "lit": 0.14, "finish": GLASS})
			if floors < 16 and rng.randf() < 0.45:
				_modern(look, rng)
		"shed":
			if area < 260.0 and longest < 26.0 and rng.randf() < 0.5:
				look.merge({"kind": "low", "paint": _one(WHITES + CREAMS, rng), "lit": 0.08, "doors": "none"}, true)
			else:
				look.merge({"kind": "shed", "paint": _one([Color(0.40, 0.42, 0.44), Color(0.36, 0.30, 0.24), Color(0.30, 0.36, 0.40), Color(0.50, 0.47, 0.40)], rng), "lit": 0.06}, true)
				if rng.randf() < 0.4:
					look.merge({"finish": PLASTER, "paint": _one(CREAMS, rng)}, true)
		"brick":
			if red and floors <= 4:
				look.merge({"kind": "factory", "paint": _one(RED_BRICKS, rng), "stripes": rng.randf() < 0.3})
			elif floors <= 2:
				look.merge({"kind": "low", "paint": _one(OCHRES, rng), "finish": BRICK})
			elif floors <= 7:
				look.merge({"kind": "brick5", "paint": _one(RED_BRICKS if red else OCHRES, rng)})
				if floors <= 4 and area > 900.0 and rng.randf() < 0.5:
					look.merge({"kind": "institute", "finish": BRICK, "paint": Color(0.46, 0.38, 0.31)}, true)
			else:
				look.merge({"kind": "brick9", "paint": _one(RED_BRICKS if red or rng.randf() < 0.35 else OCHRES, rng)})
		"panel":
			var paint := _one(WHITES, rng) if rng.randf() < 0.75 else given
			if floors > 25:
				_modern(look, rng)
				look.lit = 0.22
			elif floors >= 17:
				look.merge({"kind": "panel17", "paint": _one(WHITES, rng), "paint2": ORANGE.lerp(TERRACOTTA, rng.randf() * 0.6), "caps": rng.randf() < 0.7})
			elif floors >= 7:
				look.merge({"kind": "panel", "paint": paint, "ends": ["brick", "brick", "paint2", "plain"][rng.randi() % 4], "paint2": ORANGE if rng.randf() < 0.6 else TERRACOTTA})
			else:
				look.merge({"kind": "panel", "paint": paint, "ends": "plain", "shafts": rng.randf() < 0.2})
		_:
			_plastered(look, floors, area, longest, given, rng)
	return look


static func _plastered(look: Dictionary, floors: int, area: float, longest: float, given: Color, rng: RandomNumberGenerator) -> void:
	var paint := _one(CREAMS, rng)
	if floors > 14 and not look.has("tall"):
		_modern(look, rng)
	elif floors >= 5:
		var pick := rng.randf()
		look.merge({"kind": "stalin", "paint": paint if pick < 0.8 else _one(PINKS, rng), "bays": rng.randf() < 0.3, "sparse": rng.randf() < 0.3, "arched": rng.randf() < 0.3,
				"arch": -1 if longest > 60.0 and rng.randf() < 0.6 else 0, "garland": rng.randf() < 0.06})
		if rng.randf() < 0.22:
			look.merge({"base": "paint2", "paint2": TERRACOTTA})
	elif floors >= 3:
		var pick := rng.randf()
		if area < 260.0:
			look.merge({"kind": "low", "paint": paint if pick < 0.6 else _one(PINKS, rng)})
		elif pick < 0.45:
			look.merge({"kind": "institute", "paint": paint})
		elif pick < 0.55:
			look.merge({"kind": "school", "paint": Color(0.64, 0.61, 0.55)})
		else:
			look.merge({"kind": "stalin", "paint": paint if pick < 0.85 else _one(PINKS, rng), "sparse": true, "base": "plain" if pick < 0.75 else "stone"})
	else:
		look.merge({"kind": "low", "paint": [given, paint, _one(PINKS, rng), Color(0.62, 0.61, 0.58)][rng.randi() % 4], "lit": 0.12, "doors": "yard" if area > 120.0 else "none"}, true)


static func _modern(look: Dictionary, rng: RandomNumberGenerator) -> void:
	look.merge({"kind": "modern_grid", "paint": [Color(0.70, 0.70, 0.68), Color(0.33, 0.25, 0.18), Color(0.20, 0.14, 0.11), Color(0.62, 0.55, 0.44)][rng.randi() % 4]}, true)
	look.erase("finish")


## One of a list of paints, a little lighter or darker than the next house that has it.
static func _one(paints: Array, rng: RandomNumberGenerator) -> Color:
	var paint: Color = paints[rng.randi() % paints.size()]
	var by := rng.randf_range(0.92, 1.06)
	return Color(paint.r * by, paint.g * by * rng.randf_range(0.98, 1.02), paint.b * by * rng.randf_range(0.95, 1.05))


# --- Test street -------------------------------------------------------------------------------

## A box of a house beside the test street: `side` 1 right or -1 left, its front `away` metres from the middle.
func _beside(side: float, away: float, from: float, long: float, deep: float, look: Dictionary, shops := false) -> float:
	var a := side * away
	var b := side * (away + deep)
	var ring := PackedVector2Array([Vector2(a, from), Vector2(b, from), Vector2(b, from - long), Vector2(a, from - long)])
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	look.near = away - 4.0
	look.fronts = PackedFloat32Array()
	look.roads = PackedFloat32Array()
	for i in 4:
		var middle := (ring[i] + ring[(i + 1) % 4]) * 0.5
		look.fronts.append(away if shops and absf(middle.x) < away + 0.1 else 0.0)
		look.roads.append(absf(middle.x) - 4.0 if absf(middle.x) < away + deep * 0.9 else 60.0)
	return raise(ring, 0.0, look)


func demo() -> Array:
	# Right side, driving away along -z; then the left side.
	_beside(1, 12, 52, 58, 15, {"kind": "stalin", "floors": 8, "paint": CREAMS[2], "seed": 3, "base": "paint2", "paint2": TERRACOTTA, "arch": 1, "flood": 0.7, "lit": 0.2, "garland": true}, true)
	_beside(1, 14, -14, 48, 13, {"kind": "brick5", "floors": 5, "paint": OCHRES[1], "seed": 5, "doors": "all"})
	_beside(1, 16, -70, 24, 20, {"kind": "panel17", "floors": 19, "paint": WHITES[0], "seed": 4})
	_beside(1, 11, -102, 40, 14, {"kind": "festive", "floors": 4, "paint": CREAMS[1], "seed": 9, "doors": "street"})
	_beside(1, 11, -150, 44, 15, {"kind": "wrapped", "floors": 4, "paint": CREAMS[3], "seed": 2})
	_beside(1, 13, -202, 46, 16, {"kind": "institute", "floors": 4, "paint": Color(0.64, 0.58, 0.46), "seed": 6, "doors": "street"})
	_beside(1, 14, -256, 40, 15, {"kind": "modern_grid", "floors": 12, "paint": Color(0.30, 0.21, 0.15), "seed": 6, "lit": 0.25})
	_beside(1, 14, -304, 40, 18, {"kind": "brick9", "floors": 10, "paint": RED_BRICKS[1], "seed": 8})
	_beside(-1, 15, 52, 80, 13, {"kind": "panel", "floors": 12, "paint": WHITES[0], "seed": 7, "ends": "brick"})
	_beside(-1, 11, -36, 60, 15, {"kind": "stalin", "floors": 9, "paint": CREAMS[3], "seed": 11, "bays": true, "arched": true, "lit": 0.2}, true)
	_beside(-1, 10, -104, 50, 14, {"kind": "factory", "floors": 2, "paint": RED_BRICKS[0], "seed": 4})
	_beside(-1, 11, -162, 60, 18, {"kind": "frame", "floors": 3, "seed": 5})
	_beside(-1, 14, -230, 20, 11, {"kind": "low", "floors": 2, "paint": PINKS[1], "seed": 5, "doors": "street"})
	_beside(-1, 14, -256, 22, 12, {"kind": "shed", "floors": 1, "paint": Color(0.40, 0.42, 0.44), "seed": 3})
	_beside(-1, 14, -284, 40, 14, {"kind": "school", "floors": 3, "paint": Color(0.64, 0.61, 0.55), "seed": 3, "doors": "street"})
	_beside(-1, 16, -330, 36, 16, {"kind": "modern_glass", "floors": 14, "paint": Color(0.36, 0.44, 0.52), "seed": 3, "sign": "ВЕКТОР", "lit": 0.14})
	_yard(Vector2(60, 40))
	var cat := cat_windows[0]
	return [
		["stalin", Vector3(-1.5, 1.15, 48), Vector3(12, 8, 18)],
		["stalin_near", Vector3(2, 1.15, 34), Vector3(12, 4.5, 24)],
		["panel", Vector3(1.5, 1.15, 44), Vector3(-15, 9, 8)],
		["brick5", Vector3(-1.5, 1.15, -10), Vector3(14, 5, -36)],
		["brick5_near", Vector3(2, 1.15, -28), Vector3(14, 3.2, -36)],
		["stalin_bays", Vector3(1.5, 1.15, -32), Vector3(-11, 8, -62)],
		["panel17", Vector3(-2, 1.15, -40), Vector3(17, 20, -82)],
		["festive", Vector3(-1.5, 1.15, -92), Vector3(11, 6, -118)],
		["wrapped", Vector3(-1.5, 1.15, -146), Vector3(11, 6, -168)],
		["institute", Vector3(-1.5, 1.15, -200), Vector3(13, 6, -222)],
		["grid", Vector3(-1.5, 1.15, -244), Vector3(14, 12, -276)],
		["brick9", Vector3(-1.5, 1.15, -294), Vector3(14, 10, -324)],
		["factory", Vector3(1.5, 1.15, -98), Vector3(-10, 4, -122)],
		["frame", Vector3(1.5, 1.15, -156), Vector3(-11, 5, -182)],
		["low_shed", Vector3(1.5, 1.15, -224), Vector3(-14, 3, -248)],
		["school", Vector3(1.5, 1.15, -280), Vector3(-14, 5, -300)],
		["glass", Vector3(1.5, 1.15, -310), Vector3(-16, 22, -350)],
		["yard", Vector3(98, 1.15, 34), Vector3(84, 4.5, 6)],
		["yard_door", Vector3(92, 1.15, 16), Vector3(82, 2.4, 6)],
		["yard_cat", Vector3(cat.origin.x, 1.15, cat.origin.z) + cat.basis.z * 4.2 + cat.basis.x * 0.8, cat.origin],
		["panel_end", Vector3(1.5, 1.15, 78), Vector3(-19, 9, 50)],
		["roofs", Vector3(0, 34, 60), Vector3(0, 12, -60)],
	]


## The courtyard: a house bent round three sides of it, open to the south.
func _yard(at: Vector2) -> void:
	var ring := PackedVector2Array()
	for p: Vector2 in [Vector2(0, 0), Vector2(0, -58), Vector2(72, -58), Vector2(72, 0), Vector2(56, 0), Vector2(56, -43), Vector2(17, -43), Vector2(17, 0)]:
		ring.append(at + p)
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var roads := PackedFloat32Array()
	for i in ring.size():
		var middle := (ring[i] + ring[(i + 1) % ring.size()]) * 0.5 - at
		roads.append(4.0 if absf(middle.x - 36.5) < 24.0 and middle.y > -50.0 else 80.0)
	raise(ring, 0.0, {"kind": "yard_house", "floors": 9, "paint": Color(0.68, 0.57, 0.48), "seed": 21, "near": 4.0, "roads": roads, "doors": "all", "cats": 3, "lit": 0.2})
	town.omni(Vector3(at.x + 36, 6.5, at.y - 22), Town.SODIUM, 60.0, 34.0, 200.0)
