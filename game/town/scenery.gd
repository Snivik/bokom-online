class_name Scenery
extends RefCounted
## Everything that stands beside the roads: lamps, panel blocks, forest, dachas,
## garages, parked cars, kiosks. Placed by rules and one fixed seed, so every
## player's computer builds exactly the same town.

const FLOOR_SNOW := 0.1 # height of the trodden snow behind the banks

var town: Town
var plan: TownPlan
var rng: RandomNumberGenerator
var taken := {} # 32 m cell -> footprints, so buildings do not overlap
var snow: StandardMaterial3D
var steel: StandardMaterial3D
var walls := {} # size -> mesh
var facade: ShaderMaterial
var city: RealCity # only on maps of real places; it is let go when all is built
var streets: Array[TownPlan.Road] = [] # all roads but bare paving


func _init(on: Town) -> void:
	town = on
	plan = on.plan
	rng = on.rng
	snow = Town.paint(Color(0.72, 0.74, 0.79), 0.9)
	steel = Town.paint(Color(0.20, 0.21, 0.22), 0.55, 0.6)
	facade = town.shader("facade", {"noise": town.noise})
	streets = plan.roads.filter(func(road: TownPlan.Road) -> bool: return not road.paving)


func steps() -> Array[Callable]:
	if plan.map.data.has("buildings"):
		city = RealCity.new(self)
		return city.steps()
	return [_landmarks, _garages, _dachas, _lamps, _blocks, _town_trees, _forest, _parked_cars, _garlands, _kiosks, _bus_stops, _wires, _crossings, _markers, _highways]


func _highways() -> void:
	var props := KitProps.new(town)
	Highways.new(plan).put_boards(town, props)
	props.finish()


func zone(p: Vector2) -> String:
	return plan.zone(p)


## Is this among houses?
func _built(p: Vector2) -> bool:
	return plan.zone(p) in ["blocks", "city"]


## `y` is metres above the ground there.
func _flat(at: Vector2, forward: Vector2, y := 0.0) -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(forward.x, 0, forward.y)), _spot(at, y))


func _spot(at: Vector2, y := 0.0) -> Vector3:
	return Vector3(at.x, y + plan.height(at), at.y)


## A place beside a road, `d` metres to the right of its middle.
func _beside(track: Track, u: float, d: float, y := 0.0, turn := 0.0) -> Transform3D:
	var place := track.frame(u, d, y, turn)
	place.origin.y += plan.height(Vector2(place.origin.x, place.origin.z))
	return place


## Claim ground for a building: a box of half sizes `half`, turned like `place`.
## Fails if it would stand on a road or on something else.
func _claim(place: Transform3D, half: Vector2, clear: float, gap := 5.0) -> bool:
	var middle := Vector2(place.origin.x, place.origin.z)
	var x := Vector2(place.basis.x.x, place.basis.x.z)
	var z := Vector2(place.basis.z.x, place.basis.z.z)
	for i in range(-1, int(half.x / 4.0) + 1):
		for side: float in [-1.0, 1.0]:
			for end: float in [-1.0, 0.0, 1.0]:
				if plan.edge(middle + x * side * minf((i + 1) * 4.0, half.x) + z * end * half.y) < clear:
					return false
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		corners.append(middle + x * corner.x * (half.x + gap * 0.5) + z * corner.y * (half.y + gap * 0.5))
	var box := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		box = box.expand(corner)
	var cells := []
	for cy in range(floori(box.position.y / 32.0), floori(box.end.y / 32.0) + 1):
		for cx in range(floori(box.position.x / 32.0), floori(box.end.x / 32.0) + 1):
			cells.append(Vector2i(cx, cy))
			for other: PackedVector2Array in taken.get(cells[-1], []):
				if not Geometry2D.intersect_polygons(corners, other).is_empty():
					return false
	for cell: Vector2i in cells:
		taken.get_or_add(cell, []).append(corners)
	return true


func _is_free(p: Vector2) -> bool:
	for other: PackedVector2Array in taken.get(Vector2i((p / 32.0).floor()), []):
		if Geometry2D.is_point_in_polygon(p, other):
			return false
	return true


## Calls `put(road, u, side)` along both sides of every street, and of village lanes if asked.
func _along(with_lanes: bool, step: Vector2, put: Callable) -> void:
	for road in streets:
		if road.kind.town or (with_lanes and road.kind.name == "lane"):
			for side: float in [-1.0, 1.0]:
				var u := rng.randf_range(0.0, step.y)
				while u < road.track.length:
					if not road.is_low(u):
						put.call(road, u, side)
					u += rng.randf_range(step.x, step.y)


# --- Lamps --------------------------------------------------------------------

