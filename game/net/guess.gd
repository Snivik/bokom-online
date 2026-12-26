class_name Guess
extends RefCounted
## Where a car on another computer is right now. News of it is always a little old, so
## this carries its last known movement on, and slips the picture gently over to the
## truth when the next news shows that it went elsewhere.

const FURTHEST := 0.45 # seconds it is carried on at full speed without news
const JUMP := 9.0 # metres: further than this it was put somewhere else
const EASE := 0.13 # seconds in which most of a mistake is worked off
const KNOCK := 0.30 # seconds a knock is believed before its own computer has told about it

var last: Wire.State
var at := Vector2.ZERO
var yaw := 0.0
var velocity := Vector2.ZERO
var turning := 0.0
var jumped := false # it is somewhere else since the last step
var _push := Vector2.ZERO # speed from knocks on this computer
var _twist := 0.0
var _off := Vector2.ZERO # picture minus truth
var _off_yaw := 0.0
var _when := 0.0 # the moment that is shown
var _gain := Vector2.ZERO # how its speed changes, metres per second squared


func news(s: Wire.State, now: float) -> void:
	if last and s.time <= last.time:
		return
	if not last or s.life != last.life:
		last = s
		_gain = Vector2.ZERO
		_forget()
		_show(now)
		jumped = true
		return
	var was := at
	var was_yaw := yaw
	var gap := s.time - last.time
	var gain := (s.velocity - last.velocity) / maxf(gap, 0.02)
	_gain = _gain.lerp(gain.limit_length(12.0), 0.5) if gap < 0.4 else Vector2.ZERO
	last = s
	_off = was - _carried(_when) # the moment that is shown, not now: it has moved on since
	_off_yaw = wrapf(was_yaw - _carried_yaw(_when), -PI, PI)
	if _off.length() > JUMP:
		_forget()
		jumped = true
	_show(now if jumped else _when)


func _forget() -> void:
	_off = Vector2.ZERO
	_off_yaw = 0.0
	_push = Vector2.ZERO
	_twist = 0.0


func _ahead(now: float) -> float:
	var age := maxf(now - last.time, -0.1) # below 0 if the server is so near that its news is ahead of the last step here
	return age if age < FURTHEST else FURTHEST + 0.25 * (1.0 - exp(-(age - FURTHEST) * 4.0)) # then it rolls to a stop


func _carried(now: float) -> Vector2:
	var t := _ahead(now)
	var bend := minf(t, 0.25) # a guess at the bend goes wrong sooner than one at the speed
	return last.at + last.velocity * t + _gain * (bend * t - bend * bend * 0.5)


func _carried_yaw(now: float) -> float:
	return last.yaw + last.turning * minf(_ahead(now), 0.3)


func _show(now: float) -> void:
	_when = now
	at = _carried(now) + _off
	yaw = _carried_yaw(now) + _off_yaw
	var going := 1.0 if now - last.time < FURTHEST else exp(-(now - last.time - FURTHEST) * 4.0)
	velocity = (last.velocity + _gain * clampf(now - last.time, 0.0, 0.25)) * going + _push
	turning = last.turning * going + _twist


## One step of the simulation, at the server's time `now`.
func step(dt: float, now: float) -> void:
	if not last:
		return
	_off += _push * dt
	_off_yaw += _twist * dt
	_off *= exp(-dt / EASE)
	_off_yaw *= exp(-dt / EASE)
	_push *= exp(-dt / KNOCK)
	_twist *= exp(-dt / KNOCK)
	_show(now)


## Something on this computer ran into it: it moved by `by`, and now has this speed and spin.
func knocked(by: Vector2, to_velocity: Vector2, to_turning: float) -> void:
	_off += by
	at += by
	_push += to_velocity - velocity
	_twist += to_turning - turning
	velocity = to_velocity
	turning = to_turning


## Seconds since the last news.
func silent(now: float) -> float:
	return now - last.time if last else INF
