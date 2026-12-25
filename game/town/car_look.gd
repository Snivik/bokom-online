class_name CarLook
extends RefCounted
## Body, lamps and turning wheels of a car seen from outside.

var node := Node3D.new()
var lamp := Vector3(0.5, 0.66, -2.0) # right-hand headlamp

var _tail := OmniLight3D.new()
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
	town.halo(front, Color(1.0, 0.86, 0.66), 2.4, 1.5, node)
	var beam := SpotLight3D.new()
	beam.light_color = Color(1.0, 0.90, 0.74)
	beam.light_energy = 380.0
	beam.spot_range = 70.0
	beam.spot_angle = 34.0
	beam.spot_attenuation = 1.55
	beam.light_cull_mask = 1
	beam.position = Vector3(0, lamp.y, lamp.z - 0.35)
	beam.rotation.x = deg_to_rad(-1.4)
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
	_tail.light_energy = 3.0 * level
	for glass: MeshInstance3D in _glasses:
		glass.set_instance_shader_parameter("own_lamps", Vector3(18.0, 5.0 * level, blinkers))
	for wheel in _wheels:
		wheel.rotation.x = fposmod(-rolled / _wheel_size, TAU)
