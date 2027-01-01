class_name Figure
## Whoever drives the cars around you: a face under a knitted hat, a jacket, two hands on the wheel. It sits in the places
## of the Öre, and turns its head to whatever is worth a look, see CarLook.watch. Made by tools/car/people/figure.py. The jacket and the hat are dyed, so that not everybody is the same person.

const MODEL := "res://car/models/people/figure.gltf"
const SEEN := 40.0 # metres
const EYES := Vector3(-0.33, 1.14, -0.07) # in the car
const NECK := 1.25 # radians that a head turns, with the shoulders helping a little
const JACKETS := [Color(0.020, 0.028, 0.075), Color(0.030, 0.030, 0.033), Color(0.050, 0.060, 0.030), Color(0.160, 0.016, 0.014), Color(0.090, 0.060, 0.034), Color(0.110, 0.115, 0.120)]
const HATS := [Color(1.0, 1.0, 1.0), Color(5.5, 0.9, 0.7), Color(0.9, 1.5, 3.4), Color(3.2, 2.9, 2.4)] # times the dark wool of the model

static var _mesh: Mesh
static var _paints: Array[ShaderMaterial] = [] # one for each surface


## Seat somebody in a car. `who` from 0 to 1 says what they wear.
static func sit(parent: Node3D, who: float) -> MeshInstance3D:
	if not _mesh:
		_load()
	var one := MeshInstance3D.new()
	one.name = "figure"
	one.mesh = _mesh
	one.visibility_range_end = SEEN
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in _paints.size():
		one.set_surface_override_material(i, _paints[i])
	var dice := int(who * 9973.0)
	one.set_instance_shader_parameter("own_dye", _of(JACKETS[dice % JACKETS.size()]))
	one.set_instance_shader_parameter("own_hat", _of(HATS[floori(dice / 7.0) % HATS.size()]))
	parent.add_child(one)
	return one


static func look(one: MeshInstance3D, left: float) -> void:
	one.set_instance_shader_parameter("own_look", clampf(left, -NECK, NECK))


static func _of(colour: Color) -> Vector3:
	return Vector3(colour.r, colour.g, colour.b)


static func _load() -> void:
	var scene: Node = (load(MODEL) as PackedScene).instantiate()
	_mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	for i in _mesh.get_surface_count():
		var plain: BaseMaterial3D = _mesh.surface_get_material(i)
		var paint := ShaderMaterial.new()
		paint.shader = load("res://shaders/figure.gdshader")
		paint.set_shader_parameter("rough", plain.roughness)
		paint.set_shader_parameter("dyed", {"cloth": 1.0, "wool": 2.0}.get(plain.resource_name, 0.0))
		_paints.append(paint)
