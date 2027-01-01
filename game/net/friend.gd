class_name Friend
extends RefCounted
## Somebody who drives on another computer, and their car here. The rest of the game
## treats the car like any other: it can be seen, bumped into and splashed by.

const WORTH := 120.0 # newton seconds: less is not worth telling, about 0.1 m/s
const NEAR := 14.0 # metres: nobody hits from further away
const BELIEVED := 0.7 # seconds in which their word about a hit must arrive

var id := 0
var name := ""
var kind := "ore": # of CarKit.DRIVEN
	set(now):
		kind = now
		car.becomes(CarKit.numbers(kind))
var paint := 0
var bot := false # the server drives it, in a race, see Race
var toy := "" # on their mirror, one of Trinkets.TOYS
var car: FreeCar
var guess := Guess.new()
var _put := Vector2.ZERO # where the last step left the car
var _going := Vector2.ZERO
var _spin := 0.0
var _dealt := Vector2.ZERO # what my car has given theirs in hits, not told yet
var _dealt_spin := 0.0
var _taken := Vector2.ZERO # what theirs has given mine here, that they have not told me about yet
var _taken_for := 0.0


func _init(plan: TownPlan, who: int) -> void:
	id = who
	car = FreeCar.new(plan)
	car.becomes(CarKit.numbers(kind))
	car.mirrored = true
	car.shift(Vector2(1e5, 1e5)) # nowhere, until there is news


func is_here() -> bool:
	return guess.last != null


## Too far away for news. It comes back with the next.
func lose() -> void:
	guess = Guess.new()
	car.place(Vector2(1e5, 1e5), Vector2.UP)
	_keep()


func news(s: Wire.State, now: float) -> void:
	_notice_knocks()
	guess.news(s, now)
	if guess.jumped:
		car.place(guess.at, Vector2(sin(guess.yaw), -cos(guess.yaw)), guess.velocity.length(), clampi(s.level, 0, car.plan.lower.size()))
		_keep()


## Bump pushes the car itself about. Hand that on, or it would be forgotten at once.
func _notice_knocks() -> void:
	if not is_here():
		return
	var by := car.at() - _put
	var going := car.model.velocity()
	if by.length_squared() > 1e-8 or going.distance_squared_to(_going) > 1e-4 or absf(car.model.yaw_rate - _spin) > 0.01:
		guess.knocked(by, going, car.model.yaw_rate)


func _keep() -> void:
	_put = car.at()
	_going = car.model.velocity()
	_spin = car.model.yaw_rate


func step(dt: float, now: float) -> void:
	if not is_here():
		return
	_notice_knocks()
	_taken_for -= dt
	car.given = Vector2.ZERO # what the traffic gave it is not mine to tell
	car.given_spin = 0.0
	guess.jumped = false
	guess.step(dt, now)
	car.mirror(guess.at, guess.yaw, guess.velocity, guess.turning, guess.last, dt)
	_keep()


## Each computer works out a hit by itself, and each sees the other a little late. So one may feel
## it fully while on the other the cars hardly touch. That is why both also tell what they gave.
## Right after my car has met theirs.
func tally() -> void:
	if car.given:
		_dealt += car.given
		_dealt_spin += car.given_spin
		_taken = (_taken if _taken_for > 0.0 else Vector2.ZERO) - car.given
		_taken_for = BELIEVED


## What my car gave theirs since the last time, as impulse and spin. Empty if nothing.
func dealt() -> Array:
	if _dealt.length() < WORTH:
		return []
	var out := [_dealt, _dealt_spin]
	_dealt = Vector2.ZERO
	_dealt_spin = 0.0
	return out


## They say that they gave my car this much. I get what I have not felt here yet.
func hit_me(impulse: Vector2, spin: float, me: FreeCar) -> void:
	if not is_here() or me.at().distance_to(car.at()) > NEAR or absf(me.high - car.high) > 2.5:
		return
	impulse = impulse.limit_length(car.MASS * 40.0)
	var hard := impulse.length()
	if hard < WORTH:
		return
	var felt := clampf(_taken.dot(impulse) / hard, 0.0, hard)
	_taken -= impulse / hard * felt
	var rest := 1.0 - felt / hard
	if rest < 0.1:
		return
	impulse *= rest
	spin = clampf(spin * rest, -hard * 2.0, hard * 2.0)
	me.shove(impulse, Vector2(impulse.y, -impulse.x) * spin / impulse.length_squared())
	me.struck(impulse.length() / me.MASS)


## My own car, as the others need to know it.
static func state_of(it: FreeCar, now: float) -> Wire.State:
	var s := Wire.State.new()
	s.time = now
	s.at = it.at()
	s.velocity = it.model.velocity()
	s.yaw = it.model.yaw
	s.turning = it.model.yaw_rate
	s.steer = clampf(it.steering, -1.0, 1.0)
	s.wheels = it.model.wheel_speed
	s.revs = it.model.rpm
	s.pulls = it.model.pulls() > 0.4
	s.level = it.level
	s.braking = it.brakes > 0.1
	s.handbrake = it.handbrake
	s.signals = it.signals
	return s
