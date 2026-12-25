class_name KitFlyovers
extends RefCounted
## The interchange over which and under which one drives: curved decks on round
## piers, tunnel mouths, the amber tunnel itself, and bridges seen from below.

const PALE := Color(0.52, 0.51, 0.49)
const CONCRETE := Color(0.44, 0.43, 0.41)
const UNDER := Color(0.27, 0.26, 0.25)
const ZINC := Color(0.42, 0.43, 0.44)
const CREAM := Color(0.78, 0.71, 0.58)
const AMBER := Color(1.0, 0.58, 0.20)
const BULB := Color(1.0, 0.46, 0.12) # deeper, as the bloom bleaches it
const STEP := 4.0 # metres between the frames of a deck
const SPAN := 28.0
const HIGH := 3.5 # a deck higher than this stands on piers, a lower one on earth between walls
const SCREEN := 1.5

var town: Town
var _concrete: ShaderMaterial
var _smooth: ShaderMaterial
var _steel: ShaderMaterial
var _tiles: ShaderMaterial
var _glass: ShaderMaterial
var _posts: Array[Transform3D] = [] # of the screens
var _stubs: Array[Transform3D] = [] # of the rails
var _masts: Array[Transform3D] = []
var _bulbs: Array[Transform3D] = []
var _tubes: Array[Transform3D] = [] # lamps in the tunnel
var _columns: Array[Transform3D] = []


func _init(on: Town) -> void:
	town = on
	# Lamps and the glow of the snow below reach the bellies a little.
	_concrete = _solid({"streaks": 0.38, "cover": 0.55, "flood_tint": Vector3(1.0, 0.72, 0.48), "flood_tall": 9.0})
	_smooth = _solid({"streaks": 0.12, "cover": 0.55})
	_steel = _solid({"streaks": 0.2, "gloss": 0.40, "metal": 0.25, "cover": 0.4, "flood_tint": Vector3(0.80, 0.90, 1.0), "flood_tall": 8.0})
	_tiles = _solid({"streaks": 0.07, "gloss": 0.30, "flood_tint": Vector3(1.0, 0.52, 0.17), "flood_tall": 3.2, "cover": 0.0})
	_glass = town.shader("kit_mark_screen", {"noise": town.noise, "tall": SCREEN})


func _solid(values: Dictionary) -> ShaderMaterial:
	return town.shader("kit_mark_solid", {"noise": town.noise}.merged(values))


func _show(heap: KitMarkHeap, material: Material, at: Vector3, seen_from: float, shadows := true) -> void:
	if heap.is_empty():
		return
	MeshKit.add(town.home(at), heap.mesh(), material, Transform3D(Basis.IDENTITY, at), 1, shadows).visibility_range_end = seen_from


## Frames along a path, `step` metres apart or a little less, on a curve through its
## points. They stand upright and look forward (-Z), seen from `from`.
static func frames(path: PackedVector3Array, step: float, from := Vector3.ZERO) -> Array[Transform3D]:
	var points := PackedVector3Array()
	for i in path.size() - 1:
		var many := ceili(path[i].distance_to(path[i + 1]) / step)
		for k in many:
			points.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], float(k) / many))
	points.append(path[-1])
	var out: Array[Transform3D] = []
	for i in points.size():
		var ahead := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		out.append(Transform3D(Basis.looking_at(Vector3(ahead.x, 0, ahead.z)), points[i] - from))
	return out


# --- Decks --------------------------------------------------------------------------

