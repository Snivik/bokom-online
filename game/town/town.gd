class_name Town
extends Node3D
## The town as you see it: ground, lamps and shared materials. Where things are
## comes from TownPlan; what stands beside the roads is put there by Scenery.

const SODIUM := Color(1.0, 0.54, 0.19)
const WHITE_LED := Color(0.74, 0.86, 1.0)
const LAMP_ENERGY := 150.0
const FADES := 10.0 # metres before and after its distance in which a small thing fades in
const CELL := 64.0 # scattered things are grouped by this, so far ones can be skipped
const FINEST := 16.0 # size of the smallest ground tiles, metres
const LARGEST := 256.0
const ASPHALT := preload("res://textures/asphalt.png")
const ROAD_SIGNS := preload("res://textures/road_signs.png")

var plan: TownPlan
var noise: NoiseTexture2D
var plates: Texture2D
var lamps: Array[Vector3] = []
var lamp_colours: Array[Color] = []
var rng := RandomNumberGenerator.new()
var taken := Taken.new() # where solid things stand

var _lamps_in := {} # CELL cell -> lamp numbers
var _cells := {} # CELL cell -> Node3D
var _marks: RoadMarks # what is painted on the roads
var grounds: Array[ShaderMaterial] = [] # all that show the living snow, see SnowView
var _ground: ShaderMaterial
var _ground_open: ShaderMaterial # for the tiles where a road comes out from under others
var _tile: ArrayMesh
var _shade: ArrayMesh # a coarse tile that is never seen and only casts the shadow: every lamp near draws it again
var _tiles := {} # (x, z, size) -> MeshInstance3D
var _spare: Array[MeshInstance3D] = []
var _tiled_at := Vector2.INF
var reach := 380.0 # the view distance: metres at which the haze has closed
var vehicles: KitVehicles: # parked ones and those that drive share their meshes
	get:
		if not vehicles:
			vehicles = KitVehicles.new(self)
		return vehicles
var escort: KitEscort: # the cars of a motorcade and what the rich drive
	get:
		if not escort:
			escort = KitEscort.new(self)
			has_escort = true
		return escort
var has_escort := false
var street: StreetCars: # the ordinary cars
	get:
		if not street:
			street = StreetCars.new(self)
		return street
var trucks: Trucks: # ploughs, skip lorries and tippers
	get:
		if not trucks:
			trucks = Trucks.new(self)
		return trucks
var city_bus: CityBus:
	get:
		if not city_bus:
			city_bus = CityBus.new(self)
		return city_bus
var lorries: LightLorries: # vans, light lorries, tow trucks
	get:
		if not lorries:
			lorries = LightLorries.new(self)
		return lorries
const REST := 25 # milliseconds of work between two pictures
var _progress := Callable() # while it is being built
var _done := 0.0
var _rested := 0


## Size, lamps and wheels of a car that one of the kits builds; empty for those one can drive.
static func about_car(kind: String) -> Dictionary:
	return StreetCars.facts(kind) if StreetCars.has(kind) or Trucks.KINDS.has(kind) or LightLorries.KINDS.has(kind) else KitVehicles.SIZES.get(kind, KitEscort.about(kind))


## The kit that builds a car.
func fleet(kind: String) -> KitVehicles:
	return city_bus if kind == CityBus.KIND else lorries if LightLorries.KINDS.has(kind) else trucks if Trucks.KINDS.has(kind) else street if StreetCars.has(kind) else escort if KitEscort.CARS.has(kind) else vehicles


func look_of(parent: Node3D, kind: String, paint: Color, plate: float, beam_pattern: Texture2D, flash := false) -> CarLook:
	if KitEscort.CARS.has(kind) and not KitEscort.is_civil(kind):
		return KitEscort.EscortLook.new(escort, parent, kind, plate, beam_pattern, {"flash": flash})
	return CarLook.new(self, parent, kind, paint, plate, beam_pattern)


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
	reach = plan.map.view()
	_progress = progress
	plates = load("res://car/plates.png")
	await _make_ground()
	var scenery := Scenery.new(self)
	var steps := scenery.steps()
	for i in steps.size():
		_done = float(i) / steps.size()
		if progress:
			await progress.call(_done)
			_rested = Time.get_ticks_msec()
		await steps[i].call()
	RoadHelp.dress(self)
	street.finish()
	trucks.finish()
	city_bus.finish()
	if has_escort: # the civil ones stand about on every map
		escort.finish()
	lorries.finish()
	_progress = Callable()
	scenery.city = null
	_marks = null
	_veil()


