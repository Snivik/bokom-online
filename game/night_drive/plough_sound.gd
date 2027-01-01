class_name PloughSound
extends Node3D
## What one hears of snow ploughs close by, each thing from where it is: a deep diesel under the cab that revs as the truck drives,
## the steel of the blade that scrapes and shudders over the road and is still when the truck stands, the brush that whirrs in the
## middle, and a clank now and then where the blade meets a manhole. Only the nearest ones sound; there are more than enough of them.

const RATE := 22050
const MANY := 3
const FAR := 90.0
const PARTS := ["engine", "steel", "brush"] # that go on and on
const PLACES := {"engine": Vector3(0, 1.0, -2.2), "steel": Vector3(0, 0.3, -4.2), "brush": Vector3(0, 0.4, 1.0), "clank": Vector3(0, 0.3, -4.2)}
const IDLES := 0.60 # of the pitch it has at work
const CLANKS := [5.0, 16.0] # seconds between two


## The voices of one truck. They stay with it for as long as it is among the nearest.
class Voice:
	var car: Traffic.Car
	var node := Node3D.new()
	var parts := {}
	var tuned := 1.0 # or they would be one
	var speed := 0.0
	var clanks := 0.0


var traffic: Traffic
var _trucks := []
var _voices: Array[Voice] = []


func _init(of: Traffic) -> void:
	traffic = of


func _ready() -> void:
	_trucks = traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.blade > 0.0)
	if _trucks.is_empty():
		return
	var sounds := {"clank": CabinSound._wav(_clank(), RATE, false)}
	for part: String in PARTS:
		sounds[part] = CabinSound._wav(loop_of(part), RATE)
	for i in MANY:
		var voice := Voice.new()
		voice.tuned = 0.95 + 0.05 * i
		voice.clanks = randf_range(CLANKS[0], CLANKS[1])
		add_child(voice.node)
		for part: String in PLACES:
			var player := AudioStreamPlayer3D.new()
			player.stream = sounds[part]
			player.bus = Volumes.bus("others")
			player.unit_size = 7.0
			player.max_distance = FAR
			player.max_db = 2.0
			player.attenuation_filter_cutoff_hz = 1800.0 # heard through glass
			player.attenuation_filter_db = -18.0
			player.position = PLACES[part]
			voice.node.add_child(player)
			voice.parts[part] = player
		_voices.append(voice)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _voices.is_empty() or not camera:
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var near := _trucks.filter(func(car: Traffic.Car) -> bool: return car.out and car.where.distance_squared_to(eye) < FAR * FAR)
	near.sort_custom(func(a: Traffic.Car, b: Traffic.Car) -> bool: return a.where.distance_squared_to(eye) < b.where.distance_squared_to(eye))
	near.resize(mini(near.size(), MANY))
	for voice in _voices:
		if voice.car and not voice.car in near:
			voice.car = null
			for player: AudioStreamPlayer3D in voice.parts.values():
				player.stop()
	for car: Traffic.Car in near:
		if not _voices.any(func(voice: Voice) -> bool: return voice.car == car):
			_give(_voices[_voices.find_custom(func(voice: Voice) -> bool: return voice.car == null)], car)
	for voice in _voices:
		if voice.car:
			_follow(voice, delta)


func _give(voice: Voice, car: Traffic.Car) -> void:
	voice.car = car
	voice.speed = car.speed
	for part: String in PARTS:
		voice.parts[part].play(randf() * 3.0)


