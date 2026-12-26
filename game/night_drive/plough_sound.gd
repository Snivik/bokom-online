class_name PloughSound
extends Node3D
## What one hears of snow ploughs close by: a deep diesel under load, and the steel of the blade that
## scrapes and shudders over the road. Only the nearest ones sound; there are more than enough of them.

const RATE := 22050
const MANY := 3
const FAR := 90.0

var traffic: Traffic
var _trucks := []
var _players: Array[AudioStreamPlayer3D] = []


func _init(of: Traffic) -> void:
	traffic = of


func _ready() -> void:
	_trucks = traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.blade > 0.0)
	if _trucks.is_empty():
		return
	var sound := CabinSound._wav(_tune(), RATE)
	for i in MANY:
		var player := AudioStreamPlayer3D.new()
		player.stream = sound
		player.bus = Volumes.bus("others")
		player.unit_size = 7.0
		player.max_distance = FAR
		player.max_db = 2.0
		player.attenuation_filter_cutoff_hz = 1800.0 # heard through glass
		player.attenuation_filter_db = -18.0
		player.pitch_scale = 0.94 + 0.05 * i # or they would be one
		add_child(player)
		_players.append(player)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _players.is_empty() or not camera:
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var near := _trucks.filter(func(car: Traffic.Car) -> bool: return car.out and car.where.distance_squared_to(eye) < FAR * FAR)
	near.sort_custom(func(a: Traffic.Car, b: Traffic.Car) -> bool: return a.where.distance_squared_to(eye) < b.where.distance_squared_to(eye))
	for i in _players.size():
		var player := _players[i]
		if i < near.size():
			var car: Traffic.Car = near[i]
			player.global_position = car.node.global_transform * Vector3(0, 0.8, -3.0)
			player.volume_db = lerpf(-14.0, -2.0, clampf(car.speed / Ploughs.TOP, 0.0, 1.0))
			if not player.playing:
				player.play(i * 1.3)
		elif player.playing:
			player.stop()


## Four seconds that run into each other: a slow six-in-line, and rough steel that shudders.
static func _tune() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var count := RATE * 4
	var blend := RATE / 2
	var raw := PackedFloat32Array()
	raw.resize(count + blend)
	var low := 0.0
	var lower := 0.0
	var steel := 0.0
	var ring := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		var stroke := fmod(t * 66.0, 1.0)
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.05
		lower += (low - lower) * 0.05
		var engine := exp(-stroke * 5.0) * sin(TAU * stroke * 1.5) * 0.55 + sin(TAU * 33.0 * t) * 0.22
		ring += steel * 0.075 # the plate answers near 280 Hz
		steel += (noise - ring - steel * 0.55) * 0.075
		var shudder := 0.55 + 0.3 * sin(TAU * 7.0 * t + 1.4 * sin(TAU * 0.75 * t)) + 0.15 * sin(TAU * 1.25 * t)
		raw[i] = tanh(engine * 0.8 + lower * 3.0 + steel * 1.3 * shudder) * 0.8
	var out := raw.slice(0, count)
	for i in blend:
		var t := float(i) / blend
		out[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1.0 - t)
	return out
