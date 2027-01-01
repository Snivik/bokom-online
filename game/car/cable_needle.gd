class_name CableNeedle
extends RefCounted
## The needle of an old speedometer. A long cable from the gearbox turns a magnet, and that drags the disc of the needle along against
## a weak spring. The cable rubs in its tube: it catches, winds itself up and lets go. Slowly driven, the needle jerks in step with the
## wheels; faster, that becomes a fine tremble. Standing, it quivers with the engine, and more when somebody blips the throttle. It follows the speed a little late and swings a little past it.
## Only what one sees is wrong: whoever wants to know the speed asks the car. How much of everything is in Quirks.

const ROUND := 1.8 # metres for one turn of a wheel
const SPRING := 17.0 # radians a second, of the jump over a hole
const FADES := 7.0
const LETS_GO := 0.78 # share of a turn in which it winds itself up

var off := 0.0 # degrees to add to where it should point
var late := 0.0 # km/h to add to the true speed: how far the disc is behind, or past it
var _time := 0.0
var _turned := 0.0 # wheels
var _jerk := 1.0 # no turn is like the last one
var _shows := NAN # km/h
var _gains := 0.0
var _crank := 0.0 # of the engine, in turns
var _revs := NAN
var _rushes := 0.0 # how fast those change, 0 to 1
var _jump := 0.0
var _jumps := 0.0


## `road` is how much the car shakes and `drop` a hole just now, both 0 to 1.
func tick(delta: float, kmh: float, rpm: float, road: float, drop: float) -> void:
	_time = fmod(_time + delta, 1000.0)
	_turned += absf(kmh) / 3.6 / ROUND * delta
	if _turned >= 1.0:
		_turned = fmod(_turned, 1.0)
		_jerk = randf_range(0.65, 1.2)
	if is_nan(_shows) or absf(kmh - _shows) > 120.0: # it has just been put there
		_shows = kmh
		_gains = 0.0
	_jumps += minf(drop, 1.5) * Quirks.JUMPS * SPRING * 1.6
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.008)
		left -= dt
		_gains += ((kmh - _shows) * Quirks.LATE * Quirks.LATE - _gains * 2.0 * Quirks.OVERSHOOTS * Quirks.LATE) * dt
		_shows += _gains * dt
		_jumps += (-_jump * SPRING * SPRING - _jumps * FADES) * dt
		_jump += _jumps * dt
	late = _shows - kmh
	# The engine: it rocks once for every two turns of the crank. Above 13 times a second the screen would make a slow swing of it.
	_crank = fmod(_crank + minf(rpm / 60.0, 26.0) * delta, 1000.0)
	if not is_nan(_revs) and delta > 0.0:
		_rushes = lerpf(_rushes, clampf(absf(rpm - _revs) / delta / 5000.0, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	_revs = rpm
	var rocks := 0.62 * sin(TAU * _crank * 0.5) + 0.38 * sin(TAU * _crank + 0.8)
	rocks *= 1.0 + 0.35 * sin(_time * 2.3) * sin(_time * 1.1) # no engine runs evenly
	var shakes := (Quirks.IDLES * lerpf(1.0, 0.75, smoothstep(1000.0, 3000.0, rpm)) + Quirks.BLIPS * _rushes) * float(rpm > 100.0)
	shakes *= lerpf(1.0, Quirks.ROLLS, smoothstep(2.0, 15.0, kmh))
	var winds := _turned / LETS_GO * 2.0 - 1.0 if _turned < LETS_GO else 1.0 - 2.0 * smoothstep(LETS_GO, 1.0, _turned)
	var jerks := Quirks.JERKS * _jerk * winds * smoothstep(0.5, 6.0, kmh) * smoothstep(55.0, 15.0, kmh)
	# Faster than the eye follows, and slower than it really is: see LooseLever
	var fast := (sin(_time * 131.0) + 0.6 * sin(_time * 93.0 + 1.0)) / 1.6
	var trembles := Quirks.TREMBLES * smoothstep(5.0, 40.0, kmh) * lerpf(1.0, Quirks.CALMS, smoothstep(50.0, 120.0, kmh)) * (0.65 + 0.7 * clampf(road, 0.0, 1.0))
	off = clampf(jerks + trembles * fast + shakes * rocks + _jump, -Quirks.MOST, Quirks.MOST)
