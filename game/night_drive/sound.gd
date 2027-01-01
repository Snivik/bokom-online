class_name CabinSound
extends Node
## Every sound here is generated from code: engine, road and wind, tyres, wipers, knocks. How loud
## each kind is belongs to Volumes; the music is in music/stereo.gd.

const RATE := 22050
const SLIDE := 0.45 # how loud tyres slide on snow
const GEAR := 0.16 # how loud a gear goes in
const GRIND := 0.30 # and how loud it does not

var engine := AudioStreamPlayer.new()
var engine_high := AudioStreamPlayer.new()
var road := AudioStreamPlayer.new()
var wiper := AudioStreamPlayer.new()
var scrub := AudioStreamPlayer.new()
var crunch := AudioStreamPlayer.new()
var swish := AudioStreamPlayer.new()
var squeal := AudioStreamPlayer.new()
var thud := AudioStreamPlayer.new()
var scrub_level := 0.0
var ploughs := 0.0 # what the wheels break through as they slide: it makes the slide swell
var under := Surfaces.mix_of(Snow.PLAIN) # what the tyres run on, a little behind so that nothing clicks
var fan_level := 0.0
var buzz_level := 0.0
var last_stroke := 0
var slap := AudioStreamPlayer.new()
var crump := AudioStreamPlayer.new()
var _banks: Array[AudioStreamPlayer3D] = [] # the same for everybody else, whoever began first in front
var clink := AudioStreamPlayer.new()
var ice := AudioStreamPlayer.new()
var fan := AudioStreamPlayer.new()
var pump := AudioStreamPlayer.new()
var buzz := AudioStreamPlayer.new() # the gear lever in its bushes
var gate := AudioStreamPlayer3D.new() # a gear going in, down where the box is
var grind := AudioStreamPlayer3D.new() # or not quite
var voice: EngineVoice # of a car that has its own engine; set it before this goes into the tree
var gas := 0.0 # a little behind the engine
var singing := {} # the loops of that voice that sound now -> player


static func _wav(samples: PackedFloat32Array, rate: int, loop := true) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


## A four-cylinder engine at a steady speed: one exhaust pulse per half turn, each
## cylinder a little different. Rich enough in overtones for laptop speakers.
static func _engine(turns := 20.0) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(RATE)
	var strength := [1.0, 0.86, 0.95, 0.80]
	var pulses := int(turns * 2.0)
	for p in pulses:
		var from := int(p * RATE / float(pulses))
		var loud: float = strength[p % 4]
		for i in int(RATE * 0.11):
			var t := float(i) / RATE
			var v := sin(TAU * 88.0 * t) * exp(-t * 34.0) * 0.9 + sin(TAU * 176.0 * t + 0.5) * exp(-t * 46.0) * 0.75
			v += sin(TAU * 315.0 * t) * exp(-t * 60.0) * 0.85 + sin(TAU * 540.0 * t + 1.0) * exp(-t * 90.0) * 0.55
			out[(from + i) % RATE] += v * loud * minf(t * 900.0, 1.0)
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	for i in RATE:
		out[i] = tanh(out[i] / peak * 1.8) * 0.62
	return _wav(out, RATE)


static func _road() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var count := RATE * 4
	var blend := RATE / 2
	var raw := PackedFloat32Array()
	raw.resize(count + blend)
	# A deep, muffled rumble: three soft filters leave nothing that hisses.
	var low := 0.0
	var lower := 0.0
	var lowest := 0.0
	for i in raw.size():
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.055
		lower += (low - lower) * 0.055
		lowest += (lower - lowest) * 0.055
		raw[i] = lowest * 4.5
	var out := raw.slice(0, count)
	for i in blend:
		var t := float(i) / blend
		out[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1.0 - t)
	return _wav(out, RATE)


