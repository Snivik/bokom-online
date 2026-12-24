class_name Street
extends Node3D
## One snowy Moscow street, built from code. `s` is metres along the road,
## `d` is metres to the right of its centre line.
##
## The street repeats every LENGTH metres. It is built once, in segments, and
## `follow` moves whole segments so there is always street around the driver.

const LENGTH := 1000.0 # shaders rely on this being 1000: their patterns repeat with it
const SEGMENTS := 5
const SODIUM := Color(1.0, 0.54, 0.19)
const WHITE_LED := Color(0.74, 0.86, 1.0)
const LAMP_HEIGHT := 8.6
const LAMP_ENERGY := 150.0

var lamps: Array[Vector3] = []
var lamp_colours: Array[Color] = []
var noise: NoiseTexture2D
var plates: Texture2D
var rng := RandomNumberGenerator.new()
var segments: Array[Node3D] = []
var puddles: Array[Dictionary] = [] # s, d, long, wide (half sizes in metres), deep (0 to 1)
var _puddles_near := {} # the same puddles, looked up by every ten metres of road


func centre(s: float) -> Vector3:
	return Vector3(20.0 * sin(s * TAU * 2.0 / LENGTH) + 4.5 * sin(s * TAU * 4.0 / LENGTH), 0.0, -s)


func forward(s: float) -> Vector3:
	return (centre(s + 0.5) - centre(s - 0.5)).normalized()


func at(s: float, d: float, y := 0.0) -> Vector3:
	return centre(s) + forward(s).cross(Vector3.UP) * d + Vector3(0, y, 0)


## Placement on the road: -Z points along it, +X to the right.
func frame(s: float, d: float, y := 0.0, turn := 0.0) -> Transform3D:
	return Transform3D(Basis.looking_at(forward(s)) * Basis(Vector3.UP, turn), at(s, d, y))


func bend(s: float) -> float:
	return forward(s - 2.0).signed_angle_to(forward(s + 2.0), Vector3.UP) / 4.0


## Where a point lies along (x) and across (y) the street.
func locate(point: Vector3) -> Vector2:
	var s := -point.z
	for i in 4:
		var along := centre(s + 0.5) - centre(s - 0.5)
		s += (point - centre(s)).dot(along) / along.length_squared()
	return Vector2(s, (point - centre(s)).dot(forward(s).cross(Vector3.UP)))


func _init() -> void:
	rng.seed = 7
	noise = NoiseTexture2D.new()
	noise.width = 512
	noise.height = 512
	noise.seamless = true
	noise.generate_mipmaps = true
	var source := FastNoiseLite.new()
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 0.012
	source.fractal_octaves = 6
	noise.noise = source
	_place_puddles()


## Salted slush collects in the wheel tracks and in holes nobody has mended.
func _place_puddles() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 2105
	var s := 45.0
	while s < LENGTH - 20.0:
		var hole := dice.randf() < 0.35 # short and deep, or long and shallow
		var puddle := {"s": s, "d": (1.0 if dice.randf() < 0.5 else -1.0) * (2.05 + (0.76 if dice.randf() < 0.5 else -0.76) + dice.randf_range(-0.15, 0.15)),
			"long": dice.randf_range(0.7, 1.1) if hole else dice.randf_range(1.8, 4.2), "wide": dice.randf_range(0.42, 0.55) if hole else dice.randf_range(0.45, 0.85),
			"deep": dice.randf_range(0.8, 1.0) if hole else dice.randf_range(0.35, 0.6), "hole": hole}
		puddles.append(puddle)
		for cell in range(int((s - puddle.long) / 10.0), int((s + puddle.long) / 10.0) + 1):
			_puddles_near.get_or_add(cell, []).append(puddle)
		s += dice.randf_range(22.0, 62.0)


## How deep the slush is at a spot, 0 to 1.
func puddle_at(s: float, d: float) -> float:
	var here := fposmod(s, LENGTH)
	var deepest := 0.0
	for puddle: Dictionary in _puddles_near.get(int(here / 10.0), []):
		var along: float = (here - puddle.s) / puddle.long
		var across: float = (d - puddle.d) / puddle.wide
		var inside := 1.0 - along * along - across * across
		if inside > 0.0:
			deepest = maxf(deepest, puddle.deep * minf(inside * 2.5, 1.0))
	return deepest


