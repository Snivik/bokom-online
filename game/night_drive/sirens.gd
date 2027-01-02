class_name Sirens
extends Node3D
## What one hears of a motorcade. Nothing of it is a loop: somebody sits there and plays with the buttons, as in real ones. While all is well there
## is a quack or a howl now and then. Who comes near hears groups of quacks, and who is squeezed gets yelps and quacks at once. Before one rams it
## leans on the deep horn for as long as it swings out: that is the moment to get away. And whoever has got past them hears what they think of it.
## Siren and howl come from the first car, the quacks from the guard that is nearest to you.
## All of it is made here by code after measurements of real ones, see docs/research/sirens.md.
## Each has the pitch of something that drives past, as heard from a car that drives too.

const RATE := 22050
const FAR := 430.0
const TIRES := 14.0 # seconds of anger after which the siren gets a bit quieter: one has understood by then

## What they play in each mood, and for how many seconds they then keep their hands still, at least and at most.
const HORN := {
	Motorcade.CALM: [["quack", "quack", "two"], 6.0, 12.0],
	Motorcade.WARNS: [["four", "five", "two", "three", "short_long"], 0.7, 1.6],
	Motorcade.BLOCKS: [["four", "five", "short_long", "long", "three"], 0.5, 1.5]}
const SIREN := {
	Motorcade.CALM: [["tap", "howl", "tap", "howl", "wail"], 8.0, 15.0],
	Motorcade.WARNS: [["howl", "tap", "howls"], 3.0, 6.0],
	Motorcade.BLOCKS: [["yelps", "yelp", "yelps", "howl", "yelps", "howls"], 0.4, 1.3],
	Motorcade.RAMS: [["yelps"], 0.1, 0.3]}

## When each quack begins, how long it is and how high.
const QUACKS := {
	"quack": [[0.0, 0.15, 1.0]],
	"two": [[0.0, 0.14, 1.0], [0.27, 0.16, 1.0]],
	"four": [[0.0, 0.10, 1.0], [0.22, 0.12, 1.0], [0.43, 0.12, 1.0], [0.66, 0.13, 1.0]],
	"five": [[0.0, 0.09, 1.0], [0.34, 0.11, 1.0], [0.56, 0.12, 1.0], [0.77, 0.13, 1.0], [1.0, 0.13, 1.0]],
	"three": [[0.0, 0.18, 1.0], [0.38, 0.23, 1.0], [0.78, 0.27, 1.0]],
	"short_long": [[0.0, 0.17, 1.0], [0.24, 0.40, 1.0]],
	"long": [[0.0, 0.40, 1.0], [0.76, 0.16, 1.0]],
	"beaten": [[0.0, 0.30, 1.0], [0.42, 0.30, 0.88], [0.84, 0.95, 0.74]]}

## How the siren moves: seconds, hertz. Between two of these the pitch goes by equal steps of the scale.
const MOVES := {
	"tap": [[0.0, 470], [0.05, 640], [0.35, 372], [0.42, 330]],
	"howl": [[0.0, 470], [0.05, 640], [0.37, 366], [0.43, 580], [0.66, 372], [0.88, 220], [1.02, 155]],
	"howls": [[0.0, 530], [0.06, 690], [0.25, 560], [0.32, 690], [0.60, 480], [0.79, 340], [0.87, 690], [1.15, 476], [1.40, 310], [1.70, 185]],
	"wail": [[0.0, 530], [0.13, 804], [0.25, 960], [0.37, 1108], [0.49, 1236], [0.61, 1352], [0.73, 1455], [0.90, 1510], [1.09, 1532], [1.20, 1380],
		[1.44, 1028], [1.68, 784], [1.92, 592], [2.16, 436], [2.40, 340], [2.64, 252], [2.80, 200]],
	"up": [[0.0, 790], [0.03, 920], [0.05, 1060], [0.07, 1125], [0.09, 1172], [0.11, 1212], [0.13, 1232], [0.145, 1225]]}