## A curved road in the air; `path` is the middle of its surface. options:
## ground: Callable(Vector2) -> float, height of the ground (0)
## keep_clear: Callable(Vector2) -> bool, true where no pier may stand
## screens (true): glass on both edges, or "left" / "right"
## lamps (true), lanes (as many as fit), piers (true)
func deck(path: PackedVector3Array, wide: float, options := {}) -> void:
	var from := path[path.size() / 2]
	var way := frames(path, STEP, from)
	var ground: Callable = options.get("ground", func(_p: Vector2) -> float: return 0.0)
	var above := PackedFloat32Array()
	var run := PackedFloat32Array([0.0])
	for i in way.size():
		var p := way[i].origin + from
		above.append(p.y - float(ground.call(Vector2(p.x, p.z))))
		if i:
			run.append(run[-1] + way[i].origin.distance_to(way[i - 1].origin))
	var stands: Array[int] = []
	if options.get("piers", true):
		stands = _stands(way, from, above, run, options.get("keep_clear", func(_p: Vector2) -> bool: return false))
	var half := wide * 0.5
	var reach := run[-1] * 0.5 # distances count from the middle
	var body := KitMarkHeap.new()
	body.flood(-7.0, 0.16)
	_girder(body, way, half, run, stands)
	for i in stands:
		_pier(body, way[i], half, above[i])
	_note(way, from, half, above, stands)
	body.flood(-7.0, 0.16)
	_banks(body, way, half, above)
	# Where the slabs meet, a dark joint runs over the edge and down.
	body.use(Color(0.12, 0.12, 0.12))
	for i in stands:
		for s: float in [-1.0, 1.0]:
			body.box(way[i] * Vector3(s * (half + 0.42), -0.12, 0), Vector3(0.06, 0.85, 0.07), way[i].basis)
	_show(body, _concrete, from, reach + 600.0)

	var road := KitMarkHeap.new()
	road.sweep(way, PackedVector2Array([Vector2(-half + 0.02, 0.0), Vector2(half - 0.02, 0.0)]))
	var lanes: int = options.get("lanes", maxi(1, int((wide - 1.0) / 3.5)))
	_show(road, town.shader("kit_mark_road", {"noise": town.noise, "asphalt": Town.ASPHALT, "half_wide": half, "lanes": float(lanes), "lane": minf(3.75, (wide - 1.0) / maxi(lanes, 1))}), from, reach + 400.0)

	var steel := KitMarkHeap.new()
	steel.flood(8.6, -0.30)
	var glass := KitMarkHeap.new()
	var screens: Variant = options.get("screens", true)
	for s: float in [-1.0, 1.0]:
		var screened: bool = screens is bool and screens or screens is String and screens == ("left" if s < 0.0 else "right")
		_edge(steel, glass, way, run, s, half, screened, from)
	_show(steel, _steel, from, reach + 250.0, false)
	_show(glass, _glass, from, reach + 400.0, false)
	if options.get("lamps", true):
		_lamps(way, run, half, from)


## Tells the list of taken ground about the piers, the ends that lie on the ground, and the deck overhead.
func _note(way: Array[Transform3D], from: Vector3, half: float, above: PackedFloat32Array, stands: Array[int]) -> void:
	var whole := town.taken.whole()
	for i in stands:
		town.taken.note("deck", "pier", Taken.disc(Vector2(way[i].origin.x + from.x, way[i].origin.z + from.z), 1.55), 0.0, above[i], whole)
	for i in range(0, way.size() - 1, 2):
		var k := mini(i + 2, way.size() - 1)
		var ring := PackedVector2Array()
		for corner: Array in [[i, -1.0], [k, -1.0], [k, 1.0], [i, 1.0]]:
			var p := way[corner[0]] * Vector3(corner[1] * (half + 0.4), 0, 0) + from
			ring.append(Vector2(p.x, p.z))
		var down := minf(above[i], above[k])
		town.taken.note("deck" if down < HIGH else "roof", "deck", ring, 0.0 if down < HIGH else down - 1.75, maxf(above[i], above[k]) + 1.0, whole)


