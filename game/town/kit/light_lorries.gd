class_name LightLorries
extends StreetCars
## Vans, light lorries and tow trucks: one cab and one chassis of our own, the Сайгак, see docs/cars/saiga/design.md. Models and the picture of all
## prints come from tools/car/street/saiga.py and saiga/livery.py. Asked for like StreetCars, which does most of the work.
##
## Which firm a lorry belongs to follows from its seed, as its paint does. It travels to the shader as the whole part of the number for its plate.

## What may be printed on each. A tent has no back doors, so its words may be wider; and nobody writes in the dirt on cloth.
const KINDS := {
	"saiga_van": ["utkovoz", "suhar", "pelmen", "skvoznyak", "wash_me", "was_white", "was_white"],
	"saiga_box": ["utkovoz", "suhar", "pelmen", "pelmen", "skvoznyak", "wash_me"],
	"saiga_tent": ["perforatych", "perforatych", "movers", "elki", "plain"],
	"saiga_bed": ["plain"],
	"saiga_tow": ["plain"],
	"tsap": ["plain"], # these three are cars with a print: the pickup of the road patrol, the каблучок and a taxi
	"kabluk": ["plain"],
	"chereshnya": ["plain"],
}
const OWN := {"saiga_tow": Color(0.58, 0.58, 0.565), "tsap": Color(0.006, 0.270, 0.080), "kabluk": Color(0.80, 0.42, 0.003), "chereshnya": Color(0.80, 0.44, 0.006)} # those that come in one colour
## What "saiga" in a list of traffic may turn out to be. With a list this short a tow truck is as likely as any other.
const ANY := ["saiga_tent", "saiga_van", "saiga_box", "saiga_bed", "saiga_tow"]
const FACTORY := Color(0.58, 0.58, 0.565)
const CABS := [FACTORY, FACTORY, FACTORY, Color(0.30, 0.31, 0.32), Color(0.040, 0.095, 0.210), Color(0.045, 0.085, 0.055), Color(0.33, 0.27, 0.17), Color(0.20, 0.022, 0.016)] # as they leave the works, grey, blue, green, sand, dark red
const MUD := 1.15 # metres that the dirt of the road reaches
const EMPTY := 4 # one tow truck in so many has nothing on its bed

static var _printed: Shader
static var _book := {} # saiga.json


## The kind of car `number` of the traffic. Everybody has to draw the same, so the number is all it may depend on.
static func drawn(kind: String, number: int) -> String:
	return ANY[(number * 3 + floori(number / 10.0)) % ANY.size()] if kind == "saiga" else kind


static func book() -> Dictionary:
	if not _book:
		_book = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "saiga.json"))
	return _book


## As in StreetCars. A tow truck has more children: "load", one of our cars as it stands at the roadside, and the belts over its tyres.
func moving(kind: String, options := {}) -> Node3D:
	var node := super(kind, options)
	var about := facts(kind)
	if not about.has("load"):
		return node
	var dice := absi(hash([options.get("seed", 1), "load"]))
	if options.get("empty", dice % EMPTY == 0):
		return node
	var other: String = options.get("carries", about.carries[dice / EMPTY % about.carries.size()])
	var parts: Dictionary = StreetCars.model(other).parts
	var load := Node3D.new()
	load.name = "load"
	load.position = about.load
	node.add_child(load)
	var street := town.street
	var state := street._state(other, {"seed": dice, "snow": 0.45, "dirt": 1.0}, 1)
	street._put(load, "car", parts.stand, "stand", state, 0.0, DRIVES)
	street._put(load, "glass", parts.stand_glass, "glass", state, 0.0, DRIVES)
	street._put(load, "far", parts.far, "far", state, DRIVES, town.reach + 20.0)
	street._put(load, "shade", parts.far, "shade", [], 0.0, DRIVES).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_put(node, "straps", model(kind).parts["straps_" + other], "body", _state(kind, options, 1), 0.0, DRIVES)
	return node