const YELPS := 0.187 # seconds from one yelp to the next

## The horn is a row of knocks, this many in a second, and these are its overtones before the amplifier tears them, in decibels. The deep one is another button.
const KNOCKS := 66.84
const DEEP := 43.1
const OVERTONES: Array[int] = [
	-60, -60, -60, -15, -18, -27, -11, -5, 0, -1, -15, -2, -20, -3, -17, -12, -3, -4, -8, -19, -11, -60, -15, -60, -11, -15, -16, -15, -21, -17,
	-17, -60, -19, -60, -60, -22, -60, -60, -10, -60, -60, -20, -60, -60, -23, -60, -60, -23, -27, -26, -60, -17, -60, -22, -30, -24, -60, -60, -30, -60,
	-19, -60, -21, -28, -23, -60, -59, -60, -60, -60, -60, -28, -27, -43, -29, -23, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -47, -60, -60, -32,
	-40, -60, -39, -46, -22, -37, -60, -60, -26, -35, -49, -60, -60, -60, -60, -60, -60, -47, -60, -33, -60, -49, -60, -39, -32, -60, -60, -44, -37, -32,
	-39, -60, -40, -60, -36, -60, -53, -60, -60, -38, -39, -60, -60]
const DEEP_ONES: Array[int] = [
	-60, -60, -24, -60, -60, -60, -60, -60, -60, -60, -28, -19, -12, -9, -8, 0, -1, -14, -12, -17, -20, -18, -14, -60, -22, -17, -17, -17, -14, -60,
	-14, -60, -29, -17, -15, -11, -12, -15, -15, -15, -13, -60, -16, -60, -60, -25, -19, -60, -20, -16, -60, -60, -40, -19, -60, -60, -60, -28, -22, -60,
	-60, -60, -60, -25, -60, -60, -19, -24, -16, -22, -60, -60, -30, -60, -25, -17, -29, -28, -60, -60, -37, -28, -32, -25, -60, -60, -60, -23, -60, -60,
	-60, -26, -60, -41, -60, -60, -30, -60, -29, -60, -60, -60, -60, -38, -60, -44, -60, -60, -60, -60, -60, -60, -60, -37, -60, -60, -60, -60, -60, -60,
	-60, -60, -60, -60, -56, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -60, -46, -60, -60, -60, -38, -60, -43, -60]
const TABLE := 2048

const LINGERS := 0.9 # seconds that the street still answers
const FADES := 27.0 # decibels a second
const ECHO := 0.135
const ROOMS: Array[int] = [389, 547, 683, 811, 953] # ways to the houses and back, in samples of half the rate
const BLURS: Array[int] = [113, 37]

static var _tables := {} # overtones -> one turn of them
static var _sounds := {} # name -> AudioStreamWAV, made once

var traffic: Traffic
var me: FreeCar
var _rows: Array[Row] = []
var _dice := RandomNumberGenerator.new()


