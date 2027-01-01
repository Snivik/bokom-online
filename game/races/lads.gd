class_name Lads
extends Node
## Three lads around a fire in a barrel, and the cars they came in: that is where a race can be had. They turn their
## heads to whoever stops beside them. Whoever only asks for something stands there alone, without a fire. The figures are made by tools/car/people/lads.py.

const MODELS := ["res://car/models/people/lad_hands.gltf", "res://car/models/people/lad_phone.gltf", "res://car/models/people/lad_fists.gltf"]
## Where each stands, and where the cars do: metres from the fire, +Z towards the road, and degrees turned from looking at the road.
const PLACES := [[-0.62, -0.50, 130.0], [1.55, -0.35, -28.0], [0.55, -0.75, -150.0]]
const CARS := [[-4.6, -0.3, 76.0], [4.9, -0.1, -98.0]]
const NECKS := [Vector3(0.0, 1.50, -0.10), Vector3(0.035, 1.51, 0.0), Vector3(0.0, 1.50, -0.05)]
const FIRE := Color(1.0, 0.42, 0.10)
const GLOWS := 2.2 # light of the fire
const SEEN := 90.0 # metres
const LOOKS := 30.0 # metres from which they look at you
const TURNS := 1.0 # radians that a head turns

static var _meshes := {}

var _fires: Array = [] # [light, its place]
var _heads: Array = [] # [figure, how far its head is turned]
var _clock := 0.0


func _init(town: Town, plan: TownPlan) -> void:
	for i in plan.map.meets.size():
		_stand(town, plan, plan.map.meets[i], i)


## Their place: the fire is its middle, and its front (+Z) looks at the road.
static func place_of(plan: TownPlan, about: Dictionary) -> Transform3D:
	var at := GameMap.spot(about.at)
	var front := -plan.outward(at)
	if about.has("front"):
		front = GameMap.spot(about.front).normalized()
	return Transform3D(Basis.looking_at(Vector3(-front.x, 0, -front.y)), Vector3(at.x, plan.height(at) + Dresser.GROUND, at.y))


func _stand(town: Town, plan: TownPlan, about: Dictionary, number: int) -> void:
	var place := place_of(plan, about)
	var root := Node3D.new()
	town.home(place.origin).add_child(root)
	root.global_transform = place
	var grounded := func(x: float, z: float, turn: float) -> Transform3D: # every one on the ground below their own feet
		var to := place * Vector3(x, 0, z)
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, plan.height(Vector2(to.x, to.z)) + Dresser.GROUND - place.origin.y, z))
	if Meet.kind_of(about) == "errand":
		var one := _figure(1, number * 3 + 1)
		root.add_child(one)
		one.transform = grounded.call(0.0, 0.0, 180.0)
		_heads.append([one, 0.0])
		plan.standing.get_or_add(Vector2i((GameMap.spot(about.at) / Standing.CELL).floor()), []).append(Standing.new(GameMap.spot(about.at), Vector2.UP, Vector2(0.3, 0.3)))
		return
	_burn(town, root)
	for i in MODELS.size():
		var row: Array = PLACES[(i + number) % MODELS.size()] # not the same picture everywhere
		var one := _figure(i, number * 3 + i)
		root.add_child(one)
		one.transform = grounded.call(row[0], row[1], 180.0 + row[2])
		_heads.append([one, 0.0])
	for i in CARS.size():
		var spot: Transform3D = grounded.call(CARS[i][0], CARS[i][1], 180.0 + CARS[i][2])
		var body := Node3D.new()
		root.add_child(body)
		body.transform = spot
		CarKit.of("ore", town.noise, town.plates).assemble(body, CarKit.PAINTS[(number * 3 + i * 4 + 1) % CarKit.PAINTS.size()], fposmod(0.31 * (number * 2 + i), 1.0), true, SEEN * 1.6)
		town.halo([-0.52, 0.52].map(func(x: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, 0.743, 2.04))), Color(1.0, 0.05, 0.02), 0.9, 0.55, body).set_shader_parameter("faces", Vector3.BACK)
		var on := root.global_transform * spot
		var at := Vector2(on.origin.x, on.origin.z)
		var f := Vector2(-on.basis.z.x, -on.basis.z.z).normalized()
		plan.standing.get_or_add(Vector2i((at / Standing.CELL).floor()), []).append(Standing.new(at, f, Vector2(2.02, 0.80)))
	var fire := Vector2(place.origin.x, place.origin.z)
	plan.standing.get_or_add(Vector2i((fire / Standing.CELL).floor()), []).append(Standing.new(fire, Vector2.UP, Vector2(0.3, 0.3)))