## Which frames get a pier: about every 28 m, moved along where one may not stand.
func _stands(way: Array[Transform3D], from: Vector3, above: PackedFloat32Array, run: PackedFloat32Array, shut: Callable) -> Array[int]:
	var out: Array[int] = []
	var next := SPAN * 0.35
	var last := -INF
	for i in way.size():
		if run[i] < next or above[i] < HIGH:
			continue
		var best := -1
		for away: int in [0, -1, 1, -2, 2, 3, 4, 5]:
			var k := i + away
			if k < 0 or k >= way.size() or above[k] < HIGH or run[k] - last < SPAN * 0.45:
				continue
			# The whole foot must be clear, not only its middle.
			var p := way[k].origin + from
			var free := true
			for side: Vector2 in [Vector2.ZERO, Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:
				free = free and not shut.call(Vector2(p.x, p.z) + side)
			if free:
				best = k
				break
		if best >= 0:
			out.append(best)
			last = run[best]
			next = last + SPAN
	return out


## Light edges, a dark belly: a box girder that is deeper over the piers, with
## a slab that reaches out on both sides.
func _girder(heap: KitMarkHeap, way: Array[Transform3D], half: float, run: PackedFloat32Array, stands: Array[int]) -> void:
	var edge := half + 0.4
	var web := half * 0.56
	var foot := half * 0.44
	var bellies: Array[PackedVector2Array] = []
	var webs: Array[PackedVector2Array] = []
	var others: Array[PackedVector2Array] = []
	for i in way.size():
		var near := INF
		for k in stands:
			near = minf(near, absf(run[i] - run[k]))
		var deep := -1.65 - 0.55 * exp(-near * near / 40.0)
		webs.append(PackedVector2Array([Vector2(web, -0.72), Vector2(foot, deep)]))
		others.append(PackedVector2Array([Vector2(-foot, deep), Vector2(-web, -0.72)]))
		bellies.append(PackedVector2Array([Vector2(foot, deep), Vector2(-foot, deep)]))
	heap.use(PALE).sweep(way, PackedVector2Array([Vector2(-edge, -0.52), Vector2(-edge, 0.28), Vector2(-half, 0.28), Vector2(-half, -0.05)]))
	heap.sweep(way, PackedVector2Array([Vector2(half, -0.05), Vector2(half, 0.28), Vector2(edge, 0.28), Vector2(edge, -0.52)]))
	heap.use(UNDER.lightened(0.05))
	heap.sweep(way, PackedVector2Array([Vector2(edge, -0.52), Vector2(edge - 0.3, -0.42), Vector2(web, -0.72)]))
	heap.sweep(way, PackedVector2Array([Vector2(-web, -0.72), Vector2(-edge + 0.3, -0.42), Vector2(-edge, -0.52)]))
	heap.use(CONCRETE.darkened(0.12)).loft(way, webs)
	heap.loft(way, others)
	heap.use(UNDER).loft(way, bellies)
	# Seams of the shuttering and thin ribs under the slab
	heap.use(UNDER.darkened(0.25))
	for i in range(1, way.size() - 1):
		for s: float in [-1.0, 1.0]:
			heap.box(way[i] * Vector3(s * (web + edge - 0.3) * 0.5, -0.55, 0), Vector3(edge - web - 0.3, 0.34, 0.22), way[i].basis)


## A round pier with a head like a T.
func _pier(heap: KitMarkHeap, frame: Transform3D, half: float, tall: float) -> void:
	var low := -2.2
	var arm := maxf(half * 0.50, 1.7)
	var head: Array[Transform3D] = [frame.translated_local(Vector3(0, low, 0.95)), frame.translated_local(Vector3(0, low, -0.95))]
	heap.flood(-tall - low, 0.16).use(CONCRETE).sweep(head, PackedVector2Array([Vector2(-arm, 0), Vector2(arm, 0), Vector2(arm, -0.5), Vector2(0.98, -1.35), Vector2(-0.98, -1.35), Vector2(-arm, -0.5), Vector2(-arm, 0)]), true)
	var foot := frame.origin - Vector3(0, tall, 0)
	heap.flood(foot.y, 0.16).use(CONCRETE.lightened(0.06)).lathe(foot, PackedVector2Array([Vector2(1.02, -0.6), Vector2(1.0, tall + low - 1.3)]), 20)
	heap.use(UNDER).lathe(foot, PackedVector2Array([Vector2(1.55, -0.3), Vector2(1.55, 0.28), Vector2(1.45, 0.34), Vector2(1.0, 0.36)]), 20)
	# Bearings, and the pipe that brings the water down
	heap.use(Color(0.10, 0.10, 0.10))
	for x: float in [-0.6, 0.6]:
		heap.box(frame * Vector3(x * arm, low + 0.02, 0), Vector3(0.6, 0.14, 0.7), frame.basis)
	heap.use(ZINC).limb(PackedVector3Array([frame * Vector3(0.4, low, 1.0), frame * Vector3(0.25, low - 1.5, 1.08), frame * Vector3(0.25, -tall + 0.4, 1.08)]), PackedFloat32Array([0.07, 0.07, 0.07]), 6)


## Where the deck comes down, walls hold the earth under it, with one across at the end.
func _banks(heap: KitMarkHeap, way: Array[Transform3D], half: float, above: PackedFloat32Array) -> void:
	heap.use(PALE)
	var x := half + 0.15
	for i in way.size() - 1:
		var j := i + 1
		var low := above[i] < HIGH
		if low and above[j] < HIGH + 0.6:
			for s: float in [-1.0, 1.0]:
				var a := way[i] * Vector3(s * x, -0.45, 0)
				var b := way[j] * Vector3(s * x, -0.45, 0)
				var c := way[j] * Vector3(s * x, minf(-above[j], -0.45) - 0.5, 0)
				var d := way[i] * Vector3(s * x, minf(-above[i], -0.45) - 0.5, 0)
				if s < 0.0:
					heap.quad(a, b, c, d)
				else:
					heap.quad(d, c, b, a)
		if low != (above[j] < HIGH):
			# The face looks to where the deck is high.
			var frame := way[i] if low else way[j]
			var deep := above[i] if low else above[j]
			var corners := [Vector3(-x, -deep - 0.5, 0), Vector3(-x, -0.45, 0), Vector3(x, -0.45, 0), Vector3(x, -deep - 0.5, 0)]
			if low:
				corners.reverse()
			heap.quad(frame * corners[0], frame * corners[1], frame * corners[2], frame * corners[3])


## What stands on one edge: a steel rail towards the road, and glass behind it.
func _edge(steel: KitMarkHeap, glass: KitMarkHeap, way: Array[Transform3D], run: PackedFloat32Array, s: float, half: float, screened: bool, from: Vector3) -> void:
	steel.use(ZINC)
	var rail := s * (half - 0.06)
	for y: float in [0.52, 0.86]:
		steel.sweep(way, PackedVector2Array([Vector2(rail - 0.06, y - 0.08), Vector2(rail - 0.06, y + 0.08), Vector2(rail + 0.06, y + 0.08), Vector2(rail + 0.06, y - 0.08), Vector2(rail - 0.06, y - 0.08)]))
	var x := s * (half + 0.22)
	if screened:
		for y: float in [0.34, 0.28 + SCREEN]:
			steel.sweep(way, PackedVector2Array([Vector2(x - 0.04, y - 0.03), Vector2(x - 0.04, y + 0.03), Vector2(x + 0.04, y + 0.03), Vector2(x + 0.04, y - 0.03)]))
		for i in way.size() - 1:
			var a := way[i] * Vector3(x, 0.30, 0)
			var b := way[i + 1] * Vector3(x, 0.30, 0)
			var up := Vector3(0, SCREEN, 0)
			glass.quad(a, a + up, b + up, b, PackedVector2Array([Vector2(run[i], 0), Vector2(run[i], SCREEN), Vector2(run[i + 1], SCREEN), Vector2(run[i], 0), Vector2(run[i + 1], SCREEN), Vector2(run[i + 1], 0)]))
	else:
		steel.sweep(way, PackedVector2Array([Vector2(x - 0.04, 1.22), Vector2(x - 0.04, 1.30), Vector2(x + 0.04, 1.30), Vector2(x + 0.04, 1.22), Vector2(x - 0.04, 1.22)]))
	for i in way.size() - 1:
		for k in 2:
			var place := way[i].interpolate_with(way[i + 1], k * 0.5)
			place.origin += from
			_posts.append(place * Transform3D(Basis.from_scale(Vector3(1, 1.0 if screened else 0.68, 1)), Vector3(x + s * 0.05, 0.25, 0)))
			_stubs.append(place * Transform3D(Basis.IDENTITY, Vector3(s * (half + 0.06), 0.25, 0)))


## Tapered poles on the right edge, or in turn on both of a wide deck, with two arms.
func _lamps(way: Array[Transform3D], run: PackedFloat32Array, half: float, from: Vector3) -> void:
	var next := 12.0
	var side := 1.0
	for i in way.size():
		if run[i] < next:
			continue
		var place := way[i]
		place.origin += from
		_masts.append(place * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(side * (half + 0.62), -0.1, 0)))
		for reach: float in [-1.9, 1.3]:
			var bulb := place * Transform3D(Basis.IDENTITY, Vector3(side * (half + 0.62 + reach), 8.62, 0))
			_bulbs.append(bulb)
			if reach < 0.0:
				town.add_lamp(bulb.origin, Town.WHITE_LED)
				town.omni(bulb.origin - Vector3(0, 0.4, 0), Town.WHITE_LED, 70.0, 24.0, 90.0)
		next = run[i] + 32.0
		if half > 5.5:
			side = -side


