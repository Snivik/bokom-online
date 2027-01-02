class_name StreetCars
extends KitVehicles
## Cars of our own that nobody sits in: the ones that drive around you and stand at the roadside. Their models come from
## tools/car/street and lie in game/car/street; how to make one is in .claude/skills/build-car/references/street.md.
## They are asked for as in KitVehicles: parked(), moving(), finish(). -Z is forward, the origin is on the ground in the middle.
##
## A model is one mesh for all that is not glass and one for the glass, and every car of every kind has the same two
## materials. What differs from car to car comes from its `seed`, which is the same for all players: paint, dirt,
## plate, rims, grille, what the headlamps are filled with, who drives it.

## The cars. `paints` if it doesn't come in all colours, `rims` are the other wheels in its file, `sizes` what the
## model itself doesn't say. To add one, put its folder into game/car/street and its name here.
const STREET := {
	"saloon": {},
	"crossover": {},
	"minivan": {},
	"taxi": {"paints": [Color(0.80, 0.44, 0.006)]},
	"van": {"paints": [Color(0.58, 0.58, 0.565), Color(0.58, 0.58, 0.565), Color(0.30, 0.31, 0.32), Color(0.010, 0.024, 0.080)]},
	"bus": {"ours": true, "haze": 0.5}, # built by CityBus
}
const FOLDER := "res://car/street/"
## White, black, graphite, silver, dark blue, brown, dark red, grey green, beige, petrol, bright red, light blue. Most are not coloured, as on any street.
const COLOURS := [Color(0.60, 0.60, 0.58), Color(0.60, 0.60, 0.58), Color(0.008, 0.008, 0.009), Color(0.012, 0.012, 0.013), Color(0.055, 0.058, 0.063), Color(0.12, 0.125, 0.13), Color(0.30, 0.31, 0.32), Color(0.30, 0.31, 0.32),
	Color(0.010, 0.024, 0.080), Color(0.085, 0.055, 0.035), Color(0.150, 0.010, 0.012), Color(0.045, 0.065, 0.050), Color(0.38, 0.33, 0.25), Color(0.010, 0.060, 0.075), Color(0.36, 0.020, 0.012), Color(0.14, 0.24, 0.34)]
const WEATHER := ["paint", "black", "plastic", "rubber", "alloy", "alloy_dark", "steel", "red", "sign", "plate", "board", "chrome"] # what gets dirty and snowed on
const STANDS := 34.0 # metres from which a parked car is the far one
const DRIVES := 52.0 # and one that drives
const CLOSE := 16.0 # metres of the groups in which parked cars show their fine model: every car of a group passes through the graphics card, also those that the shader then hides
const PEOPLE := 40.0 # up to here one sees who is inside

static var _models := {} # kind -> {"about": ..., "parts": name -> Mesh, "places": name -> Vector3}
static var _table := []

var _skins := {} # name -> ShaderMaterial


## Size, lamps and wheels, as KitVehicles.SIZES has them.
static func facts(kind: String) -> Dictionary:
	return model(kind).about


static func has(kind: String) -> bool:
	return STREET.has(kind)


static func model(kind: String) -> Dictionary:
	if not _models.has(kind):
		var folder: String = FOLDER + kind
		var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "/facts.json"))
		for key: String in about:
			if about[key] is Array and about[key].size() == 3 and about[key][0] is float: # three beacons are no place, nor are three names
				about[key] = Vector3(about[key][0], about[key][1], about[key][2])
		about.merge(STREET.get(kind, {}), true)
		about.ours = true # its tail lamps are deep and bright by themselves: see CarLook._light_tail
		about.behind = about.length * 0.5 - about.tail.z + 0.20 # the tail is round, and its middle is further back than its lamps
		var parts := {}
		var places := {}
		var scene: Node = (load(folder + "/car.gltf") as PackedScene).instantiate()
		for node: Node3D in scene.find_children("*", "Node3D", true, false):
			if node is MeshInstance3D:
				parts[String(node.name)] = (node as MeshInstance3D).mesh
			else:
				places[String(node.name)] = node.position
		scene.free()
		_models[kind] = {"about": about, "parts": parts, "places": places}
	return _models[kind]


