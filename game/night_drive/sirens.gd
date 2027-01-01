class_name Sirens
extends Node3D
## What one hears of a motorcade. From its first car the siren: a wail that comes and goes while all is well, and a
## hectic yelp once somebody gets on their nerves. From the guard that is nearest to you the quacking horn of Moscow's
## escort cars, now and then, and the more often the angrier they are. Before one rams it leans on its horn for as long
## as it swings out: that is the moment to get away. And whoever has got past them hears what they think of it.
## Each has the pitch of something that drives past, as heard from a car that drives too.

const RATE := 22050
const FAR := 430.0
const TIRES := 14.0 # seconds of hectic siren after which it gets a bit quieter: one has understood by then
const QUACKS := { # mood -> seconds between two of them, at least and at most
	Motorcade.CALM: [5.0, 9.0], Motorcade.WARNS: [1.5, 2.6], Motorcade.BLOCKS: [1.3, 2.8]}

static var _sounds := {} # name -> AudioStreamWAV, made once

var traffic: Traffic
var me: FreeCar
var _rows: Array[Row] = []
var _dice := RandomNumberGenerator.new()


## One motorcade.
class Row:
	var convoy: Motorcade
	var siren: AudioStreamPlayer3D
	var horn: AudioStreamPlayer3D
	var whose: Traffic.Car # the one that is quacking
	var wait := 3.0
	var angry := 0.0 # seconds of hectic siren
	var loud := 0.0 # of the siren, 0 to 1
	var was := 0 # mood


func _init(of: Traffic, who: FreeCar) -> void:
	traffic = of
	me = who


func _ready() -> void:
	for one: Convoy in traffic.convoys:
		if not one is Motorcade:
			continue
		var row := Row.new()
		row.convoy = one
		row.siren = _player(-9.0, 15.0)
		row.horn = _player(-3.0, 13.0)
		_rows.append(row)
	if _rows:
		sound("wail")
		sound("yelp")