## Tyres sliding over snow, as on a rally stage: one long rough roar that never stops, broad and low, with grit in it. No
## grains that stand out, or a slide sounds like shots (the owner, 2026-12-31), and no tone in it, or it sounds like
## messages coming in on a telephone.
static func _scrub() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var count := RATE * 4
	var blend := RATE / 2
	var raw := PackedFloat32Array()
	raw.resize(count + blend)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var under_it := 0.0
	var deep := 0.0
	var fast := 0.0 # how rough the snow is just now
	var slow := 0.0 # and over half a second
	var to_fast := 0.0
	var to_slow := 0.0
	for i in raw.size():
		if i % 420 == 0: # some fifty times a second
			to_fast = rng.randf_range(-1.0, 1.0)
		if i % 5200 == 0:
			to_slow = rng.randf_range(-1.0, 1.0)
		fast += (to_fast - fast) * 0.010
		slow += (to_slow - slow) * 0.0006
		var grit := rng.randf_range(-1.0, 1.0)
		if rng.randf() < 0.03:
			grit *= 2.6
		a += (grit - a) * 0.20
		b += (a - b) * 0.20
		c += (b - c) * 0.24
		under_it += (c - under_it) * 0.035
		deep += (under_it - deep) * 0.035
		raw[i] = 0.8 * tanh(((c - under_it) * 2.1 + deep * 2.4) * (1.0 + 0.30 * fast + 0.22 * slow))
	var out := raw.slice(0, count)
	for i in blend:
		var t := float(i) / blend
		out[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1.0 - t)
	return _wav(out, RATE)


## Tyres rolling over packed snow: soft, uneven crunching without any hiss. Hardly any tone in the grains, and none much
## louder than the rest.
static func _crunch() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var count := RATE * 3
	var out := PackedFloat32Array()
	out.resize(count)
	for grain in 900:
		var from := rng.randi() % count
		var pitch := rng.randf_range(110.0, 420.0)
		var loud := rng.randf_range(0.13, 0.33)
		var fade := rng.randf_range(45.0, 110.0)
		var low := 0.0
		var lower := 0.0
		for i in int(RATE * 0.06):
			var t := float(i) / RATE
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.14
			lower += (low - lower) * 0.14
			out[(from + i) % count] += (sin(TAU * pitch * t) * 0.10 + lower * 3.0) * exp(-t * fade) * minf(t * 500.0, 1.0) * loud
	return _wav(out, RATE)


## Water pressed out from under the tyres on cleared asphalt: a soft rush, without the
## bright noise on top that would tire the ears.
static func _swish() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var count := RATE * 3
	var blend := RATE / 3
	var raw := PackedFloat32Array()
	raw.resize(count + blend)
	var low := 0.0
	var band := 0.0
	var dull := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		low += band * 0.17 # a wide resonance near 600 Hz
		band += (rng.randf_range(-1.0, 1.0) - low - band * 1.1) * 0.17
		dull += (band - dull) * 0.26
		raw[i] = dull * (0.85 + 0.15 * sin(TAU * t / 1.5))
	var out := raw.slice(0, count)
	for i in blend:
		var t := float(i) / blend
		out[i] = raw[i] * sqrt(t) + raw[count + i] * sqrt(1.0 - t)
	return _wav(out, RATE)


## Rubber sliding on asphalt: two tones close together that waver, never quite clean.
static func _squeal() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(RATE * 2)
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		var waver := sin(TAU * 3.0 * t) * 0.6 + sin(TAU * 7.0 * t + 1.0) * 0.4
		a += (700.0 + 26.0 * waver) / RATE
		b += (838.0 + 34.0 * sin(TAU * 5.0 * t)) / RATE
		var rough := 0.72 + 0.28 * sin(TAU * 58.0 * t * 2.0)
		out[i] = tanh((sin(TAU * a) * 0.6 + sin(TAU * b) * 0.4) * 1.5) * 0.5 * rough
	for i in RATE / 10: # fade the end into the start
		var k := i / (RATE / 10.0)
		out[i] *= k
		out[-1 - i] *= k
	return _wav(out, RATE)


## Wet slush slapping against the car: heavy and soft, all low notes.
static func _slap() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var count := int(RATE * 0.8)
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	var lower := 0.0
	for i in count:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * lerpf(0.30, 0.05, minf(t * 3.0, 1.0))
		lower += (low - lower) * 0.22
		out[i] = tanh(lower * (exp(-t * 7.0) * 5.0 + 1.6 * exp(-pow((t - 0.16) * 12.0, 2.0))) * minf(t * 160.0, 1.0) + sin(TAU * 70.0 * t) * exp(-t * 18.0) * 0.5)
	return _wav(out, RATE, false)


