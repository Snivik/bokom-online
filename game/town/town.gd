class_name Town
extends Node3D
## The town as you see it: ground, lamps and shared materials. Where things are
## comes from TownPlan; what stands beside the roads is put there by Scenery.

const SODIUM := Color(1.0, 0.54, 0.19)
const WHITE_LED := Color(0.74, 0.86, 1.0)
const LAMP_ENERGY := 150.0
const CELL := 64.0 # scattered things are grouped by this, so far ones can be skipped
const FINEST := 16.0 # size of the smallest ground tiles, metres
const LARGEST := 256.0

var plan: TownPlan
var noise: NoiseTexture2D
var plates: Texture2D
var lamps: Array[Vector3] = []
var lamp_colours: Array[Color] = []
var rng := RandomNumberGenerator.new()

var _lamps_in := {} # CELL cell -> lamp numbers
var _cells := {} # CELL cell -> Node3D
var _ground: ShaderMaterial
var _tile: ArrayMesh
var _tiles := {} # (x, z, size) -> MeshInstance3D
var _spare: Array[MeshInstance3D] = []
var _tiled_at := Vector2.INF


func _init(on: TownPlan) -> void:
	plan = on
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


## Build everything. `progress` is called between steps with a share from 0 to 1 and may wait for a frame.
func build(progress := Callable()) -> void:
	plates = preload("res://car/plates.gd").new().texture(self, preload("res://car/plates.gd").SIZE)
	_make_ground()
	var scenery := Scenery.new(self)
	var steps := scenery.steps()
	for i in steps.size():
		if progress:
			await progress.call(float(i) / steps.size())
		steps[i].call()


# --- Ground -----------------------------------------------------------------