func _lamps() -> void:
	if city and not city.rules.get("lamps", true):
		return
	var pole_mesh := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 4, 0), Vector3(0, 7.9, 0), Vector3(-0.25, 8.45, 0), Vector3(-0.9, 8.72, 0), Vector3(-2.0, 8.78, 0)]), PackedFloat32Array([0.13, 0.10, 0.075, 0.055, 0.045, 0.04]), 10)
	var post_mesh := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 6.6, 0), Vector3(-0.3, 6.9, 0), Vector3(-1.0, 7.0, 0)]), PackedFloat32Array([0.13, 0.10, 0.03, 0.03]), 8)
	var head_mesh := MeshKit.rounded_box(Vector3(0.78, 0.17, 0.30), 0.07)
	var lens_mesh := MeshKit.rounded_box(Vector3(0.50, 0.07, 0.22), 0.034)
	var poles := []
	var posts := []
	var heads := []
	var lenses := [[], []]
	var stand := func(foot: Transform3D, kind: int, wooden: bool, dead: bool, twin := false) -> void:
		if city:
			city.dresser.rule_lamp("lamp_fat" if kind else "lamp_led", foot, kind == 1, dead)
			return
		(posts if wooden else poles).append(foot)
		for way in (2 if twin else 1):
			var arm := foot * Transform3D(Basis(Vector3.UP, PI * way), Vector3.ZERO)
			if way:
				poles.append(arm)
			var reach := Vector3(-1.2, 7.02, 0) if wooden else Vector3(-2.2, 8.80, 0)
			heads.append(arm * Transform3D(Basis.IDENTITY, reach))
			if dead:
				continue
			var bulb := arm * Transform3D(Basis.IDENTITY, reach - Vector3(0, 0.09, 0))
			var colour: Color = [Town.SODIUM, Town.WHITE_LED][kind]
			lenses[kind].append(bulb)
			town.add_lamp(bulb.origin, colour)
			_lamp_light(bulb.origin - Vector3(0, 0.08, 0), -foot.basis.z, colour, 0.55 if wooden else 1.0)
	for road in streets:
		var step := road.kind.lamps
		var alley := road.kind.name == "alley"
		if step == 0.0:
			continue
		var u := 10.0
		var side := 1.0
		var count := rng.randi() % 20
		while u < road.track.length:
			for s: float in ([side, -side] if road.kind.both_sides else [side]):
				var at := road.track.beside(u + (19.0 if s != side else 0.0), (road.half + (2.4 if alley else 3.05)) * s)
				if plan.edge(at) > (1.6 if alley else 2.3) and zone(at) != "forest" and _is_free(at) and not road.is_low(u):
					# Moscow is swapping sodium for white LED, a few lamps at a time.
					var led := rng.randf() < 0.7 if road.kind.both_sides else count % 25 in [8, 9, 18]
					var f := road.track.heading(u) * s
					stand.call(_flat(at, f), int(led), road.kind.wooden, rng.randf() < (0.35 if road.kind.name == "lane" else 0.10))
				count += 1
			u += step
			if not road.kind.both_sides:
				side = -side
	# Lone lamps where the ring road meets the others, and masts in the car parks.
	for junction in plan.junctions:
		if zone(junction.at) == "forest":
			for turn in 8:
				var f := Vector2.from_angle(turn * TAU / 8.0 + 0.3)
				var at := junction.at + f * 11.0
				if plan.edge(at) > 1.5 and plan.edge(at) < 4.0:
					stand.call(_flat(at, Track.right_of(f) * -1.0), 0, false, false)
					break
	for island: Dictionary in plan.map.data.get("islands", []):
		if island.get("lamp", false):
			stand.call(_flat(GameMap.spot(island.at), Vector2(0, 1)), 1, false, false, true)
	town.scatter(pole_mesh, steel, poles, true, 230.0)
	town.scatter(post_mesh, Town.paint(Color(0.10, 0.08, 0.065), 0.9), posts, true, 200.0)
	town.scatter(head_mesh, steel, heads, false, 200.0)
	for kind in 2:
		var colour: Color = [Town.SODIUM, Town.WHITE_LED][kind]
		town.scatter(lens_mesh, Town.glowing(colour, 26.0), lenses[kind], false, 320.0)
		town.halo(lenses[kind], colour, 5.2, 0.55)


func _lamp_light(at: Vector3, along: Vector3, colour: Color, strength: float) -> void:
	var light := SpotLight3D.new()
	light.transform = Transform3D(Basis.looking_at(Vector3.DOWN, along), at)
	light.light_color = colour
	light.light_energy = Town.LAMP_ENERGY * strength
	light.spot_range = 34.0
	light.spot_attenuation = 2.0
	light.spot_angle = 66.0
	light.spot_angle_attenuation = 1.1
	light.light_size = 0.12
	light.light_volumetric_fog_energy = 1.6
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	light.light_cull_mask = 1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 120.0
	light.distance_fade_length = 40.0
	light.distance_fade_shadow = 55.0
	town.home(at).add_child(light)


# --- Panel blocks ---------------------------------------------------------------

func _wall_mesh(length: float, height: float, depth: float) -> ArrayMesh:
	var key := Vector3(length, height, depth)
	if walls.has(key):
		return walls[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := length * 0.5
	var z := depth * 0.5
	var corners := [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, -z)]
	var run := 0.0
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var wide := a.distance_to(b)
		var up := Vector3(0, height, 0)
		for v: Array in [[a, 0.0, 0.0], [a + up, 0.0, height], [b + up, wide, height], [a, 0.0, 0.0], [b + up, wide, height], [b, wide, 0.0]]:
			st.set_normal((b - a).cross(Vector3.UP).normalized())
			st.set_tangent(Plane((b - a).normalized(), -1.0))
			st.set_uv(Vector2(run + float(v[1]), float(v[2])))
			st.add_vertex(v[0])
		run += ceilf(wide / 3.2) * 3.2 + 32.0
	walls[key] = st.commit()
	return walls[key]


## A house with windows on all sides. `place` is its middle, its front faces +Z.
func _house(place: Transform3D, bays: int, floors: int, depth: float, tint: Color, lit: float) -> void:
	var length := bays * 3.2
	var height := floors * 2.8 + 0.5
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := place * Vector3(corner.x * length * 0.5, 0.0, corner.y * depth * 0.5)
		corners.append(Vector2(at.x, at.z))
	plan.cover.add(corners)
	var parent := town.home(place.origin)
	var node := MeshKit.add(parent, _wall_mesh(length, height, depth), facade, place)
	node.set_instance_shader_parameter("seed", rng.randf() * 90.0)
	node.set_instance_shader_parameter("tint", tint)
	node.set_instance_shader_parameter("lit_share", lit)
	var key := Vector3(length + 0.7, 0.55, depth + 0.7)
	if not walls.has(key):
		walls[key] = MeshKit.rounded_box(key, 0.22, 2)
	MeshKit.add(parent, walls[key], snow, place * Transform3D(Basis.IDENTITY, Vector3(0, height + 0.2, 0)))
	if floors >= 12:
		town.halo([place * Transform3D(Basis.IDENTITY, Vector3(0, height + 2.4, 0))], Color(1.0, 0.06, 0.03), 2.6, 1.2)


