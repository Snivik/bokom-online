class_name KeenDriver
extends RefCounted
## A scripted person for tests and tuning. Keen and not perfect: flat out where the road is straight,
## on the brakes a bit late, looks at a point down the road and not at the bonnet, sees everything a
## moment late, throws the car in with the handbrake where it is tight, and stays on the gas in a slide.
## Drives on keys unless `stick` is set.

const LATE := 0.16 # seconds between seeing and doing
const EVERY := 1.0 / 30.0
const SEES := 150.0 # metres ahead

var car: FreeCar
var track: Track # what they aim along: more or less the good line
var u := 0.0
var laps := 0
var stick := false
var bold := 1.0 # how much faster into bends than the car can take on packed snow
var flicks := true # uses the handbrake
var holds := 8.0 # m/s² that they have learned the car can do in bends
var stops := 6.0 # and under braking
var late := LATE
var aside := 0.0 # metres off the line that they want to be, to get round somebody
var most := INF # and how fast at most, behind whoever cannot be passed
var stuck := 0 # times in a snowbank
var lost := 0 # times put back on the road

var _dice := RandomNumberGenerator.new()
var _plans := [] # what they have decided and not done yet
var _due := 0.0
var _clock := 0.0
var _bends := PackedFloat32Array() # speed for each metre of the line that is right for its bend
var _pulled := -9.0 # when they last pulled the handbrake
var _pull_for := 0.0
var _back := true
var _since := 0.0
var _held := false
var _best := 0.0 # furthest so far, and when
var _best_at := 0.0


func _init(drives: FreeCar, along: Track, dice := 1) -> void:
	car = drives
	track = along
	_dice.seed = dice
	u = track.locate(car.at()).x


## Finds out on an empty field what the car can do on packed snow.
func learn() -> void:
	var tried := OpenField.car_on("packed snow", 70.0)
	tried.brakes = 1.0
	while tried.model.speed > 1.0:
		tried.tick(Sim.TICK)
	stops = pow(70.0 / 3.6, 2.0) / 2.0 / tried.rolled
	tried = OpenField.car_on("packed snow", 50.0)
	tried.steer = 1.0
	for i in 200:
		tried.gas = float(tried.model.speed < 50.0 / 3.6)
		tried.tick(Sim.TICK)
	var way := tried.model.velocity()
	for i in 60:
		tried.gas = float(tried.model.speed < 50.0 / 3.6)
		tried.tick(Sim.TICK)
	holds = absf(way.angle_to(tried.model.velocity())) * 2.0 * tried.model.speed


## Another way from here on.
func take(along: Track, about := -1.0) -> void:
	track = along
	u = track.locate(car.at(), about, 60.0).x
	_best = -INF
	look_ahead()


func look_ahead() -> void:
	_bends.clear()
	for i in int(track.length) + 1:
		_bends.append(sqrt(holds * bold / maxf(absf(track.bend(i, 9.0)), 0.0005)))


func distance() -> float:
	return laps * track.length + u


func drive(dt: float) -> void:
	_clock += dt
	_due -= dt
	if _due <= 0.0:
		_due += EVERY
		if _bends.is_empty():
			look_ahead()
		_plans.append([_clock + late] + _decide())
	while _plans and _plans[0][0] <= _clock:
		var now: Array = _plans.pop_front()
		car.steer = now[1]
		car.gas = now[2]
		car.brakes = now[3]
		car.handbrake = now[4]
	car.analog = stick


func _at(list: PackedFloat32Array, metres: float) -> float:
	var i := int(metres)
	return list[i % (list.size() - 1) if track.closed else mini(i, list.size() - 1)]


## Steer, gas, brakes, handbrake.
func _decide() -> Array:
	var m := car.model
	var here := track.locate(car.at(), u, 40.0).x
	if track.closed and here < track.length * 0.25 and u > track.length * 0.75:
		laps += 1
	u = here
	if distance() > _best + 4.0:
		_best = distance()
		_best_at = _clock
	elif _clock - _best_at > 14.0:
		lost += 1
		_best_at = _clock
		car.place(track.at(u), track.heading(u), 0.0, track.level(u))
	if car.bank.held or _since > 0.0 and car.bank.nose > 0.0:
		return _rock()
	_since = 0.0
	_held = false
	var speed := m.speed
	var goal := _goal(speed)
	var going := m.velocity() if speed > 4.0 and m.vx > 0.0 else car.forward()
	var sliding := absf(m.drift_angle) > 0.14
	var off := (going if sliding else car.forward()).angle_to(goal) - (m.ay / maxf(speed, 4.0) * 0.35 if sliding else m.yaw_rate * 0.16) # where it will be going in a moment
	# How fast may it be here, so that it can still slow down for all that is in sight?
	var brakes := speed > most
	var s := 0.0
	while s < SEES: # they know that they are late, and do not count on the last bit of the brakes
		if speed > sqrt(pow(_at(_bends, u + s), 2.0) + 2.0 * stops * 0.8 * maxf(s - speed * late, 0.0)):
			brakes = true
			break
		s += 3.0
	var tap := fmod(_clock, 0.2) * 5.0 # on keys a small correction is a short tap
	var steer := clampf(off * 3.0, -1.0, 1.0) if stick else signf(off) * float(absf(off) > 0.03 and absf(off) * 5.0 > tap)
	var gas := not brakes
	# Tight ones: the handbrake, once, with the wheel turned in.
	var now := u + speed * late
	var turn := track.heading(now).angle_to(track.heading(now + 16.0))
	if flicks and absf(turn) > 0.75 and absf(track.heading(now).angle_to(track.heading(now + 5.0))) > 0.3 and speed > 7.0 and not sliding and _clock - _pulled > 2.5:
		_pulled = _clock
		_pull_for = _dice.randf_range(0.2, 0.45)
	var pulls := _clock - _pulled < _pull_for
	if pulls:
		steer = signf(turn)
		brakes = false
		gas = false
	elif sliding:
		if absf(m.drift_angle) > 0.75: # too much of a good thing
			steer = signf(m.drift_angle)
			gas = false
		elif brakes and absf(m.drift_angle) > 0.3:
			brakes = false
	if car.bank.nose > 0.1 and not pulls: # lift and steer out, or the snow pulls it in
		return [-float(car.bank.side), 0.0, 0.0, false]
	if m.vx < 2.0 and absf(car.forward().angle_to(goal)) > 1.7: # facing the wrong way
		return [-signf(car.forward().angle_to(goal)), 0.0, 1.0, false]
	return [steer, float(gas), float(brakes), pulls]


## The furthest point down the road that they can head for without crossing the snow beside it.
func _goal(speed: float) -> Vector2:
	var from := car.at()
	var far := 7.0 + speed * 0.55
	while far > 7.0:
		var to := track.beside(u + far, aside) if aside else track.at(u + far)
		var free := true
		for i in range(1, 4):
			free = free and car.plan.edge(from.lerp(to, i * 0.25), car.level) < -1.2
		if free:
			break
		far -= 2.0
	return (track.beside(u + far, aside) if aside else track.at(u + far)) - from


## Back and forth out of a snowbank, as the game tells people to.
func _rock() -> Array:
	if not _held:
		_held = true
		stuck += 1
		_back = true
	_since += EVERY
	if _since > 0.5 and absf(car.model.vx) < 0.12 or _since > 1.6 and absf(car.model.vx) < 0.5:
		_back = not _back
		_since = EVERY
	return [0.0, 0.0 if _back else 0.6, 0.6 if _back else 0.0, false]
