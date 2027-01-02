class_name CityBus
extends StreetCars
## The city bus of our own, see docs/cars/bus/design.md. It is asked for like any street car. What it has more than they: print, light inside,
## doors that open (`open_doors`) and passengers, whom BusFolk moves. Its model comes from tools/car/street/bus.py and bus/*.py.

const KIND := "bus"
const HOME := "res://car/street/bus/"
const SEEN := 64.0 # metres from which it is the far one
const AMONG := 56.0 # and up to which one sees who sits in it
const COAT := Color(0.012, 0.215, 0.640)
const OUT := 0.085 # metres that a leaf comes out before it slides aside
const ASIDE := 0.56

static var _folk := {} # "child", "grown" -> Mesh, and "about"
var _wears := {}


static func places() -> Dictionary:
	return StreetCars.model(KIND).about


func moving(kind: String, options := {}) -> Node3D:
	var state := _state(kind, {"paint": COAT}.merged(options), 1)
	var made := StreetCars.model(kind)
	var node := Node3D.new()
	node.name = kind
	_put(node, "body", made.parts.body, "body", state, 0.0, SEEN)
	_put(node, "glass", made.parts.body_glass, "glass", state, 0.0, SEEN)
	_put(node, "far", made.parts.far, "far", state, SEEN, town.reach + 20.0)
	_put(node, "shade", made.parts.far, "shade", [], 0.0, SEEN).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var doors: Array = made.about.doors
	for part: Array in [["leaf", "leaf"], ["leaf_glass", "leaf_glass"]]:
		_put_many(node, part[0], made.parts[part[0]], _skin(part[1]), doors.size(), SEEN, state)
	open_doors(node, 0.0)
	for who: String in ["child", "grown"]:
		_put_many(node, who, _people()[who], _clothes(who), 0, AMONG)
	for hub: String in made.places:
		var wheel := Node3D.new()
		wheel.name = hub
		wheel.position = made.places[hub]
		node.add_child(wheel)
		_put(wheel, "tyre", made.parts.wheel, "wheel", state, 0.0, SEEN).rotation.y = 0.0 if wheel.position.x > 0.0 else PI
	return node


func _put_many(parent: Node3D, named: String, mesh: Mesh, skin: ShaderMaterial, many: int, to: float, state := []) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_colors = true
	all.use_custom_data = true
	all.mesh = mesh
	all.custom_aabb = AABB(Vector3(-1.6, 0.0, -6.3), Vector3(3.2, 3.2, 12.6))
	all.instance_count = many
	var one := MultiMeshInstance3D.new()
	one.name = named
	one.multimesh = all
	one.material_override = skin
	one.visibility_range_end = to
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if state:
		_dress(one, state)
	parent.add_child(one)


## 0 shut, 1 open: both leaves of every door come out a little and slide apart along the side.
static func open_doors(node: Node3D, how_far: float) -> void:
	var doors: Array = places().doors
	var out := smoothstep(0.0, 0.25, how_far) * OUT
	var along := smoothstep(0.15, 1.0, how_far) * ASIDE
	for part: String in ["leaf", "leaf_glass"]:
		var all: MultiMesh = (node.get_node(part) as MultiMeshInstance3D).multimesh
		for i in doors.size():
			# They come in pairs, the front one first.
			all.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(out, 0.0, doors[i] + (-along if i % 2 == 0 else along))))
			all.set_instance_custom_data(i, Color(doors[i], 0, 0, 0))
			all.set_instance_color(i, Color.WHITE)


static func _people() -> Dictionary:
	if not _folk:
		_folk = {"about": JSON.parse_string(FileAccess.get_file_as_string(HOME + "folk.json"))}
		var scene: Node = (load(HOME + "folk.gltf") as PackedScene).instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_folk[String(node.name)] = node.mesh
		scene.free()
	return _folk


func _clothes(who: String) -> ShaderMaterial:
	if not _wears.has(who):
		var about: Dictionary = _people().about
		var dye := PackedVector4Array()
		var limb := PackedVector4Array()
		for one: Array in about.stuff:
			dye.append(Vector4(one[1], one[2], one[3], one[4]))
			limb.append(Vector4(one[5], one[6], 0, 0))
		dye.resize(32)
		limb.resize(32)
		var at: Array = about[who].shoulder
		_wears[who] = town.shader("bus_folk", {"dye": dye, "limb": limb, "shoulder": Vector3(at[0], at[1], at[2]), "elbow": about[who].elbow, "neck": about[who].neck[1], "grown": float(who == "grown")})
	return _wears[who]