func _player(volume: float, near: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.bus = Volumes.bus("others")
	player.unit_size = near
	player.max_distance = FAR
	player.max_db = -5.0
	player.volume_db = volume
	player.attenuation_filter_cutoff_hz = 3000.0 # heard through glass and snow
	player.attenuation_filter_db = -18.0
	add_child(player)
	return player


func _process(delta: float) -> void:
	for row in _rows:
		_sing(row, delta)
		_quack_about(row, delta)


func _is_heard(car: Traffic.Car) -> bool:
	return car.out and car.node != null and car.node.visible and car.where.distance_squared_to(me.at()) < FAR * FAR


func _carry(player: AudioStreamPlayer3D, car: Traffic.Car) -> void:
	player.global_position = car.node.global_position + Vector3(0, 1.4, 0)
	player.pitch_scale = EngineSound.shift(car.where, car.velocity, me)


func _sing(row: Row, delta: float) -> void:
	var first: Traffic.Car = null # of those that still drive
	for car in row.convoy.cars:
		if _is_heard(car) and not car.loose:
			first = car
			break
	if not first:
		row.siren.stop()
		row.loud = 0.0
		return
	var hectic := first.mood in [Motorcade.WARNS, Motorcade.BLOCKS, Motorcade.RAMS]
	row.angry = row.angry + delta if hectic else maxf(row.angry - delta * 2.0, 0.0)
	var wanted := sound("yelp" if hectic else "wail")
	if row.siren.stream != wanted or not row.siren.playing:
		row.loud = maxf(row.loud - delta / 0.12, 0.0) if row.siren.playing else 0.0
		if row.loud == 0.0:
			row.siren.stream = wanted
			row.siren.play(_dice.randf() * 2.0)
	else:
		row.loud = minf(row.loud + delta / 0.25, 1.0)
	row.siren.volume_db = -9.0 - 5.0 * smoothstep(TIRES, TIRES + 6.0, row.angry) + linear_to_db(maxf(row.loud, 0.001))
	_carry(row.siren, first)


func _quack_about(row: Row, delta: float) -> void:
	row.wait -= delta
	var nearest: Traffic.Car = null
	var mood := 0
	var rams: Traffic.Car = null
	for car in row.convoy.cars:
		if not _is_heard(car) or car.loose:
			continue
		if not nearest or car.where.distance_squared_to(me.at()) < nearest.where.distance_squared_to(me.at()):
			nearest = car
		if car.mood == Motorcade.RAMS:
			rams = car
		mood = maxi(mood, car.mood)
	if nearest:
		if mood == Motorcade.RAMS and row.was != mood: # whatever the others were saying
			_say(row, rams, "rams")
		elif mood == Motorcade.SALUTES and row.was != mood:
			_say(row, nearest, "beaten")
			row.wait = 4.0
		elif mood in QUACKS and row.wait <= 0.0 and not row.horn.playing:
			_say(row, nearest, ["quack", "quack", "double", "double", "long"][_dice.randi() % 5] if mood != Motorcade.CALM else "double")
			row.wait = _dice.randf_range(QUACKS[mood][0], QUACKS[mood][1])
	row.was = mood
	if row.horn.playing:
		if row.whose and _is_heard(row.whose):
			_carry(row.horn, row.whose)
		else:
			row.horn.stop()


func _say(row: Row, who: Traffic.Car, what: String) -> void:
	row.whose = who
	row.horn.stream = sound(what)
	_carry(row.horn, who)
	row.horn.play()


# --- The sounds -----------------------------------------------------------------------------

static func sound(what: String) -> AudioStreamWAV:
	if not _sounds.has(what):
		match what:
			"wail": _sounds[what] = CabinSound._wav(_siren(9.0, 3.0, 2, 560.0, 1350.0), RATE) # up and down twice, and a rest
			"yelp": _sounds[what] = CabinSound._wav(_siren(4.2, 0.30, 14, 620.0, 1480.0), RATE)
			"quack": _sounds[what] = CabinSound._wav(_quack(0.34), RATE, false)
			"double": _sounds[what] = CabinSound._wav(_row([[0.0, 0.26, 1.0], [0.38, 0.34, 1.0]]), RATE, false)
			"long": _sounds[what] = CabinSound._wav(_row([[0.0, 0.2, 1.06], [0.3, 0.8, 1.0]]), RATE, false)
			"rams": _sounds[what] = CabinSound._wav(_ram(), RATE, false)
			"beaten": _sounds[what] = CabinSound._wav(_row([[0.0, 0.34, 1.0], [0.48, 0.34, 0.86], [0.96, 1.15, 0.72]]), RATE, false)
	return _sounds[what]


## A siren that goes up and down so many times, in so many seconds each, and then is silent for the rest of `long`.
static func _siren(long: float, each: float, times: int, low: float, high: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * long))
	var end := each * times
	var turn := 0.0
	for i in int(RATE * each): # how often it swings in one go: a whole number of times in all, or it would click where it begins again
		turn += lerpf(low, high, pow(0.5 - 0.5 * cos(TAU * i / RATE / each), 0.8)) / RATE
	var tuned := roundf(turn * times) / (turn * times)
	low *= tuned
	high *= tuned
	turn = 0.0
	for i in mini(int(RATE * end), out.size()):
		var t := float(i) / RATE
		var rise := 0.5 - 0.5 * cos(TAU * t / each)
		turn += lerpf(low, high, pow(rise, 0.8)) / RATE
		var x := fmod(turn, 1.0)
		var v := (absf(x * 4.0 - 2.0) - 1.0) * 0.7 + sin(TAU * turn * 2.0) * 0.22 + sin(TAU * turn * 3.0) * 0.12
		var fade := 1.0 if end >= long - 0.001 else smoothstep(0.0, 0.05, t) * smoothstep(end, end - 0.2, t)
		out[i] = v * 0.55 * fade
	return out


## Several quacks: each begins at a second, lasts so long, and is so high.
static func _row(quacks: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * (quacks[-1][0] + quacks[-1][1])) + 1)
	for one: Array in quacks:
		var made := _quack(one[1], one[2])
		var from := int(RATE * one[0])
		for i in made.size():
			out[from + i] += made[i]
	return out


## The horn: a rough low buzz with an open, nasal colour.
static func _quack(long: float, high := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * long))
	var phase := 0.0
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += (238.0 - 42.0 * t / long + 5.0 * sin(TAU * 31.0 * t)) * high / RATE
		var saw := fmod(phase, 1.0) * 2.0 - 1.0
		var pulse := signf(sin(TAU * phase)) * 0.4 + saw * 0.6
		low += band * 0.28 # a resonance near 1 kHz
		band += (pulse - low - band * 0.35) * 0.28
		out[i] = tanh((band * 0.9 + pulse * 0.25) * 1.6) * 0.6 * smoothstep(0.0, 0.012, t) * smoothstep(long, long - 0.05, t)
	return out


## Somebody leans on it: two big horns under the quack, which climbs while the car comes.
static func _ram() -> PackedFloat32Array:
	const LONG := 1.55
	var out := _quack(LONG, 1.0)
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var up := 1.0 + 0.10 * smoothstep(0.45, 1.1, t)
		a += 185.0 * up / RATE
		b += 233.0 * up / RATE
		var horns := tanh((fmod(a, 1.0) + fmod(b, 1.0) - 1.0) * 1.5)
		out[i] = tanh(out[i] * 0.8 + horns * 0.5 * smoothstep(0.0, 0.05, t) * smoothstep(LONG, LONG - 0.15, t))
	return out