func _blocks() -> void:
	var tints := [Color(0.50, 0.49, 0.46), Color(0.47, 0.40, 0.33), Color(0.42, 0.46, 0.50), Color(0.55, 0.50, 0.40), Color(0.44, 0.30, 0.24)]
	var doors := []
	# Along the streets first, then whatever fits in the yards behind.
	for road in streets:
		if not road.kind.town:
			continue
		for side: float in [-1.0, 1.0]:
			var u := 0.0
			while u < road.track.length:
				var floors: int = [5, 9, 9, 9, 12, 16][rng.randi() % 6]
				var bays := rng.randi_range(7, 20) if floors < 12 else rng.randi_range(6, 9)
				var length := bays * 3.2
				var setback := rng.randf_range(12.0, 19.0) + (4.0 if floors > 9 else 0.0)
				var middle := u + length * 0.5
				var place := _beside(road.track, middle, side * (road.half + setback + 6.4), 0.35, PI * 0.5 * -side)
				if middle < road.track.length and zone(Vector2(place.origin.x, place.origin.z)) == "blocks" and _claim(place, Vector2(length * 0.5, 6.4), 7.5, 9.0):
					_house(place, bays, floors, 12.8, tints[rng.randi() % tints.size()], rng.randf_range(0.06, 0.17))
					for i in range(3, bays, 9):
						doors.append(place * Transform3D(Basis.IDENTITY, Vector3((i + 0.5) * 3.2 - length * 0.5, 3.0, 6.7)))
					u += length + rng.randf_range(9.0, 26.0)
				else:
					u += 12.0
	var infill: Dictionary = plan.map.data.get("infill", {"box": [0, 0, 0, 0], "tries": 0})
	for i in int(infill.tries):
		var at := Vector2(rng.randf_range(infill.box[0], infill.box[2]), rng.randf_range(infill.box[1], infill.box[3]))
		if zone(at) != "blocks" or plan.edge(at) < 24.0:
			continue
		var floors: int = [5, 9, 9, 12, 16, 16][rng.randi() % 6]
		var bays := rng.randi_range(8, 18) if floors < 12 else 7
		var place := Transform3D(Basis(Vector3.UP, PI * 0.5 * (rng.randi() % 2) + rng.randf_range(-0.08, 0.08)), Vector3(at.x, 0.3, at.y))
		if _claim(place, Vector2(bays * 1.6, 6.4), 20.0, 22.0):
			_house(place, bays, floors, 12.8, tints[rng.randi() % tints.size()], rng.randf_range(0.06, 0.15))
	for door: Transform3D in doors: # lit doorways
		MeshKit.add(town.home(door.origin), _canopy(), snow, door * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0.7))).visibility_range_end = 160.0
		town.omni(door * Vector3(0, -0.25, 0.9), Color(1.0, 0.83, 0.62), 5.0, 9.0, 80.0)
	town.halo(doors, Color(1.0, 0.8, 0.55), 1.5, 0.8)


func _canopy() -> Mesh:
	if not walls.has("canopy"):
		walls["canopy"] = MeshKit.rounded_box(Vector3(2.9, 0.16, 1.9), 0.06, 2)
	return walls["canopy"]


# --- Trees ------------------------------------------------------------------------

func _branch(st: Array, from: Vector3, dir: Vector3, length: float, radius: float, depth: int) -> void:
	var points := PackedVector3Array([from])
	var p := from
	var heading := dir
	for i in 3:
		heading = (heading + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.02, 0.16), rng.randf_range(-0.2, 0.2))).normalized()
		p += heading * length / 3.0
		points.append(p)
	st.append([points, PackedFloat32Array([radius, radius * 0.8, radius * 0.62, radius * 0.45]), 6 if depth > 2 else 3])
	if depth == 0:
		return
	for i in (6 if depth == 3 else 4):
		var along := rng.randf_range(0.35, 1.0)
		var origin := points[int(along * 3.0)] if along < 1.0 else p
		var out := (heading + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.15, 0.7), rng.randf_range(-1, 1)) * 0.95).normalized()
		_branch(st, origin, out, length * rng.randf_range(0.45, 0.68), radius * 0.5, depth - 1)


## Bare trees of one shape. Their shadow comes from a simpler copy: every lamp near
## draws it again whenever something moves in its light. An even simpler one stands
## from 130 m out into the haze; letting thin branches fade in costs far more.
func bare_trees(height: float, bark: Material, places: Array) -> void:
	var parts := []
	_branch(parts, Vector3.ZERO, Vector3.UP, height, 0.15, 3)
	var tree := SurfaceTool.new()
	var shade := SurfaceTool.new()
	var far := SurfaceTool.new()
	tree.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	far.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twigs := SurfaceTool.new() # on their own: loose triangles and indexed ones do not mix
	twigs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		var path: PackedVector3Array = part[0]
		var thick: PackedFloat32Array = part[1]
		tree.append_from(MeshKit.tube(path, thick, part[2]), 0, Transform3D.IDENTITY)
		if thick[0] > 0.03:
			shade.append_from(MeshKit.tube(path, thick, 3), 0, Transform3D.IDENTITY)
			far.append_from(MeshKit.tube(PackedVector3Array([path[0], path[-1]]), PackedFloat32Array([thick[0], thick[-1]]), 3), 0, Transform3D.IDENTITY)
			continue
		# A twig: one flat, straight ribbon, turned so that a lamp above sees its broad side.
		var from := path[0]
		var to := path[-1]
		var side := (to - from).cross(Vector3.UP).normalized() * thick[0]
		for corner: Vector3 in [from - side, from + side, to, to, from + side, from - side]:
			twigs.set_normal(Vector3.UP)
			twigs.add_vertex(corner)
	twigs.index()
	var thin := twigs.commit()
	shade.append_from(thin, 0, Transform3D.IDENTITY)
	far.append_from(thin, 0, Transform3D.IDENTITY)
	town.scatter(tree.commit(), bark, places, false, 130.0, 0.0, false)
	town.scatter(far.commit(), bark, places, false, 0.0, 128.0)
	town.cast(shade.commit(), bark, places, 100.0)


## A spruce one metre tall, to be scaled: drooping, ragged skirts of branches.
func _spruce(skirts: int, points: int, sides_seed: int) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = sides_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in skirts:
		var t := float(k) / skirts
		var top := 0.16 + 0.84 * (t + 1.35 / skirts) if k < skirts - 1 else 1.0
		var low := 0.07 + 0.84 * t
		var wide := 0.195 * pow(1.0 - t, 0.85) + 0.018
		var spin := dice.randf() * TAU
		var rim := []
		for i in points * 2:
			var a := spin + PI * i / points
			var r := wide * (dice.randf_range(0.92, 1.12) if i % 2 == 0 else dice.randf_range(0.52, 0.66))
			rim.append(Vector3(cos(a) * r, low + (0.0 if i % 2 == 0 else 0.022) + dice.randf_range(-0.008, 0.008), sin(a) * r))
		var tip := Vector3(0, minf(top, 1.0), 0)
		for i in rim.size():
			var a: Vector3 = rim[i]
			var b: Vector3 = rim[(i + 1) % rim.size()]
			for v: Vector3 in [tip, b, a]:
				st.set_normal((Vector3(v.x, 0, v.z).normalized() * 0.9 + Vector3(0, 0.62, 0)).normalized())
				st.add_vertex(v)
	st.index() # or the trunk, which has an index, would hide everything above
	st.append_from(MeshKit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0.2, 0)]), PackedFloat32Array([0.013, 0.010]), 5), 0, Transform3D.IDENTITY)
	return st.commit()


