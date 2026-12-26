class_name Horns
extends Node3D
## Everybody's horn: the player's own for as long as it is held, and those of friends, racers and the traffic
## from where they are. All have the same two notes that a Lada had, each a little higher or lower.

const RATE := 22050
const MANY := 4
const FAR := 190.0
const NOTES := [405.0, 505.0] # hertz; whole numbers, so that one second runs into the next
const FADES := 0.03 # seconds, or it clicks

var game: Node3D
var _own := AudioStreamPlayer.new()
var _own_loud := 0.0
var _others: Array[AudioStreamPlayer3D] = []
var _of: Array[RefCounted] = [] # whose horn each of them is now
var _loud: Array[float] = []


func _init(of: Node3D) -> void:
	game = of


func _ready() -> void:
	var sound := CabinSound._wav(_tune(), RATE)
	_own.stream = sound
	_own.bus = Volumes.bus("inside")
	_own.pitch_scale = 0.985
	add_child(_own)
	for i in MANY:
		var player := AudioStreamPlayer3D.new()
		player.stream = sound
		player.bus = Volumes.bus("others")
		player.unit_size = 12.0
		player.max_distance = FAR
		player.max_db = 0.0
		player.attenuation_filter_cutoff_hz = 3200.0 # heard through glass
		player.attenuation_filter_db = -14.0
		add_child(player)
		_others.append(player)
		_of.append(null)
		_loud.append(0.0)


func _process(delta: float) -> void:
	var me: FreeCar = game.player
	_own_loud = move_toward(_own_loud, float(me.signals & FreeCar.HORN != 0 and not game.in_menu), delta / FADES)
	_own.volume_db = linear_to_db(maxf(_own_loud, 0.001)) - 7.0
	if _own_loud > 0.0 and not _own.playing:
		_own.play()
	elif _own_loud == 0.0 and _own.playing:
		_own.stop()
	var now := {} # who honks -> [node, how high]
	for car: FreeCar in game.looks:
		if car.signals & FreeCar.HORN and car.at().distance_squared_to(me.at()) < FAR * FAR:
			now[car] = [game.looks[car].node, game.racers.horn_of(car) * EngineSound.shift(car.at(), car.model.velocity(), me)]
	for i: int in game.traffic.cars.size():
		var car: Traffic.Car = game.traffic.cars[i]
		if car.is_honking() and car.out and car.where.distance_squared_to(me.at()) < FAR * FAR:
			now[car] = [car.node, (0.9 + 0.03 * (i % 8)) * EngineSound.shift(car.where, car.velocity, me)]
	for i in MANY:
		var still := _of[i] != null and now.has(_of[i])
		_loud[i] = move_toward(_loud[i], float(still), delta / FADES)
		var player := _others[i]
		if still:
			player.global_position = now[_of[i]][0].global_transform * Vector3(0.0, 0.7, -1.7)
			player.pitch_scale = now[_of[i]][1]
			now.erase(_of[i])
		elif _loud[i] == 0.0:
			_of[i] = null
			player.stop()
		player.volume_db = linear_to_db(maxf(_loud[i], 0.001))
	for who: RefCounted in now:
		var free := _of.find(null)
		if free < 0:
			break
		_of[free] = who
		_others[free].global_position = now[who][0].global_transform * Vector3(0.0, 0.7, -1.7)
		_others[free].pitch_scale = now[who][1]
		_others[free].play(free * 0.21)


## One second of two steel horns that do not quite agree: a buzz with most of its strength near 2000 Hz.
static func _tune() -> PackedFloat32Array:
	var parts := [] # [radians in each sample, strength, where it begins]
	for note: float in NOTES:
		for n in range(1, 11):
			var pitch := note * n
			parts.append([TAU * pitch / RATE, (0.35 / n + 0.5 * exp(-pow((pitch - 2000.0) / 1100.0, 2.0))), n * n * 0.7 + note])
	var out := PackedFloat32Array()
	out.resize(RATE)
	for part: Array in parts:
		var step: float = part[0]
		var strong: float = part[1]
		var from: float = part[2]
		for i in RATE:
			out[i] += sin(from + step * i) * strong
	for i in RATE:
		out[i] = tanh(out[i] * 0.45) * 0.8
	return out
