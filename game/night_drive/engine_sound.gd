class_name EngineSound
extends Node3D
## The engines of rivals and friends close by, muffled by the glass. One hears them change gear, run into
## the limiter on the handbrake and spin their wheels in the snow, and go by. Only the nearest ones sound.

const MANY := 3
const FAR := 90.0
const SOUND := 343.0 # metres per second

var game: Node3D
var _players: Array[AudioStreamPlayer3D] = []


func _init(of: Node3D) -> void:
	game = of


func _ready() -> void:
	for i in MANY:
		var player := AudioStreamPlayer3D.new()
		player.stream = game.sound.engine_high.stream
		player.bus = Volumes.bus("others")
		player.unit_size = 5.0
		player.max_distance = FAR
		player.max_db = 0.0
		player.attenuation_filter_cutoff_hz = 2200.0
		player.attenuation_filter_db = -18.0
		add_child(player)
		_players.append(player)


func _process(_delta: float) -> void:
	var me: FreeCar = game.player
	var near: Array = game.looks.keys().filter(func(car: FreeCar) -> bool: return car.at().distance_squared_to(me.at()) < FAR * FAR)
	near.sort_custom(func(a: FreeCar, b: FreeCar) -> bool: return a.at().distance_squared_to(me.at()) < b.at().distance_squared_to(me.at()))
	for i in MANY:
		var player := _players[i]
		if i >= near.size():
			player.stop()
			continue
		var car: FreeCar = near[i]
		player.global_position = game.looks[car].node.global_transform * Vector3(0.0, 0.6, -1.4)
		player.pitch_scale = pitch(car, me)
		player.volume_db = lerpf(-15.0, -5.0, clampf(car.model.rpm / 6000.0, 0.0, 1.0)) + 5.0 * car.model.pulls()
		if not player.playing:
			player.play(i * 0.31)


static func pitch(car: FreeCar, me: FreeCar) -> float:
	return clampf(car.model.rpm / 3360.0 * shift(car.at(), car.model.velocity(), me), 0.2, 2.6)


## Higher while it comes nearer and lower once it is past.
static func shift(there: Vector2, moving: Vector2, me: FreeCar) -> float:
	var away := (moving - me.model.velocity()).dot((there - me.at()).normalized())
	return SOUND / (SOUND + clampf(away, -90.0, 90.0))
