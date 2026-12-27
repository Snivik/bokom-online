class_name LastTune
## What the stereo plays when there is neither internet nor a single file of music: sixteen seconds
## of slow chords over a bass and a soft beat, worked out by code.

const RATE := 22050
const BEAT := 0.5 # seconds
const CHORDS := [[57, 60, 64, 71], [53, 60, 64, 69], [50, 60, 65, 69], [52, 59, 62, 69]]
const MELODY := [[0.0, 76], [1.5, 74], [2.0, 72], [5.0, 71], [6.0, 72], [8.0, 77], [9.5, 76], [10.5, 74], [13.0, 71], [14.0, 68]]
const BASS := [0.0, 0.75, 1.5, 2.5, 3.0, 3.5] # beats on which it plays, out of every four


static func make() -> AudioStreamWAV:
	var bar := BEAT * 8.0
	var out := PackedFloat32Array()
	out.resize(int(RATE * bar * CHORDS.size()))
	for c in CHORDS.size():
		for note: int in CHORDS[c]:
			_add(out, c * bar, bar + 0.9, func(t: float) -> float:
				var f := _pitch(note)
				return (sin(TAU * f * t) + sin(TAU * f * 1.004 * t) + 0.35 * sin(TAU * f * 2.0 * t)) * minf(t / 0.8, 1.0) * clampf((bar + 0.9 - t) / 0.9, 0.0, 1.0) * 0.045)
		for half in 2:
			for beat: float in BASS:
				var f := _pitch(int(CHORDS[c][0]) - 24)
				_add(out, c * bar + (half * 4.0 + beat) * BEAT, 0.45, func(t: float) -> float:
					return tanh((sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t)) * 1.6) * exp(-t * 4.0) * minf(t * 200.0, 1.0) * 0.30)
		for beat in 8:
			if beat & 1 == 0:
				_add(out, c * bar + beat * BEAT, 0.3, func(t: float) -> float:
					return sin(TAU * (46.0 * t + 2.2 * (1.0 - exp(-t * 28.0)))) * exp(-t * 11.0) * 0.55)
			else:
				_add(out, c * bar + beat * BEAT, 0.16, func(t: float) -> float: return randf_range(-1.0, 1.0) * exp(-t * 26.0) * 0.13)
			for off: float in [0.0, 0.5]:
				_add(out, c * bar + (beat + off) * BEAT, 0.05, func(t: float) -> float: return randf_range(-1.0, 1.0) * exp(-t * 95.0) * 0.05)
	for note: Array in MELODY:
		for echo in 3:
			var f := _pitch(note[1])
			_add(out, float(note[0]) + echo * 0.375, 1.8, func(t: float) -> float:
				return sin(TAU * f * t + 1.6 * sin(TAU * f * 2.0 * t) * exp(-t * 7.0)) * exp(-t * 3.0) * minf(t * 300.0, 1.0) * 0.17 * pow(0.42, echo))
	return CabinSound._wav(out, RATE)


static func _pitch(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


## Put a sound in, going round the end to the start.
static func _add(out: PackedFloat32Array, at: float, seconds: float, sound: Callable) -> void:
	var from := int(at * RATE)
	for i in int(seconds * RATE):
		out[posmod(from + i, out.size())] += float(sound.call(float(i) / RATE))