## A car going into a snowbank: a dull, deep blow, and then the snow that gives way and settles.
static func _crump() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var count := int(RATE * 1.1)
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	var lower := 0.0
	var crackle := 0.0
	for i in count:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * lerpf(0.16, 0.05, minf(t * 2.5, 1.0))
		lower += (low - lower) * 0.12
		if rng.randf() < 0.012 * exp(-t * 3.0): # lumps that break
			crackle = rng.randf_range(0.3, 1.0)
		crackle *= 0.992
		var blow := sin(TAU * (46.0 * t + 0.9 * (1.0 - exp(-t * 22.0)))) * exp(-t * 8.0)
		out[i] = tanh((blow * 0.9 + lower * (7.0 * exp(-t * 6.5) + 1.1 * exp(-t * 2.2)) + low * crackle * 1.4 * exp(-t * 3.0)) * minf(t * 120.0, 1.0)) * minf((1.1 - t) * 8.0, 1.0)
	return _wav(out, RATE, false)


## One coin touching another.
static func _clink() -> AudioStreamWAV:
	var count := int(RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var t := float(i) / RATE
		out[i] = (sin(TAU * 3900.0 * t) * exp(-t * 34.0) + 0.6 * sin(TAU * 5650.0 * t) * exp(-t * 48.0) + 0.35 * sin(TAU * 7300.0 * t) * exp(-t * 70.0)) * 0.4
	return _wav(out, RATE, false)


## Lumps of ice in a paper cup: a few dull knocks, close together.
static func _ice() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.5))
	for k in 9:
		var from := int(RATE * (0.002 + 0.30 * pow(rng.randf(), 1.4)))
		var tone := rng.randf_range(1300.0, 2700.0)
		var loud := rng.randf_range(0.10, 0.34)
		for i in int(RATE * 0.05):
			var t := float(i) / RATE
			out[from + i] += (sin(TAU * tone * t) * exp(-t * 170.0) + 0.5 * sin(TAU * tone * 1.62 * t) * exp(-t * 260.0) + rng.randf_range(-0.5, 0.5) * exp(-t * 420.0)) * loud
	return _wav(out, RATE, false)


## A steel rod chattering in a worn plastic bush: many small dry knocks, never quite even.
static func _buzz() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var count := RATE * 2
	var out := PackedFloat32Array()
	out.resize(count)
	for k in 78: # the beat of a four-cylinder engine at 2350 turns a minute, two knocks to each other pulse
		for echo in 2:
			if echo == 1 and k % 2:
				continue
			var from := int(count * (k + rng.randf_range(-0.10, 0.10) + echo * 0.42) / 78.0)
			var tone := rng.randf_range(1050.0, 1350.0)
			var loud := rng.randf_range(0.30, 1.0) * (0.5 if echo else 1.0)
			for i in int(RATE * 0.030):
				var t := float(i) / RATE
				out[posmod(from + i, count)] += (sin(TAU * tone * t) * exp(-t * 260.0) + 0.45 * sin(TAU * tone * 2.31 * t) * exp(-t * 420.0) + 0.55 * sin(TAU * 330.0 * t) * exp(-t * 150.0) + rng.randf_range(-0.4, 0.4) * exp(-t * 700.0)) * loud * 0.42
	return _wav(out, RATE)


## A gear going in, heard through the floor: the sleeve comes to rest in the box, and the box gives it on to the tunnel.
## Nothing in it rings, and there is no click on top.
static func _gate() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.26))
	var low := 0.0
	var lower := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var late := maxf(t - 0.034, 0.0)
		var soft := minf(t / 0.006, 1.0)
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.055
		lower += (low - lower) * 0.055
		var body := sin(TAU * (74.0 * t + 0.5 * (1.0 - exp(-t * 40.0)))) * exp(-t * 34.0) + sin(TAU * 131.0 * t) * exp(-t * 52.0) * 0.55 + sin(TAU * 205.0 * t) * exp(-t * 75.0) * 0.25
		body += minf(late / 0.004, 1.0) * sin(TAU * 96.0 * late) * exp(-late * 48.0) * 0.45
		out[i] = tanh((body + lower * 9.0 * exp(-t * 30.0)) * soft) * 0.8 * minf((0.26 - t) * 40.0, 1.0)
	return _wav(out, RATE, false)