# --- What the game asks for ---------------------------------------------------------

## A standing car. Options: `seed`, `snow` (0 driven today, 1 buried), `paint`, `dirt` (0 to 1), `lit` (0 to 1, lamps on).
func parked(kind: String, place: Transform3D, options := {}) -> void:
	var state := _state(kind, options, hash(Vector3i(place.origin * 8.0)))
	var about := facts(kind)
	town.taken.note("car", kind, Taken.patch(place, Rect2(-about.width * 0.5, -about.length * 0.5, about.width, about.length)), 0.0, about.height)
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / Town.CELL).floor())
	(_waiting.get_or_add(kind, {}) as Dictionary).get_or_add(cell, []).append([place, state[0], state[1]])


## One car that can drive. Its children are "body", "glass", "far", "shade", people, and the hubs "wheel_fl" and so on: turn them
## about x to roll and the front ones about y to steer. The lamps follow `own_lamps` of "body" and "far", see KitVehicles.show_lamps.
func moving(kind: String, options := {}) -> Node3D:
	var state := _state(kind, options, 1)
	state[1].r *= 0.5 # the wind takes most of it, and a thick dust makes blotches on black glass
	var made := model(kind)
	var node := Node3D.new()
	node.name = kind
	_put(node, "body", made.parts.body, "body", state, 0.0, DRIVES)
	_put(node, "glass", made.parts.body_glass, "glass", state, 0.0, DRIVES)
	_put(node, "far", made.parts.far, "far", state, DRIVES, town.reach + 20.0)
	var shade := _put(node, "shade", made.parts.far, "shade", [], 0.0, DRIVES)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var seed: float = state[1].b
	if options.get("people", true):
		_put(node, "driver", made.parts.driver, "body", state, 0.0, PEOPLE)
		if made.parts.has("riders") and fmod(seed * 57.3, 1.0) < 0.3:
			_put(node, "riders", made.parts.riders, "body", state, 0.0, PEOPLE)
	var wheels: Array = ["wheel", "wheel_b", "wheel_c"].filter(func(one: String) -> bool: return made.parts.has(one))
	# The same dice as in the shader, where a parked car picks its rims.
	var tyre: Mesh = made.parts[wheels[int(fmod(seed * 17.31, 1.0) * 2.999) % wheels.size()]]
	for hub: String in made.places:
		if not hub.begins_with("wheel_"):
			continue
		var wheel := Node3D.new()
		wheel.name = hub
		wheel.position = made.places[hub]
		node.add_child(wheel)
		_put(wheel, "tyre", tyre, "wheel", state, 0.0, DRIVES).rotation.y = 0.0 if wheel.position.x > 0.0 else PI
	return node


func _put(parent: Node3D, named: String, mesh: Mesh, skin: String, state: Array, from: float, to: float) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.name = named
	one.mesh = mesh
	one.material_override = _skin(skin)
	one.visibility_range_begin = from
	one.visibility_range_end = to
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if skin == "far" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if state:
		_dress(one, state)
	parent.add_child(one)
	return one


func finish() -> void:
	var heaps := {} # kind -> places where snow has been ploughed against the car
	for kind: String in _waiting:
		var parts: Dictionary = model(kind).parts
		for cell: Vector2i in _waiting[kind]:
			var list: Array = _waiting[kind][cell]
			for one: Array in list:
				if one[2].r > 0.6:
					heaps.get_or_add(kind, []).append(one[0])
			var home := town.home((list[0][0] as Transform3D).origin)
			# Every car picks its own mesh in the shader, so a group holds all colours and rims.
			var close := {}
			for one: Array in list:
				(close.get_or_add(Vector2i((Vector2(one[0].origin.x, one[0].origin.z) / CLOSE).floor()), []) as Array).append(one)
			for part: Array in [["stand", "stand", Vector2(0.0, STANDS)], ["stand_glass", "glass", Vector2(0.0, STANDS)], ["far", "far", Vector2(STANDS, 9999.0)], ["far", "shade", Vector2(0.0, 9999.0)]]:
				var fine: bool = part[2].y == STANDS
				for group: Array in close.values() if fine else [list]:
					var many := MultiMesh.new()
					many.transform_format = MultiMesh.TRANSFORM_3D
					many.use_colors = true
					many.use_custom_data = true
					many.mesh = parts[part[0]]
					many.instance_count = group.size()
					for i in group.size():
						many.set_instance_transform(i, group[i][0])
						many.set_instance_color(i, group[i][1])
						many.set_instance_custom_data(i, group[i][2])
					var node := MultiMeshInstance3D.new()
					node.multimesh = many
					node.material_override = _skin(part[1])
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part[1] == "shade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if part[1] != "shade":
						node.set_instance_shader_parameter("own_range", part[2])
					node.visibility_range_end = FAR if part[1] == "far" else STANDS + (CLOSE if fine else Town.CELL) * 0.75
					if part[1] != "far": # its cars swap one by one, so the group as a whole must not fade
						node.visibility_range_end_margin = 0.01
					home.add_child(node)
	for kind: String in heaps:
		town.scatter(Shape.heap_round(facts(kind)), town.shader("snowy", {"noise": town.noise, "base": Color(0.62, 0.65, 0.70), "cover": 1.0}), heaps[kind], false, 90.0)
	_waiting.clear()


