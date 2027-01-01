class_name Electrics
extends RefCounted
## The dynamo, the battery and the tired wires of an old car. Whoever uses power takes it from the lamps: at idle the dynamo
## gives less than the headlamps need, and then wipers, the fan, brake lamps and every beat of a loud stereo make them dimmer.
## With the revs they become bright again. The left lamp has a loose plug and flickers when the car is shaken.
## Only numbers, no pictures. Amperes and volts are those of a small car of the seventies.

const MOST := 42.0 # what the dynamo can give
const CUTS_IN := 700.0 # below these revs it gives nothing
const RISES := 900.0
const FULL := 14.1 # volts, held by the regulator
const RESTS := 1.5 # volts lower lies the battery, once it has to help
const WIRES := 0.06 # volts lost for each ampere that it has to add
const FLAT := 10.4
const NEEDS := {"lamps": 11.0, "spark": 3.0, "fan": [0.0, 3.5, 6.0], "wipers": [1.0, 5.0], "stereo": 8.0, "horn": 7.0, "brakes": 3.5, "blinkers": 3.5}
const THREAD := 3.4 # the light of a bulb goes with the voltage to this power
const WARMS := 0.07 # seconds that a thread takes to become brighter or darker

var volts := FULL
var light := 1.0 # of every bulb in the car, 1 with the dynamo well awake
var left := 1.0 # the same for the left headlamp, with its loose plug
var short := 0.0 # amperes that come out of the battery just now
var _loose := 0.0 # seconds that the plug is still off
var _hangs := 1.0 # how much gets through meanwhile
var _luck := RandomNumberGenerator.new()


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


## `jolt` is how hard the car is shaken just now, 0 to 1.
func tick(delta: float, revs: float, use := {}, jolt := 0.0) -> void:
	short = maxf(needed(use) - given(revs), 0.0)
	volts = maxf(FULL - RESTS * (1.0 - exp(-short / 4.0)) - WIRES * short, FLAT)
	var share := 1.0 - exp(-delta / WARMS)
	light = lerpf(light, bright(volts), share)
	if _loose <= 0.0 and _luck.randf() < jolt * jolt * delta * 6.0:
		_loose = _luck.randf_range(0.04, 0.22)
	_loose -= delta
	_hangs = _luck.randf_range(0.05, 0.75) if _loose > 0.0 else 1.0
	left = lerpf(left, light * _hangs, share)


## Straight to where it would be after a while, for a car that has just appeared.
func settle(revs: float, use := {}) -> void:
	for i in 20:
		tick(WARMS, revs, use)
