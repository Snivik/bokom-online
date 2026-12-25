class_name CabinSound
extends Node
## Every sound here is generated from code: engine, road and wind, wipers, and
## a quiet original tune on the car radio.

const RATE := 22050
const RADIO_RATE := 16000

var engine := AudioStreamPlayer.new()
var engine_high := AudioStreamPlayer.new()
var road := AudioStreamPlayer.new()
var wiper := AudioStreamPlayer.new()
var radio := AudioStreamPlayer.new()
var scrub := AudioStreamPlayer.new()
var thud := AudioStreamPlayer.new()
var scrub_level := 0.0
var fan_level := 0.0
var last_stroke := 0
var slap := AudioStreamPlayer.new()
var clink := AudioStreamPlayer.new()
var fan := AudioStreamPlayer.new()
var pump := AudioStreamPlayer.new()
var task := -1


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


## A dull knock with a rattle of trim after it.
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


static func _tune() -> AudioStreamWAV:
	# Four slow chords with a sparse melody, thin like a small door speaker.
	var chords := [[57, 60, 64, 71], [53, 60, 64, 69], [50, 60, 65, 69], [52, 59, 62, 69]]
	var melody := [[0.0, 76], [1.5, 74], [2.0, 72], [5.0, 71], [6.0, 72], [8.0, 77], [9.5, 76], [10.5, 74], [13.0, 71], [14.0, 68]]
	var bar := 4.0
	var count := int(RADIO_RATE * bar * chords.size())
	var out := PackedFloat32Array()
	out.resize(count)
	for c in chords.size():
		for note: int in chords[c]:
			var f := 440.0 * pow(2.0, (note - 69) / 12.0)
			var from := int(c * bar * RADIO_RATE)
			var phase := 0.0
			var phase2 := 1.0
			for i in int((bar + 0.9) * RADIO_RATE):
				var t := float(i) / RADIO_RATE
				var env := minf(t / 0.8, 1.0) * clampf((bar + 0.9 - t) / 0.9, 0.0, 1.0)
				phase += TAU * f / RADIO_RATE
				phase2 += TAU * f * 1.004 / RADIO_RATE
				out[(from + i) % count] += (sin(phase) + sin(phase2) + 0.35 * sin(phase * 2.0)) * env * 0.045
	for m: Array in melody:
		var f := 440.0 * pow(2.0, (int(m[1]) - 69) / 12.0)
		for echo in 3:
			var from := int((float(m[0]) + echo * 0.375) * RADIO_RATE)
			var gain := 0.17 * pow(0.42, echo)
			for i in int(1.8 * RADIO_RATE):
				var t := float(i) / RADIO_RATE
				out[(from + i) % count] += sin(TAU * f * t + 1.6 * sin(TAU * f * 2.0 * t) * exp(-t * 7.0)) * exp(-t * 3.0) * minf(t * 300.0, 1.0) * gain
	# Small speaker: drop the bass.
	var slow := 0.0
	for i in count:
		slow += (out[i] - slow) * 0.09
		out[i] = tanh((out[i] - slow * 0.8) * 1.5) * 0.8
	return _wav(out, RADIO_RATE)


func _ready() -> void:
	if AudioServer.get_bus_effect_count(0) == 0: # a crash on top of everything else must not distort
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	for player: AudioStreamPlayer in [engine, engine_high, road, wiper, radio, scrub, thud, slap, clink, fan, pump]:
		add_child(player)
	engine.stream = _engine(20.0)
	engine_high.stream = _engine(56.0)
	road.stream = _road()
	wiper.stream = _wiper()
	wiper.volume_db = -17.0
	radio.volume_db = -19.0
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
	task = WorkerThreadPool.add_task(func() -> void: _start_radio.call_deferred(_tune()))


func _start_radio(tune: AudioStreamWAV) -> void:
	radio.stream = tune
	radio.play()


func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)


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