# --- Bridges seen from below ------------------------------------------------------------

## A deck over an outline (flat world x/z), seen from its edge and from below; its top
## is a wet road without lines.
func slab(ring: PackedVector2Array, top: float, thick: float) -> void:
	var middle := Vector2.ZERO
	for p in ring:
		middle += p / ring.size()
	var from := Vector3(middle.x, top, middle.y)
	var outline := KitLandmarks.inside(ring, Transform3D(Basis.IDENTITY, from))
	var heap := KitMarkHeap.new()
	heap.flood(-6.0, 0.16).use(PALE)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		heap.quad(Vector3(b.x, -thick * 0.55, b.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, a.y), Vector3(a.x, -thick * 0.55, a.y))
	heap.use(UNDER).plate(outline, -thick * 0.55, true)
	# Girders lie across the shorter way.
	var fitted := KitLandmarks.fit(outline, 0.0)
	var frame: Transform3D = fitted[0]
	var size: Vector2 = fitted[1]
	if size.x < size.y:
		frame = frame * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-size.x * 0.5, 0, -size.y * 0.5))
		size = Vector2(size.y, size.x)
	heap.use(CONCRETE.darkened(0.2))
	var many := maxi(2, roundi(size.x / 2.4))
	for k in many:
		var x := (k + 0.5) * size.x / many - size.x * 0.5
		var a := frame * Vector3(x, 0, 1.0)
		var b := frame * Vector3(x, 0, -size.y - 1.0)
		for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)]), outline):
			if part[0].distance_to(part[-1]) > 0.5:
				var low := -thick * 0.75
				heap.bar(Vector3(part[0].x, low, part[0].y), Vector3(part[-1].x, low, part[-1].y), 0.55, thick * 0.46)
	_show(heap, _concrete, from, 500.0)
	var road := KitMarkHeap.new()
	road.plate(outline, 0.0)
	var flat := StandardMaterial3D.new()
	flat.albedo_color = Color(0.17, 0.17, 0.175)
	flat.roughness = 0.35
	_show(road, flat, from, 500.0)


# --- Tunnels ----------------------------------------------------------------------------

