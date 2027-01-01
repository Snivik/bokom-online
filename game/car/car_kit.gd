class_name CarKit
## A car model made ready for the street by tools/prepare_car.py, or one of our own by tools/car/into_game.py: its
## merged parts, dressed in our own paint, glass and lamp materials. Each kind is
## loaded once and shared by every car of that kind. -Z is forward, the origin is
## on the ground in the middle of the car.

## `head` and `tail` are the middles of the right-hand lamps, `factory` the paint
## colour in the model's own picture, `plates` where our number plates go: the middle of the front one and of the rear one,
## or the middles of the upper and lower edge of each if they lean. `ours` was built by us: its materials have
## names that say what they are (tools/car/models), so paint, chrome and each lamp are dressed by them. `age` is what the
## years have done to the paint, 0 to 1, `drive` are the numbers of CarModel in which it differs
## from the 2105, `low` how much lower it stands, `lamps` old bulbs, and `slower` how much longer it needs for a rally stage than that one.
const KINDS := {
	"2105": {"charm": Vector3(0.0, 1.228, -0.572), "head": Vector3(0.500, 0.690, -1.98), "tail": Vector3(0.520, 0.655, 2.02), "paint": {"carcass": Color(1, 1, 1), "carcass2": Color(1, 1, 1)},
		"plates": [Vector3(0.0, 0.445, -2.075), Vector3(0.0, 0.640, 2.010)]},
	"2108": {"head": Vector3(0.520, 0.655, -1.93), "tail": Vector3(0.560, 0.650, 1.93), "paint": {}, "plates": []},
	"2101": {"head": Vector3(0.600, 0.590, -1.98), "tail": Vector3(0.560, 0.575, 2.00), "paint": {"Paint_body": Color(0.93, 0.74, 0.27)}, "plates": []},
	"uaz452": {"head": Vector3(0.590, 0.910, -2.10), "tail": Vector3(0.860, 0.880, 2.16), "paint": {}, "plates": []},
	"ore": {"head": Vector3(0.589, 0.665, -1.93), "tail": Vector3(0.520, 0.743, 1.98), "paint": {}, "ours": true, "age": 0.6,
		"charm": Vector3(0.004, 1.236, -0.634), # where a toy hangs from the mirror
		"whip": Vector4(-0.7332, 0.914, -1.043, 0.952), # the aerial: its foot, and how long it is. See Whip
		"low": 0.030, # two fingers on worn springs: its wheels sit that much higher in the model (LOW in tools/car/models/2101/wheels.py), so all of it goes down by it
		"lamps": {"strength": 0.62, "colour": Color(1.0, 0.76, 0.46)}, # "dim yellow bulbs", and Electrics makes them follow the dynamo; cars without this have steady ones
		"plates": [[Vector3(0, 0.4055, -2.0155), Vector3(0, 0.2875, -1.9800)], [Vector3(0, 0.7910, 1.9428), Vector3(0, 0.6790, 1.9420)]], "board": Vector2(0.517, 0.109),
		# "Friends have been under the bonnet": 106 hp and four long gears, picked by the owner in the wizard (docs/cars/2101/picks.json)
		"drive": {"MASS": 1030, "YAW_INERTIA": 1480, "FRONT_AXLE": 1.115, "REAR_AXLE": 1.309, "WEIGHT_TRANSFER": 0.22, "WHEEL_RADIUS": 0.285, "WHEEL_INERTIA": 72, "ROLLING": 135, "AIR": 0.6, "GEARS": [3.753, 2.303, 1.493, 1], "FINAL_DRIVE": 4.3, "TORQUE": 142, "BITE": 300, "LIMIT": 6800, "SHIFT_UP": 6200, "SHIFTING": 0.28, "HOLDS": 0.85}, "slower": 1.03},
	# The racing version (docs/cars/2101/racing.md). `like` says where everything comes from that is not here, and its wheel, seats for people and engine.
	"ore9": {"like": "ore", "age": 0.75, "plates": [null, [Vector3(0, 0.7910, 1.9428), Vector3(0, 0.6790, 1.9420)]], "plate": 2.0,
		"past_seat": Vector3(0.24, 0.02, -0.05), # to see anything behind the car, the driver has to lean over
		"dead": {"tail": 1.0}, # no lamp at all at the back on the right: 1 right, -1 left
		"sprayed": {"bonnet": Color(0.012, 0.012, 0.013)}, "wheels": {1.0: Color(0.115, 0.050, 0.018)}, # what is painted from a can, and the steel of the wheels on one side
		"drive": {"MASS": 985, "YAW_INERTIA": 1400}},
	# The same with fir branches on its roof (docs/cars/2101/fir.md). `load` is what lies on top of the car that it is `like`; of its own it has nothing else.
	"ore9fir": {"like": "ore9", "load": "fir",
		"drive": {"MASS": 1009, "YAW_INERTIA": 1420, "WEIGHT_TRANSFER": 0.235, "AIR": 0.67, "PRESS": 0.45}}, # 24 kg high up, more wind, and the downforce it is said to make. PRESS 0 switches that off
	# The estate (docs/cars/2102). Cabin, engine, wheels and front half are the Öre's, and so is its origin: it stands 4 cm ahead of the true middle.
	"tvaa": {"like": "ore", "tail": Vector3(0.660, 0.790, 1.82), "plates": [[Vector3(0, 0.4055, -2.0155), Vector3(0, 0.2875, -1.9800)], [Vector3(0, 0.4890, 1.8765), Vector3(0, 0.3770, 1.8765)]],
		"panes": {"slope": 1.035}, # its rear windows stand nearly upright
		"gnaws": 0.5, # less rust on its edges, and browner: on light paint black spots along an arch look like torn metal
		"haze": 0.0, # its tail light does not shine in the air: that close to an upright tail it made a red blotch in the middle of the doors
		"repainted": {"doors": ["door_br", Vector3(0.88, 0.80, 0.88)], "body": ["wing_fl", Vector3(1.06, 1.10, 1.45)]},
		"drive": {"MASS": 1130, "YAW_INERTIA": 1700, "FRONT_AXLE": 1.235, "REAR_AXLE": 1.189, "WEIGHT_TRANSFER": 0.235, "WHEEL_RADIUS": 0.285, "WHEEL_INERTIA": 72, "ROLLING": 145, "AIR": 0.68, "GEARS": [3.753, 2.303, 1.493, 1], "FINAL_DRIVE": 4.44, "TORQUE": 142, "BITE": 300, "LIMIT": 6800, "SHIFT_UP": 6200, "SHIFTING": 0.28, "HOLDS": 0.85}, "slower": 1.03},
	# The estate made ready for winter races (docs/cars/2102/versions.md). Its bashed corner in front is part of the model and always looks like that.
	"tvaa2": {"like": "tvaa", "age": 0.92, "gnaws": 1.0, "plates": [null, [Vector3(0, 0.4890, 1.8765), Vector3(0, 0.3770, 1.8765)]],
		"past_seat": Vector3(0.24, 0.02, -0.05),
		"dead": {"head": 1.0}, # the headlamp on the right: no glow, no beam
		"repainted": {"doors": ["door_br", Vector3(0.90, 0.96, 1.04)], "body": ["wing_fl", Vector3(1.10, 1.04, 0.98)]},
		"drive": {"MASS": 1095, "YAW_INERTIA": 1640, "AIR": 0.66}},
	# The ordinary one with fir branches on its rack, over the sledge.
	"tvaafir": {"like": "tvaa", "load": "fir_estate",
		"drive": {"MASS": 1156, "YAW_INERTIA": 1725, "WEIGHT_TRANSFER": 0.25, "AIR": 0.75, "PRESS": 0.45}},
	# The ordinary one with diodes stuck where the glass of its tail lamps was. Its `load` is those lamps. `loose`: they hang on one bad wire.
	"tvaaled": {"like": "tvaa", "load": "diodes", "loose": true},
	"uaz469": {"head": Vector3(0.610, 0.900, -1.74), "tail": Vector3(0.720, 0.830, 1.80), "paint": {}, "plates": []},
}
## Those one can sit in, the usual one first: name and a line about it in the menu. Each has a Cabin.
const DRIVEN := {
	"ore": ["Амбар Öre", "Built part by part from photos of a 1974 saloon. Silver dials, no rev counter."],
	"ore9": ["Амбар Öre №9", "The same car after some winters of racing on ice. Nobody has straightened anything."],
	"ore9fir": ["Амбар Öre №9 с ёлкой", "Number 9 with fir branches, glass balls and snow on its roof. They say it presses the car down."],
	"tvaa": ["Амбар Tvåa", "The estate: barn doors at the back, potatoes inside, a sledge on the roof. The heavy end swings out late and far."],
	"tvaa2": ["Амбар Tvåa №2", "The estate for long winter races: a cage, two spare wheels and one headlamp. The other one met a gatepost."],
	"tvaafir": ["Амбар Tvåa с ёлкой", "The estate with fir branches on its rack. The sledge is still under there, and so are the potatoes."],
	"tvaaled": ["Амбар Tvåa на диодах", "The glass of its tail lamps is gone. A reel of diodes and half a roll of blue tape took its place."],
	"2105": ["2105", "The first car of this game, with a rev counter."],
}
## Colours these cars really came in: white, beige, cherry, dark blue, green, aubergine, wet asphalt, red, light blue, yellow.
const PAINTS := [Color(0.62, 0.62, 0.59), Color(0.44, 0.37, 0.25), Color(0.115, 0.010, 0.014), Color(0.018, 0.032, 0.095), Color(0.022, 0.060, 0.034), Color(0.050, 0.013, 0.042), Color(0.070, 0.074, 0.082), Color(0.34, 0.022, 0.012), Color(0.13, 0.24, 0.33), Color(0.62, 0.36, 0.045)]
const BODY := ["body", "bonnet", "doors", "wipers"] # snow and grime land on these
const WORN := ["body", "bonnet", "doors"] # and the years on these
## The painted sheets, in the order in which tools/car/into_game.py numbers them.
const PANELS := ["", "wing_fl", "wing_fr", "wing_bl", "wing_br", "door_fl", "door_fr", "door_bl", "door_br", "bonnet", "boot", "roof", "panel_front", "panel_rear", "sill_l", "sill_r", "flap", "gate_l", "gate_r"]
## One door and one wing were sprayed again some time, nearly in the right shade: which, and what became of the colour. That was mixed for red;
## a kind with another colour brings its own, `repainted`.
const REPAINTED := {"doors": ["door_fr", Vector3(0.88, 0.74, 0.88)], "body": ["wing_fl", Vector3(1.04, 1.40, 1.15)]}
## The lamp glasses of our own cars: what lights them (see car_lens.gdshader), and the colour of that light.
const LENSES := {
	"lens_head": [Vector4(1, 0, 0, 0), Color(1.0, 0.70, 0.34)], "lens_side": [Vector4(0, 0, 1, 0), Color(1.0, 0.36, 0.03)], "lens_turn": [Vector4(0, 0, 1, 0), Color(1.0, 0.36, 0.03)],
	"lens_tail": [Vector4(0, 0.5, 0, 0), Color(1.0, 0.02, 0.008)], "lens_brake": [Vector4(0, 1, 0, 1), Color(1.0, 0.03, 0.015)], "lens_number": [Vector4(0, 0.4, 0, 0), Color(1.0, 0.85, 0.6)],
	"lens_diode_tail": [Vector4(0, 0.85, 0, 0), Color(1.0, 0.004, 0.002)], "lens_diode_brake": [Vector4(0, 0.85, 0, 1), Color(1.0, 0.004, 0.002)], "lens_diode_turn": [Vector4(0, 0, 1.4, 0), Color(1.0, 0.26, 0.005)], # small, so brighter
	"lens_reverse": [Vector4.ZERO, Color.WHITE], "lens_dead": [Vector4.ZERO, Color.WHITE], # nobody lights these
}
const INSIDE := ["inside", "steering", "cluster", "mirror", "mirror_faces", "knobs"]
const GLASS := ["glass", "glass_front", "glass_side", "glass_back"]