## Teeth that do not meet: they knock on each other, slower and slower, until the gear goes in. Heard through the floor too.
static func _grind() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var long := LooseLever.GRINDS
	var out := PackedFloat32Array()
	out.resize(int(RATE * (long + 0.10)))
	var at := 0.0
	while at < long:
		var from := int(at * RATE)
		var loud := rng.randf_range(0.35, 1.0) * minf((at + 0.012) / 0.05, 1.0) * lerpf(1.0, 0.7, at / long)
		var tone := rng.randf_range(0.80, 1.22) # never the same twice, or it would sing
		for i in int(RATE * 0.035):
			var t := float(i) / RATE
			if from + i < out.size():
				out[from + i] += (sin(TAU * 245.0 * tone * t) * exp(-t * 120.0) * 0.9 + sin(TAU * 530.0 * tone * t) * exp(-t * 190.0) * 0.7 + sin(TAU * 960.0 * tone * t) * exp(-t * 300.0) * 0.30 + rng.randf_range(-1.0, 1.0) * exp(-t * 260.0) * 0.70) * loud * 0.62
		at += rng.randf_range(0.82, 1.18) / lerpf(172.0, 88.0, at / long)
	var low := 0.0
	for i in out.size(): # the tunnel and its carpet keep the sharp part for themselves
		low += (tanh(out[i]) - low) * 0.34
		out[i] = low * 1.1
	return _wav(out, RATE, false)


## The heater fan: a low hum with a little air in it.
static func _fan() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var out := PackedFloat32Array()
	out.resize(RATE * 2)
	var low := 0.0
	var lower := 0.0
	for i in out.size() + RATE / 5:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.05
		lower += (low - lower) * 0.05
		var t := float(i) / RATE
		var v := lower * 1.5 + sin(TAU * 96.0 * t) * 0.14 + sin(TAU * 192.0 * t) * 0.09 + sin(TAU * 288.0 * t) * 0.03
		if i < out.size():
			out[i] = v
		else: # fade the end into the start
			var k := i - out.size()
			out[k] = lerpf(v, out[k], k / (RATE / 5.0))
	return _wav(out, RATE)


## The washer pump: a small electric whine with fluid hissing onto the glass.
static func _pump() -> AudioStreamWAV:
	var rate := 22050
	var out := PackedFloat32Array()
	out.resize(rate / 2)
	var hiss := 0.0
	for i in out.size():
		var t := float(i) / rate
		hiss = lerpf(hiss, randf_range(-1.0, 1.0), 0.55)
		out[i] = 0.30 * sin(TAU * 216.0 * t) + 0.16 * sin(TAU * 432.0 * t) + 0.10 * sin(TAU * 1296.0 * t) + 0.22 * hiss
	return _wav(out, rate)


## A dull knock with a rattle of trim after it.
static func _thud() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var count := int(RATE * 0.7)
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.22
		out[i] = tanh(sin(TAU * (58.0 * t + 1.1 * (1.0 - exp(-t * 30.0)))) * exp(-t * 11.0) * 1.1 + low * exp(-t * 16.0) * 1.3 + low * 0.25 * exp(-t * 5.0) * absf(sin(t * 95.0)))
	return _wav(out, RATE, false)


static func _wiper() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	var count := int(RATE * 0.62)
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	for i in count:
		var t := float(i) / count
		low += (rng.randf_range(-1.0, 1.0) - low) * (0.10 + 0.14 * sin(t * PI))
		var thud := sin(TAU * 62.0 * t * 0.62) * exp(-t * 26.0) * 0.7
		out[i] = low * pow(sin(t * PI), 1.4) * 0.55 + thud
	return _wav(out, RATE, false)