## A tunnel mouth, its origin on the road in the middle of the opening, +Z towards who
## drives in. options: boards: [[lines], [lines], []], spread evenly from the left, an
## empty one ("" or []) leaves its place free; wing (14): length of the walls before it, 0 for none;
## lamps (true): amber light comes out.
func portal(place: Transform3D, wide: float, tall: float, options := {}) -> void:
	var heap := KitMarkHeap.new()
	var half := wide * 0.5
	const BEAM := 1.5
	heap.flood(-1.0, 0.30)
	heap.use(PALE).box(Vector3(0, tall + BEAM * 0.5, -0.45), Vector3(wide + 3.0, BEAM, 0.9))
	heap.use(PALE.lightened(0.08)).box(Vector3(0, tall + BEAM - 0.12, -0.35), Vector3(wide + 3.2, 0.24, 1.25))
	heap.use(CONCRETE).box(Vector3(0, tall + BEAM + 0.45, -0.55), Vector3(wide + 3.0, 0.9, 0.35))
	heap.use(UNDER).box(Vector3(0, tall + 0.3, -1.6), Vector3(wide + 2.0, 0.6, 1.4))
	# Pillars at the sides of the opening
	var whole := town.taken.whole()
	for s: float in [-1.0, 1.0]:
		heap.use(PALE).block(Vector3(s * (half + 0.75), -0.6, -0.45), Vector3(1.5, tall + 0.6, 0.9))
		var wings: Array = options.get("wings", [14.0, 14.0])
		var wing: float = wings[0 if s < 0.0 else 1]
		town.taken.note("wall", "portal", Taken.patch(place, Rect2(s * (half + 0.75) - 0.75, -0.9, 1.5, 0.9)), 0.0, tall, whole)
		if wing > 0.5:
			town.taken.note("wall", "wing", Taken.patch(place, Rect2(s * (half + 0.55) - 0.25, 0.0, 0.5, wing)), 0.0, 2.0, whole)
		if wing > 0.5:
			# A wall that comes down towards the driver, its top a slope
			var x := s * (half + 0.55)
			var across := Basis(Vector3.UP, PI * 0.5)
			var top := tall + BEAM
			var low := maxf(top - wing * 0.22, 1.2)
			var section := PackedVector2Array([Vector2(-wing, -0.6), Vector2(-wing, low), Vector2(0, top), Vector2(0, -0.6), Vector2(-wing, -0.6)])
			var both: Array[Transform3D] = [Transform3D(across, Vector3(x + 0.25, 0, 0)), Transform3D(across, Vector3(x - 0.25, 0, 0))]
			heap.use(CONCRETE.lightened(0.08)).sweep(both, section, true)
			heap.use(CONCRETE.darkened(0.45))
			for k in int(wing / 2.4):
				heap.box(Vector3(x - s * 0.255, low * 0.5 - 0.3, wing - (k + 0.5) * 2.4), Vector3(0.02, low + 0.5, 0.05))
			heap.use(PALE).bar(Vector3(x, low + 0.06, wing), Vector3(x, top + 0.06, 0), 0.7, 0.22)
	heap.at = Transform3D(place.basis, Vector3.ZERO)
	var turned := KitMarkHeap.new()
	turned.use(ZINC)
	for y: float in [0.5, 1.0]:
		turned.box(Vector3(0, tall + BEAM + 0.9 + y, -0.55), Vector3(wide + 3.0, 0.07, 0.07))
	for k in int(wide / 2.0) + 2:
		turned.block(Vector3((k - int(wide / 2.0) * 0.5 - 0.5) * 2.0, tall + BEAM + 0.9, -0.55), Vector3(0.07, 1.0, 0.07))
	_place(heap, _smooth, place, 700.0)
	_place(turned, _steel, place, 250.0)

	var boards: Array = options.get("boards", [])
	var plates := []
	for i in boards.size():
		if not boards[i]:
			continue
		if not boards[i]:
			continue
		var x := (i + 0.5) * wide / boards.size() - half
		var size := Vector2(minf(wide / boards.size() * 0.8, 5.2), 1.9)
		var face := place * Transform3D(Basis.IDENTITY, Vector3(x, tall + 1.05, 0.40))
		plates.append(face * Transform3D(Basis.from_scale(Vector3(size.x, size.y, 0.08)), Vector3.ZERO))
		_board(face, size, boards[i])
	if plates:
		town.scatter(BoxMesh.new(), town.shader("reflective", {"colour": Color(0.80, 0.81, 0.80), "glow": 0.10}), plates, false, 260.0)
	if options.get("lamps", true):
		for x: float in [-0.25, 0.25]:
			town.halo([place * Transform3D(Basis.IDENTITY, Vector3(x * wide, tall - 1.0, -3.0))], BULB, tall * 2.4, 0.35)
		town.omni(place * Vector3(0, tall - 0.8, 1.6), AMBER, 30.0, wide * 0.8, 90.0)


