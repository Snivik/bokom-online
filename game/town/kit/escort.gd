class_name KitEscort
extends StreetCars
## The cars of the government road: the motorcade with its flashing lamps, and the expensive ones that stand before the luxury village.
## All are ours: see docs/cars/escorts/design.md. Models come from tools/car/street, and StreetCars does most of the work, so -Z is forward for
## parked() and moving(). Only put() follows the kits of this map and looks along +Z.
##
##   moving(kind, {"flash": true})            a car for the traffic; flashes by itself
##   EscortLook.new(escort, parent, kind, plate, beam_pattern)   the same with its light, a CarLook
##   KitEscort.clock = seconds                once a frame: makes everybody see the same flashes

const MOTORCADE := ["patrol_saloon", "long_saloon", "big_saloon", "box_offroader", "box_offroader", "patrol_suv"]
const FLASHING := ["patrol_saloon", "patrol_suv"] # these flash unless told not to
const BEATS := 2.0 # double flashes a second on each side
const BLACK := Color(0.0055, 0.0055, 0.0062)
const GRAPHITE := Color(0.050, 0.053, 0.058)
const PALE := Color(0.60, 0.60, 0.585)

## The names that maps and traffic know, the model behind each, and its colours.
const CARS := {
	"long_saloon": {"model": "limousine", "paints": [BLACK]},
	"big_saloon": {"model": "chief", "paints": [BLACK, BLACK, GRAPHITE, BLACK, Color(0.085, 0.010, 0.014)]},
	"box_offroader": {"model": "guard", "paints": [BLACK]},
	"big_suv": {"model": "manor", "paints": [BLACK, BLACK, PALE, GRAPHITE]},
	"patrol_saloon": {"model": "patrol", "paints": [PALE]},
	"patrol_suv": {"model": "patrol_suv", "paints": [PALE]},
	"escort_van": {"model": "minivan", "paints": [BLACK]},
	"low_coupe": {"model": "saloon", "paints": [Color(0.200, 0.006, 0.010), Color(0.085, 0.089, 0.096), Color(0.68, 0.43, 0.010)]},
	"estate_dark": {"model": "crossover", "paints": [Color(0.030, 0.033, 0.038), Color(0.008, 0.016, 0.045), Color(0.012, 0.024, 0.018)]},
	# The same cars without anything of the police, for the ordinary traffic: see `instead_of`.
	"square": {"model": "square", "paints": StreetCars.COLOURS, "civil": true},
	"box": {"model": "box", "paints": StreetCars.COLOURS, "civil": true},
	"black_box": {"model": "box", "paints": [BLACK], "civil": true},
	"long_car": {"model": "long_car", "paints": [BLACK], "civil": true},
}
const INDOORS := ["curtain"] # of the own materials, those that no dirt lies on

## Seconds by which all lamps flash. Whoever knows a time that is the same for everybody sets it in every
## frame; as long as nobody does, this computer's own clock serves.
static var clock := -1.0

static var _lit := {} # model -> Mesh of its burning lamps

var _flash: ShaderMaterial


# --- What the game asks for ---------------------------------------------------------

## Size, lamps and wheels; empty for cars of others.
static func about(kind: String) -> Dictionary:
	return StreetCars.facts(CARS[kind].model) if CARS.has(kind) else {}


## Is this one of the cars that only look like a motorcade's? They drive and stand about like any other.
static func is_civil(kind: String) -> bool:
	return CARS.has(kind) and CARS[kind].get("civil", false)


## Some of the ordinary cars are ours. `number` is that of a car in the traffic, or any number for a parked one; the same number always
## gives the same car, so all who play together see the same. A quarter of the saloons and crossovers, and very rarely a black one.
static func instead_of(kind: String, number: int) -> String:
	var one := posmod(number * 29 + 3, 160) # in the traffic: one black box, and a limousine that is only out on big roads
	if kind == CityBus.KIND or Trucks.KINDS.has(kind) or LightLorries.KINDS.has(kind):
		return kind
	if one == 0:
		return "long_car"
	if one == 1:
		return "black_box"
	if one > 42 or not kind in ["saloon", "crossover"]:
		return kind
	return "square" if kind == "saloon" else "box"


## Like parked(), but the front looks along the place's +Z, as with the other kits of this map.
func put(kind: String, place: Transform3D, options := {}) -> void:
	parked(kind, place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), options)