## One motorcade.
class Row:
	var convoy: Motorcade
	var siren: AudioStreamPlayer3D
	var sings: Traffic.Car
	var horn: AudioStreamPlayer3D
	var whose: Traffic.Car # the one that is quacking
	var wait := 3.0 # seconds until the next quack
	var rests := 1.5 # and until the siren's next turn
	var angry := 0.0 # seconds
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
		row.siren = _player(-8.0, 15.0)
		row.horn = _player(-3.0, 13.0)
		_rows.append(row)
	if _rows:
		for what: String in QUACKS.keys() + ["tap", "howl", "howls", "wail", "yelp", "yelps", "rams"]:
			sound(what) # now, and not while somebody is being rammed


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
	var first := row.sings # whoever has begun a phrase ends it
	if not row.siren.playing or not first or not _is_heard(first) or first.loose:
		first = null
		for car in row.convoy.cars: # the nearest of those that still drive: the one at the head is soon far away from whoever is being held up
			if _is_heard(car) and not car.loose and (not first or car.where.distance_squared_to(me.at()) < first.where.distance_squared_to(me.at())):
				first = car
	row.sings = first
	if not first:
		row.siren.stop()
		return
	var hectic := first.mood in [Motorcade.WARNS, Motorcade.BLOCKS, Motorcade.RAMS]
	row.angry = row.angry + delta if hectic else maxf(row.angry - delta * 2.0, 0.0)
	if not row.siren.playing:
		row.rests -= delta
		if first.mood in SIREN:
			row.rests = minf(row.rests, SIREN[first.mood][2]) # from calm to cross they do not wait
			if row.rests <= 0.0:
				row.siren.stream = sound(_pick(SIREN[first.mood][0]))
				row.siren.play()
				row.rests = _dice.randf_range(SIREN[first.mood][1], SIREN[first.mood][2])
	row.siren.volume_db = -8.0 - 5.0 * smoothstep(TIRES, TIRES + 6.0, row.angry)
	_carry(row.siren, first)


func _pick(of: Array) -> String:
	return of[_dice.randi() % of.size()]


func _quack_about(row: Row, delta: float) -> void:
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
	if not row.horn.playing:
		row.wait -= delta
	if nearest:
		if mood == Motorcade.RAMS and row.was != mood: # whatever the others were saying
			_say(row, rams, "rams")
		elif mood == Motorcade.SALUTES and row.was != mood:
			_say(row, nearest, "beaten")
			row.wait = 4.0
		elif mood in HORN and not row.horn.playing:
			row.wait = minf(row.wait, HORN[mood][2])
			if row.wait <= 0.0:
				_say(row, nearest, _pick(HORN[mood][0]))
				row.wait = _dice.randf_range(HORN[mood][1], HORN[mood][2])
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
		var made: PackedFloat32Array
		match what:
			"yelp": made = _yelps(3)
			"yelps": made = _yelps(9)
			"rams": made = _row([[0.0, 0.12, 1.0]], 1.55, [[0.17, 1.35, 1.0]])
			_: made = _row(QUACKS[what]) if what in QUACKS else _siren(MOVES[what])
		_sounds[what] = CabinSound._wav(_echo(made), RATE, false)
	return _sounds[what]


static func _yelps(many: int) -> PackedFloat32Array:
	var one := _siren(MOVES.up)
	var out := PackedFloat32Array()
	out.resize(int(RATE * (YELPS * many)) + one.size())
	for k in many:
		var from := int(RATE * YELPS * k)
		for i in one.size():
			out[from + i] += one[i]
	return out


## A square tone that moves like that, out of a small horn speaker: it swallows what is below 490 hertz, so that a howl that sinks
## keeps only its snarl. That is what makes one turn round.
static func _siren(way: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var end: float = way[-1][0]
	out.resize(int(RATE * end))
	var turn := 0.0
	var at := 0
	var step := 1.0
	var loud := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	const WHICH := [1.0, 2.0, 3.0, 5.0, 7.0, 9.0]
	const STRONG := [1.0, 0.055, 0.26, 0.17, 0.12, 0.09]
	for i in out.size():
		var t := float(i) / RATE
		if i % 32 == 0:
			while at < way.size() - 2 and t > way[at + 1][0]:
				at += 1
			var hertz: float = way[at][1] * pow(float(way[at + 1][1]) / way[at][1], (t - way[at][0]) / (way[at + 1][0] - way[at][0]))
			step = hertz / RATE
			for k in 6:
				var f: float = hertz * WHICH[k]
				loud[k] = STRONG[k] / sqrt(1.0 + pow(490.0 / f, 6.0)) / (1.0 + pow(f / 3900.0, 2.0)) * (1.0 if f < 9000.0 else 0.0)
		turn += step
		var a := TAU * turn
		var v := loud[0] * sin(a) + loud[1] * sin(a * 2.0) + loud[2] * sin(a * 3.0) + loud[3] * sin(a * 5.0) + loud[4] * sin(a * 7.0) + loud[5] * sin(a * 9.0)
		out[i] = tanh(v * 1.3) * 0.62 * smoothstep(0.0, 0.006, t) * smoothstep(end, end - 0.022, t)
	return out


## Several quacks, each [when, how long, how high], and some on the deep horn.
static func _row(quacks: Array, long := 0.0, deep := []) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * maxf(long, quacks[-1][0] + quacks[-1][1])) + 1)
	for one: Array in quacks:
		_quack_on(out, one, KNOCKS, _turn_of(OVERTONES))
	for one: Array in deep:
		_quack_on(out, one, DEEP, _turn_of(DEEP_ONES))
	return out