func _town_trees() -> void:
	var bark := town.shader("snowy", {"base": Color(0.12, 0.10, 0.09), "cover": 0.35, "noise": town.noise})
	var places := [[], [], [], []]
	_along(false, Vector2(7, 30), func(road: TownPlan.Road, u: float, side: float) -> void:
		var at := road.track.beside(u, side * (road.half + rng.randf_range(6.2, 10.7)))
		var size := rng.randf_range(0.8, 1.45)
		if _built(at) and plan.edge(at) > 5.8 and _is_free(at):
			places[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), _spot(at, FLOOR_SNOW))))
	for kind in 4:
		bare_trees(rng.randf_range(4.2, 6.0), bark, places[kind])


func _forest() -> void:
	var needles := town.shader("snowy", {"base": Color(0.012, 0.030, 0.018), "cover": 0.62, "ragged": 1.5, "noise": town.noise})
	var birch := town.shader("snowy", {"base": Color(0.42, 0.41, 0.38), "cover": 0.35, "noise": town.noise})
	var spruces := [[], [], []]
	var thin := [[], [], []] # simpler ones, for behind the front rows
	var birches := [[], []]
	for road in streets:
		var u := 0.0
		while u < road.track.length:
			for side: float in [-1.0, 1.0]:
				for deep in 2:
					var out := rng.randf_range(4.2, 9.0) if deep == 0 else 9.0 + pow(rng.randf(), 1.3) * 34.0
					var at := road.track.beside(u + rng.randf_range(-2.0, 2.0), side * (road.half + out))
					var where := zone(at)
					var chance: float = {"forest": 0.75, "dacha": 0.10, "works": 0.05}.get(where, 0.02)
					if rng.randf() > chance or plan.edge(at) < 4.0 or not _is_free(at):
						continue
					var turned := Basis(Vector3.UP, rng.randf() * TAU)
					var spot := _spot(at, 0.25)
					if rng.randf() < 0.16:
						birches[rng.randi() % 2].append(Transform3D(turned.scaled(Vector3.ONE * rng.randf_range(1.2, 1.9)), spot))
					else:
						var tall := rng.randf_range(7.0, 17.0) * (1.0 if deep else 0.8)
						(spruces if deep == 0 else thin)[rng.randi() % 3].append(Transform3D(turned.scaled(Vector3(tall * rng.randf_range(0.8, 1.1), tall, tall * rng.randf_range(0.8, 1.1))), spot))
			u += 2.6
	for kind in 3:
		town.scatter(_spruce(8, 9, 40 + kind), needles, spruces[kind], true, 190.0)
		town.scatter(_spruce(5, 6, 50 + kind), needles, thin[kind], false, 170.0)
	for kind in 2:
		bare_trees(rng.randf_range(5.0, 6.5), birch, birches[kind])


# --- Dachas ------------------------------------------------------------------------