## A standing car. Options as in StreetCars, and `flash`: its lamps are on. These came an hour ago: little snow.
func parked(kind: String, place: Transform3D, options := {}) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", hash(Vector3i(place.origin * 8.0)))
	super(CARS[kind].model, place, _dressed(kind, options, dice.seed).merged({"seed": dice.seed, "snow": dice.randf_range(0.06, 0.20), "dirt": dice.randf_range(0.25, 0.60)}))
	if options.get("flash", false):
		var lamps := flashing(kind, dice.randf())
		lamps.transform = place
		town.home(place.origin).add_child(lamps)


static func outline_of(kind: String, place: Transform3D, grow := Vector2.ZERO) -> PackedVector2Array:
	var size := about(kind)
	return Taken.patch(place, Rect2(-size.width * 0.5, -size.length * 0.5, size.width, size.length).grow_individual(grow.x, grow.y, grow.x, grow.y))


static func ground(kind: String, _options := {}) -> Vector3:
	var size := about(kind)
	return Vector3(size.width, size.length, size.height + (0.16 if kind in FLASHING else 0.0))


## One car that can drive, with the same children as in StreetCars, and if it flashes one more, "flash".
func moving(kind: String, options := {}) -> Node3D:
	var seed: int = options.get("seed", 1)
	var node := super(CARS[kind].model, _dressed(kind, options, seed).merged({"dirt": 0.3 + 0.3 * fmod(seed * 0.377, 1.0)}))
	if options.get("flash", kind in FLASHING):
		var dice := RandomNumberGenerator.new()
		dice.seed = seed
		node.add_child(flashing(kind, dice.randf()))
	return node


func _dressed(kind: String, options: Dictionary, seed: int) -> Dictionary:
	var paints: Array = CARS[kind].paints
	return options.merged({"paint": paints[absi(hash(seed)) % paints.size()]})


## The lamps of a kind, burning, for a car that stands or drives where this node is put. `offset`
## (0 to 1) keeps one car out of step with the next.
func flashing(kind: String, offset := 0.0) -> Flashes:
	var node := Flashes.new()
	node.name = "flash"
	node.offset = offset
	if not _flash:
		_flash = town.shader("kit_escort_flash")
	node.glass.mesh = _lamps_of(CARS[kind].model)
	node.glass.material_override = _flash
	node.glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.glass.visibility_range_end = town.reach * 1.3
	node.glass.visibility_range_end_margin = 0.01
	node.add_child(node.glass)
	if kind in FLASHING:
		var light := OmniLight3D.new()
		light.omni_range = 22.0
		light.omni_attenuation = 1.35
		light.light_cull_mask = 1
		light.light_volumetric_fog_energy = 1.1
		light.position = Vector3(0, about(kind).height + 0.75, 0.1)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 170.0
		light.distance_fade_length = 40.0
		node.light = light
		node.add_child(light)
	return node


## How bright blue (x) and red (y) are at a time: each flashes twice and rests, while the other has its turn.
static func power(seconds: float, offset := 0.0) -> Vector2:
	var beat := fposmod(seconds * BEATS + offset, 1.0)
	return Vector2(_twice(beat), _twice(fposmod(beat + 0.5, 1.0)))


static func _twice(beat: float) -> float:
	var since := fmod(beat, 0.21)
	return 1.0 - since * 3.0 if beat < 0.42 and since < 0.13 else 0.0


static func time() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() * 0.001


class Flashes:
	extends Node3D
	## The burning lamps of one car: their glass and glow, and the light they throw around.

	const THROWN := 34.0

	var offset := 0.0
	var glass := MeshInstance3D.new()
	var light: OmniLight3D
	var _was := Vector2(-1, -1)

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			show_at(KitEscort.time())

	func show_at(seconds: float) -> void:
		var now := KitEscort.power(seconds, offset)
		if now == _was:
			return
		_was = now
		glass.set_instance_shader_parameter("own_flash", now)
		if light:
			var most := maxf(now.x, now.y)
			light.visible = most > 0.0
			light.light_color = Color(0.06, 0.20, 1.0) if now.x >= now.y else Color(1.0, 0.05, 0.05)
			var eyes := get_viewport().get_camera_3d()
			var away := eyes.global_position.distance_to(light.global_position) if eyes else INF
			# The eye sees the blue less. And beside you it is the only light there is: the whole picture would jump eight times a second.
			light.light_energy = most * THROWN * (1.0 if now.x >= now.y else 0.62) * (0.35 + 0.65 * smoothstep(3.0, 14.0, away))