func _state(kind: String, options: Dictionary, fallback: int) -> Array:
	return super(kind, {"paint": COAT}.merged(options, true), fallback)


func _skin(which: String) -> ShaderMaterial:
	if _skins.has(which):
		return _skins[which]
	if which == "shade":
		return super(which)
	var table: Array = JSON.parse_string(FileAccess.get_file_as_string(HOME + "stuff.json"))
	var tone := PackedVector4Array()
	var how := PackedVector4Array()
	var number := {}
	for one: Array in table:
		number[one[0]] = tone.size()
		tone.append(Vector4(one[1][0], one[1][1], one[1][2], one[2]))
		how.append(Vector4(one[3], one[4], one[5], 2.0 if one[7] else float(one[6])))
	tone.resize(64)
	how.resize(64)
	var glass := which.ends_with("glass")
	var skin := town.shader("city_bus_glass" if glass else "city_bus", {"noise": town.noise, "tone": tone, "leaves": float(which.begins_with("leaf"))})
	if glass:
		skin.set_shader_parameter("window_stuff", number.window)
	else:
		for value: Array in [["how", how], ["plates", town.plates], ["livery", load(HOME + "livery.png")], ["pictures", load(HOME + "inside.png")], ["routes", load(HOME + "routes.png")], ["wheel", float(which == "wheel")]]:
			skin.set_shader_parameter(value[0], value[1])
		for name: String in ["snow", "plate", "paint", "black", "route", "print", "strip", "aglow"]:
			skin.set_shader_parameter(name + "_stuff", number[name])
	_skins[which] = skin
	return skin


static func livery_of(dice: float) -> int:
	var one := fmod(dice * 5.31, 1.0)
	return 0 if one < 0.67 else 1


## For tools/pictures.sh kits city_bus: both liveries, with a racer beside it, behind it, and nobody about. Then two that are parked,
## cleared and buried, from near and from where the far one takes over.
func demo() -> Array:
	var shots := []
	for i in 3:
		var seed := i * 40
		while livery_of(_state(KIND, {"seed": seed}, 1)[1].b) != i % 2:
			seed += 1
		var z := -14.0 - i * 34.0
		var node := moving(KIND, {"seed": seed})
		node.position = Vector3(-2.3, 0, z)
		town.add_child(node)
		KitVehicles.show_lamps(node, 9.0, 5.0)
		var folk := BusFolk.new(i + 3, places())
		var racer := FreeCar.new(town.plan)
		var spot: Vector2 = [Vector2(1.6, z + 2.0), Vector2(-1.5, z + 13.0), Vector2(200, 0)][i]
		racer.place(spot, Vector2(0, -1), 17.0)
		for k in 150:
			folk.step(1.0 / 60.0, Transform3D(Basis.IDENTITY, node.position), Vector2(0, -9), Vector2.ZERO, [racer], k / 60.0)
		for who: String in ["child", "grown"]:
			var all: MultiMesh = (node.get_node(who) as MultiMeshInstance3D).multimesh
			all.instance_count = folk.many(who == "child")
			all.buffer = folk.pack(who == "child")
		if i == 2:
			open_doors(node, 1.0)
		shots.append(["%d-side" % i, Vector3(5.4, 2.05, z + 2.0), Vector3(-2.0, 1.4, z - 0.3)])
		shots.append(["%d-close" % i, Vector3(1.7, 1.25, z + 2.6), Vector3(-1.4, 1.45, z + 0.3)])
		shots.append(["%d-back" % i, Vector3(-1.0, 1.25, z + 12.0), Vector3(-2.2, 1.6, z + 6.0)])
		shots.append(["%d-front" % i, Vector3(1.9, 1.5, z - 13.0), Vector3(-2.1, 1.5, z - 4.0)])
	for i in 2:
		var z := -124.0 - i * 20.0
		parked(KIND, Transform3D(Basis.IDENTITY, Vector3(5.6, 0.0, z)), {"seed": i * 7 + 2, "snow": float(i), "lit": 1.0 - i})
		shots.append(["parked-%d" % i, Vector3(-2.4, 1.6, z + 9.0), Vector3(5.0, 1.4, z)])
		shots.append(["parked-%d-far" % i, Vector3(-4.0, 1.6, z + STANDS + 3.0), Vector3(4.0, 1.4, z)])
	return shots
