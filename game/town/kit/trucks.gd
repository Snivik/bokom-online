class_name Trucks
extends StreetCars
## The heavy trucks, all on one chassis with one cab: snow plough, skip lorry and tipper of the city service Горсугроб, a flatbed with a
## tent and a concrete mixer. Tipper, flatbed and mixer have two axles at the back.
## Models come from tools/car/street/truck.py, where the words on them stand too. Asked for like StreetCars, which does most of the work.
## "truck" is the plough, as the game has always called it. What moves on it is turned by PloughWork.

const ORANGE := Color(0.80, 0.24, 0.012) # the orange of city vehicles. Any less green, and street lamps make it tomato red
const FADED := Color(0.075, 0.16, 0.27) # blue once
const KHAKI := Color(0.125, 0.125, 0.065)
const PALE := Color(0.50, 0.50, 0.48)
const KINDS := {
	"truck": [ORANGE],
	"skip_lorry": [ORANGE, ORANGE, PALE],
	"tipper": [ORANGE, ORANGE, ORANGE, FADED, KHAKI],
	"flatbed": [FADED, FADED, KHAKI, ORANGE, PALE],
	"mixer": [ORANGE, FADED, PALE],
}
const MUD := 1.25 # metres that the dirt of the road reaches
const MOVES := ["blade", "brush", "disc", "heap"]
const INDOORS := ["work", "amber_lit"] # of its own materials, those that no dirt lies on


## As in StreetCars. A plough has more children: what MOVES names.
func moving(kind: String, options := {}) -> Node3D:
	var node := super(kind, options)
	var made := StreetCars.model(kind)
	for hub in node.get_children():
		if hub.name.begins_with("wheel_") and not hub.name.begins_with("wheel_f"):
			(hub.get_child(0) as MeshInstance3D).mesh = made.parts.wheel_back
	var state := _state(kind, options, 1)
	for part: String in MOVES:
		if made.parts.has(part):
			_put(node, part, made.parts[part], "body", state, 0.0, DRIVES).position = made.places[part + "_at"]
	if made.parts.has("drum"):
		var drum := Drum.new()
		drum.position = made.places.drum_at
		drum.rotation.x = -float(made.about.drum_raised)
		node.add_child(drum)
		_put(drum, "drum", made.parts.drum, "body", state, 0.0, DRIVES)
	return node


## The drum of a mixer never stands still while there is concrete in it.
class Drum:
	extends Node3D

	func _process(delta: float) -> void:
		rotate_object_local(Vector3.BACK, delta * 0.9)


func _state(kind: String, options: Dictionary, fallback: int) -> Array:
	var told := {"paint": KINDS[kind][absi(hash(options.get("seed", fallback))) % KINDS[kind].size()]}
	if not options.has("dirt"): # the city washes its ploughs, nobody washes a tipper
		told["dirt"] = (0.35 if kind == "truck" else 0.65) + 0.35 * fposmod(float(hash(options.get("seed", fallback))) * 0.0137, 1.0)
	told.merge(options, true)
	return super(kind, told, fallback)


## The materials of all street cars, and those that only trucks have.
func _skin(which: String) -> ShaderMaterial:
	if _skins.has(which):
		return _skins[which]
	var skin := super(which)
	if which == "shade":
		return skin
	var more: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "trucks.json"))
	var tone: PackedVector4Array = skin.get_shader_parameter("tone")
	var how: PackedVector4Array = skin.get_shader_parameter("how") if which != "glass" else PackedVector4Array()
	for i: int in more.stuff.size():
		var one: Array = more.stuff[i]
		tone[int(more.first) + i] = Vector4(one[1][0], one[1][1], one[1][2], one[2])
		if how:
			how[int(more.first) + i] = Vector4(one[3], one[4], one[5], float(one[0] not in INDOORS))
	skin.set_shader_parameter("tone", tone)
	if how:
		skin.set_shader_parameter("how", how)
		skin.set_shader_parameter("mud", MUD)
	return skin


# --- For tools/pictures.sh kits trucks ------------------------------------------------

func demo() -> Array:
	var shots := []
	var z := -12.0
	for kind: String in KINDS:
		parked(kind, Transform3D(Basis.IDENTITY, Vector3(5.6, 0, z - 2.0)), {"seed": 3, "snow": 0.9})
		var look := CarLook.new(town, town, kind, Color.BLACK, 0.3, null)
		look.show_at(Transform3D(Basis.IDENTITY, Vector3(-1.8, 0, z)), 1.0, 0.0)
		if look.work:
			look.work.light_up()
		shots.append([kind + "-back", Vector3(2.2, 1.5, z + 12.0), Vector3(-1.5, 1.4, z)])
		shots.append([kind + "-tail", Vector3(-1.2, 1.3, z + 9.0), Vector3(-1.8, 1.6, z + 3.0)])
		shots.append([kind + "-front", Vector3(1.6, 1.4, z - 11.5), Vector3(-1.5, 1.5, z)])
		shots.append([kind + "-side", Vector3(3.6, 1.3, z - 6.0), Vector3(-1.4, 1.3, z - 0.6)])
		shots.append([kind + "-parked", Vector3(-1.0, 1.6, z + 9.0), Vector3(5.2, 1.3, z - 2.0)])
		shots.append([kind + "-far", Vector3(0.5, 1.4, z + 62.0), Vector3(-1.5, 1.4, z)])
		z -= 24.0
	return shots
