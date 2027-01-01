class_name EngineSound
extends Node3D
## The engines of rivals and friends close by, muffled by the glass, and their tyres when they slide. One hears them
## change gear, run into the limiter on the handbrake and spin their wheels in the snow, and go by. Only the nearest
## ones sound.

const MANY := 3
const FAR := 90.0
const SOUND := 343.0 # metres per second
const TYRES := 3.4 # sliding tyres are outside for everybody, so they carry further than an engine under its bonnet
const NEAR := 1.9 # its own loops are made for the driver, who plays them quieter

var game: Node3D
var _players: Array[Dictionary] = [] # for each car that sounds: sound -> its player
var _slides := {} # car -> how loud it slides


func _init(of: Node3D) -> void:
	game = of


func _ready() -> void:
	for i in MANY:
		_players.append({})


func _another() -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.bus = Volumes.bus("others")
	player.unit_size = 5.0
	player.max_distance = FAR
	player.max_db = 0.0
	player.attenuation_filter_cutoff_hz = 2200.0
	player.attenuation_filter_db = -18.0
	add_child(player)
	return player


func _process(_delta: float) -> void:
	var me: FreeCar = game.player
	var near: Array = game.looks.keys().filter(func(car: FreeCar) -> bool: return car.at().distance_squared_to(me.at()) < FAR * FAR)
	near.sort_custom(func(a: FreeCar, b: FreeCar) -> bool: return a.at().distance_squared_to(me.at()) < b.at().distance_squared_to(me.at()))
	for i in MANY:
		if i >= near.size():
			EngineVoice.play(_players[i], {}, _another)
			continue
		var car: FreeCar = near[i]
		var voice := EngineVoice.of(game.looks[car].kind)
		var what := {}
		if voice:
			what = voice.mix(car.model.rpm, car.model.pulls(), false)
			var bent := shift(car.at(), car.model.velocity(), me)
			for sound: AudioStream in what:
				what[sound] = [what[sound][0] * bent, what[sound][1] * NEAR]
		else:
			what[game.sound.engine_high.stream] = [pitch(car, me), db_to_linear(lerpf(-15.0, -5.0, clampf(car.model.rpm / 6000.0, 0.0, 1.0)) + 5.0 * car.model.pulls())]
		var slide := CabinSound.follow(_slides.get(car, 0.0), Wake.sliding(car))
		_slides[car] = slide
		var tyres: AudioStream = game.sound.scrub.stream
		if slide > 0.01:
			what[tyres] = [CabinSound.slide_pitch(slide, car.model.speed) * shift(car.at(), car.model.velocity(), me), slide * CabinSound.SLIDE * TYRES * Surfaces.SCRUB.dot(car.tread.mix)]
		EngineVoice.play(_players[i], what, _another)
		for sound: AudioStream in what:
			_players[i][sound].global_position = game.looks[car].node.global_transform * (Vector3(0.0, 0.2, 1.4) if sound == tyres else Vector3(0.0, 0.6, -1.4))
	for car: FreeCar in _slides.keys():
		if car not in near:
			_slides.erase(car)


static func pitch(car: FreeCar, me: FreeCar) -> float:
	return clampf(car.model.rpm / 3360.0 * shift(car.at(), car.model.velocity(), me), 0.2, 2.6)


## Higher while it comes nearer and lower once it is past.
static func shift(there: Vector2, moving: Vector2, me: FreeCar) -> float:
	var away := (moving - me.model.velocity()).dot((there - me.at()).normalized())
	return SOUND / (SOUND + clampf(away, -90.0, 90.0))
