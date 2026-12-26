class_name Sirens
extends Node3D
## What one hears of a motorcade: a wail that comes and goes, and between two of them
## the quacking horn of Moscow's escort cars. Each comes from its first car, with the
## pitch of something that drives past.

const RATE := 22050
const FAR := 430.0

var traffic: Traffic
var _convoys := []
var _horns := [] # one player for each motorcade
var _sound: AudioStreamWAV


func _init(of: Traffic) -> void:
	traffic = of


func _ready() -> void:
	_convoys = traffic.convoys.filter(func(one: Convoy) -> bool: return not one is Ploughs)
	if _convoys.is_empty():
		return
	_sound = CabinSound._wav(_tune(), RATE)
	for one in _convoys:
		var horn := AudioStreamPlayer3D.new()
		horn.stream = _sound
		horn.bus = Volumes.bus("others")
		horn.unit_size = 16.0
		horn.max_distance = FAR
		horn.max_db = -3.0
		horn.volume_db = -4.0
		horn.attenuation_filter_cutoff_hz = 2600.0 # heard through glass and snow
		horn.attenuation_filter_db = -20.0
		horn.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		add_child(horn)
		_horns.append(horn)


func _process(_delta: float) -> void:
	for i in _horns.size():
		var horn: AudioStreamPlayer3D = _horns[i]
		var first: Traffic.Car = _convoys[i].cars[0]
		var on := first.node != null and first.node.visible and not first.loose
		if on:
			horn.global_position = first.node.global_position + Vector3(0, 1.5, 0)
		if on != horn.playing:
			if on:
				horn.play(i * 3.1)
			else:
				horn.stop()


## Nine seconds: a wail up and down twice, then three quacks.
static func _tune() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RATE * 9)
	var turn := 0.0
	for i in RATE * 6:
		var t := float(i) / RATE
		var rise := 0.5 - 0.5 * cos(TAU * t / 3.0)
		turn += lerpf(560.0, 1350.0, pow(rise, 0.8)) / RATE
		var x := fmod(turn, 1.0)
		var v := (absf(x * 4.0 - 2.0) - 1.0) * 0.7 + sin(TAU * turn * 2.0) * 0.22 + sin(TAU * turn * 3.0) * 0.12
		out[i] = v * 0.55 * smoothstep(0.0, 0.05, t) * smoothstep(6.0, 5.8, t)
	for k in 3:
		var from := int(RATE * (6.35 + k * 0.62 + (0.25 if k == 2 else 0.0)))
		var quack := _quack(0.34 if k < 2 else 0.7)
		for i in quack.size():
			out[from + i] += quack[i]
	return out


## The horn: a rough low buzz with an open, nasal colour.
static func _quack(long: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(RATE * long))
	var phase := 0.0
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += (238.0 - 42.0 * t / long + 5.0 * sin(TAU * 31.0 * t)) / RATE
		var saw := fmod(phase, 1.0) * 2.0 - 1.0
		var pulse := signf(sin(TAU * phase)) * 0.4 + saw * 0.6
		low += band * 0.28 # a resonance near 1 kHz
		band += (pulse - low - band * 0.35) * 0.28
		out[i] = tanh((band * 0.9 + pulse * 0.25) * 1.6) * 0.6 * smoothstep(0.0, 0.012, t) * smoothstep(long, long - 0.05, t)
	return out