func _follow(voice: Voice, delta: float) -> void:
	voice.node.global_transform = voice.car.node.global_transform
	voice.speed = lerpf(voice.speed, voice.car.speed, 1.0 - exp(-delta * 1.8)) # a heavy engine takes its time
	var works := clampf(voice.speed / Ploughs.TOP, 0.0, 1.0)
	var strains := clampf((voice.car.speed - voice.speed) * 0.25, 0.0, 1.0) # while it gathers speed
	voice.parts.engine.pitch_scale = voice.tuned * (lerpf(IDLES, 1.0, works) + 0.12 * strains)
	voice.parts.engine.volume_db = lerpf(-11.0, -3.0, works) + 2.0 * strains
	voice.parts.steel.pitch_scale = voice.tuned * lerpf(0.8, 1.0, works)
	voice.parts.steel.volume_db = linear_to_db(maxf(smoothstep(0.03, 0.8, works), 0.0001)) - 2.0
	voice.parts.brush.pitch_scale = voice.tuned * lerpf(0.55, 1.0, works)
	voice.parts.brush.volume_db = lerpf(-16.0, -5.0, works)
	if works > 0.5:
		voice.clanks -= delta
		if voice.clanks < 0.0:
			voice.clanks = randf_range(CLANKS[0], CLANKS[1])
			voice.parts.clank.pitch_scale = randf_range(0.85, 1.12)
			voice.parts.clank.volume_db = randf_range(-12.0, -5.0)
			voice.parts.clank.play()


## Four seconds that run into each other.
static func loop_of(part: String) -> PackedFloat32Array:
	var count := RATE * 4
	var blend := RATE / 2
	var raw: PackedFloat32Array = {"engine": _engine, "steel": _steel, "brush": _brush}[part].call(count + blend)
	var out := raw.slice(0, count)
	for i in blend:
		var t := float(i) / blend
		out[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1.0 - t)
	return out


## A slow six-in-line: every stroke a thud, no two cylinders quite alike, and a turbo that sings very softly.
static func _engine(count: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var raw := PackedFloat32Array()
	raw.resize(count)
	var low := 0.0
	var lower := 0.0
	var strength := [1.0, 0.86, 0.95, 0.8, 1.04, 0.9]
	for i in count:
		var t := float(i) / RATE
		var stroke := fmod(t * 66.0, 1.0)
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.05
		lower += (low - lower) * 0.05
		var hit: float = exp(-stroke * 5.0) * strength[int(t * 66.0) % 6]
		raw[i] = tanh((hit * sin(TAU * stroke * 1.5) * 0.55 + sin(TAU * 33.0 * t) * 0.22 + low * hit * 0.5) * 0.9 + lower * 2.4 + 0.006 * sin(TAU * 1180.0 * t + 3.0 * sin(TAU * 0.5 * t))) * 0.8
	return raw


## Rough steel that shudders over the road. The plate answers near 280 Hz.
static func _steel(count: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var raw := PackedFloat32Array()
	raw.resize(count)
	var steel := 0.0
	var ring := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.0008
		ring += steel * 0.075
		steel += (noise - ring - steel * 0.55) * 0.075
		var shudder := 0.5 + 0.3 * sin(TAU * 7.0 * t + 1.4 * sin(TAU * 0.75 * t)) + 0.15 * sin(TAU * 1.25 * t) + 6.0 * low # and the road is never the same
		raw[i] = tanh(steel * 1.3 * maxf(shudder, 0.08)) * 0.8
	return raw


## Bristles that lash the road: soft noise in quick waves.
static func _brush(count: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var raw := PackedFloat32Array()
	raw.resize(count)
	var a := 0.0
	var b := 0.0
	var base := 0.0
	for i in count:
		var t := float(i) / RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.16
		b += (a - b) * 0.16
		base += (b - base) * 0.03
		var lash := pow(0.5 + 0.5 * sin(TAU * 14.0 * t), 2.0)
		raw[i] = (b - base) * (0.35 + 0.65 * lash) * (0.85 + 0.15 * sin(TAU * 2.25 * t)) * 0.9
	return raw


## Half a second of a heavy plate that hits an iron lid.
static func _clank() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.55))
	for i in out.size():
		var t := float(i) / RATE
		var sum := 0.0
		for tone: Array in [[96.0, 0.5, 14.0], [283.0, 0.4, 11.0], [471.0, 0.26, 15.0], [742.0, 0.16, 20.0], [1130.0, 0.07, 28.0]]:
			sum += sin(TAU * tone[0] * t) * tone[1] * exp(-t * tone[2])
		out[i] = tanh(sum) * minf(t * 900.0, 1.0) * minf((0.55 - t) * 20.0, 1.0) * 0.8
	return out