func _state(kind: String, options: Dictionary, fallback: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([options.get("seed", fallback), "firm"])
	var firms: Array = KINDS[kind]
	var firm: String = options.get("firm", firms[dice.randi() % firms.size()])
	var row := int(book().print.rows[firm])
	var ground: Array = book().print.ground[row]
	var cab: Color = CABS[dice.randi() % CABS.size()]
	var told := {"dirt": dice.randf_range(0.6, 1.0)}
	if _is_by_hand(row):
		cab = [FACTORY, FACTORY, Color(0.42, 0.42, 0.40)][dice.randi() % 3]
		told.dirt = 1.0
	elif kind == "saiga_van" or kind != "saiga_bed" and firm != "plain" and dice.randf() < 0.3: # a van is painted as a whole, of the others some have a cab to match
		cab = Color(ground[0], ground[1], ground[2])
	told.paint = OWN.get(kind, cab)
	told.merge(options, true)
	var state := super(kind, told, fallback)
	state[1].g = minf(state[1].g, 0.98) + row
	return state


static func _is_by_hand(row: int) -> bool:
	return book().print.by_hand.any(func(one: float) -> bool: return int(one) == row)


## The materials of all street cars, those that only these have, and the prints.
func _skin(which: String) -> ShaderMaterial:
	if _skins.has(which):
		return _skins[which]
	var skin := super(which)
	if which == "shade" or which == "glass":
		return skin
	if not _printed:
		_printed = Shader.new()
		_printed.code = skin.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define PRINTED")
	skin.shader = _printed
	var tone: PackedVector4Array = skin.get_shader_parameter("tone")
	var how: PackedVector4Array = skin.get_shader_parameter("how")
	for i: int in book().stuff.size():
		var one: Array = book().stuff[i]
		tone[int(book().first) + i] = Vector4(one[1][0], one[1][1], one[1][2], one[2])
		how[int(book().first) + i] = Vector4(one[3], one[4], one[5], float(one[0] not in book().indoors))
	var print: Dictionary = book().print
	var grounds := PackedVector4Array()
	for i: int in print.ground.size():
		grounds.append(Vector4(print.ground[i][0], print.ground[i][1], print.ground[i][2], float(_is_by_hand(i))))
	grounds.resize(16)
	for value: Array in [["tone", tone], ["how", how], ["mud", MUD], ["grounds", grounds], ["row_high", print.row], ["side_wide", print.side], ["strips", print.strips], ["prints", load(FOLDER + "saiga.png")]]:
		skin.set_shader_parameter(value[0], value[1])
	return skin


# --- For tools/pictures.sh kits light_lorries --------------------------------------------

func demo() -> Array:
	var shots := []
	var z := -12.0
	var rows := [["saiga_van", "utkovoz"], ["saiga_van", "wash_me"], ["saiga_van", "was_white"], ["saiga_tent", "perforatych"], ["saiga_tent", "plain"], ["saiga_box", "pelmen"], ["saiga_box", "wash_me"], ["saiga_bed", "plain"], ["saiga_bed", "plain"], ["saiga_bed", "plain"],
		["saiga_tow", "plain", "saloon"], ["saiga_tow", "plain", "crossover"], ["saiga_tow", "plain", "minivan"], ["tsap", "plain"], ["kabluk", "plain"], ["chereshnya", "plain"]]
	var loads := {} # which loads have been seen
	for i in rows.size():
		var kind: String = rows[i][0]
		var how := {"seed": i * 13 + 5, "firm": rows[i][1], "snow": 0.15}
		if kind == "saiga_bed": # until it is one that has not been shown
			while loads.has(_load_of(how)):
				how.seed += 1
			loads[_load_of(how)] = true
		if rows[i].size() > 2:
			how.merge({"carries": rows[i][2], "empty": false})
		var node := moving(kind, how)
		node.position = Vector3(-1.9, 0, z)
		town.add_child(node)
		show_lamps(node, 12.0, 6.0)
		how.snow = [0.0, 0.5, 1.0][i % 3]
		parked(kind, Transform3D(Basis.IDENTITY, Vector3(5.3, 0, z - 3.0)), how)
		var named := "%02d-%s-%s" % [i, kind, rows[i][1]]
		shots.append([named + "-back", Vector3(1.6, 1.6, z + 8.5), Vector3(-1.5, 1.2, z)])
		shots.append([named + "-front", Vector3(1.9, 1.5, z - 8.0), Vector3(-1.5, 1.1, z)])
		shots.append([named + "-side", Vector3(3.2, 1.4, z + 0.5), Vector3(-1.9, 1.3, z)])
		shots.append([named + "-parked", Vector3(0.2, 1.6, z + 5.0), Vector3(5.1, 1.1, z - 2.6)])
		if i % 5 == 0:
			shots.append([named + "-far", Vector3(1.0, 1.4, z + DRIVES + 4.0), Vector3(-1.9, 1.2, z)])
		z -= 19.0
	return shots


## The same dice as in the shader.
func _load_of(how: Dictionary) -> int:
	var seed: float = _state("saiga_bed", how, 1)[1].b
	return int(fmod(seed * (17.31 + 9.77), 1.0) * 2.999)
