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
var thud := AudioStreamPlayer.new()
var scrub_level := 0.0
var fan_level := 0.0
var last_stroke := 0
var slap := AudioStreamPlayer.new()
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
	var kinds := {"engine": [engine, engine_high], "road": [road, scrub], "knocks": [thud, slap], "inside": [wiper, clink, fan, pump]}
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
	scrub.volume_db = -80.0
	thud.stream = _thud()
	slap.stream = _slap()
	clink.stream = _clink()
	fan.stream = _fan()
	pump.stream = _pump()
	fan.volume_db = -80.0
	fan.play()
	scrub.play()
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


## `load` is how hard the engine is working, `sliding` how much the tyres scrub, both 0 to 1.
func update(speed: float, rpm: float, load := 0.3, sliding := 0.0) -> void:
	scrub_level = lerpf(scrub_level, sliding, 0.15)
	scrub.volume_db = linear_to_db(maxf(scrub_level * 0.8, 0.0001))
	scrub.pitch_scale = 0.9 + 0.25 * scrub_level
	# Two recordings, faded into each other, so the tone stays natural as it revs.
	var high := smoothstep(1700.0, 3000.0, rpm)
	var level := 0.20 + 0.14 * clampf(rpm / 6000.0, 0.0, 1.0) + 0.24 * load
	engine.pitch_scale = clampf(rpm / 1200.0, 0.5, 3.0)
	engine_high.pitch_scale = clampf(rpm / 3360.0, 0.35, 2.2)
	engine.volume_db = linear_to_db(maxf(level * sqrt(1.0 - high), 0.0001))
	engine_high.volume_db = linear_to_db(maxf(level * 0.8 * sqrt(high), 0.0001))
	road.pitch_scale = 0.92 + minf(speed, 40.0) * 0.005
	road.volume_db = linear_to_db(0.02 + 0.30 * clampf(speed / 38.0, 0.0, 1.0))