func _roof(length: float, depth: float, rise: float) -> ArrayMesh:
	var x := length * 0.5 + 0.35
	var z := depth * 0.5 + 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var a := Vector3(-x * side, 0, z * side)
		var b := Vector3(x * side, 0, z * side)
		var c := Vector3(x * side, rise, 0)
		var e := Vector3(-x * side, rise, 0)
		for v: Vector3 in [a, c, b, a, e, c]:
			st.add_vertex(v)
		for v: Vector3 in [Vector3(x * side * 0.93, 0, z), Vector3(x * side * 0.93, rise, 0), Vector3(x * side * 0.93, 0, -z)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _dachas() -> void:
	var roof := _roof(6.4, 7.2, 2.6)
	var wood := [Color(0.13, 0.22, 0.16), Color(0.14, 0.20, 0.30), Color(0.38, 0.27, 0.12), Color(0.26, 0.10, 0.07), Color(0.32, 0.30, 0.26)]
	var gables := town.shader("snowy", {"base": Color(0.10, 0.08, 0.07), "cover": 0.80, "noise": town.noise})
	var panels := [[], [], [], []]
	var porches := []
	for road in streets:
		if road.kind.name != "lane":
			continue
		for side: float in [-1.0, 1.0]:
			var u := rng.randf_range(4.0, 14.0)
			while u < road.track.length:
				var place := _beside(road.track, u, side * (road.half + rng.randf_range(10.0, 15.0)), 0.2, PI * 0.5 * -side + rng.randf_range(-0.12, 0.12))
				if zone(Vector2(place.origin.x, place.origin.z)) == "dacha" and _claim(place, Vector2(4.0, 4.4), 6.0, 6.0):
					_house(place, 2, 1, 7.2, wood[rng.randi() % wood.size()], 0.42)
					MeshKit.add(town.home(place.origin), roof, gables, place * Transform3D(Basis.IDENTITY, Vector3(0, 3.35, 0))).visibility_range_end = 260.0
					if rng.randf() < 0.45:
						porches.append(place * Transform3D(Basis.IDENTITY, Vector3(1.1, 2.7, 4.1)))
				u += rng.randf_range(17.0, 30.0)
			# Fences of corrugated iron, each plot in its own colour.
			u = 1.3
			var colour := 0
			while u < road.track.length:
				var at := road.track.beside(u, side * (road.half + 3.2))
				if fmod(u, 23.0) < 2.6:
					colour = rng.randi() % 4
				elif plan.edge(at) > 2.9 and zone(at) == "dacha":
					panels[colour].append(_flat(at, Track.right_of(road.track.heading(u)), 0.95))
				u += 2.6
	for k in 4:
		var paint: Color = [Color(0.045, 0.12, 0.07), Color(0.16, 0.07, 0.05), Color(0.05, 0.08, 0.17), Color(0.20, 0.19, 0.17)][k]
		town.scatter(_fence(), Town.paint(paint, 0.5, 0.2), panels[k], true, 150.0)
		town.scatter(MeshKit.rounded_box(Vector3(2.64, 0.14, 0.2), 0.06, 2), snow, panels[k].map(func(p: Transform3D) -> Transform3D: return p * Transform3D(Basis.IDENTITY, Vector3(0, 0.99, 0))), false, 110.0)
	for porch: Transform3D in porches:
		town.omni(porch.origin, Color(1.0, 0.72, 0.42), 4.0, 9.0, 90.0)
	town.scatter(MeshKit.rounded_box(Vector3(0.14, 0.18, 0.14), 0.05, 2), Town.glowing(Color(1.0, 0.72, 0.42), 14.0), porches, false, 160.0)
	town.halo(porches, Color(1.0, 0.72, 0.42), 1.4, 0.8)


func _fence() -> ArrayMesh:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in 53:
		var x := -1.3 + 2.6 * i / 52.0
		var z := 0.022 * clampf(sin(x * TAU / 0.2) * 1.8, -1.0, 1.0)
		low.append(Vector3(x, -0.95, z))
		high.append(Vector3(x, 0.95, z))
	return MeshKit.skin([high, low])


# --- Garages -----------------------------------------------------------------------

func _garages() -> void:
	var boxes := []
	var roofs := []
	var doors := [[], [], [], [], []]
	for road in streets:
		if road.kind.name != "alley":
			continue
		for side: float in [-1.0, 1.0]:
			var u := 1.6
			while u < road.track.length:
				var place := _beside(road.track, u, side * (road.half + 4.3), 0.0, PI * 0.5 * -side)
				u += 3.2
				if zone(Vector2(place.origin.x, place.origin.z)) != "garages" or not _claim(place, Vector2(1.55, 3.0), 1.0, 0.0):
					continue
				boxes.append(place * Transform3D(Basis.IDENTITY, Vector3(0, 1.25, 0)))
				roofs.append(place * Transform3D(Basis.IDENTITY, Vector3(0, 2.62, 0)))
				doors[rng.randi() % 5].append(place * Transform3D(Basis.IDENTITY, Vector3(0, 1.12, 3.03)))
	town.scatter(MeshKit.rounded_box(Vector3(3.18, 2.5, 6.0), 0.02, 1), Town.paint(Color(0.21, 0.17, 0.15), 0.9), boxes, true, 220.0)
	town.scatter(MeshKit.rounded_box(Vector3(3.3, 0.34, 6.3), 0.14, 2), snow, roofs, false, 220.0)
	var door := MeshKit.rounded_box(Vector3(2.6, 2.15, 0.05), 0.02, 1)
	for k in 5:
		town.scatter(door, Town.paint([Color(0.06, 0.13, 0.08), Color(0.19, 0.045, 0.03), Color(0.07, 0.10, 0.17), Color(0.17, 0.17, 0.17), Color(0.13, 0.08, 0.04)][k], 0.45, 0.3), doors[k], false, 160.0)


# --- Landmarks ---------------------------------------------------------------------

## Each landmark in the map file names one of these.
func _landmarks() -> void:
	var known := {"new_year_tree": _new_year_tree, "supermarket": _supermarket, "boiler_house": _boiler_house, "metro": _metro}
	for mark: Dictionary in plan.map.data.get("landmarks", []):
		var at := GameMap.spot(mark.at)
		if known.has(mark.what):
			known[mark.what].call(Transform3D(Basis(Vector3.UP, deg_to_rad(mark.get("turn", 0.0))), Vector3(at.x, 0, at.y)), mark)


func _supermarket(place: Transform3D, _mark: Dictionary) -> void:
	_claim(place, Vector2(46, 16), 3.0)
	var shell := Town.paint(Color(0.17, 0.18, 0.20), 0.6, 0.2)
	var parent := town.home(place.origin)
	MeshKit.add(parent, MeshKit.rounded_box(Vector3(90, 8, 30), 0.1), shell, place * Transform3D(Basis.IDENTITY, Vector3(0, 4, 0)))
	MeshKit.add(parent, MeshKit.rounded_box(Vector3(91, 0.6, 31), 0.25), snow, place * Transform3D(Basis.IDENTITY, Vector3(0, 8.1, 0)))
	var window := town.shader("shop_window", {"noise": town.noise, "pane": Vector2(5.2, 3.2)})
	for i in 14:
		MeshKit.add(parent, MeshKit.rounded_box(Vector3(5.2, 3.2, 0.05), 0.02), window, place * Transform3D(Basis.IDENTITY, Vector3(-39 + i * 6.0, 1.9, 15.04)), 1, false).set_instance_shader_parameter("shop", Vector3(3, 0, i * 6.0))
		if i % 2 == 0:
			town.omni(place * Vector3(-36 + i * 6.0, 2.6, 18.5), Color(1.0, 0.82, 0.6), 26.0, 20.0, 170.0)
	town.sign_text("УНИВЕРСАМ", place * Transform3D(Basis.IDENTITY, Vector3(0, 6.1, 15.3)), Color(1.0, 0.16, 0.08), 3.2)
	town.sign_text("24 ЧАСА", place * Transform3D(Basis.IDENTITY, Vector3(33, 6.0, 15.3)), Color(0.2, 0.9, 0.4), 1.5)
	for x: float in [-14.0, 0.0, 14.0]:
		town.omni(place * Vector3(x, 6.0, 20.0), Color(1.0, 0.16, 0.08), 60.0, 34.0, 190.0)


## With its two chimneys.
func _boiler_house(place: Transform3D, _mark: Dictionary) -> void:
	place.origin.y = 0.2
	_claim(place, Vector2(34, 14), 3.0)
	_house(place, 20, 5, 26.0, Color(0.30, 0.15, 0.10), 0.05)
	var red := Town.paint(Color(0.33, 0.04, 0.03), 0.9)
	var white := Town.paint(Color(0.45, 0.44, 0.42), 0.9)
	var warnings := []
	for x: float in [-14.0, 14.0]:
		for ring in 10:
			var low := ring * 7.0
			MeshKit.add(town.home(place.origin), MeshKit.tube(PackedVector3Array([Vector3(0, low, 0), Vector3(0, low + 7.0, 0)]), PackedFloat32Array([2.6 - ring * 0.13, 2.47 - ring * 0.13]), 20), red if ring % 2 else white, place * Transform3D(Basis.IDENTITY, Vector3(x, 0, -22)))
		for y: float in [35.0, 69.0]:
			for turn in 3:
				warnings.append(place * Transform3D(Basis.IDENTITY, Vector3(x, y, -22) + Vector3(2.5, 0, 0).rotated(Vector3.UP, turn * TAU / 3.0)))
		_steam(place * Vector3(x, 70.5, -22))
	town.halo(warnings, Color(1.0, 0.05, 0.02), 5.0, 2.2, null, 0.45)


## The way down to the metro.
func _metro(place: Transform3D, mark: Dictionary) -> void:
	place.origin.y = 0.1
	_claim(place, Vector2(4.5, 3.5), 2.0)
	var parent := town.home(place.origin)
	var shell := Town.paint(Color(0.17, 0.18, 0.20), 0.6, 0.2)
	var window := town.shader("shop_window", {"noise": town.noise, "pane": Vector2(1.6, 2.1)})
	MeshKit.add(parent, MeshKit.rounded_box(Vector3(8, 3.2, 5), 0.08), shell, place * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)))
	MeshKit.add(parent, MeshKit.rounded_box(Vector3(8.6, 0.4, 5.6), 0.18), snow, place * Transform3D(Basis.IDENTITY, Vector3(0, 3.35, 0)))
	for i in 4:
		MeshKit.add(parent, MeshKit.rounded_box(Vector3(1.6, 2.1, 0.05), 0.02), window, place * Transform3D(Basis.IDENTITY, Vector3(-2.7 + i * 1.8, 1.25, 2.54)), 1, false).set_instance_shader_parameter("shop", Vector3(7, 2, i * 1.8))
	town.sign_text(mark.text, place * Transform3D(Basis.IDENTITY, Vector3(0, 2.72, 2.6)), Color(0.8, 0.85, 1.0), 0.42)
	town.sign_text("М", place * Transform3D(Basis.IDENTITY, Vector3(0, 5.0, 2.0)), Color(1.0, 0.05, 0.03), 2.4)
	town.omni(place * Vector3(0, 4.4, 4.0), Color(1.0, 0.08, 0.05), 22.0, 18.0, 150.0)
	town.omni(place * Vector3(0, 1.8, 4.5), Color(1.0, 0.85, 0.65), 14.0, 13.0, 120.0)