## The puddles as a picture for the road shader: across the road by along it.
func _puddle_map() -> ImageTexture:
	const WIDE := 64
	const LONG := 4096
	var image := Image.create(WIDE, LONG, false, Image.FORMAT_L8)
	for puddle in puddles:
		for y in range(int((puddle.s - puddle.long * 1.4) / LENGTH * LONG), int((puddle.s + puddle.long * 1.4) / LENGTH * LONG) + 1):
			for x in range(int((puddle.d - puddle.wide * 1.4 + 6.0) / 12.0 * WIDE), int((puddle.d + puddle.wide * 1.4 + 6.0) / 12.0 * WIDE) + 1):
				var along: float = ((y + 0.5) / LONG * LENGTH - puddle.s) / puddle.long
				var across: float = ((x + 0.5) / WIDE * 12.0 - 6.0 - puddle.d) / puddle.wide
				var value := clampf(1.3 - along * along - across * across, 0.0, 1.0) # a little more than the puddle, for soft edges
				if value > 0.0 and x >= 0 and x < WIDE:
					image.set_pixel(x, y, Color(maxf(value, image.get_pixel(x, y).r), 0, 0))
	return ImageTexture.create_from_image(image)


func _home(s: float) -> Node3D:
	return segments[clampi(int(floorf(s / LENGTH * SEGMENTS)), 0, SEGMENTS - 1)]


## Like MeshKit.scatter, but split by segment so far ones can be skipped.
func _scatter(mesh: Mesh, material: Material, places: Array, shadows := true) -> void:
	var groups := {}
	for place: Transform3D in places:
		groups.get_or_add(_home(-place.origin.z), []).append(place)
	for home: Node3D in groups:
		MeshKit.scatter(home, mesh, material, groups[home], shadows)


## Keep the nearest copy of every segment around position `s`.
func follow(s: float) -> void:
	for i in SEGMENTS:
		var middle := (i + 0.5) * LENGTH / SEGMENTS
		segments[i].position.z = -roundf((s - middle) / LENGTH) * LENGTH


## The copy of a lamp nearest to a point.
func nearest_copy(lamp: Vector3, z: float) -> Vector3:
	return Vector3(lamp.x, lamp.y, lamp.z + roundf((z - lamp.z) / LENGTH) * LENGTH)


func build() -> void:
	for i in SEGMENTS:
		var segment := Node3D.new()
		add_child(segment)
		segments.append(segment)
	plates = preload("res://car/plates.gd").new().texture(self, preload("res://car/plates.gd").SIZE)
	_ground()
	_lamps()
	_buildings()
	_trees()
	_parked_cars()
	_garlands()
	_kiosks()
	_wires()