func _figure(which: int, who: int) -> MeshInstance3D:
	if not _meshes.has(which):
		var scene: Node = (load(MODELS[which]) as PackedScene).instantiate()
		_meshes[which] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	var one := MeshInstance3D.new()
	one.mesh = _meshes[which]
	one.visibility_range_end = SEEN
	for i in one.mesh.get_surface_count():
		var plain: BaseMaterial3D = one.mesh.surface_get_material(i)
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/figure.gdshader")
		paint.set_shader_parameter("rough", plain.roughness)
		paint.set_shader_parameter("dyed", {"cloth": 1.0, "wool": 2.0}.get(plain.resource_name, 0.0))
		paint.set_shader_parameter("glows", 0.0)
		paint.set_shader_parameter("neck", NECKS[which])
		paint.set_shader_parameter("told", true)
		one.set_surface_override_material(i, paint)
	one.set_instance_shader_parameter("own_dye", Figure._of(Figure.JACKETS[(who * 2 + 1) % Figure.JACKETS.size()] * 1.5))
	one.set_instance_shader_parameter("own_hat", Figure._of(Figure.HATS[who % Figure.HATS.size()]))
	return one


func _burn(town: Town, root: Node3D) -> void:
	var rust := Town.paint(Color(0.10, 0.050, 0.030), 0.9)
	var barrel := MeshKit.add(root, MeshKit.tube(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0, 0.30, 0), Vector3(0, 0.32, 0), Vector3(0, 0.60, 0), Vector3(0, 0.62, 0), Vector3(0, 0.88, 0)]), PackedFloat32Array([0.29, 0.29, 0.305, 0.29, 0.305, 0.29]), 20), rust)
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var coals := MeshKit.add(root, MeshKit.tube(PackedVector3Array([Vector3(0, 0.80, 0), Vector3(0, 0.84, 0)]), PackedFloat32Array([0.28, 0.28]), 16), Town.glowing(Color(1.0, 0.25, 0.04), 2.0))
	coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var card := QuadMesh.new()
	card.size = Vector2(0.78, 1.05)
	card.center_offset = Vector3(0, 0.52, 0)
	var flame := MeshInstance3D.new()
	flame.mesh = card
	flame.material_override = town.shader("fire", {"noise": town.noise})
	flame.position = Vector3(0, 0.84, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visibility_range_end = 160.0
	root.add_child(flame)
	town.halo([Transform3D(Basis.IDENTITY, Vector3(0, 1.10, 0))], FIRE, 2.2, 0.8, root)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.75, 0)
	light.light_color = FIRE
	light.light_energy = GLOWS
	light.omni_range = 15.0
	light.omni_attenuation = 0.9
	light.light_cull_mask = 1
	light.shadow_enabled = true
	light.distance_fade_enabled = true
	light.distance_fade_begin = 130.0
	light.distance_fade_length = 40.0
	light.distance_fade_shadow = 45.0
	root.add_child(light)
	_fires.append([light, light.global_position])


## `eye`: where you are. Fires flicker, and heads turn.
func tick(delta: float, eye: Vector3) -> void:
	_clock += delta
	for i in _fires.size():
		if eye.distance_squared_to(_fires[i][1]) < 170.0 * 170.0:
			var t := _clock * 1.0 + i * 7.3
			_fires[i][0].light_energy = GLOWS * (1.0 + 0.16 * sin(t * 11.0) * sin(t * 3.7) + 0.10 * sin(t * 23.0 + sin(t * 5.0)))
	for i in _heads.size():
		var one: MeshInstance3D = _heads[i][0]
		var to := one.global_transform.affine_inverse() * eye
		var far := Vector2(to.x, to.z).length()
		var want := 0.0
		if far < LOOKS:
			want = atan2(-to.x, -to.z)
			if absf(want) > TURNS * 1.5: # they would have to turn round
				want = 0.0
		elif far > SEEN:
			continue
		_heads[i][1] = lerpf(_heads[i][1], clampf(want, -TURNS, TURNS), 1.0 - exp(-delta * 3.0))
		one.set_instance_shader_parameter("own_look", _heads[i][1])