## Body, wheels and lamps of a driven car: a CarLook whose headlamps are whiter and reach further.
class EscortLook:
	extends CarLook

	func _init(escort: KitEscort, parent: Node3D, kind: String, plate: float, beam_pattern: Texture2D, options := {}) -> void:
		parent.add_child(node)
		var about: Dictionary = KitEscort.about(kind)
		var made := escort.moving(kind, {"seed": int(plate * 9000.0)}.merged(options, true))
		node.add_child(made)
		_glasses = [made.get_node("body"), made.get_node("far")]
		for part in made.get_children():
			if part.name.begins_with("wheel"):
				_wheels.append(part)
		_wheel_size = about.wheel
		lamp = about.head
		var front := []
		var back := []
		for side: float in [-1.0, 1.0]:
			front.append(Transform3D(Basis.IDENTITY, lamp * Vector3(side, 1, 1) + Vector3(0, 0, -0.08)))
			back.append(Transform3D(Basis.IDENTITY, (about.tail as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, 0.06)))
		_light_tail(about)
		escort.town.halo(back, Color(1.0, 0.05, 0.02), 1.3, 0.8, node)
		escort.town.halo(front, Color(0.72, 0.86, 1.0), 2.2, 1.2, node)
		var beam := _beam # every CarLook comes with one
		beam.light_color = Color(0.86, 0.93, 1.0)
		beam.light_energy = 480.0
		beam.spot_range = 85.0
		beam.spot_angle = 36.0
		beam.spot_attenuation = 1.5
		beam.light_cull_mask = 1
		beam.position = Vector3(0, lamp.y, lamp.z - 0.35)
		beam.rotation.x = deg_to_rad(-1.4)
		beam.light_projector = beam_pattern
		# They come in a row: their fog and their mirror image in the wet road would drown the blue.
		beam.light_volumetric_fog_energy = 0.03
		beam.light_specular = 0.0
		beam.shadow_enabled = true
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 170.0
		beam.distance_fade_length = 40.0
		beam.distance_fade_shadow = 38.0
		node.add_child(beam)


	## They brake right before your nose, and that is when you have to see them: so their red light goes down on to the road and your bonnet,
	## and not through your windscreen.
	func _light_tail(about: Dictionary) -> void:
		var back := SpotLight3D.new()
		back.spot_range = 8.0
		back.spot_attenuation = 1.6
		back.spot_angle = 62.0
		back.spot_angle_attenuation = 1.0
		back.rotation = Vector3(-1.05, PI, 0)
		back.position = Vector3(0, about.tail.y, about.tail.z + 0.25)
		back.light_color = Color(1.0, 0.05, 0.02)
		back.light_cull_mask = 1
		back.light_volumetric_fog_energy = 0.25
		_tail = back
		node.add_child(back)


# --- How they look --------------------------------------------------------------------

## The materials of all street cars, and those that only these have.
func _skin(which: String) -> ShaderMaterial:
	if _skins.has(which) or which == "shade":
		return super(which)
	var skin := super(which)
	var more: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "escorts.json"))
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
	return skin


## Glass and glow of the flashing lamps, as kit_escort_flash.gdshader wants them. The facts of the model say where they are: middle, size,
## which (0 blue, 1 red, 2 blue with the beat of the red one) and how wide it glows.
static func _lamps_of(model_name: String) -> Mesh:
	if _lit.has(model_name):
		return _lit[model_name]
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var extra := PackedVector2Array()
	for one: Array in StreetCars.facts(model_name).get("blue", {}).get("at", []):
		var middle := Vector3(one[0], one[1], one[2])
		var half := Vector3(one[3], one[4], one[5]) * 0.5
		var round := is_equal_approx(half.x, half.z)
		var ring := PackedVector2Array() # its outline from above
		for k in 10 if round else 4:
			ring.append(Vector2.from_angle(TAU * k / 10.0) * half.x if round else Vector2(half.x * (1 if k in [0, 3] else -1), half.z * (1 if k < 2 else -1)))
		var along := 0.0
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			var far := along + a.distance_to(b)
			for spot: Array in [[a, -1, along], [b, -1, far], [a, 1, along], [b, -1, far], [b, 1, far], [a, 1, along]]:
				at.append(middle + Vector3(spot[0].x, half.y * spot[1], spot[0].y))
				uv.append(Vector2(spot[2], half.y * spot[1]) / 0.047 + Vector2.ONE * 0.5) # a net of points 5 cm apart
				extra.append(Vector2(0, one[6]))
			for spot: Vector2 in [a, b, Vector2.ZERO]:
				at.append(middle + Vector3(spot.x, half.y, spot.y))
				uv.append(spot / 0.047 + Vector2.ONE * 0.5)
				extra.append(Vector2(0, one[6]))
			along = far
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: # the shader spreads these four
			at.append(middle)
			uv.append(corner)
			extra.append(Vector2(one[7], one[6]))
	var out := ArrayMesh.new()
	if at:
		var made := []
		made.resize(Mesh.ARRAY_MAX)
		made[Mesh.ARRAY_VERTEX] = at
		made[Mesh.ARRAY_TEX_UV] = uv
		made[Mesh.ARRAY_TEX_UV2] = extra
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		out.custom_aabb = out.get_aabb().grow(3.0)
	_lit[model_name] = out
	return out