## Pictures with this in their name stay on the computer of whoever has them: git ignores them and builds leave them out. Others see the ones that come with the game,
## and so do pictures, films and tests, unless somebody asks for these with --own: a picture is soon passed on.
const OWN := "own_"
const LOADS := ["needles", "trim", "snow"] # what a load is made of: each part is there for near, and as "far_…" for further away
const GARLAND := ["load_garland", "load_garland_pools"] # and the lights on the dashboard that come with it: the string itself, and what it throws on things
const LOAD_FAR := 26.0 # metres: from here on the simple one


static var ready := {} # kind, and "kind parked" -> CarKit
static var _whole := {} # kind -> see facts()

var kind: String
var about: Dictionary
var parts := {} # part -> Mesh
var places := {} # part or wheel -> Transform3D
var dressed := {} # part -> Array of materials, one per surface
var radius := 0.3 # of a wheel
var low := 0.0 # how far below the road the origin of the model belongs
var resting := false # parked, with no lamp on


## `which` if one can drive it, or else what everybody drove before there was a choice.
static func driven(which: Variant) -> String:
	return which if which is String and DRIVEN.has(which) else "2105"


## What others are told about a car, and what they make of it. One with a load goes by the name of the car under it, and the load is
## said beside that: a game or a server that is older than the load then shows the car without it, and not some other car.
static func told(which: String) -> Dictionary:
	return {"car": KINDS[which].like, "load": KINDS[which].load} if KINDS[which].has("load") else {"car": which}