## One quack, for the settings.
static func _quack(long: float) -> PackedFloat32Array:
	return _row([[0.0, long, 1.0]])


## Switched on and off, and dead even between.
static func _quack_on(out: PackedFloat32Array, one: Array, knocks: float, table: PackedFloat32Array) -> void:
	var from := int(RATE * float(one[0]))
	var long: float = one[1]
	var step: float = knocks * float(one[2]) * TABLE / RATE
	for i in int(RATE * long):
		var t := float(i) / RATE
		var x := fmod(step * i, TABLE)
		var k := int(x)
		out[from + i] += lerpf(table[k], table[(k + 1) % TABLE], x - k) * smoothstep(0.0, 0.004, t) * smoothstep(long, long - 0.020, t)


static func _turn_of(overtones: Array[int]) -> PackedFloat32Array:
	if _tables.has(overtones):
		return _tables[overtones]
	var out := PackedFloat32Array()
	out.resize(TABLE)
	var all := 0.0
	for n in range(1, overtones.size() + 1):
		var loud := db_to_linear(overtones[n - 1])
		all += loud * loud * 0.5
		for i in TABLE:
			out[i] += sin(TAU * (n * i % TABLE) / TABLE + n * n * 0.9) * loud
	for i in TABLE:
		out[i] = tanh(out[i] / sqrt(all) * 1.5) * 0.62 # an amplifier driven too far. OVERTONES are those before it, chosen so that what comes out is as measured
	_tables[overtones] = out
	return out


## The street answers: loud at first, as between houses, and dying away over a second. Dull, so half as many samples do for it.
static func _echo(dry: PackedFloat32Array) -> PackedFloat32Array:
	var out := dry.duplicate()
	out.resize(dry.size() + int(RATE * LINGERS))
	var half := out.size() >> 1
	var heard := PackedFloat32Array()
	heard.resize(half)
	var low := 0.0
	var deep := 0.0
	for i in dry.size() >> 1: # only what the speaker is good at comes back
		low += ((dry[i * 2] + dry[i * 2 + 1]) * 0.5 - low) * 0.55
		deep += (low - deep) * 0.16
		heard[i] = low - deep
	var wet := PackedFloat32Array()
	wet.resize(half)
	for long: int in ROOMS:
		var line := PackedFloat32Array()
		line.resize(half)
		var back := pow(10.0, -FADES / 20.0 * long * 2.0 / RATE)
		for i in range(long, half):
			line[i] = heard[i - long] + line[i - long] * back
			wet[i] += line[i]
	for long: int in BLURS:
		var line := PackedFloat32Array()
		line.resize(half)
		for i in half:
			var was := line[i - long] if i >= long else 0.0
			line[i] = wet[i] + was * 0.6
			wet[i] = was - line[i] * 0.6
	var close := out.size() - int(RATE * 0.15)
	for i in half - 1:
		var loud := ECHO * smoothstep(out.size(), close, i * 2.0)
		out[i * 2] += wet[i] * loud
		out[i * 2 + 1] += (wet[i] + wet[i + 1]) * 0.5 * loud
	for i in out.size():
		out[i] *= 0.72 # room for both at once
	return out
