class_name CarKit
## A downloaded car model made ready for the street by tools/prepare_car.py: its
## merged parts, dressed in our own paint, glass and lamp materials. Each kind is
## loaded once and shared by every car of that kind. -Z is forward, the origin is
## on the ground in the middle of the car.

## `head` and `tail` are the middles of the right-hand lamps, `factory` the paint
## colour in the model's own picture, `plates` where our number plates go.
const KINDS := {
	"2105": {"head": Vector3(0.500, 0.690, -1.98), "tail": Vector3(0.520, 0.655, 2.02), "paint": {"carcass": Color(1, 1, 1), "carcass2": Color(1, 1, 1)},
		"plates": [Vector3(0.0, 0.445, -2.075), Vector3(0.0, 0.640, 2.010)]},
	"2108": {"head": Vector3(0.520, 0.655, -1.93), "tail": Vector3(0.560, 0.650, 1.93), "paint": {}, "plates": []},
	"2101": {"head": Vector3(0.600, 0.590, -1.98), "tail": Vector3(0.560, 0.575, 2.00), "paint": {"Paint_body": Color(0.93, 0.74, 0.27)}, "plates": []},
	"uaz452": {"head": Vector3(0.590, 0.910, -2.10), "tail": Vector3(0.860, 0.880, 2.16), "paint": {}, "plates": []},
	"uaz469": {"head": Vector3(0.610, 0.900, -1.74), "tail": Vector3(0.720, 0.830, 1.80), "paint": {}, "plates": []},
}
## Colours these cars really came in: white, beige, cherry, dark blue, green, aubergine, wet asphalt, red, light blue, yellow.
const PAINTS := [Color(0.62, 0.62, 0.59), Color(0.44, 0.37, 0.25), Color(0.115, 0.010, 0.014), Color(0.018, 0.032, 0.095), Color(0.022, 0.060, 0.034), Color(0.050, 0.013, 0.042), Color(0.070, 0.074, 0.082), Color(0.34, 0.022, 0.012), Color(0.13, 0.24, 0.33), Color(0.62, 0.36, 0.045)]
const BODY := ["body", "bonnet", "doors", "wipers"] # snow and grime land on these
const INSIDE := ["inside", "steering", "cluster", "mirror", "mirror_faces", "knobs"]
const GLASS := ["glass", "glass_front", "glass_side", "glass_back"]

static var ready := {} # kind, and "kind parked" -> CarKit

var kind: String
var about: Dictionary
var parts := {} # part -> Mesh
var places := {} # part or wheel -> Transform3D
var dressed := {} # part -> Array of materials, one per surface
var radius := 0.3


static func of(which: String, noise: Texture2D, plates: Texture2D, parked := false) -> CarKit:
	var key := which + (" parked" if parked else "")
	if not ready.has(key):
		var kit := CarKit.new()
		kit._load(which, noise, plates, parked)
		ready[key] = kit
	return ready[key]


func _load(which: String, noise: Texture2D, plates: Texture2D, parked: bool) -> void:
	kind = which
	about = KINDS[which]
	var scene: Node = (load("res://car/models/%s/car.gltf" % which) as PackedScene).instantiate()
	for node: Node3D in scene.find_children("*", "Node3D", true, false):
		places[String(node.name)] = node.transform
		if node is MeshInstance3D:
			parts[String(node.name)] = (node as MeshInstance3D).mesh
	scene.free()
	radius = places.wheel_fr.origin.y
	var cap: ShaderMaterial = null
	if parked:
		cap = _shader("snow_cap", {"noise": noise})
	for part: String in parts:
		var mesh: Mesh = parts[part]
		var list: Array[Material] = []
		for i in mesh.get_surface_count():
			var from: BaseMaterial3D = mesh.surface_get_material(i)
			if part in GLASS:
				var glass := _shader("car_glass", {"noise": noise, "snowed": 1.0 if parked else 0.12})
				glass.next_pass = cap
				list.append(glass)
			elif part.begins_with("lamps"):
				list.append(_shader("car_lamps", {"noise": noise, "colour": from.albedo_texture, "tone": from.albedo_color, "front": float(part == "lamps_front")}))
			elif part in INSIDE:
				list.append(from)
			else:
				var factory: Color = about.paint.get(from.resource_name, Color.BLACK).srgb_to_linear()
				var skin := _shader("car_skin", {"noise": noise, "colour": from.albedo_texture, "tone": from.albedo_color, "rough": from.roughness, "metal": from.metallic,
					"factory": Vector3(factory.r, factory.g, factory.b), "cover": 0.0 if part == "wheel" else (0.72 if parked else 0.26)})
				if from.roughness_texture:
					skin.set_shader_parameter("finish", from.roughness_texture)
				if from.normal_texture:
					skin.set_shader_parameter("bumps", from.normal_texture)
				if part != "wheel":
					skin.next_pass = cap
				list.append(skin)
		dressed[part] = list
	if about.plates:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.52, 0.112)
		parts["plate"] = quad
		dressed["plate"] = [_shader("plate", {"plates": plates})]


static func _shader(name: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for key: String in values:
		if values[key] != null:
			m.set_shader_parameter(key, values[key])
	return m


## Add one part to `parent`, dressed.
func put(part: String, parent: Node3D, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = parts[part]
	for i in dressed[part].size():
		node.set_surface_override_material(i, dressed[part][i])
	node.transform = at
	parent.add_child(node)
	return node


## A whole car. Returns its lamp glasses and the four wheel hubs.
## `seen_from` hides it beyond that distance; 0 always draws it.
func assemble(parent: Node3D, paint: Color, plate: float, with_inside := true, seen_from := 0.0) -> Dictionary:
	var made := {"lamps": [], "wheels": [] as Array[Node3D]}
	for part: String in parts:
		if part == "wheel" or part == "plate" or (part in INSIDE and not with_inside):
			continue
		var node := put(part, parent, places[part])
		node.visibility_range_end = seen_from
		if part in BODY:
			node.set_instance_shader_parameter("own_paint", Vector3(paint.r, paint.g, paint.b))
		if part.begins_with("lamps"):
			made.lamps.append(node)
		if part in INSIDE:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 45.0
	for name: String in ["wheel_fl", "wheel_fr", "wheel_bl", "wheel_br"]:
		var hub := Node3D.new()
		hub.position = places[name].origin
		parent.add_child(hub)
		var tyre := put("wheel", hub, Transform3D(Basis(Vector3.UP, 0.0 if hub.position.x > 0.0 else PI), Vector3.ZERO))
		tyre.visibility_range_end = seen_from * 0.55
		made.wheels.append(hub)
	for i in about.plates.size():
		var board := put("plate", parent, Transform3D(Basis(Vector3.UP, PI if i == 0 else 0.0), about.plates[i]))
		board.set_instance_shader_parameter("own_pick", plate)
		board.visibility_range_end = 60.0
	return made