static func heard(said: Dictionary) -> String:
	var car := driven(said.get("car"))
	var carries: Variant = said.get("load")
	if carries is String:
		for which: String in DRIVEN:
			if KINDS[which].get("load", "") == carries and KINDS[which].like == car:
				return which
	return car


## How it drives: what differs from CarModel's own numbers, under the same names.
static func numbers(which: String) -> Dictionary:
	return facts(which).get("drive", {})


## All that is known about a kind, with what it takes from the one that it is a version of.
static func facts(which: String) -> Dictionary:
	var own: Dictionary = KINDS[which]
	if not own.has("like"):
		return own
	if not _whole.has(which):
		var from := facts(own.like)
		var all := from.merged(own, true)
		all["drive"] = (from.get("drive", {}) as Dictionary).merged(own.get("drive", {}), true)
		_whole[which] = all
	return _whole[which]


## Which car this one is a version of, or itself.
static func family(which: String) -> String:
	while KINDS.has(which) and KINDS[which].has("like"):
		which = KINDS[which].like
	return which


## The folder with its model. A car that only carries something is the same metal as the one without.
static func model(which: String) -> String:
	return KINDS[which].like if KINDS[which].has("load") else which


static func of(which: String, noise: Texture2D, plates: Texture2D, parked := false) -> CarKit:
	var key := which + (" parked" if parked else "")
	if not ready.has(key):
		var kit := CarKit.new()
		kit._load(which, noise, plates, parked)
		ready[key] = kit
	return ready[key]