## In the middle of something long: lets a picture through if the last one is a while ago, as somebody is looking on.
func rest() -> void:
	if _progress.is_valid() and Time.get_ticks_msec() - _rested > REST:
		await _progress.call(_done)
		_rested = Time.get_ticks_msec()


## The same while threads work at something.
func rest_until_done(work: int) -> void:
	while _progress.is_valid() and not WorkerThreadPool.is_group_task_completed(work):
		OS.delay_msec(3)
		await rest()
	WorkerThreadPool.wait_for_group_task_completion(work)


# --- Ground -----------------------------------------------------------------

func _make_ground() -> void:
	_marks = RoadMarks.new(plan)
	await rest()
	var pictures := plan.puddle_pictures()
	var puddles := [ImageTexture.create_from_image(pictures[0]), ImageTexture.create_from_image(pictures[1])]
	_ground = _ground_of(plan, puddles, "ground")
	if plan.lower:
		_ground_open = _ground_of(plan, puddles, "ground_mouths")
		var all := []
		for under in plan.lower:
			all.append_array(under.mouths)
		_open(_ground_open, all)
		for under in plan.lower:
			_lay_lower(under)
	_tile = _flat(48)
	_shade = _flat(12)


## One flat tile for all sizes; the shader lifts it. A skirt hangs from its rim.
func _flat(n: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for z in range(-1, n + 2):
		for x in range(-1, n + 2):
			var rim := x < 0 or z < 0 or x > n or z > n
			points.append(Vector3(clampi(x, 0, n) / float(n), -0.5 if rim else 0.0, clampi(z, 0, n) / float(n)))
	for z in n + 2:
		for x in n + 2:
			var i := z * (n + 3) + x
			order.append_array([i, i + 1, i + n + 3, i + 1, i + n + 4, i + n + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.custom_aabb = AABB(Vector3(0, -0.6, 0), Vector3(1, 2.8, 1)) if not plan.relief else AABB(Vector3(0, plan.reaches().x, 0), Vector3(1, plan.reaches().y - plan.reaches().x, 1))
	return made


## A material that draws the ground of a plan.
func _ground_of(on: TownPlan, puddles: Array, by: String) -> ShaderMaterial:
	var made := shader(by, {"noise": noise, "map": ImageTexture.create_from_image(on.picture), "puddle_where": puddles[0], "puddle_how": puddles[1], "size": Vector2(on.size), "middle": on.centre})
	var marks := _marks.pictures(plan.lower.find(on) + 1)
	for pair: Array in [["asphalt", ASPHALT], ["road_signs", ROAD_SIGNS], ["mark_cells", ImageTexture.create_from_image(marks[0])], ["mark_things", ImageTexture.create_from_image(marks[1])], ["mark_corner", on.centre - Vector2(on.size) * 0.5]]:
		made.set_shader_parameter(pair[0], pair[1])
	if on.pages:
		made.set_shader_parameter("pages", ImageTexture.create_from_image(on.pages))
		made.set_shader_parameter("paged", true)
	if on.relief:
		made.set_shader_parameter("relief", ImageTexture.create_from_image(on.relief))
		made.set_shader_parameter("hilly", 1.0)
	var half := PackedFloat32Array()
	var lanes := PackedVector3Array()
	var wear := PackedFloat32Array()
	var bank := PackedFloat32Array()
	var spread := PackedFloat32Array()
	for i in RoadKind.MOST:
		var kind := on.kinds[mini(i, on.kinds.size() - 1)]
		half.append(kind.half)
		lanes.append(kind.track_places())
		wear.append(kind.wear)
		bank.append(kind.bank)
		spread.append(kind.spread)
	for pair: Array in [["half_wide", half], ["lane_at", lanes], ["wear_of", wear], ["bank_of", bank], ["spread_of", spread]]:
		made.set_shader_parameter(pair[0], pair[1])
	grounds.append(made)
	return made


## After TownPlan.clear_away().
func show_ground() -> void:
	for material: ShaderMaterial in [_ground, _ground_open]:
		if material:
			(material.get_shader_parameter("map") as ImageTexture).update(plan.picture)


static func _open(material: ShaderMaterial, mouths: Array) -> void:
	material.set_shader_parameter("mouths", mouths.size())
	material.set_shader_parameter("mouth_at", mouths.map(func(mouth: Array) -> Vector4: return Vector4(mouth[0].x, mouth[0].y, mouth[1].x, mouth[1].y)))
	material.set_shader_parameter("mouth_size", mouths.map(func(mouth: Array) -> Vector2: return Vector2(mouth[2] + 0.55, mouth[3]))) # to the middle of the walls beside it


## The ground of a road that runs under others, between the walls that hold those up.
func _lay_lower(under: TownPlan) -> void:
	var nothing := Image.create(under.size.x / 16, under.size.y / 16, false, Image.FORMAT_RGBAF)
	var material := _ground_of(under, [ImageTexture.create_from_image(nothing), ImageTexture.create_from_image(nothing)], "ground_mouths")
	_open(material, under.mouths)
	material.set_shader_parameter("below", true)
	var corner := under.centre - Vector2(under.size) * 0.5
	var wanted := {} # cells of one metre
	for z in under.size.y:
		for x in under.size.x:
			var p := corner + Vector2(x, z) + Vector2.ONE * 0.5
			if under.mouths.all(func(mouth: Array) -> bool: return (p - mouth[0]).dot(mouth[1]) < mouth[3] + 1.0) and under.mouths.any(func(mouth: Array) -> bool: return (p - mouth[0]).dot(mouth[1]) > -200.0 and absf((p - mouth[0]).cross(mouth[1])) < mouth[2] + 1.5):
				wanted[Vector2i(x, z)] = true
	var numbers := {}
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for cell: Vector2i in wanted:
		var at := PackedInt32Array()
		for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if not numbers.has(cell + step):
				numbers[cell + step] = points.size()
				points.append(Vector3(corner.x + cell.x + step.x, 0, corner.y + cell.y + step.y))
			at.append(numbers[cell + step])
		order.append_array([at[0], at[1], at[2], at[1], at[3], at[2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = mesh.get_aabb().expand(Vector3(under.centre.x, -14, under.centre.y)).expand(Vector3(under.centre.x, 4, under.centre.y))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	add_child(node)


## Lay fine tiles near the driver and coarse ones far away.
func follow(eye: Vector3) -> void:
	var here := Vector2(eye.x, eye.z)
	if here.distance_to(_tiled_at) < 3.0:
		return
	_tiled_at = here
	var far := reach + 30.0
	var wanted := {}
	var from := Vector2i(((here - Vector2.ONE * far) / LARGEST).floor())
	var to := Vector2i(((here + Vector2.ONE * far) / LARGEST).floor())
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
		Recorder.note("tiles")
		var node: MeshInstance3D
		if _spare.is_empty():
			node = MeshInstance3D.new()
			node.mesh = _tile
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()
			shade.mesh = _shade
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			# 15 cm lower, or its flatter faces would shade the real ground. The shader
			# takes the height of a point for its skirt, which it stretches on hills.
			shade.position.y = -0.15 if not plan.relief else -0.025
			node.add_child(shade)
			add_child(node)
		else:
			node = _spare.pop_back()
			node.visible = true
		node.material_override = _ground_open if _is_open(key) else _ground
		var shade: MeshInstance3D = node.get_child(0)
		shade.material_override = node.material_override
		shade.visible = key.z <= FINEST * 2.0
		node.transform = Transform3D(Basis.from_scale(Vector3(key.z, 1.0, key.z)), Vector3(key.x, 0.0, key.y))
		_tiles[key] = node


func _is_open(tile: Vector3) -> bool:
	for under in plan.lower:
		var mouth: Array = under.mouths[0]
		if Rect2(mouth[0], Vector2.ZERO).expand(under.mouths[1][0]).grow(mouth[2] + mouth[3]).intersects(Rect2(tile.x, tile.y, tile.z, tile.z)):
			return true
	return false


func _divide(corner: Vector2, size: float, here: Vector2, wanted: Dictionary) -> void:
	var away := (here - corner - Vector2.ONE * size * 0.5).abs() - Vector2.ONE * size * 0.5
	if maxf(away.x, away.y) > reach + 30.0:
		return
	if size > FINEST and maxf(away.x, away.y) < size * 0.9:
		for quarter: Vector2 in [Vector2.ZERO, Vector2(0.5, 0), Vector2(0, 0.5), Vector2(0.5, 0.5)]:
			_divide(corner + quarter * size, size * 0.5, here, wanted)
	else:
		wanted[Vector3(corner.x, corner.y, size)] = true


# --- The view distance --------------------------------------------------------

## Nothing may pop up in front of the driver. Large things are drawn from beyond the
## haze; small ones, which would cost too much out there, fade in. They do so within
## 20 m: what is half transparent costs the graphics card many times more, and one long
## fence that faded over 60 m took 3 of the 16 ms. Things that set a margin of their
## own are left alone.
func _veil() -> void:
	for cell: Node3D in _cells.values():
		for node: GeometryInstance3D in cell.find_children("*", "GeometryInstance3D", true, false):
			if node.visibility_range_end_margin > 0.0:
				continue
			var size := node.get_aabb().size * node.basis.get_scale()
			var half := Vector2(size.x, size.z).length() * 0.5
			var end := node.visibility_range_end
			var margin := FADES
			if end <= 0.0 or end > reach:
				node.visibility_range_end = reach + half
				if size.y < 25.0: # taller ones stand out against the sky, even when the haze has them
					continue
				end = reach + half + 40.0
				margin = 45.0
			node.visibility_range_end = end
			node.visibility_range_end_margin = minf(end * 0.25, margin)
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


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


## Many copies of a mesh, grouped so that far ones can be skipped: they are drawn up to
## `seen_from` metres away, and only from `beyond` on if a finer copy stands there nearer by.
func scatter(mesh: Mesh, material: Material, places: Array, shadows := true, seen_from := 0.0, beyond := 0.0, fades := true) -> void:
	var groups := {}
	for place: Transform3D in places:
		groups.get_or_add(home(place.origin), []).append(place)
	for parent: Node3D in groups:
		var node := MeshKit.scatter(parent, mesh, material, groups[parent], shadows)
		node.visibility_range_end = seen_from
		node.visibility_range_begin = beyond
		if not fades:
			node.visibility_range_end_margin = 0.01 # the veil leaves it alone


## The same for a simpler copy that nobody sees and that only casts the shadow.
## Lamps throw shadows up to 55 m away, so nothing beyond `seen_from` is needed.
func cast(mesh: Mesh, material: Material, places: Array, seen_from: float) -> void:
	var groups := {}
	for place: Transform3D in places:
		groups.get_or_add(home(place.origin), []).append(place)
	for parent: Node3D in groups:
		var node := MeshKit.scatter(parent, mesh, material, groups[parent])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.visibility_range_end = seen_from + CELL
		node.visibility_range_end_margin = 0.01 # not one for the veil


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
func halo(places: Array, colour: Color, size: float, strength: float, parent: Node3D = null, blink := 0.0) -> ShaderMaterial:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := shader("halo", {"colour": colour, "strength": strength, "blink": blink})
	if parent:
		MeshKit.scatter(parent, quad, material, places, false)
	else:
		scatter(quad, material, places, false)
	return material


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
	label.visibility_range_end = maxf(220.0, size * 110.0) if glow else 70.0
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