func shader(path: String, values := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % path)
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func paint(colour: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func glowing(colour: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK
	m.emission_enabled = true
	m.emission = colour
	m.emission_energy_multiplier = energy
	return m


func _ground() -> void:
	var lumps := FastNoiseLite.new()
	lumps.frequency = 0.23
	lumps.fractal_octaves = 4
	var columns := PackedFloat32Array()
	for d: float in [-70, -45, -30, -22, -17, -14, -12, -11, -10.4]:
		columns.append(d)
	var d := -10.0
	while d <= 10.01:
		columns.append(d)
		d += 0.25 if absf(d) > 4.4 and absf(d) < 8.4 else 0.4
	for far: float in [10.4, 11, 12, 14, 17, 22, 30, 45, 70]:
		columns.append(far)
	var material := shader("ground", {"noise": noise, "puddles": _puddle_map()})
	# Split into chunks so far ones can be skipped.
	var step := 0.8
	var chunk := 40.0
	var from := 0.0
	while from < LENGTH - 0.01:
		var rows := []
		var uvs := []
		var s := from
		while s <= from + chunk + 0.01:
			var row := PackedVector3Array()
			var uv := PackedVector2Array()
			for c in columns:
				row.append(at(s, c, _height(c, s, lumps)))
				uv.append(Vector2(c, s))
			rows.append(row)
			uvs.append(uv)
			s += step
		MeshKit.add(_home(from + 1.0), MeshKit.skin(rows, uvs), material)
		from += chunk


func _height(d: float, s: float, lumps: FastNoiseLite) -> float:
	var a := absf(d)
	var n := lumps.get_noise_2d(d * 1.6, s)
	if s > LENGTH - 40.0: # blend into the start, so the loop has no step
		n = lerpf(n, lumps.get_noise_2d(d * 1.6, s - LENGTH), smoothstep(LENGTH - 40.0, LENGTH, s))
	var bank := smoothstep(4.9, 6.1, a) * (1.0 - smoothstep(6.5, 7.9, a))
	var h := bank * (0.62 + 0.55 * n + 0.22 * sin(s * TAU * 21.0 / LENGTH + signf(d)))
	h += smoothstep(7.4, 7.9, a) * 0.10
	h += smoothstep(10.3, 12.5, a) * (0.32 + 0.35 * n)
	return maxf(h, 0.0) + (0.012 * n if a < 5.0 else 0.0)


func _lamps() -> void:
	var pole := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 4, 0), Vector3(0, 7.9, 0), Vector3(-0.25, 8.45, 0), Vector3(-0.9, 8.72, 0), Vector3(-2.0, 8.78, 0)])
	var pole_mesh := MeshKit.tube(pole, PackedFloat32Array([0.13, 0.10, 0.075, 0.055, 0.045, 0.04]), 10)
	var head_mesh := MeshKit.rounded_box(Vector3(0.78, 0.17, 0.30), 0.07)
	var lens_mesh := MeshKit.rounded_box(Vector3(0.50, 0.07, 0.22), 0.034)
	var steel := paint(Color(0.20, 0.21, 0.22), 0.55, 0.6)
	var poles := []
	var heads := []
	var lenses := [[], []]
	var s := 10.0
	var count := 0
	var side := 1.0
	var dead := [6, 13, 14, 21]
	while s < LENGTH:
		var foot := frame(s, 7.9 * side, 0.0, 0.0 if side > 0 else PI)
		poles.append(foot)
		heads.append(foot * Transform3D(Basis.IDENTITY, Vector3(-2.2, 8.80, 0)))
		var bulb := foot * Transform3D(Basis.IDENTITY, Vector3(-2.2, 8.71, 0))
		# Moscow is swapping sodium for white LED, a few lamps at a time.
		var kind := 1 if count % 25 in [8, 9, 18] else 0
		if count in dead:
			count += 1
			s += 40.0
			side = -side
			continue
		var colour: Color = [SODIUM, WHITE_LED][kind]
		count += 1
		lenses[kind].append(bulb)
		lamps.append(bulb.origin)
		lamp_colours.append(colour)
		var light := SpotLight3D.new()
		light.transform = Transform3D(Basis.looking_at(Vector3.DOWN, forward(s)), bulb.origin - Vector3(0, 0.08, 0))
		light.light_color = colour
		light.light_energy = LAMP_ENERGY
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
		_home(s).add_child(light)
		s += 40.0
		side = -side
	_scatter(pole_mesh, steel, poles)
	_scatter(head_mesh, steel, heads, false)
	for kind in 2:
		var colour: Color = [SODIUM, WHITE_LED][kind]
		_scatter(lens_mesh, glowing(colour, 26.0), lenses[kind], false)
		halo(lenses[kind], colour, 5.2, 0.55)


## Soft round glows that stand in for light scattered by snowy air.
func halo(places: Array, colour: Color, size: float, strength: float, parent: Node3D = null) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := shader("halo", {"colour": colour, "strength": strength})
	if parent:
		MeshKit.scatter(parent, quad, material, places, false)
	else:
		_scatter(quad, material, places, false)


func _wall_mesh(length: float, height: float, depth: float) -> ArrayMesh:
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
		var normal := Vector3.UP.cross(b - a).normalized() * -1.0
		normal = (b - a).cross(Vector3.UP).normalized()
		var up := Vector3(0, height, 0)
		for v: Array in [[a, 0.0, 0.0], [a + up, 0.0, height], [b + up, wide, height], [a, 0.0, 0.0], [b + up, wide, height], [b, wide, 0.0]]:
			st.set_normal(normal)
			st.set_tangent(Plane((b - a).normalized(), -1.0))
			st.set_uv(Vector2(run + float(v[1]), float(v[2])))
			st.add_vertex(v[0])
		run += ceilf(wide / 3.2) * 3.2 + 32.0
	return st.commit()


