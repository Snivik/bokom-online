class_name Wipers
extends RefCounted
## The two wiper blades, which move together: off, now and then, slow or fast.
## Remembers when they last crossed each angle, so the glass can show what has
## landed since. Only numbers, no pictures.

enum { OFF, NOW_AND_THEN, SLOW, FAST }
const STROKE := [0.66, 0.72, 0.66, 0.42] # seconds from one end to the other
const PERIOD := [INF, 5.0, 2.0, 0.92] # seconds from one start to the next
const FROM := 0.07 # resting angle
const TO := 1.66 # and the other end, on most cars
const ANGLES := 128 # the shader has the same number
const SEGMENTS := 12 # each blade is as clean or dirty as its parts; the shader has the same number

var to := TO
var mode := SLOW
var angle := FROM
var moving := 0.0 # speed of the blades, 0 to 1
var strokes := 0 # one way counts as one; odd ones go up
var began := -999.0 # when this stroke started
var washing := 0 # sweeps still to do after the washer, even when switched off
var packed := PackedFloat32Array() # snow packed onto each part of both blades, 0 to 1
var grime := PackedFloat32Array() # dirt on them, which only the washer takes off
var missing := PackedFloat32Array() # share each part misses in this stroke
var missed := PackedFloat32Array() # and in the one before
var crossed := PackedVector2Array() # per angle: when a blade last crossed it, and the time before
var matters := 0.75 # how much a dirty blade can miss
var _sweep := 2.0 # 0 to 1 going up, 1 to 2 coming down, 2 at rest
var _rest := 99.0


func _init() -> void:
	crossed.resize(ANGLES)
	crossed.fill(Vector2(-999.0, -999.0))
	for list: PackedFloat32Array in [packed, grime, missing, missed]:
		list.resize(SEGMENTS * 2)


func change(by: int) -> void:
	mode = clampi(mode + by, OFF, FAST)


## A new stroke. Clogged parts miss some of it, never twice the same.
func _begin(now: float) -> void:
	strokes += 1
	began = now
	missed = missing.duplicate()
	for i in missing.size():
		if randf() < 0.05: # a lump comes loose
			packed[i] *= 0.25
		var clogged := minf(packed[i] + grime[i], 1.0)
		missing[i] = clampf(clogged * (0.35 + 1.3 * randf()) * matters, 0.0, 0.97)


## Share of what lies on the glass that this part leaves there.
func misses(blade: int, segment: int) -> float:
	return missing[blade * SEGMENTS + segment]


## What a stroke does to the blade itself: it packs with snow in the cold, gets
## dirty, and comes clean where there is washer fluid.
func gather(blade: int, segment: int, snow: float, warmth: float, alcohol: float, s: Dictionary) -> void:
	var i := blade * SEGMENTS + segment
	matters = s.dirt_matters
	if warmth < s.warm_from:
		packed[i] = minf(packed[i] + snow * s.clogging * 0.25, 1.0)
	else:
		packed[i] = maxf(packed[i] - 0.05, 0.0)
	grime[i] = minf(grime[i] + s.dirtying * 0.25, 1.0)
	if alcohol > 0.08:
		packed[i] *= 1.0 - s.washer_cleans
		grime[i] *= 1.0 - s.washer_cleans


## How dirty they are together, 0 to 1.
func dirtiness() -> float:
	var sum := 0.0
	for i in grime.size():
		sum += minf(packed[i] + grime[i], 1.0)
	return sum / grime.size()


## Slush over the car leaves its dirt on the blades too.
func soil(much: float) -> void:
	for i in grime.size():
		grime[i] = minf(grime[i] + much * randf_range(0.0, 2.0), 1.0)


## `ice` under the blades slows them down, 0 to 1.
func tick(dt: float, now: float, ice := 0.0) -> void:
	var pace := SLOW if washing > 0 and mode < SLOW else mode
	var stroke: float = STROKE[pace] * (1.0 + 0.5 * ice)
	if _sweep >= 2.0:
		_rest += dt
		moving = 0.0
		if pace == OFF or _rest < (0.05 if washing > 0 else PERIOD[pace] - 2.0 * STROKE[pace]):
			return
		_sweep = 0.0
		_rest = 0.0
		washing = maxi(washing - 1, 0)
		_begin(now - dt)
	var before := _sweep
	_sweep = minf(_sweep + dt / stroke, 2.0)
	if before < 1.0 and _sweep >= 1.0:
		_begin(now - dt)
	var share := _sweep if _sweep < 1.0 else 2.0 - _sweep
	moving = sin(share * PI)
	var last := angle
	angle = lerpf(FROM, to, (1.0 - cos(share * PI)) * 0.5)
	# Mark every angle passed since the last tick.
	var a := (last - FROM) / (to - FROM) * (ANGLES - 1)
	var b := (angle - FROM) / (to - FROM) * (ANGLES - 1)
	var far := maxf(a, b)
	if before < 1.0 and _sweep >= 1.0:
		far = ANGLES - 1 # turned round between two ticks: it did reach the end
	for i in range(ceili(minf(a, b) - 0.01), floori(far + 0.01) + 1):
		var when := now - dt * (1.0 - clampf((i - a) / (b - a), 0.0, 1.0) if a != b else 0.0)
		if when - crossed[i].x > 0.05: # not twice where the blade turns round
			crossed[i] = Vector2(when, crossed[i].x)