# --- For tools/pictures.sh kits escort ----------------------------------------------

func demo() -> Array:
	KitEscort.clock = 0.02 # pictures need lamps that burn: every other car starts half a beat later
	var shots := []
	var z := -8.0
	var i := 0
	for kind: String in ["box_offroader", "big_saloon", "low_coupe", "big_suv", "estate_dark", "escort_van", "long_saloon"]:
		var long: float = about(kind).length
		parked(kind, Transform3D(Basis(Vector3.UP, 0.02 * (i % 3 - 1)), Vector3(5.4, 0, z - long * 0.5)), {"seed": 3 + i})
		shots.append(["park_" + kind, Vector3(0.6, 1.4, z + 2.6), Vector3(5.2, 0.8, z - long * 0.5)])
		z -= long + 1.1
		i += 1
	put("patrol_saloon", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -12.0)), {"seed": 2})
	put("patrol_suv", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -20.0)), {"seed": 5, "flash": true})
	shots.append(["park_patrol", Vector3(-1.2, 1.15, -5.4), Vector3(-5.6, 0.9, -12)])
	shots.append(["park_patrol_suv", Vector3(-0.8, 1.15, -26.2), Vector3(-5.6, 1.0, -20)])
	z = -34.0
	for kind: String in ["square", "box", "long_car"]: # without anything of the police
		for k in 2 if kind != "long_car" else 1:
			var long: float = about(kind).length
			parked(kind, Transform3D(Basis(Vector3.UP, PI + 0.02 * k), Vector3(-5.6, 0, z - long * 0.5)), {"seed": 21 + i})
			if k == 0:
				shots.append(["civil_" + kind, Vector3(-0.6, 1.4, z + 2.8), Vector3(-5.4, 0.8, z - long * 0.5)])
			z -= long + 1.2
			i += 1
	var at := -110.0
	var pattern: Texture2D = null
	if DisplayServer.get_name() != "headless":
		var game: Object = load("res://night_drive/night_drive.gd").new()
		pattern = game._beam_pattern()
		game.free()
	for k in MOTORCADE.size():
		var kind: String = MOTORCADE[k]
		var long: float = about(kind).length
		at -= long * 0.5
		var node := Node3D.new()
		node.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, at))
		town.home(node.position).add_child(node)
		var look := EscortLook.new(self, node, kind, 0.09 + k * 0.11, pattern, {"flash": true})
		look.show_at(Transform3D.IDENTITY, 1.0, k * 0.4)
		(look.node.get_child(0).get_node("flash") as Flashes).offset = k % 2 * 0.5
		if k != 4:
			shots.append([kind + "_front", Vector3(3.0, 1.3, at + long * 0.5 + 3.4), Vector3(0, 0.8, at + 0.6)])
			if kind in FLASHING: # the letters on the bonnet
				shots.append([kind + "_bonnet", Vector3(0.9, 1.98, at + long * 0.5 + 1.5), Vector3(0, 0.85, at + long * 0.5 - 0.9)])
			shots.append([kind + "_back", Vector3(3.0, 1.3, at - long * 0.5 - 3.4), Vector3(0, 0.8, at - 0.6)])
			shots.append([kind + "_side", Vector3(5.4, 1.15, at - 0.3), Vector3(0, 0.8, at)])
		at -= long * 0.5 + 7.0
	return shots + [
		["cade_front", Vector3(1.6, 1.15, -78), Vector3(0, 1.0, -120)],
		["cade_far", Vector3(1.9, 1.15, -12), Vector3(0, 1.4, -120)],
		["cade_back", Vector3(2.2, 1.15, at - 30), Vector3(0, 1.0, at + 20)],
	]
