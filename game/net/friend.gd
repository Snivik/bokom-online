class_name Friend
extends RefCounted
## Somebody who drives on another computer, and their car here. The rest of the game
## treats the car like any other: it can be seen, bumped into and splashed by.

var id := 0
var name := ""
var kind := "2105"
var paint := 0
var car: FreeCar
var guess := Guess.new()
var far := 0.0 # metres to me, for the name above the car
var _put := Vector2.ZERO # where the last step left the car
var _going := Vector2.ZERO
var _spin := 0.0


func _init(plan: TownPlan, who: int) -> void:
	id = who
	car = FreeCar.new(plan)
	car.mirrored = true
	car.shift(Vector2(1e5, 1e5)) # nowhere, until there is news


func is_here() -> bool:
	return guess.last != null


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
	guess.jumped = false
	guess.step(dt, now)
	car.mirror(guess.at, guess.yaw, guess.velocity, guess.turning, guess.last, dt)
	_keep()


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
	s.level = it.level
	s.braking = it.brakes > 0.1
	s.handbrake = it.handbrake
	return s