func _new_year_tree(place: Transform3D, _mark: Dictionary) -> void:
	const TALL := 21.0
	var foot := place.origin + Vector3(0, 0.4, 0)
	var needles := town.shader("snowy", {"base": Color(0.010, 0.050, 0.022), "cover": 0.45, "ragged": 1.4, "noise": town.noise})
	MeshKit.add(town.home(foot), _spruce(13, 15, 99), needles, Transform3D(Basis.from_scale(Vector3(TALL * 1.25, TALL, TALL * 1.25)), foot))
	var colours := [Color(1.0, 0.62, 0.22), Color(0.25, 0.55, 1.0), Color(1.0, 0.12, 0.10), Color(0.25, 1.0, 0.42)]
	var bulbs := [[], [], [], []]
	for i in 420:
		var t := i / 420.0
		var y := 0.09 + 0.87 * t
		var a := t * TAU * 13.0 + i * 0.1
		var r := (0.205 * pow(1.0 - (y - 0.07) / 0.93, 0.85) + 0.022) * TALL * 1.25
		bulbs[i % 4].append(Transform3D(Basis.IDENTITY, foot + Vector3(cos(a) * r, y * TALL, sin(a) * r)))
	var ball := SphereMesh.new()
	ball.radius = 0.10
	ball.height = 0.20
	ball.radial_segments = 8
	ball.rings = 4
	for k in 4:
		town.scatter(ball, Town.glowing(colours[k], 16.0), bulbs[k], false)
		town.halo(bulbs[k], colours[k], 1.3, 0.7, null, 0.35 + 0.1 * k)
		town.omni(foot + Vector3(6.5, 4.0, 0).rotated(Vector3.UP, k * TAU / 4.0), colours[k], 55.0, 30.0, 200.0)
	var star := Transform3D(Basis.IDENTITY, foot + Vector3(0, TALL + 0.5, 0))
	MeshKit.add(town.home(foot), MeshKit.rounded_box(Vector3(0.9, 0.9, 0.9), 0.3), Town.glowing(Color(1.0, 0.1, 0.05), 20.0), star.rotated_local(Vector3(1, 0, 1).normalized(), 0.9), 1, false)
	town.halo([star], Color(1.0, 0.12, 0.05), 9.0, 1.3)


func _steam(at: Vector3) -> void:
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.8
	how.direction = Vector3(0.8, 1, 0.3)
	how.spread = 8.0
	how.initial_velocity_min = 3.0
	how.initial_velocity_max = 4.5
	how.gravity = Vector3(0.35, 0.02, 0.12)
	how.scale_min = 5.0
	how.scale_max = 9.0
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 3.0))
	var growing := CurveTexture.new()
	growing.curve = grow
	how.scale_curve = growing
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	how.color_ramp = fading
	var puff := QuadMesh.new()
	var soft := StandardMaterial3D.new()
	var round_one := GradientTexture2D.new()
	round_one.fill = GradientTexture2D.FILL_RADIAL
	round_one.fill_from = Vector2(0.5, 0.5)
	round_one.fill_to = Vector2(0.5, 0.0)
	round_one.gradient = Gradient.new()
	round_one.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.30), Color(1, 1, 1, 0)])
	soft.albedo_texture = round_one
	soft.albedo_color = Color(0.085, 0.060, 0.045) # lit from below by the whole town
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	soft.vertex_color_use_as_albedo = true
	soft.disable_fog = true
	puff.material = soft
	var plume := GPUParticles3D.new()
	plume.amount = 44
	plume.lifetime = 16.0
	plume.preprocess = 16.0
	plume.process_material = how
	plume.draw_pass_1 = puff
	plume.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(160, 100, 120))
	plume.position = at
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.home(at).add_child(plume)


# --- Along the streets ---------------------------------------------------------------

func _parked_cars() -> void:
	var kinds := Dresser.USUAL
	_along(true, Vector2(9, 66), func(road: TownPlan.Road, u: float, side: float) -> void:
		var at := road.track.beside(u, side * (road.half + rng.randf_range(4.2, 4.5)))
		if plan.edge(at) < 4.0 or not zone(at) in ["blocks", "works", "city"] or not _is_free(at):
			return
		if plan.network and (road.kind.name != "street" or absf(plan.climb(at).length()) > 0.03): # nobody parks on a big road
			return
		var snow := rng.randf_range(0.55, 1.0) if rng.randf() < 0.8 else 0.0 # the others were cleared today
		var place := _beside(road.track, u, side * (road.half + 4.35), 0.05, rng.randf_range(-0.05, 0.05) + (PI if side < 0 else 0.0))
		var kind := KitEscort.instead_of(kinds[rng.randi() % kinds.size()], hash(at))
		town.fleet(kind).parked(kind, place, {"seed": rng.randi(), "snow": snow}))