func _load(which: String, noise: Texture2D, plates: Texture2D, parked: bool) -> void:
	kind = which
	about = facts(which)
	resting = parked
	var scene: Node = (load("res://car/models/%s/car.gltf" % model(which)) as PackedScene).instantiate()
	for node: Node3D in scene.find_children("*", "Node3D", true, false):
		places[String(node.name)] = node.transform
		if node is MeshInstance3D:
			parts[String(node.name)] = (node as MeshInstance3D).mesh
	scene.free()
	if not parts.has("wheel"):
		parts["wheel"] = of(about.like, noise, plates, parked).parts.wheel
		places["wheel"] = Transform3D.IDENTITY
	if about.has("load"):
		_take_load(noise)
	low = about.get("low", 0.0)
	radius = places.wheel_fr.origin.y - low
	var cap: ShaderMaterial = null
	if parked:
		cap = _shader("snow_cap", {"noise": noise})
	if parts.has("shade"): # a rough copy of the car, and plain rollers for its wheels, cast the shadows
		var tyre: AABB = (parts.wheel as Mesh).get_aabb()
		var roller := CylinderMesh.new()
		roller.radial_segments = 24
		roller.rings = 0
		roller.top_radius = tyre.size.y * 0.48
		roller.bottom_radius = roller.top_radius
		roller.height = tyre.size.x * 0.9
		parts["wheel_shade"] = roller
		var dark := StandardMaterial3D.new()
		dark.cull_mode = BaseMaterial3D.CULL_DISABLED
		dressed["shade"] = [] as Array[Material]
		for i in (parts.shade as Mesh).get_surface_count():
			dressed.shade.append(dark)
		dressed["wheel_shade"] = [dark]
	for part: String in parts:
		if dressed.has(part):
			continue
		var mesh: Mesh = parts[part]
		var list: Array[Material] = []
		for i in mesh.get_surface_count():
			var from: BaseMaterial3D = mesh.surface_get_material(i)
			if about.has("ours") and part.begins_with("lamps") and LENSES.has(from.resource_name):
				var lens: Array = LENSES[from.resource_name]
				list.append(_shader("car_lens", {"noise": noise, "tone": from.albedo_color, "kind": lens[0], "glow": lens[1]}))
			elif about.has("ours") and part.begins_with("lamps"):
				list.append(from)
			elif part in GLASS:
				var glass := _shader("car_glass", {"noise": noise, "snowed": 1.0 if parked else 0.12})
				glass.next_pass = cap
				list.append(glass)
			elif part == "stickers":
				var own := _own(which, from.resource_name)
				list.append(_shader("car_sticker", {"noise": noise, "print": own if own else from.albedo_texture, "age": about.get("age", 0.5)}))
			elif part.begins_with("lamps"):
				list.append(_shader("car_lamps", {"noise": noise, "colour": from.albedo_texture, "tone": from.albedo_color, "front": float(part == "lamps_front")}))
			elif part in INSIDE:
				list.append(from)
			else:
				var factory: Color = (from.albedo_color if about.has("ours") and from.resource_name == "paint_red" else about.paint.get(from.resource_name, Color.BLACK) as Color).srgb_to_linear()
				var skin := _shader("car_skin", {"noise": noise, "colour": from.albedo_texture, "tone": from.albedo_color, "rough": from.roughness, "metal": from.metallic,
					"factory": Vector3(factory.r, factory.g, factory.b), "cover": 0.0 if part == "wheel" or (about.has("ours") and from.resource_name != "paint_red") else (0.72 if parked else 0.26)})
				if about.has("ours") and part == "wheel": # its middle is its origin, so all of it would count as low down
					skin.set_shader_parameter("soiled", 0.3)
				if about.has("whip") and part == "body" and from.resource_name == "chrome":
					skin.set_shader_parameter("whip", about.whip)
				if about.has("age") and part in WORN:
					skin.set_shader_parameter("age", about.age)
					skin.set_shader_parameter("gnaws", about.get("gnaws", 1.0))
					skin.set_shader_parameter("chromed", float(from.resource_name == "chrome"))
					skin.set_shader_parameter("axles", Vector3(places.wheel_fr.origin.z, places.wheel_br.origin.z, radius + low))
					var again: Dictionary = about.get("repainted", REPAINTED)
					if again.has(part):
						skin.set_shader_parameter("other_panel", PANELS.find(again[part][0]))
						skin.set_shader_parameter("other", again[part][1])
					if part in about.get("sprayed", {}) and from.resource_name == "paint_red":
						var can: Color = about.sprayed[part]
						skin.set_shader_parameter("sprayed", Vector4(can.r, can.g, can.b, 1.0))
				if from.roughness_texture:
					skin.set_shader_parameter("finish", from.roughness_texture)
				if from.normal_texture:
					skin.set_shader_parameter("bumps", from.normal_texture)
				if part != "wheel":
					skin.next_pass = cap
				list.append(skin)
		dressed[part] = list
	for side: float in about.get("wheels", {}):
		var steel: Color = about.wheels[side]
		var list: Array[Material] = []
		for i in (parts.wheel as Mesh).get_surface_count():
			var skin: ShaderMaterial = dressed.wheel[i]
			if (parts.wheel as Mesh).surface_get_material(i).resource_name == "wheel_steel":
				skin = skin.duplicate()
				skin.set_shader_parameter("tone", steel.linear_to_srgb())
				skin.set_shader_parameter("rough", 0.92)
				skin.set_shader_parameter("metal", 0.1)
			list.append(skin)
		dressed["wheel %d" % signf(side)] = list
	if about.plates:
		var quad := QuadMesh.new()
		quad.size = about.get("board", Vector2(0.52, 0.112))
		parts["plate"] = quad
		var own := _own(which, "plate")
		dressed["plate"] = [_shader("plate", {"plates": own, "noise": noise, "rows": 1.0} if own else {"plates": plates, "noise": noise})]


