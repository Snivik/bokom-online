class_name EvenLevel
extends RefCounted
## Makes everything the stereo plays equally loud. Radio stations are up to 12 dB apart, and so are
## old and new records. It listens to the music on a bus, slowly makes up its mind how loud that is,
## and turns the bus up or down. Slow enough that quiet and loud parts of a song stay what they are.
##
## Also gives the levels of low to high notes, for the bars of the display.

const MEMORY := 25.0 # seconds it goes by
const EVERY := 8 # one sample in so many is enough to tell
const QUIET := 0.00001 # power below which nothing plays
const UP := 5.0 # dB it may add; more would make a quiet beginning a trap
const DOWN := 14.0 # and take
const BARS := 12
const LOW := 50.0 # Hz
const HIGH := 11000.0

var wanted: float # LUFS
var gain := 0.0

var _ear := AudioEffectCapture.new()
var _notes := AudioEffectSpectrumAnalyzer.new()
var _amplifier := AudioEffectAmplify.new()
var _bus: StringName
var _slow := Vector2.ZERO
var _power := 0.0
var _seconds := 0.0


func _init(bus: StringName, loud: float) -> void:
	wanted = loud
	_ear.buffer_length = 0.2
	_notes.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	_notes.buffer_length = 0.2
	_bus = bus
	for effect: AudioEffect in [_ear, _notes, _amplifier]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), effect)


## Take everything off the bus again.
func leave() -> void:
	var at := AudioServer.get_bus_index(_bus)
	for i in range(AudioServer.get_bus_effect_count(at) - 1, -1, -1):
		if AudioServer.get_bus_effect(at, i) in [_ear, _notes, _amplifier]:
			AudioServer.remove_bus_effect(at, i)


## Something else plays now. `known` is the gain it had the last time.
func start(known := 0.0) -> void:
	_power = 0.0
	_seconds = 0.0
	gain = known


## Whether it has heard enough to be sure.
func is_sure() -> bool:
	return _seconds > 10.0


func tick() -> void:
	var sound := _ear.get_buffer(_ear.get_frames_available())
	var rate := AudioServer.get_mix_rate() / EVERY
	var cut := 1.0 - exp(-TAU * 100.0 / rate) # ears hardly count what is below 100 Hz
	var sum := 0.0
	for i in range(0, sound.size(), EVERY):
		_slow += (sound[i] - _slow) * cut
		sum += (sound[i] - _slow).length_squared()
	var long := ceilf(float(sound.size()) / EVERY) / rate
	if long > 0.0 and sum / (long * rate) > QUIET:
		_power += sum / rate
		_seconds += long
		var keep := minf(MEMORY / _seconds, 1.0)
		_power *= keep
		_seconds *= keep
		var loud := 10.0 * log(_power / _seconds) / log(10.0) + 1.9 # so that it agrees with Loudness in the tests
		gain = lerpf(gain, clampf(wanted - loud, -DOWN, UP), 1.0 - exp(-long * (6.0 if _seconds < 3.0 else 0.5)))
	_amplifier.volume_db = gain


## 0 to 1 for low to high notes.
func bars() -> PackedFloat32Array:
	var found := PackedFloat32Array()
	var at := AudioServer.get_bus_index(_bus)
	var notes: AudioEffectSpectrumAnalyzerInstance
	for i in AudioServer.get_bus_effect_count(at): # Godot makes new ones whenever a bus changes
		if AudioServer.get_bus_effect(at, i) == _notes:
			notes = AudioServer.get_bus_effect_instance(at, i)
	for i in BARS:
		var from := LOW * pow(HIGH / LOW, float(i) / BARS)
		var to := LOW * pow(HIGH / LOW, float(i + 1) / BARS)
		var level := linear_to_db(notes.get_magnitude_for_frequency_range(from, to).length() + 0.000001)
		found.append(clampf((level + gain + 36.0 + i * 2.3) / 24.0, 0.0, 1.0)) # high notes are always weaker
	return found