# --- How they look --------------------------------------------------------------------

func _state(kind: String, options: Dictionary, fallback: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", fallback)
	var paints: Array = facts(kind).get("paints", COLOURS)
	var picked: Color = paints[dice.randi() % paints.size()]
	var paint: Color = options.get("paint", picked)
	paint.a = options.get("dirt", dice.randf_range(0.45, 1.0))
	return [paint, Color(options.get("snow", 0.0), dice.randf(), dice.randf(), options.get("lit", 0.0))]


func _skin(which: String) -> ShaderMaterial:
	if not _skins.has(which):
		if which == "shade":
			_skins[which] = town.shader("street_shade")
			return _skins[which]
		if not _table:
			_table = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "stuff.json"))
		var tone := PackedVector4Array()
		var how := PackedVector4Array()
		for one: Array in _table:
			tone.append(Vector4(one[1][0], one[1][1], one[1][2], one[2]))
			how.append(Vector4(one[3], one[4], one[5], float(one[0] in WEATHER)))
		tone.resize(64)
		how.resize(64)
		var skin := town.shader("street_glass" if which == "glass" else "street_car", {"noise": town.noise, "tone": tone})
		if which != "glass":
			for value: Array in [["how", how], ["plates", town.plates], ["wheel", float(which == "wheel")], ["swell", 0.13 if which == "far" else 0.0]]:
				skin.set_shader_parameter(value[0], value[1])
		_skins[which] = skin
	return _skins[which]


# --- For tools/pictures.sh kits street_cars ----------------------------------------------

func demo() -> Array:
	var shots := []
	var along := 0.0
	var number := 0
	for kind: String in STREET.keys().filter(func(one: String) -> bool: return one != CityBus.KIND):
		for snow: float in [0.0, 0.0, 0.35, 1.0]:
			parked(kind, Transform3D(Basis.IDENTITY, Vector3(5.3, 0.0, -6.0 - along)), {"seed": number * 7 + 3, "snow": snow})
			number += 1
			along += 6.4
		var node := moving(kind, {"seed": number + 20})
		node.position = Vector3(-1.6, 0, -6.0 - along + 12.8)
		town.add_child(node)
		show_lamps(node, 18.0, 12.0, RIGHT_ON)
		var z := -6.0 - along + 12.8
		shots.append([kind + "-back", Vector3(1.6, 1.5, z + 6.0), Vector3(-1.2, 0.7, z)])
		shots.append([kind + "-front", Vector3(1.4, 1.3, z - 6.2), Vector3(-1.5, 0.7, z)])
		shots.append([kind + "-parked", Vector3(1.0, 1.5, z + 12.0), Vector3(5.3, 0.6, z + 5.0)])
		shots.append([kind + "-snow", Vector3(1.0, 1.6, z + 0.5), Vector3(5.3, 0.6, z - 5.0)])
		shots.append([kind + "-wheel", Vector3(0.9, 0.7, z - 2.6), Vector3(-0.8, 0.45, z - 1.3)])
		along += 6.4
	return shots


const RIGHT_ON := 59.0 # CarLook.RIGHT