func _garlands() -> void:
	# New Year lights strung across the road.
	var colours := [Color(1.0, 0.62, 0.22), Color(0.25, 0.55, 1.0), Color(1.0, 0.12, 0.10), Color(0.25, 1.0, 0.42)]
	var bulbs := [[], [], [], []]
	var cable := Town.paint(Color(0.02, 0.02, 0.02), 0.8)
	for road in streets:
		if not road.kind.town:
			continue
		var wide := road.half + 3.05
		var u := 95.0
		while u < road.track.length - 40.0:
			if _built(road.track.at(u)) and not road.is_low(u) and plan.edge(road.track.beside(u, wide)) > 2.0 and plan.edge(road.track.beside(u, -wide)) > 2.0:
				for strand in 3:
					var path := PackedVector3Array()
					for i in 41:
						var t := i / 40.0
						var at := road.track.beside(u + strand * 4.5, lerpf(-wide, wide, t))
						path.append(_spot(at, 7.0 - 1.1 * sin(t * PI)))
						bulbs[i % 4 if strand != 1 else 0].append(Transform3D(Basis.IDENTITY, path[i] - Vector3(0, 0.07, 0)))
					MeshKit.add(town.home(path[20]), MeshKit.tube(path, PackedFloat32Array([0.008]), 4), cable, Transform3D.IDENTITY, 1, false).visibility_range_end = 60.0
				var middle := road.track.at(u + 4.5)
				town.omni(_spot(middle, 5.4), Color(1.0, 0.66, 0.40), 9.0, 16.0)
			u += rng.randf_range(210.0, 330.0)
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	bulb.radial_segments = 6
	bulb.rings = 3
	for i in 4:
		town.scatter(bulb, Town.glowing(colours[i], 14.0), bulbs[i], false, 150.0)
		town.halo(bulbs[i], colours[i], 0.55, 0.5)


func _kiosks() -> void:
	var signs := [["ЦВЕТЫ 24", Color(1.0, 0.16, 0.42)], ["ШАУРМА", Color(1.0, 0.24, 0.06)], ["АПТЕКА", Color(0.10, 1.0, 0.34)], ["ПРОДУКТЫ 24", Color(1.0, 0.20, 0.10)],
		["КОФЕ", Color(1.0, 0.62, 0.20)], ["РЕМОНТ ОБУВИ", Color(0.95, 0.75, 0.15)], ["ШИНОМОНТАЖ", Color(0.22, 0.5, 1.0)], ["ПИВО", Color(1.0, 0.5, 0.1)], ["ТЕЛЕФОНЫ", Color(0.3, 0.7, 1.0)], ["ХЛЕБ", Color(1.0, 0.8, 0.4)]]
	var shell := Town.paint(Color(0.16, 0.18, 0.20), 0.5, 0.2)
	var window := town.shader("shop_window", {"noise": town.noise})
	var hut := MeshKit.rounded_box(Vector3(5.2, 2.7, 2.6), 0.06, 2)
	var cap := MeshKit.rounded_box(Vector3(5.6, 0.34, 3.0), 0.15, 2)
	var pane := MeshKit.rounded_box(Vector3(1.42, 1.35, 0.05), 0.02, 1)
	var pick := [0]
	_along(false, Vector2(110, 250), func(road: TownPlan.Road, u: float, side: float) -> void:
		var place := _beside(road.track, u, side * (road.half + 7.75), 0.1, -PI * 0.5 * side)
		if not _built(Vector2(place.origin.x, place.origin.z)) or not _claim(place, Vector2(2.8, 1.5), 5.4, 1.0):
			return
		var what: Array = signs[pick[0] % signs.size()]
		pick[0] += 1
		var parent := town.home(place.origin)
		MeshKit.add(parent, hut, shell, place * Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0)))
		MeshKit.add(parent, cap, snow, place * Transform3D(Basis.IDENTITY, Vector3(0, 2.84, 0)))
		for i in 3:
			MeshKit.add(parent, pane, window, place * Transform3D(Basis.IDENTITY, Vector3(-1.6 + i * 1.6, 1.42, 1.31)), 1, false).set_instance_shader_parameter("shop", Vector3(pick[0], pick[0] + 2, i * 1.6))
		town.sign_text(what[0], place * Transform3D(Basis.IDENTITY, Vector3(0, 2.42, 1.38)), what[1], 0.52)
		town.omni(place * Vector3(0, 1.2, 2.6), Color(1.0, 0.82, 0.6), 15.0, 15.0)
		town.omni(place * Vector3(0, 2.5, 2.2), what[1], 9.0, 15.0))


var shelters := PackedVector2Array() # where it put them. Buses read the same places from `bus_stops` of the map, which bus_test.gd compares

func _bus_stops() -> void:
	var glass := Town.paint(Color(0.10, 0.12, 0.13), 0.1, 0.3)
	for road in streets:
		if not road.kind.town:
			continue
		var u := 60.0
		var side := 1.0
		while u < road.track.length:
			var place := _beside(road.track, u, side * (road.half + 4.6), 0.1, -PI * 0.5 * side)
			var place_u := u
			u += rng.randf_range(190.0, 300.0)
			side = -side
			if road.is_low(place_u) or not _built(Vector2(place.origin.x, place.origin.z)) or not _claim(place, Vector2(2.4, 0.9), 3.4, 1.0):
				continue
			shelters.append(Vector2(place.origin.x, place.origin.z))
			var parent := town.home(place.origin)
			MeshKit.add(parent, MeshKit.rounded_box(Vector3(4.6, 2.2, 0.06), 0.02, 1), glass, place * Transform3D(Basis.IDENTITY, Vector3(0, 1.3, -0.8)))
			MeshKit.add(parent, MeshKit.rounded_box(Vector3(4.9, 0.26, 2.0), 0.10, 2), snow, place * Transform3D(Basis.IDENTITY, Vector3(0, 2.52, 0)))
			# An advert lit from inside.
			var colour := Color.from_hsv(rng.randf(), 0.45, 1.0)
			MeshKit.add(parent, MeshKit.rounded_box(Vector3(0.12, 1.75, 1.2), 0.03, 1), Town.glowing(colour, 1.9), place * Transform3D(Basis.IDENTITY, Vector3(2.3, 1.35, 0)), 1, false)
			town.omni(place * Vector3(1.4, 1.5, 0.4), colour, 7.0, 9.0, 80.0)


