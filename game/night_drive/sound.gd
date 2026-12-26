class_name CabinSound
extends Node
## Every sound here is generated from code: engine, road and wind, tyres, wipers, knocks. How loud
## each kind is belongs to Volumes; the music is in music/stereo.gd.

const RATE := 22050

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
var under := Surfaces.mix_of(Snow.PLAIN) # what the tyres run on, a little behind so that nothing clicks
var fan_level := 0.0
var last_stroke := 0
var slap := AudioStreamPlayer.new()
var crump := AudioStreamPlayer.new()
var clink := AudioStreamPlayer.new()
var fan := AudioStreamPlayer.new()
var pump := AudioStreamPlayer.new()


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


## Tyres sliding over packed snow: soft, uneven crunching without any hiss.
static func _scrub() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var count := RATE * 3
	var out := PackedFloat32Array()
	out.resize(count)
	for grain in 620:
		var from := rng.randi() % count
		var pitch := rng.randf_range(110.0, 420.0)
		var loud := pow(rng.randf(), 2.0) * 0.55 + 0.06
		var fade := rng.randf_range(45.0, 110.0)
		var low := 0.0
		for i in int(RATE * 0.06):
			var t := float(i) / RATE
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.10
			out[(from + i) % count] += (sin(TAU * pitch * t) * 0.35 + low * 1.5) * exp(-t * fade) * minf(t * 500.0, 1.0) * loud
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
	var kinds := {"engine": [engine, engine_high], "road": [road, scrub, crunch, swish, squeal], "knocks": [thud, slap, crump], "inside": [wiper, clink, fan, pump]}
	for kind: String in kinds:
		for player: AudioStreamPlayer in kinds[kind]:
			player.bus = Volumes.bus(kind)
			add_child(player)
	engine.stream = _engine(20.0)
	engine_high.stream = _engine(56.0)
	road.stream = _road()
	wiper.stream = _wiper()
	wiper.volume_db = -17.0
	scrub.stream = _scrub()
	crunch.stream = scrub.stream
	swish.stream = _swish()
	squeal.stream = _squeal()
	thud.stream = _thud()
	slap.stream = _slap()
	crump.stream = _crump()
	clink.stream = _clink()
	fan.stream = _fan()
	pump.stream = _pump()
	for quiet: AudioStreamPlayer in [fan, scrub, crunch, swish, squeal]:
		quiet.volume_db = -80.0
		quiet.play()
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


func coins(strength: float) -> void:
	if strength > 0.04 and not clink.playing:
		clink.volume_db = linear_to_db(clampf(strength * 0.10, 0.004, 0.07))
		clink.pitch_scale = randf_range(0.9, 1.15)
		clink.play()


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
	scrub_level = lerpf(scrub_level, sliding, 0.15)
	under = under.lerp(ground, 0.12)
	var pace := clampf(speed / 32.0, 0.0, 1.0)
	_level(scrub, scrub_level * 0.8 * Surfaces.SCRUB.dot(under))
	scrub.pitch_scale = 0.9 + 0.25 * scrub_level
	_level(crunch, Surfaces.CRUNCH.dot(under) * 0.42 * sqrt(pace))
	crunch.pitch_scale = 0.75 + 0.55 * pace
	_level(swish, Surfaces.SWISH.dot(under) * 0.30 * pace)
	swish.pitch_scale = 0.8 + 0.4 * pace
	_level(squeal, Surfaces.SQUEAL.dot(under) * 0.20 * smoothstep(0.15, 0.8, scrub_level))
	squeal.pitch_scale = 0.88 + 0.2 * scrub_level
	# Two recordings, faded into each other, so the tone stays natural as it revs.
	var high := smoothstep(1700.0, 3000.0, rpm)
	var level := 0.20 + 0.14 * clampf(rpm / 6000.0, 0.0, 1.0) + 0.24 * load
	engine.pitch_scale = clampf(rpm / 1200.0, 0.5, 3.0)
	engine_high.pitch_scale = clampf(rpm / 3360.0, 0.35, 2.2)
	_level(engine, level * sqrt(1.0 - high))
	_level(engine_high, level * 0.8 * sqrt(high))
	road.pitch_scale = 0.90 + minf(speed, 42.0) * 0.0075
	_level(road, 0.02 + 0.30 * pace * Surfaces.RUMBLE.dot(under))


static func _level(player: AudioStreamPlayer, much: float) -> void:
	player.volume_db = linear_to_db(maxf(much, 0.0001))