## Whether lights on its dashboard come with what it carries.
static func garlanded(which: String) -> bool:
	return KINDS[which].has("load") and ResourceLoader.exists("res://car/models/%s/garland.gltf" % KINDS[which].load)


## What lies on its roof, as parts of their own: "load_needles", "load_far_needles" and so on, and "load_shade", which casts the shadow.
## Or other lamps, in the place of those that the car had.
func _take_load(noise: Texture2D) -> void:
	var folder := "res://car/models/%s/" % about.load
	var twigs := folder if ResourceLoader.exists(folder + "twigs.png") else "res://car/models/fir/" # one picture of them does for every car
	var scene: Node = (load(folder + "load.gltf") as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).begins_with("lamps"):
			parts[String(node.name)] = node.mesh # dressed with the rest
			continue
		var part := "load_" + String(node.name).trim_prefix(str(about.load) + "_")
		parts[part] = node.mesh
		places[part] = Transform3D.IDENTITY
		if part.ends_with("needles"):
			dressed[part] = [_shader("fir_needles", {"picture": load(twigs + "twigs.png"), "bumps": load(twigs + "twigs_bumps.png"), "noise": noise})]
		elif part != "load_shade":
			dressed[part] = [_shader("fir_trim", {"noise": noise, "is_snow": part.ends_with("snow")})]
		else:
			dressed[part] = [StandardMaterial3D.new()]
	scene.free()
	if ResourceLoader.exists(folder + "garland.gltf"): # lights on the dashboard belong to it
		scene = (load(folder + "garland.gltf") as PackedScene).instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			parts["load_" + String(node.name)] = node.mesh
			dressed["load_" + String(node.name)] = [_shader(String(node.name), {})]
		scene.free()