## Black words on a white board, one line under another.
func _board(face: Transform3D, size: Vector2, lines: Variant) -> void:
	var words: Array = Array(lines) if not lines is String else Array((lines as String).split("\n"))
	var tall := minf(size.y / (words.size() + 0.5), 0.62)
	for i in words.size():
		var text := str(words[i])
		var fits := minf(tall * 0.74, size.x * 0.92 / maxf(text.length() * 0.58, 1.0))
		var label := town.sign_text(text, face * Transform3D(Basis.IDENTITY, Vector3(0, ((words.size() - 1) * 0.5 - i) * tall, 0.06)), Color(0.03, 0.03, 0.04), fits, false)
		label.visibility_range_end = 200.0


func _place(heap: KitMarkHeap, material: Material, place: Transform3D, seen_from: float) -> void:
	MeshKit.add(town.home(place.origin), heap.mesh(), material, place).visibility_range_end = seen_from


## One half of the tunnel; `path` is the middle of its road, the driver goes along it.
## `ceiling` is the height under the girders. options: lamps: offsets of their rows from
## the middle; columns (true; false gives a wall on the left too); open (false; true
## leaves the left empty, for the half on the other side of the columns).
func tunnel(path: PackedVector3Array, half: float, ceiling: float, options := {}) -> void:
	var from := path[path.size() / 2]
	var way := frames(path, 2.0, from)
	var run := PackedFloat32Array([0.0])
	for i in range(1, way.size()):
		run.append(run[-1] + way[i].origin.distance_to(way[i - 1].origin))
	var open: bool = options.get("open", false)
	var columns: bool = options.get("columns", true) and not open
	var heap := KitMarkHeap.new()
	heap.flood(ceiling - 0.2, -0.22)
	var roof := ceiling + 0.85
	var left := -half - (0.0 if open else 1.3)
	heap.use(Color(0.06, 0.058, 0.055)).sweep(way, PackedVector2Array([Vector2(half + 0.6, roof), Vector2(left, roof)]))
	var walls: Array[float] = [1.0]
	if not columns and not open:
		walls.append(-1.0)
	_note_walls(way, from, half, walls, columns, ceiling, options.get("level", 0))
	for s in walls:
		var panels := PackedVector2Array([Vector2(s * (half + 0.42), roof), Vector2(s * (half + 0.08), 0.95)])
		var plinth := PackedVector2Array([Vector2(s * (half + 0.08), 1.02), Vector2(s * (half - 0.06), 0.95), Vector2(s * (half - 0.10), -0.3)])
		if s > 0.0:
			panels.reverse()
			plinth.reverse()
		heap.use(CREAM).flood(ceiling - 0.6, -0.80).sweep(way, panels)
		heap.use(Color(0.12, 0.11, 0.10)).flood(ceiling - 0.6, -0.6).sweep(way, plinth)
		# Its back, and its ends where no portal hides them
		var back := PackedVector2Array([Vector2(s * (half + 0.42), roof), Vector2(s * (half + 0.95), roof), Vector2(s * (half + 0.95), -0.3)])
		var whole := PackedVector2Array([Vector2(s * (half - 0.10), -0.3), Vector2(s * (half - 0.06), 0.95), Vector2(s * (half + 0.08), 1.02)]) + back
		if s < 0.0:
			back.reverse()
		heap.use(CONCRETE).sweep(way, back)
		_caps(heap, way, whole, ceiling)
	if columns:
		# The low wall they stand on, and a rail along it
		heap.use(CONCRETE).flood(ceiling - 0.6, -0.7)
		var low := PackedVector2Array([Vector2(-half - 1.2, -0.3), Vector2(-half - 1.2, 0.62), Vector2(-half - 0.05, 0.62), Vector2(-half, -0.3)])
		heap.sweep(way, low)
		_caps(heap, way, low, ceiling)
		heap.use(ZINC)
		for y: float in [0.84, 1.08]:
			heap.sweep(way, PackedVector2Array([Vector2(-half - 0.16, y - 0.07), Vector2(-half - 0.16, y + 0.07), Vector2(-half - 0.06, y + 0.07), Vector2(-half - 0.06, y - 0.07), Vector2(-half - 0.16, y - 0.07)]))
	var rows: Array = options.get("lamps", [-half * 0.42, half * 0.42])
	var next := {"girder": 0.6, "joint": 0.4, "column": 2.0, "lamp": 2.5, "light": 6.0, "exit": 14.0}
	var due := func(what: String, step: float, u: float) -> bool:
		if u < next[what]:
			return false
		next[what] += step
		return true
	for i in way.size():
		var f := way[i]
		var u := run[i]
		heap.flood(f.origin.y + ceiling - 0.3, -0.5)
		if due.call("girder", 6.0, u):
			heap.use(CONCRETE.darkened(0.25)).box(f * Vector3((half + 0.5 + left) * 0.5, ceiling + 0.45, 0), Vector3(half + 0.5 - left, 0.9, 0.55), f.basis)
		var seam: bool = due.call("joint", 2.4, u)
		for s in walls:
			if seam:
				heap.use(Color(0.16, 0.13, 0.09)).box(f * Vector3(s * (half + 0.22), (ceiling + 1.0) * 0.5, 0), Vector3(0.05, ceiling - 0.9, 0.04), f.basis * Basis(Vector3.BACK, -s * 0.34 / (roof - 0.95)))
		var at := Transform3D(f.basis, f.origin + from)
		if columns and due.call("column", 4.0, u):
			_columns.append(at * Transform3D(Basis.from_scale(Vector3(1, ceiling - 0.6, 1)), Vector3(-half - 0.62, 0.6, 0)))
		if due.call("lamp", 8.0, u):
			for x: float in rows:
				_tubes.append(at * Transform3D(Basis.IDENTITY, Vector3(x, ceiling + 0.02, 0)))
		if due.call("light", 16.0, u):
			var lamp := town.omni(at * Vector3(rows[int(u / 16.0) % rows.size()], ceiling - 1.2, 0), AMBER, 46.0, maxf(half * 1.9, 14.0), 90.0)
			lamp.light_specular = 0.35
		if due.call("exit", 30.0, u):
			heap.use(Color(0.03, 0.55, 0.20), 0.35).box(f * Vector3(half - 0.02, 2.5, 0), Vector3(0.05, 0.26, 0.6), f.basis)
	_show(heap, _tiles, from, run[-1] * 0.5 + 400.0)