func _make_ground() -> void:
	var pictures := plan.puddle_pictures()
	_ground = shader("ground", {"noise": noise, "map": ImageTexture.create_from_image(plan.picture),
		"puddle_where": ImageTexture.create_from_image(pictures[0]), "puddle_how": ImageTexture.create_from_image(pictures[1]), "size": Vector2(plan.size)})
	var half := PackedFloat32Array()
	var lanes := PackedVector3Array()
	var wear := PackedFloat32Array()
	var bank := PackedFloat32Array()
	for i in RoadKind.MOST:
		var kind := plan.kinds[mini(i, plan.kinds.size() - 1)]
		half.append(kind.half)
		lanes.append(kind.track_places())
		wear.append(kind.wear)
		bank.append(kind.bank)
	for pair: Array in [["half_wide", half], ["lane_at", lanes], ["wear_of", wear], ["bank_of", bank]]:
		_ground.set_shader_parameter(pair[0], pair[1])
	# One flat tile for all sizes; the shader lifts it. A skirt hangs from its rim.
	const N := 48
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for z in range(-1, N + 2):
		for x in range(-1, N + 2):
			var rim := x < 0 or z < 0 or x > N or z > N
			points.append(Vector3(clampi(x, 0, N) / float(N), -0.5 if rim else 0.0, clampi(z, 0, N) / float(N)))
	for z in N + 2:
		for x in N + 2:
			var i := z * (N + 3) + x
			order.append_array([i, i + 1, i + N + 3, i + 1, i + N + 4, i + N + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	_tile = ArrayMesh.new()
	_tile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tile.custom_aabb = AABB(Vector3(0, -0.6, 0), Vector3(1, 2.8, 1))


## Lay fine tiles near the driver and coarse ones far away.
func follow(eye: Vector3) -> void:
	var here := Vector2(eye.x, eye.z)
	if here.distance_to(_tiled_at) < 3.0:
		return
	_tiled_at = here
	var wanted := {}
	var from := Vector2i(((here - Vector2.ONE * 450.0) / LARGEST).floor())
	var to := Vector2i(((here + Vector2.ONE * 450.0) / LARGEST).floor())
	for z in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			_divide(Vector2(x, z) * LARGEST, LARGEST, here, wanted)
	for key: Vector3 in _tiles.keys():
		if not wanted.has(key):
			_tiles[key].visible = false
			_spare.append(_tiles[key])
			_tiles.erase(key)
	for key: Vector3 in wanted:
		if _tiles.has(key):
			continue
		var node: MeshInstance3D
		if _spare.is_empty():
			node = MeshInstance3D.new()
			node.mesh = _tile
			node.material_override = _ground
			add_child(node)
		else:
			node = _spare.pop_back()
			node.visible = true
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.z <= FINEST * 2.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.transform = Transform3D(Basis.from_scale(Vector3(key.z, 1.0, key.z)), Vector3(key.x, 0.0, key.y))
		_tiles[key] = node


func _divide(corner: Vector2, size: float, here: Vector2, wanted: Dictionary) -> void:
	var away := (here - corner - Vector2.ONE * size * 0.5).abs() - Vector2.ONE * size * 0.5
	if maxf(away.x, away.y) > 450.0:
		return
	if size > FINEST and maxf(away.x, away.y) < size * 0.9:
		for quarter: Vector2 in [Vector2.ZERO, Vector2(0.5, 0), Vector2(0, 0.5), Vector2(0.5, 0.5)]:
			_divide(corner + quarter * size, size * 0.5, here, wanted)
	else:
		wanted[Vector3(corner.x, corner.y, size)] = true


# --- Lamps --------------------------------------------------------------------

func add_lamp(bulb: Vector3, colour: Color) -> void:
	_lamps_in.get_or_add(Vector2i((Vector2(bulb.x, bulb.z) / CELL).floor()), []).append(lamps.size())
	lamps.append(bulb)
	lamp_colours.append(colour)


## Numbers of the lamps within about 130 m.
func lamps_near(at: Vector3) -> Array:
	var found := []
	var cell := Vector2i((Vector2(at.x, at.z) / CELL).floor())
	for y in range(-2, 3):
		for x in range(-2, 3):
			found.append_array(_lamps_in.get(cell + Vector2i(x, y), []))
	return found


# --- Helpers for everything that stands in the town ---------------------------

func home(at: Vector3) -> Node3D:
	var cell := Vector2i((Vector2(at.x, at.z) / CELL).floor())
	if not _cells.has(cell):
		var node := Node3D.new()
		add_child(node)
		_cells[cell] = node
	return _cells[cell]


## Many copies of a mesh, grouped so that far ones can be skipped.
func scatter(mesh: Mesh, material: Material, places: Array, shadows := true, seen_from := 0.0) -> void:
	var groups := {}
	for place: Transform3D in places:
		groups.get_or_add(home(place.origin), []).append(place)
	for parent: Node3D in groups:
		MeshKit.scatter(parent, mesh, material, groups[parent], shadows).visibility_range_end = seen_from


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


## Soft round glows that stand in for light scattered by snowy air.
func halo(places: Array, colour: Color, size: float, strength: float, parent: Node3D = null, blink := 0.0) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := shader("halo", {"colour": colour, "strength": strength, "blink": blink})
	if parent:
		MeshKit.scatter(parent, quad, material, places, false)
	else:
		scatter(quad, material, places, false)


func sign_text(text: String, place: Transform3D, colour: Color, size: float, glow := true) -> Label3D:
	var label := Label3D.new()
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Arial Black", "Helvetica Neue", "Arial"] if glow else ["Helvetica Neue", "Arial", "DejaVu Sans"])
	face.font_weight = 800 if glow else 600
	label.font = face
	label.text = text
	label.font_size = 160 if glow else 64
	label.pixel_size = size / label.font_size
	label.modulate = Color(colour.r * 2.4 + 0.25, colour.g * 2.4 + 0.25, colour.b * 2.4 + 0.25) if glow else colour
	label.outline_size = 0
	label.shaded = not glow
	label.transform = place
	label.visibility_range_end = 220.0 if glow else 70.0
	home(place.origin).add_child(label)
	return label


func omni(at: Vector3, colour: Color, energy: float, reach: float, seen_from := 100.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 2.0
	light.light_cull_mask = 1
	light.distance_fade_enabled = true
	light.distance_fade_begin = seen_from
	light.distance_fade_length = 30.0
	home(at).add_child(light)
	return light