## Puts only the load on a car that is there already. Returns what of it moves, for RoofLoad.
func put_load(parent: Node3D, seen_from := 0.0) -> Array[MeshInstance3D]:
	var moves: Array[MeshInstance3D] = []
	if not parts.has("load_shade"):
		return moves
	put("load_shade", parent).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for one: String in LOADS:
		for far: bool in [false, true]:
			var node := put(("load_far_" if far else "load_") + one, parent)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_begin = LOAD_FAR if far else 0.0
			node.visibility_range_end = seen_from if far else LOAD_FAR
			moves.append(node)
	return moves


## See OWN. Null where there is none, or where it is not to be seen.
static func _own(which: String, name: String) -> Texture2D:
	var said := Array(OS.get_cmdline_user_args())
	var plays: bool = Engine.get_main_loop().get_script() == null and not said.any(func(one: String) -> bool: return one.begins_with("--shots"))
	var file := "res://car/models/%s/%s%s.png" % [model(which), OWN, name]
	return load(file) if (plays or "--own" in said) and ResourceLoader.exists(file) else null


static func _shader(name: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name)
	for key: String in values:
		if values[key] != null:
			m.set_shader_parameter(key, values[key])
	return m


## Add one part to `parent`, dressed as itself or as something else in `dressed`.
func put(part: String, parent: Node3D, at := Transform3D.IDENTITY, dress := part) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = parts[part]
	for i in dressed[dress].size():
		node.set_surface_override_material(i, dressed[dress][i])
	node.transform = at
	parent.add_child(node)
	return node