func _ready() -> void:
	var kinds := {"engine": [engine, engine_high], "road": [road, scrub, crunch, swish, squeal], "knocks": [thud, slap, crump], "inside": [wiper, clink, ice, fan, pump, buzz, gate, grind]}
	for kind: String in kinds:
		for player: Node in kinds[kind]:
			player.bus = Volumes.bus(kind)
			add_child(player)
	engine.stream = _engine(20.0)
	engine_high.stream = _engine(56.0)
	road.stream = _road()
	wiper.stream = _wiper()
	wiper.volume_db = -17.0
	scrub.stream = _scrub()
	crunch.stream = _crunch()
	swish.stream = _swish()
	squeal.stream = _squeal()
	thud.stream = _thud()
	slap.stream = _slap()
	crump.stream = _crump()
	clink.stream = _clink()
	ice.stream = _ice()
	fan.stream = _fan()
	pump.stream = _pump()
	buzz.stream = _buzz()
	gate.stream = _gate()
	grind.stream = _grind()
	for below: AudioStreamPlayer3D in [gate, grind]: # it comes from one side, but never from far away
		below.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		below.attenuation_filter_cutoff_hz = 20500.0
	for quiet: AudioStreamPlayer in [buzz, fan, scrub, crunch, swish, squeal]:
		quiet.volume_db = -80.0
		quiet.play()
	if not voice:
		engine.play()
		engine_high.play()
	road.play()


func knock(strength: float) -> void:
	thud.volume_db = linear_to_db(clampf(strength / 9.0, 0.06, 0.9))
	thud.pitch_scale = randf_range(0.85, 1.1)
	thud.play()


func slush(strength: float) -> void:
	slap.volume_db = linear_to_db(clampf(strength * 0.75, 0.05, 0.75))
	slap.pitch_scale = randf_range(0.85, 1.15)
	slap.play()


## Into a snowbank, 0 to 1: the nose sounds deep and heavy, the tail shorter and lighter.
func bank(strength: float, tail: bool) -> void:
	crump.volume_db = linear_to_db(clampf(0.25 + strength * 0.75, 0.05, 1.0) * (0.7 if tail else 1.0))
	crump.pitch_scale = randf_range(1.35, 1.6) if tail else randf_range(0.85, 1.0)
	crump.play()


## The same from another car, at `there`.
func bank_of(there: Vector3, strength: float, tail: bool) -> void:
	if _banks.is_empty():
		for i in 3:
			var player := AudioStreamPlayer3D.new()
			player.stream = crump.stream
			player.bus = Volumes.bus("others")
			player.unit_size = 9.0
			player.max_distance = 120.0
			player.max_db = 3.0
			player.attenuation_filter_cutoff_hz = 3200.0 # heard through glass
			player.attenuation_filter_db = -14.0
			add_child(player)
			_banks.append(player)
	var player: AudioStreamPlayer3D = _banks.pop_front() # the one that began first
	_banks.append(player)
	player.global_position = there
	player.volume_db = linear_to_db(clampf(0.25 + strength * 0.75, 0.05, 1.0) * (0.7 if tail else 1.0))
	player.pitch_scale = randf_range(1.35, 1.6) if tail else randf_range(0.85, 1.0)
	player.play()


func coins(strength: float) -> void:
	if strength > 0.04 and not clink.playing:
		clink.volume_db = linear_to_db(clampf(strength * 0.10, 0.004, 0.07))
		clink.pitch_scale = randf_range(0.9, 1.15)
		clink.play()


func rattle(strength: float) -> void:
	if strength > 0.10 and not ice.playing:
		ice.volume_db = linear_to_db(clampf(strength * 0.30, 0.01, 0.16))
		ice.pitch_scale = randf_range(0.88, 1.12)
		ice.play()


## The gear lever and the box under it, which is at `box`: how much the lever buzzes and at what pitch, knocks from a gear
## or a hole in the road, and teeth that grind. The knocks are quiet: with the engine at work one hardly hears them.
func lever(strength: float, pitch: float, clack: float, crunches: float, rpm: float, box: Vector3) -> void:
	buzz_level = lerpf(buzz_level, strength * strength, 0.25)
	_level(buzz, buzz_level * 0.30)
	buzz.pitch_scale = pitch
	gate.global_position = box
	grind.global_position = box
	if clack > 0.08 and (not gate.playing or clack > 0.3):
		gate.volume_db = linear_to_db(clack * GEAR * lerpf(1.0, 0.35, smoothstep(1000.0, 2800.0, rpm)))
		gate.pitch_scale = randf_range(0.93, 1.07)
		gate.play()
	if crunches > 0.0:
		grind.volume_db = linear_to_db(crunches * GRIND)
		grind.pitch_scale = randf_range(0.94, 1.08)
		grind.play()


