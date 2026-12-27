class_name CarLook
extends RefCounted
## Body, lamps and turning wheels of a car seen from outside.

## Which indicators flash, and how bright. See car_lamps.gdshader.
const BOTH := 9.0
const LEFT := -9.0
const RIGHT := 59.0
const WARMS := 10.0 # by so much a second a bulb becomes brighter or darker: a brake lamp is there in 0.14 s, not in one picture

var node := Node3D.new()
var lamp := Vector3(0.5, 0.66, -2.0) # right-hand headlamp

var flashes := false # its high beams are on
var _tail := OmniLight3D.new()
var _level := 1.0 # how bright the tail lamps are just now
var _high: Node3D # what one sees of those, if it has any
var _front := [] # where its headlamps are
var _flash: Node3D # amber lamps on the roof of a plough, with the light they throw
var _beat := 0.0
var _glasses: Array # lamp glasses, brightened by `own_lamps`
var _wheels: Array[Node3D] = []
var _wheel_size := 0.3


func _init(town: Town, parent: Node3D, kind: String, paint: Color, plate: float, beam_pattern: Texture2D) -> void:
	parent.add_child(node)
	var about: Dictionary
	if KitVehicles.SIZES.has(kind):
		about = KitVehicles.SIZES[kind]
		var made := town.vehicles.moving(kind, {"seed": int(plate * 9000.0), "snow": 0.3})
		node.add_child(made)
		_glasses = [made.get_node("body"), made.get_node("far")]
		for part in made.get_children():
			if part.name.begins_with("wheel"):
				_wheels.append(part)
		_wheel_size = about.wheel
	else:
		var kit := CarKit.of(kind, town.noise, town.plates)
		var made := kit.assemble(node, paint, plate)
		_glasses = made.lamps
		_wheels = made.wheels
		_wheel_size = kit.radius
		about = kit.about
	lamp = about.head
	var front := []
	var back := []
	for side: float in [-1.0, 1.0]:
		front.append(Transform3D(Basis.IDENTITY, (about.head as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, -0.06)))
		back.append(Transform3D(Basis.IDENTITY, (about.tail as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, 0.06)))
	_tail.position = Vector3(0, about.tail.y, about.tail.z + 0.65)
	_tail.light_color = Color(1.0, 0.05, 0.02)
	_tail.omni_range = 9.0
	_tail.omni_attenuation = 2.0
	_tail.light_cull_mask = 1
	node.add_child(_tail)
	town.halo(back, Color(1.0, 0.05, 0.02), 1.3, 0.8, node)
	var working: bool = about.has("flash") # its blade and the snow before it are to be seen, not only lamps
	town.halo(front, Color(1.0, 0.86, 0.66), 1.3 if working else 2.4, 0.8 if working else 1.5, node)
	_front = front
	if working:
		_flashing(town, about.flash)
	var beam := SpotLight3D.new()
	beam.light_color = Color(1.0, 0.90, 0.74)
	beam.light_energy = 170.0 if working else 380.0
	beam.spot_range = 70.0
	beam.spot_angle = 34.0
	beam.spot_attenuation = 1.55
	beam.light_cull_mask = 1
	beam.position = Vector3(0, lamp.y, lamp.z - 0.35)
	beam.rotation.x = deg_to_rad(-6.0 if working else -1.4)
	beam.light_projector = beam_pattern
	beam.light_volumetric_fog_energy = 0.16
	beam.shadow_enabled = true
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 150.0
	beam.distance_fade_length = 40.0
	beam.distance_fade_shadow = 38.0
	node.add_child(beam)


## `level` is how bright the tail lamps are (1 driving, 2.4 braking), `rolled` metres driven.
func show_at(place: Transform3D, level: float, rolled: float, blinkers := 0.0) -> void:
	node.transform = place
	if _high:
		_high.visible = flashes
	_level = move_toward(_level, level, WARMS * node.get_process_delta_time())
	_tail.light_energy = (1.0 if _flash else 3.0) * _level # or a whole tank of orange paint turns red
	for glass: MeshInstance3D in _glasses:
		glass.set_instance_shader_parameter("own_lamps", Vector3(18.0, 5.0 * _level, blinkers))
	if _flash:
		_flash.visible = fposmod(KitEscort.clock * 1.3 + _beat, 1.0) < 0.42
	for wheel in _wheels:
		wheel.rotation.x = fposmod(-rolled / _wheel_size, TAU)


func add_high_beams(town: Town) -> void:
	_high = Node3D.new()
	node.add_child(_high)
	town.halo(_front, Color(0.95, 0.93, 1.0), 6.0, 2.6, _high)


func _flashing(town: Town, lamps: Array) -> void:
	_flash = Node3D.new()
	_beat = node.get_index() * 0.37 # each keeps its own time
	node.add_child(_flash)
	town.halo(lamps.map(func(at: Vector3) -> Transform3D: return Transform3D(Basis.IDENTITY, at)), Color(1.0, 0.45, 0.06), 3.0, 1.8, _flash)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 3.7, -2.0)
	light.light_color = Color(1.0, 0.50, 0.08)
	light.light_energy = 14.0
	light.light_specular = 0.4
	light.light_volumetric_fog_energy = 0.5
	light.omni_range = 20.0
	light.omni_attenuation = 1.3
	light.light_cull_mask = 1
	light.distance_fade_enabled = true
	light.distance_fade_begin = 110.0
	light.distance_fade_length = 30.0
	_flash.add_child(light)