## A whole car. Returns its lamp glasses and the four wheel hubs.
## `seen_from` hides it beyond that distance; 0 always draws it.
func assemble(parent: Node3D, paint: Color, plate: float, with_inside := true, seen_from := 0.0) -> Dictionary:
	var made := {"lamps": [], "wheels": [] as Array[Node3D], "load": put_load(parent, seen_from)}
	for part: String in parts:
		if part.begins_with("load_") or part in ["wheel", "wheel_shade", "plate"] or (part in INSIDE and not with_inside):
			continue
		var node := put(part, parent, places[part])
		node.visibility_range_end = seen_from if part != "stickers" else 70.0
		if parts.has("shade"):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part == "shade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part in BODY:
			node.set_instance_shader_parameter("own_paint", Vector3(paint.r, paint.g, paint.b))
		if part.begins_with("lamps"):
			made.lamps.append(node)
		if part in INSIDE:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 45.0
	if with_inside and parts.has("load_garland"):
		for part: String in GARLAND:
			var lights := put(part, parent)
			lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lights.visibility_range_end = 45.0
	for name: String in ["wheel_fl", "wheel_fr", "wheel_bl", "wheel_br"]:
		var hub := Node3D.new()
		hub.position = places[name].origin
		parent.add_child(hub)
		var dress := "wheel %d" % signf(hub.position.x)
		var tyre := put("wheel", hub, Transform3D(Basis(Vector3.UP, 0.0 if hub.position.x > 0.0 else PI), Vector3.ZERO), dress if dressed.has(dress) else "wheel")
		tyre.visibility_range_end = seen_from * 0.55
		if parts.has("shade"):
			tyre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var roller := put("wheel_shade", hub, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO))
			roller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			roller.visibility_range_end = tyre.visibility_range_end
		made.wheels.append(hub)
	for i in about.plates.size():
		if about.plates[i] == null:
			continue
		var at := Transform3D(Basis(Vector3.UP, PI if i == 0 else 0.0), Vector3.ZERO)
		if about.plates[i] is Vector3:
			at.origin = about.plates[i]
		else:
			var up: Vector3 = (about.plates[i][0] - about.plates[i][1]).normalized()
			at.basis = Basis(at.basis.x, up, at.basis.x.cross(up))
			at.origin = (about.plates[i][0] + about.plates[i][1]) * 0.5 + at.basis.z * 0.0026 # just clear of the board of the model
		var board := put("plate", parent, at)
		board.set_instance_shader_parameter("own_pick", about.get("plate", plate))
		board.set_instance_shader_parameter("own_lamp", 0.0 if i == 0 or resting else 0.45)
		board.visibility_range_end = 60.0
	return made