func _buildings() -> void:
	var facade := shader("facade", {"noise": noise})
	var snow := paint(Color(0.72, 0.74, 0.79), 0.9)
	var tints := [Color(0.50, 0.49, 0.46), Color(0.47, 0.40, 0.33), Color(0.42, 0.46, 0.50), Color(0.55, 0.50, 0.40), Color(0.44, 0.30, 0.24)]
	for side: float in [-1.0, 1.0]:
		var s := 0.0
		while true:
			var floors: int = [5, 9, 9, 9, 12, 16][rng.randi() % 6]
			var bays := rng.randi_range(7, 20) if floors < 12 else rng.randi_range(6, 9)
			var length := bays * 3.2
			if s + length > LENGTH:
				break
			var setback := rng.randf_range(17.0, 24.0) + (4.0 if floors > 9 else 0.0)
			var height := floors * 2.8 + 0.5
			var mid := s + length * 0.5
			var place := frame(mid, side * (setback + 6.4), 0.35, PI * 0.5 * -side)
			var home := _home(mid)
			var node := MeshKit.add(home, _wall_mesh(length, height, 12.8), facade, place)
			node.set_instance_shader_parameter("seed", rng.randf() * 90.0)
			node.set_instance_shader_parameter("tint", tints[rng.randi() % tints.size()])
			node.set_instance_shader_parameter("lit_share", rng.randf_range(0.06, 0.17))
			MeshKit.add(home, MeshKit.rounded_box(Vector3(length + 0.7, 0.55, 13.5), 0.22), snow, place * Transform3D(Basis.IDENTITY, Vector3(0, height + 0.2, 0)))
			if floors >= 12:
				halo([place * Transform3D(Basis.IDENTITY, Vector3(0, height + 2.4, 0))], Color(1.0, 0.06, 0.03), 2.6, 1.2)
			# Doorway lamps along the front.
			var doors := []
			for i in range(3, bays, 9):
				doors.append(place * Transform3D(Basis.IDENTITY, Vector3((i + 0.5) * 3.2 - length * 0.5, 3.0, 6.7)))
			for door: Transform3D in doors:
				MeshKit.add(home, MeshKit.rounded_box(Vector3(2.9, 0.16, 1.9), 0.06), snow, door * Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0.7)))
				var lamp := OmniLight3D.new()
				lamp.position = (door * Vector3(0, -0.25, 0.9))
				lamp.light_color = Color(1.0, 0.83, 0.62)
				lamp.light_energy = 5.0
				lamp.omni_range = 9.0
				lamp.omni_attenuation = 2.0
				lamp.light_cull_mask = 1
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 80.0
				lamp.distance_fade_length = 25.0
				home.add_child(lamp)
			halo(doors, Color(1.0, 0.8, 0.55), 1.5, 0.8)
			s += length + rng.randf_range(9.0, 26.0)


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


func _trees() -> void:
	var bark := shader("snowy", {"base": Color(0.12, 0.10, 0.09), "cover": 0.35, "noise": noise})
	for kind in 4:
		var parts := []
		_branch(parts, Vector3.ZERO, Vector3.UP, rng.randf_range(4.2, 6.0), 0.15, 3)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: Array in parts:
			st.append_from(MeshKit.tube(part[0], part[1], part[2]), 0, Transform3D.IDENTITY)
		var mesh := st.commit()
		var places := []
		for i in 46:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var size := rng.randf_range(0.8, 1.45)
			places.append(frame(rng.randf_range(0.0, LENGTH), side * rng.randf_range(11.0, 15.5), 0.1, rng.randf() * TAU) * Transform3D(Basis().scaled(Vector3.ONE * size), Vector3.ZERO))
		_scatter(mesh, bark, places)


func _parked_cars() -> void:
	var kinds := ["2105", "2108", "2101", "2105", "uaz452", "2101", "2105", "uaz469"]
	for k in 5:
		var s := 12.0 + k * 7.0
		while s < LENGTH - 6.0:
			var side := 1.0 if rng.randf() < 0.6 else -1.0
			var buried := rng.randf() < 0.8 # the others were cleared today
			var kit := CarKit.of(kinds[rng.randi() % kinds.size()], noise, plates, buried)
			var node := Node3D.new()
			node.transform = frame(s, side * rng.randf_range(9.0, 9.3), 0.05, rng.randf_range(-0.05, 0.05) + (PI if side < 0 else 0.0))
			_home(s).add_child(node)
			kit.assemble(node, CarKit.PAINTS[rng.randi() % CarKit.PAINTS.size()], rng.randf(), not buried, 130.0)
			s += rng.randf_range(26.0, 70.0)


func _garlands() -> void:
	# New Year lights strung across the road.
	var colours := [Color(1.0, 0.62, 0.22), Color(0.25, 0.55, 1.0), Color(1.0, 0.12, 0.10), Color(0.25, 1.0, 0.42)]
	var bulbs := [[], [], [], []]
	var s := 100.0
	var cable := paint(Color(0.02, 0.02, 0.02), 0.8)
	while s < LENGTH:
		for strand in 3:
			var here := s + strand * 4.5
			var path := PackedVector3Array()
			for i in 41:
				var t := i / 40.0
				path.append(at(here, lerpf(-7.9, 7.9, t), 7.0 - 1.1 * sin(t * PI)))
				bulbs[i % 4 if strand != 1 else 0].append(Transform3D(Basis.IDENTITY, path[i] - Vector3(0, 0.07, 0)))
			MeshKit.add(_home(s), MeshKit.tube(path, PackedFloat32Array([0.008]), 4), cable, Transform3D.IDENTITY, 1, false)
		var spill := OmniLight3D.new()
		spill.position = at(s + 4.5, 0.0, 5.4)
		spill.light_color = Color(1.0, 0.66, 0.40)
		spill.light_energy = 9.0
		spill.omni_attenuation = 2.0
		spill.omni_range = 16.0
		spill.light_cull_mask = 1
		_home(s).add_child(spill)
		s += 220.0
	var bulb := SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.07
	bulb.radial_segments = 8
	bulb.rings = 4
	for i in 4:
		_scatter(bulb, glowing(colours[i], 14.0), bulbs[i], false)
		halo(bulbs[i], colours[i], 0.55, 0.5)