## A piece of tunnel wall from one foot to another, where the opening is wider than the road inside.
func cheek(a: Vector3, b: Vector3, ceiling: float, level: int) -> void:
	var along := Vector3(b.x - a.x, 0, b.z - a.z)
	if along.length() < 0.2:
		return
	var middle := (a + b) * 0.5
	var turn := Basis.looking_at(along)
	var heap := KitMarkHeap.new()
	heap.use(CREAM).flood(ceiling - 0.6, -0.80).box(Vector3(0, (ceiling + 1.85) * 0.5, 0), Vector3(0.34, ceiling - 0.15, along.length() + 0.4), turn)
	heap.use(Color(0.12, 0.11, 0.10)).flood(ceiling - 0.6, -0.6).box(Vector3(0, 0.3, 0), Vector3(0.44, 1.4, along.length() + 0.4), turn)
	_show(heap, _tiles, middle, 400.0)
	town.taken.note("wall", "tunnel wall", Taken.strip(Vector2(a.x, a.z), Vector2(b.x, b.z), 0.22), 0.0, ceiling, -1, level)


## The walls and columns of a tunnel, for the list of taken ground.
func _note_walls(way: Array[Transform3D], from: Vector3, half: float, walls: Array[float], columns: bool, tall: float, level: int) -> void:
	var whole := town.taken.whole()
	var lines := walls.map(func(s: float) -> Vector2: return Vector2(s * (half + 0.42), 0.45))
	if columns:
		lines.append(Vector2(-half - 0.62, 0.58))
	for line: Vector2 in lines:
		for i in range(0, way.size() - 1, 2):
			var a := way[i] * Vector3(line.x, 0, 0) + from
			var b := way[mini(i + 2, way.size() - 1)] * Vector3(line.x, 0, 0) + from
			town.taken.note("wall", "tunnel wall" if line.y < 0.5 else "columns", Taken.strip(Vector2(a.x, a.z), Vector2(b.x, b.z), line.y), 0.0, tall, whole, level)


func _caps(heap: KitMarkHeap, way: Array[Transform3D], section: PackedVector2Array, ceiling: float) -> void:
	heap.flood(way[0].origin.y + ceiling - 0.6, -0.4).cap(way[0], section, false)
	heap.flood(way[-1].origin.y + ceiling - 0.6, -0.4).cap(way[-1], section, true)


# --- Writing out --------------------------------------------------------------------------

