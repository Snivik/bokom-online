class_name Electrics
extends RefCounted
## The dynamo, the battery and the tired wires of an old car, whose regulator has given up. Whoever uses power takes it from the
## lamps, at any revs: wipers, the fan, brake lamps and every beat of a loud stereo make them dimmer, most of all at idle, where the
## dynamo gives less than the headlamps need. With the revs they become brighter, and they flicker all the time: slowly and deeply at
## idle, then faster and fainter until it is one steady light. How much is in Quirks.
## The left lamp has a loose plug and flickers when the car is shaken.
## Only numbers, no pictures. Amperes and volts are about those of a small car of the seventies; fan, wipers and stereo take more
## than they would, so that one sees it.

const MOST := 48.0 # what the dynamo can give
const CUTS_IN := 700.0 # below these revs it gives nothing
const RISES := 900.0
const FULL := 14.1 # volts at which a bulb gives the light it was made for
const EVEN := 12.8 # where the dynamo gives just what is needed
const SPARE := 1.9 # volts more with a lot to spare,
const ENOUGH := 18.0 # amperes of it that make about two thirds of that
const RACES := 0.35 # and more at high revs, where a good regulator would hold it back
const RESTS := 0.9 # volts lower lies the battery, once it has to help
const WIRES := 0.07 # volts lost for each ampere that it has to add
const FLAT := 10.0
const BEATS := 0.12 # seconds in which the wires follow the stereo
const NEEDS := {"lamps": 11.0, "spark": 3.0, "fan": [0.0, 4.5, 8.0], "wipers": [1.5, 6.5], "stereo": 11.0, "horn": 7.0, "brakes": 3.5, "blinkers": 3.5}
const THREAD := 3.4 # the light of a bulb goes with the voltage to this power
const WARMS := 0.07 # seconds that a thread takes to become brighter or darker

var volts := FULL
var light := 1.0 # of the small bulbs inside, about 1 with the dynamo well awake
var beam := 1.0 # of the headlamps and the lamps at the back, which follow less
var left := 1.0 # the same for the left headlamp, with its loose plug
var short := 0.0 # amperes that come out of the battery just now
var _loose := 0.0 # seconds that the plug is still off
var _hangs := 1.0 # how much gets through meanwhile
var _luck := RandomNumberGenerator.new()
var _warm := 1.0 # light without the flicker
var _left := 1.0
var _music := 0.0 # what the stereo takes, 0 to 1
var _turns := randf() * 100.0 # of the flicker: no two cars in step


static func given(revs: float) -> float:
	return MOST * (1.0 - exp(-maxf(revs - CUTS_IN, 0.0) / RISES))


## `use`: fan 0 to 2, wipers (0 off, or on and how fast they move: 1 to 2), stereo 0 to 1, horn, brakes, blinkers 0 or 1.
static func needed(use: Dictionary) -> float:
	var sum: float = NEEDS.lamps + NEEDS.spark + NEEDS.fan[clampi(use.get("fan", 0), 0, 2)]
	var wipers: float = use.get("wipers", 0.0)
	if wipers > 0.0:
		sum += lerpf(NEEDS.wipers[0], NEEDS.wipers[1], clampf(wipers - 1.0, 0.0, 1.0))
	for what: String in ["stereo", "horn", "brakes", "blinkers"]:
		sum += NEEDS[what] * clampf(float(use.get(what, 0.0)), 0.0, 1.0)
	return sum


static func bright(voltage: float) -> float:
	return pow(voltage / FULL, THREAD)


## Volts on the wires when the dynamo gives so many amperes more than are needed, or fewer.
static func held(spare: float, revs: float) -> float:
	if spare < 0.0:
		return maxf(EVEN - RESTS * (1.0 - exp(spare / 4.0)) + WIRES * spare, FLAT)
	return EVEN + SPARE * (1.0 - exp(-spare / ENOUGH)) + RACES * smoothstep(2500.0, 6000.0, revs)


## What share of the light comes or goes just now.
func _flicker(delta: float, revs: float, needs: float) -> float:
	var faster := maxf(revs, 400.0) / 850.0
	_turns = fmod(_turns + delta * minf(Quirks.RHYTHM * faster, Quirks.FASTEST), 1000.0)
	var labours := 1.0 + Quirks.LABOURS * clampf((needs - NEEDS.lamps - NEEDS.spark) / 20.0, 0.0, 1.0)
	var deep := Quirks.BREATHES * labours * minf(pow(faster, -6.0), 1.0)
	deep += Quirks.HUMS * lerpf(1.0, Quirks.SMOOTH, smoothstep(Quirks.MELTS.x, Quirks.MELTS.y, revs))
	# Never twice the same: an old engine does not run evenly.
	return deep * (0.75 * sin(TAU * _turns) + 0.30 * sin(TAU * _turns * 0.5 + 0.7) + 0.20 * sin(TAU * _turns * 0.31))


## `jolt` is how hard the car is shaken just now, 0 to 1.
func tick(delta: float, revs: float, use := {}, jolt := 0.0) -> void:
	_music = lerpf(_music, clampf(float(use.get("stereo", 0.0)), 0.0, 1.0), 1.0 - exp(-delta / BEATS))
	var needs := needed(use.merged({"stereo": _music}, true))
	volts = held(given(revs) - needs, revs)
	short = maxf(needs - given(revs), 0.0)
	var share := 1.0 - exp(-delta / WARMS)
	_warm = lerpf(_warm, bright(volts), share)
	var shiver := _flicker(delta, revs, needs)
	light = pow(_warm, Quirks.DIALS) * (1.0 + shiver)
	beam = pow(_warm, Quirks.LAMPS) * (1.0 + shiver * Quirks.LAMPS_SHIVER)
	if _loose <= 0.0 and _luck.randf() < jolt * jolt * delta * 6.0:
		_loose = _luck.randf_range(0.04, 0.22)
	_loose -= delta
	_hangs = _luck.randf_range(0.05, 0.75) if _loose > 0.0 else 1.0
	_left = lerpf(_left, _hangs, share)
	left = beam * _left


## Straight to where it would be after a while, for a car that has just appeared.
func settle(revs: float, use := {}) -> void:
	for i in 20:
		tick(WARMS, revs, use)