func sign_text(text: String, place: Transform3D, colour: Color, size: float) -> void:
	var label := Label3D.new()
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Arial Black", "Helvetica Neue", "Arial"])
	face.font_weight = 800
	label.font = face
	label.text = text
	label.font_size = 160
	label.pixel_size = size / 160.0
	label.modulate = Color(colour.r * 2.4 + 0.25, colour.g * 2.4 + 0.25, colour.b * 2.4 + 0.25)
	label.outline_size = 0
	label.shaded = false
	label.transform = place
	_home(-place.origin.z).add_child(label)


func _kiosks() -> void:
	var stops := [[62.0, 1.0, "ЦВЕТЫ 24", Color(1.0, 0.16, 0.42)], [176.0, -1.0, "ШАУРМА", Color(1.0, 0.24, 0.06)], [262.0, 1.0, "АПТЕКА", Color(0.10, 1.0, 0.34)],
		[388.0, 1.0, "ПРОДУКТЫ 24", Color(1.0, 0.20, 0.10)], [505.0, -1.0, "КОФЕ", Color(1.0, 0.62, 0.20)], [610.0, 1.0, "ЦВЕТЫ", Color(1.0, 0.16, 0.42)],
		[742.0, -1.0, "АПТЕКА", Color(0.10, 1.0, 0.34)], [850.0, 1.0, "ШИНОМОНТАЖ", Color(0.22, 0.5, 1.0)]]
	var shell := paint(Color(0.16, 0.18, 0.20), 0.5, 0.2)
	var snow := paint(Color(0.74, 0.76, 0.81), 0.9)
	var window := shader("shop_window", {"noise": noise})
	for stop: Array in stops:
		var side: float = stop[1]
		var place := frame(stop[0], side * 12.6, 0.1, -PI * 0.5 * side)
		var home := _home(stop[0])
		MeshKit.add(home, MeshKit.rounded_box(Vector3(5.2, 2.7, 2.6), 0.06), shell, place * Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0)))
		MeshKit.add(home, MeshKit.rounded_box(Vector3(5.6, 0.34, 3.0), 0.15), snow, place * Transform3D(Basis.IDENTITY, Vector3(0, 2.84, 0)))
		for i in 3:
			MeshKit.add(home, MeshKit.rounded_box(Vector3(1.42, 1.35, 0.05), 0.02), window, place * Transform3D(Basis.IDENTITY, Vector3(-1.6 + i * 1.6, 1.42, 1.31)), 1, false)
		sign_text(stop[2], place * Transform3D(Basis.IDENTITY, Vector3(0, 2.42, 1.38)), stop[3], 0.52)
		for part: Array in [[Color(1.0, 0.82, 0.6), 15.0, 1.2, 2.6], [stop[3], 9.0, 2.5, 2.2]]:
			var light := OmniLight3D.new()
			light.position = place * Vector3(0, part[2], part[3])
			light.light_color = part[0]
			light.light_energy = part[1]
			light.omni_range = 15.0
			light.omni_attenuation = 2.0
			light.light_cull_mask = 1
			light.distance_fade_enabled = true
			light.distance_fade_begin = 100.0
			light.distance_fade_length = 30.0
			home.add_child(light)


func _wires() -> void:
	var cable := paint(Color(0.015, 0.015, 0.015), 0.8)
	for i in SEGMENTS:
		for d: float in [-2.4, -1.7, 1.7, 2.4]:
			var path := PackedVector3Array()
			for k in 41:
				var s := (i + k / 40.0) * LENGTH / SEGMENTS
				path.append(at(s, d, 6.1 + 0.05 * sin(s * TAU * 52.0 / LENGTH)))
			MeshKit.add(segments[i], MeshKit.tube(path, PackedFloat32Array([0.012]), 4), cable, Transform3D.IDENTITY, 1, false)
