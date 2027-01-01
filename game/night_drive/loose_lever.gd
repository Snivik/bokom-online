class_name LooseLever
extends RefCounted
## A long gear lever in worn bushes. It rocks with the engine at idle, leans over when the gas goes on
## or off because the engine turns on its rubber feet, kicks over holes, and buzzes at some revs more
## than at others. A hand on it calms it down.
## Everything is in degrees of the lever: x to the right, y ahead.

const SWING := 34.0 # how fast it swings back and forth by itself, radians per second
const LOOSE := 0.13 # share of the damping that would stop it at once
const HELD := 0.95 # the same with a hand on it
const PLAY := 1.7 # what the bushes let it move at most
const TWIST := 0.75 # to the right with full gas
const ROCK := 0.50 # at idle, where the engine runs unevenly
## Revs at which the bushes buzz, how far around them, and how much.
const BUZZES := [[2350.0, 330.0, 1.0], [4300.0, 520.0, 0.75]]
const BUZZ := 0.34
const STEP := 1.0 / 240.0
## Nobody is perfect (the owner, 2026-12-31): now and then the teeth do not meet at once, only on the way up.
const MISSES := 0.10 # share of the changes up
const SPARED := 75.0 # seconds at least from one to the next
const GRINDS := 0.27 # seconds until the gear goes in after all

var lean := Vector2.ZERO # what to add to where the lever stands
var rattle := 0.0 # how much there is to hear, 0 to 1
var pitch := 1.0
var clack := 0.0 # loudest knock since last read, 0 to 1
var crunch := 0.0 # teeth begin to grind, so loud; since last read
var misses := false # the next gear will not go in at once
var _grinds := 0.0 # seconds left of that
var _missed := -SPARED + 20.0 # when it last happened, in the time of this lever
var _at := Vector2.ZERO # of the spring
var _speed := Vector2.ZERO
var _turned := 0.0 # of the engine, in turns
var _time := 0.0
var _road := 0.0
var _pull := 0.0
var _hand := 0.0
var _shifting := false


## `rpm` and `pull` (0 to 1) of the engine, `push` as metres per second squared that things in the car feel to the
## right and to the back, `road` how much the car shakes and `drop` a hole just now, both 0 to 1.
func tick(delta: float, rpm: float, pull: float, push: Vector2, road: float, drop: float, shifting: bool) -> void:
	if shifting != _shifting: # out of one gear, and with a harder knock into the next
		if shifting or not (misses or _grinds > 0.0): # or else it knocks when the teeth have met, see kept_out()
			clack = maxf(clack, 0.35 if shifting else 1.0)
		_speed += Vector2(9.0, -14.0) if shifting else Vector2(-12.0, 38.0)
		_shifting = shifting
	if drop > 0.0:
		_speed += Vector2(26.0, 48.0) * minf(drop, 1.5)
		clack = maxf(clack, clampf(drop * 0.5, 0.0, 0.7))
	var steps := maxi(1, ceili(delta / STEP))
	for i in steps:
		_swing(delta / steps, pull, push, road, shifting)
	_turned = fmod(_turned + rpm / 60.0 * delta, 1000.0)
	_time += delta
	var loud := 0.14 + 0.44 * clampf((rpm - 850.0) / 5500.0, 0.0, 1.0)
	for one: Array in BUZZES:
		loud += one[2] * exp(-pow((rpm - one[0]) / one[1], 2.0))
	loud = minf(loud, 1.0) * (0.45 + 0.55 * _pull) * (1.0 - 0.85 * _hand)
	# An engine at idle rocks once for every two turns of the crank; faster than that it runs smoothly.
	var rock := ROCK * smoothstep(1900.0, 900.0, rpm) * (1.0 - 0.7 * _hand)
	var turn := TAU * _turned
	lean = _at + Vector2(sin(turn * 0.5) + 0.45 * sin(turn + 0.8), 0.40 * sin(turn * 0.5 + 1.9)) * rock
	# Faster than the eye follows. Slower than it really is, or the frames of the screen would make a slow swing of it.
	lean += Vector2(sin(_time * 131.0) + 0.6 * sin(_time * 93.0 + 1.0), sin(_time * 109.0 + 2.0) + 0.5 * sin(_time * 71.0)) * BUZZ * loud
	if _grinds > 0.0: # one feels it in the hand
		lean += Vector2(sin(_time * 167.0), sin(_time * 141.0 + 1.0)) * 0.55
	rattle = lerpf(rattle, clampf(loud + 0.5 * road * (1.0 - _hand) + 0.02 * _speed.length() * (1.0 - _hand), 0.0, 1.0), 1.0 - exp(-delta * 18.0))
	pitch = clampf(0.80 + rpm / 11000.0, 0.8, 1.45)


## The hand takes the next gear up. `luck` is any number from 0 to 1.
func change_up(luck: float) -> void:
	if luck < MISSES and _time - _missed > SPARED:
		misses = true


## The lever stands before a gear and wants in. True as long as the teeth keep it out.
func kept_out(delta: float) -> bool:
	if misses:
		misses = false
		_missed = _time
		_grinds = GRINDS
		crunch = randf_range(0.7, 1.0)
	if _grinds <= 0.0:
		return false
	_grinds -= delta
	if _grinds <= 0.0:
		clack = 1.0
	return true


func _swing(delta: float, pull: float, push: Vector2, road: float, shifting: bool) -> void:
	_pull = lerpf(_pull, pull, 1.0 - exp(-delta * 16.0))
	_hand = move_toward(_hand, float(shifting), delta * (20.0 if shifting else 5.0))
	_road = fmod(_road + delta, 1000.0)
	var rests := Vector2(TWIST * _pull + push.x * 0.05, -push.y * 0.07)
	rests += Vector2(sin(_road * 37.0) * sin(_road * 5.3), sin(_road * 29.0 + 1.0) * sin(_road * 7.1)) * 0.38 * road
	rests *= 1.0 - 0.7 * _hand
	_speed += ((rests - _at) * SWING * SWING - _speed * 2.0 * SWING * lerpf(LOOSE, HELD, _hand)) * delta
	_at += _speed * delta
	if _at.length() > PLAY: # the end of its play
		var out := _at.normalized()
		var fast := _speed.dot(out)
		_at = out * PLAY
		if fast > 0.0:
			_speed -= out * fast * 1.4
			clack = maxf(clack, clampf(fast / 120.0, 0.0, 0.5))
