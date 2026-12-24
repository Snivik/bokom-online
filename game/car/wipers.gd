class_name Wipers
extends RefCounted
## The two wiper blades, which move together: off, now and then, slow or fast.
## Remembers when they last crossed each angle, so the glass can show what has
## landed since. Only numbers, no pictures.

enum { OFF, NOW_AND_THEN, SLOW, FAST }
const STROKE := [0.66, 0.72, 0.66, 0.42] # seconds from one end to the other
const PERIOD := [INF, 5.0, 2.0, 0.92] # seconds from one start to the next
const KEEPS_OFF := [0.0, 0.40, 0.75, 1.0] # share of the falling snow each keeps off the glass
const FROM := 0.07 # resting angle
const TO := 1.66
const ANGLES := 128 # the shader has the same number

var mode := SLOW
var angle := FROM
var moving := 0.0 # speed of the blades, 0 to 1
var strokes := 0
var crossed := PackedVector2Array() # per angle: when a blade last crossed it, and the time before
var _sweep := 2.0 # 0 to 1 going up, 1 to 2 coming down, 2 at rest
var _rest := 99.0


func _init() -> void:
	crossed.resize(ANGLES)
	crossed.fill(Vector2(-999.0, -999.0))


func change(by: int) -> void:
	mode = clampi(mode + by, OFF, FAST)


## How well falling snow is kept off, 0 to 1.
func keeps_off() -> float:
	return KEEPS_OFF[mode]


## `ice` under the blades slows them down, 0 to 1.
func tick(dt: float, now: float, ice := 0.0) -> void:
	var stroke: float = STROKE[mode] * (1.0 + 0.5 * ice)
	if _sweep >= 2.0:
		_rest += dt
		moving = 0.0
		if mode == OFF or _rest < PERIOD[mode] - 2.0 * STROKE[mode]:
			return
		_sweep = 0.0
		_rest = 0.0
		strokes += 1
	var before := _sweep
	_sweep = minf(_sweep + dt / stroke, 2.0)
	strokes += int(before < 1.0 and _sweep >= 1.0)
	var share := _sweep if _sweep < 1.0 else 2.0 - _sweep
	moving = sin(share * PI)
	var last := angle
	angle = lerpf(FROM, TO, (1.0 - cos(share * PI)) * 0.5)
	# Mark every angle passed since the last tick.
	var a := (last - FROM) / (TO - FROM) * (ANGLES - 1)
	var b := (angle - FROM) / (TO - FROM) * (ANGLES - 1)
	var far := maxf(a, b)
	if before < 1.0 and _sweep >= 1.0:
		far = ANGLES - 1 # turned round between two ticks: it did reach the end
	for i in range(ceili(minf(a, b) - 0.01), floori(far + 0.01) + 1):
		var when := now - dt * (1.0 - clampf((i - a) / (b - a), 0.0, 1.0) if a != b else 0.0)
		if when - crossed[i].x > 0.05: # not twice where the blade turns round
			crossed[i] = Vector2(when, crossed[i].x)