func _wires() -> void:
	if city and not city.rules.get("wires", true):
		return
	var cable := Town.paint(Color(0.015, 0.015, 0.015), 0.8)
	for road in streets:
		var across: Array = [2.4, 1.7, -1.7, -2.4] if road.wires else ([road.half + 3.0] if road.kind.name in ["street", "lane"] else [])
		for d: float in across:
			var u := 0.0
			while u < road.track.length - 1.0:
				var path := PackedVector3Array()
				for k in 11:
					var at := road.track.beside(minf(u + k * 4.0, road.track.length), d)
					path.append(_spot(at, (6.1 if absf(d) < 3.0 else 7.6) - 0.5 * sin(k / 10.0 * PI) * float(absf(d) > 3.0)))
				if zone(road.track.at(u)) != "forest" and not road.is_low(u):
					MeshKit.add(town.home(path[5]), MeshKit.tube(path, PackedFloat32Array([0.012]), 3), cable, Transform3D.IDENTITY, 1, false).visibility_range_end = 90.0
				u += 40.0


## Traffic lights, which blink amber all night, and the names of the streets.
func _crossings() -> void:
	var poles := []
	var boxes := []
	var ambers := []
	var board := MeshKit.rounded_box(Vector3(2.1, 0.36, 0.04), 0.015, 1)
	var blue := town.shader("reflective", {"colour": Color(0.02, 0.09, 0.35)})
	for junction in plan.junctions:
		if not _built(junction.at):
			continue
		for arm: Array in junction.arms:
			var road: TownPlan.Road = plan.edges[arm[0]].road
			if not road.kind.town:
				continue
			# To the right of whoever drives up to the junction.
			var edge := plan.edges[arm[0]]
			if plan.network and (not _has_lights(junction.at) or edge.lanes[1 - arm[1]].is_empty()):
				continue
			var u: float = edge.from + edge.gaps.x - 1.0 if arm[1] == 0 else edge.to - edge.gaps.y + 1.0
			var side := -1.0 if arm[1] == 0 else 1.0
			var at := road.track.beside(u, side * (road.half + 1.0))
			for push in 10:
				if plan.edge(at) > 1.0:
					break
				at += plan.outward(at) * 0.6
			var foot := _flat(at, road.track.heading(u) * side)
			if city:
				city.traffic_light(road, u, side)
				continue
			poles.append(foot)
			boxes.append(foot * Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0.1)))
			ambers.append(foot * Transform3D(Basis.IDENTITY, Vector3(0, 3.5, 0.24)))
			for other: Array in junction.arms:
				var crossing: TownPlan.Road = plan.edges[other[0]].road
				if crossing != road and crossing.has_sign:
					var plate := foot * Transform3D(Basis.IDENTITY, Vector3(0, 4.5, 0.12))
					MeshKit.add(town.home(at_3d(at)), board, blue, plate, 1, false).visibility_range_end = 90.0
					town.sign_text(crossing.name, plate * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03)), Color(0.9, 0.92, 0.95), 0.20, false)
					break
	town.scatter(MeshKit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 4.8, 0)]), PackedFloat32Array([0.06]), 8), steel, poles, true, 160.0)
	town.scatter(MeshKit.rounded_box(Vector3(0.34, 0.95, 0.22), 0.05, 2), Town.paint(Color(0.02, 0.02, 0.02), 0.5), boxes, false, 160.0)
	town.halo(ambers, Color(1.0, 0.50, 0.05), 2.4, 1.5, null, 0.8)


## Real maps list where the traffic lights are.
func _has_lights(at: Vector2) -> bool:
	for pair: Array in plan.map.data.get("lights", []):
		if GameMap.spot(pair).distance_to(at) < 45.0:
			return true
	return false


func at_3d(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Reflecting posts along the forest road, and arrows at its bends.
func _markers() -> void:
	var stripes := Image.create(8, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 8:
			stripes.set_pixel(x, y, Color(0.75, 0.04, 0.02) if (y / 11) % 2 == 0 else Color(0.85, 0.85, 0.85))
	var post := town.shader("reflective", {"face": ImageTexture.create_from_image(stripes), "beam": 5.0})
	var arrows := Image.create(128, 48, true, Image.FORMAT_RGB8)
	for y in 48:
		for x in 128:
			arrows.set_pixel(x, y, Color(0.85, 0.85, 0.85) if (x + absi(y - 24)) % 43 < 20 else Color(0.75, 0.03, 0.02))
	arrows.generate_mipmaps()
	var chevron := town.shader("reflective", {"face": ImageTexture.create_from_image(arrows), "beam": 7.0})
	var posts := []
	var boards := []
	for road in streets:
		var u := 12.0
		var next_board := 0.0
		while u < road.track.length:
			if zone(road.track.at(u)) == "forest" or road.kind.name == "forest":
				for side: float in [-1.0, 1.0]:
					var at := road.track.beside(u, side * (road.half + 1.1))
					if plan.edge(at) > 0.8:
						posts.append(_flat(at, road.track.heading(u), 0.85))
				var bend := road.track.bend(u, 16.0)
				if absf(bend) > 1.0 / 85.0 and u >= next_board:
					# Stands on the outside of the bend, facing whoever comes.
					var out := signf(bend) # a left bend has its outside on the right
					for way: float in [-1.0, 1.0]:
						var at := road.track.beside(u + 7.0 * way, out * (road.half + 2.0))
						if plan.edge(at) > 1.4:
							# The arrows point into the bend: left for a driver who sees a left bend.
							var points_left := (bend > 0.0) == (way > 0.0)
							var face := _flat(at, road.track.heading(u + 7.0 * way) * way, 1.45)
							boards.append(face * Transform3D(Basis.from_scale(Vector3(-1.0 if points_left else 1.0, 1, 1)), Vector3.ZERO))
					next_board = u + 22.0
			u += 24.0 if road.kind.name == "forest" else 40.0
	town.scatter(MeshKit.flat(Vector3(-0.05, 0.75, 0), Vector3(0.05, 0.75, 0), Vector3(0.05, -0.75, 0), Vector3(-0.05, -0.75, 0)), post, posts, false, 190.0)
	town.scatter(MeshKit.flat(Vector3(-0.95, 0.36, 0), Vector3(0.95, 0.36, 0), Vector3(0.95, -0.36, 0), Vector3(-0.95, -0.36, 0)), chevron, boards, false, 220.0)