func finish() -> void:
	var post := KitMarkHeap.new()
	post.flood(8.3, -0.30).use(ZINC.darkened(0.2)).block(Vector3.ZERO, Vector3(0.07, SCREEN + 0.12, 0.10))
	town.scatter(post.mesh(), _steel, _posts, false, 220.0)
	var stub := KitMarkHeap.new()
	stub.flood(8.3, -0.30).use(ZINC.darkened(0.2)).block(Vector3.ZERO, Vector3(0.09, 0.74, 0.12))
	town.scatter(stub.mesh(), _steel, _stubs, false, 120.0)
	var mast := KitMarkHeap.new()
	mast.use(Color(0.30, 0.31, 0.32)).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.26, -0.3), Vector2(0.26, 0.5), Vector2(0.17, 0.65), Vector2(0.075, 8.2), Vector2(0, 8.25)]), 10)
	for reach: float in [-1.9, 1.3]:
		mast.limb(PackedVector3Array([Vector3(0, 7.7, 0), Vector3(reach * 0.35, 8.45, 0), Vector3(reach, 8.75, 0)]), PackedFloat32Array([0.05, 0.045, 0.04]), 6)
		mast.box(Vector3(reach - 0.1, 8.79, 0), Vector3(0.72, 0.12, 0.28))
	town.scatter(mast.mesh(), _steel, _masts, true, 260.0)
	town.scatter(MeshKit.rounded_box(Vector3(0.50, 0.06, 0.22), 0.028, 1), Town.glowing(Town.WHITE_LED, 26.0), _bulbs, false, 320.0)
	if _bulbs:
		town.halo(_bulbs, Town.WHITE_LED, 5.2, 0.5)
	# One column a metre tall, but its capital must not be stretched: so that hangs apart.
	var column := KitMarkHeap.new()
	column.use(CONCRETE.lightened(0.05)).flood(1.0, -0.5).block(Vector3.ZERO, Vector3(0.75, 1.0, 0.75))
	town.scatter(column.mesh(), _tiles, _columns, true, 300.0)
	var head := KitMarkHeap.new()
	head.use(CONCRETE.lightened(0.05)).flood(0.0, -0.5).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.53, -0.75), Vector2(1.05, -0.3), Vector2(1.05, 0.0)]), 4, false, PI * 0.25)
	town.scatter(head.mesh(), _tiles, _columns.map(func(c: Transform3D) -> Transform3D: return Transform3D(c.basis.orthonormalized(), c * Vector3.UP)), false, 300.0)
	town.scatter(MeshKit.rounded_box(Vector3(0.26, 0.14, 0.80), 0.05, 1), Town.glowing(BULB, 22.0), _tubes, false, 420.0)
	if _tubes:
		town.halo(_tubes, BULB, 1.9, 0.45)


# --- Pictures -------------------------------------------------------------------------------

func demo() -> Array:
	# The avenue's flyover crosses the street and comes down beside it on the right.
	var ramp := PackedVector3Array()
	for k in 9:
		ramp.append(Vector3(-86.0 + k * 10.0, 7.4, -56.0 - k * 1.0))
	for k in range(1, 8):
		var a := k * PI * 0.5 / 7.0
		ramp.append(Vector3(-6.0 + sin(a) * 24.0, 7.4 - k * 0.12, -88.0 + cos(a) * 24.0))
	for k in range(1, 15):
		ramp.append(Vector3(18.0, maxf(6.56 - k * 0.5, 0.05), -88.0 - k * 10.0))
	var road := func(p: Vector2) -> bool: return absf(p.x) < 5.5
	deck(ramp, 9.0, {"keep_clear": road})
	var second := PackedVector3Array()
	for k in 19:
		second.append(Vector3(-90.0 + k * 10.0, 13.6, -18.0 + sin(k * 0.17) * 9.0))
	deck(second, 12.0, {"keep_clear": road, "screens": "left"})

	# Both halves of the tunnel, 110 m
	var mine := PackedVector3Array()
	var other := PackedVector3Array()
	for k in 12:
		mine.append(Vector3(1.0, 0.0, -265.0 - k * 10.0))
		other.append(Vector3(-15.3, 0.0, -375.0 + k * 10.0))
	tunnel(mine, 7.5, 5.0)
	tunnel(other, 7.5, 5.0, {"open": true})
	portal(Transform3D(Basis.IDENTITY, Vector3(-7.15, 0, -264.6)), 31.5, 5.0, {"boards": [[], [], ["3-е кольцо", "Звенигородское ш."], ["Беговая ул.", "1905 года ул.  300 м"]]})
	slab(PackedVector2Array([Vector2(-40, -166), Vector2(-40, -186), Vector2(40, -178), Vector2(40, -158)]), 6.4, 1.6)
	town.omni(Vector3(6.0, 8.5, -372.0), Town.WHITE_LED, 90.0, 40.0, 400.0)
	return [
		["approach", Vector3(1.8, 1.15, 16), Vector3(0, 7, -56)],
		["under", Vector3(1.8, 1.15, -46), Vector3(2, 6.5, -70)],
		["beside", Vector3(1.8, 1.15, -92), Vector3(13, 4.0, -130)],
		["ramp_end", Vector3(1.8, 1.15, -164), Vector3(16, 1.5, -205)],
		["on_deck", Vector3(-60, 8.6, -60), Vector3(-10, 8.0, -66)],
		["on_curve", Vector3(9.0, 8.4, -73), Vector3(19, 7.4, -100)],
		["slab", Vector3(1.8, 1.15, -140), Vector3(0, 5.2, -172)],
		["portal_60m", Vector3(1.8, 1.15, -204), Vector3(0, 4.0, -265)],
		["portal_20m", Vector3(1.8, 1.15, -243), Vector3(0, 4.4, -265)],
		["tunnel", Vector3(1.8, 1.15, -274), Vector3(1.0, 2.0, -330)],
		["tunnel_left", Vector3(-1.5, 1.15, -290), Vector3(-9, 2.0, -310)],
		["tunnel_end", Vector3(-10.0, 1.6, -397), Vector3(-15.5, 2.4, -375)],
		["tunnel_out", Vector3(3.5, 1.15, -345), Vector3(3, 2.2, -376)],
	]