## The heater fan, and blades scraping over ice; both 0 to 1.
func windows(heater: float, scraping: float, blades: Wipers, washer := 0.0) -> void:
	if washer > 0.0 and not pump.playing:
		pump.play()
	elif washer <= 0.0 and pump.playing:
		pump.stop()
	pump.volume_db = linear_to_db(maxf(washer * 0.13, 0.0001))
	fan_level = move_toward(fan_level, heater, 0.02)
	fan.volume_db = linear_to_db(maxf(fan_level * 0.11, 0.0001))
	fan.pitch_scale = 0.6 + 0.4 * fan_level
	wiper.volume_db = -17.0 + 9.0 * scraping
	if blades.strokes != last_stroke:
		last_stroke = blades.strokes
		wiper.pitch_scale = 0.62 / Wipers.STROKE[blades.mode] * randf_range(0.94, 1.05)
		wiper.play()


## `load` is how hard the engine is working, `sliding` how much the tyres scrub, both 0 to 1,
## `ground` what the tyres run on, see Surfaces.mix_of.
func update(speed: float, rpm: float, load := 0.3, sliding := 0.0, ground := under) -> void:
	scrub_level = follow(scrub_level, sliding)
	ploughs *= 0.94
	under = under.lerp(ground, 0.12)
	var pace := clampf(speed / 32.0, 0.0, 1.0)
	_level(scrub, scrub_level * SLIDE * (1.0 + 0.5 * ploughs) * Surfaces.SCRUB.dot(under))
	scrub.pitch_scale = slide_pitch(scrub_level, speed) - 0.08 * ploughs
	_level(crunch, Surfaces.CRUNCH.dot(under) * 0.17 * sqrt(pace))
	crunch.pitch_scale = 0.75 + 0.55 * pace
	_level(swish, Surfaces.SWISH.dot(under) * 0.30 * pace)
	swish.pitch_scale = 0.8 + 0.4 * pace
	_level(squeal, Surfaces.SQUEAL.dot(under) * 0.20 * smoothstep(0.15, 0.8, scrub_level))
	squeal.pitch_scale = 0.88 + 0.2 * scrub_level
	road.pitch_scale = 0.90 + minf(speed, 42.0) * 0.0075
	_level(road, 0.02 + 0.30 * pace * Surfaces.RUMBLE.dot(under))
	gas = lerpf(gas, clampf(load, 0.0, 1.0), 0.25)
	if voice:
		EngineVoice.play(singing, voice.mix(rpm, gas, true), _another)
		return
	# Two loops, faded into each other, so the tone stays natural as it revs.
	var high := smoothstep(1700.0, 3000.0, rpm)
	var level := 0.20 + 0.14 * clampf(rpm / 6000.0, 0.0, 1.0) + 0.24 * load
	engine.pitch_scale = clampf(rpm / 1200.0, 0.5, 3.0)
	engine_high.pitch_scale = clampf(rpm / 3360.0, 0.35, 2.2)
	_level(engine, level * sqrt(1.0 - high))
	_level(engine_high, level * 0.8 * sqrt(high))


## A slide begins at once and dies away slowly, so that wheels that catch and let go again do not chop it up.
static func follow(level: float, sliding: float) -> float:
	return lerpf(level, sliding, 0.15 if sliding > level else 0.045)


static func slide_pitch(level: float, speed: float) -> float:
	return 0.80 + 0.18 * level + 0.22 * clampf(speed / 30.0, 0.0, 1.0)


func _another() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = Volumes.bus("engine")
	add_child(player)
	return player


static func _level(player: AudioStreamPlayer, much: float) -> void:
	player.volume_db = linear_to_db(maxf(much, 0.0001))
