class_name Rival
extends RefCounted
## Drives a FreeCar round a route as fast as its skill allows: cuts corners,
## brakes in time, steers round slower cars, keeps off the snowbanks and rocks itself out of them.

const HAZARDS := FreeCar.LEFT | FreeCar.RIGHT
const DEEPEST := 2.0 # keeps this far from the snowbanks
const TOP := 42.0 # metres per second that it tries for on a straight
const HOLDS := 0.92 # share of the grip that it counts on in bends
const STOPS := 6.0 # metres per second squared that it counts on when it brakes
const SEES := 1.3 # seconds before it would hit somebody it starts to steer round them
const SEES_LONG := 2.2 # the same for a bus or a lorry, which does not get pushed aside like a car
const SWERVES := 2.5 # metres per second that it really gets to the side
const RUN_UP := 9.0 # metres more for those, or it never gets round one that it stands behind
const FLICKS := 0.75 # skill from which it throws the car into tight bends with the handbrake
const FLICK := 0.45 # seconds it holds it, which is three quarters of the way up, see CarModel.PULLING


## The quickest line through a route, and how fast each part of it can be taken.
class Line:
	var track: Track # the middle of the road
	var line: Track
	var speeds := PackedFloat32Array()

	func speed_at(u: float) -> float:
		var i := int(u / line.step)
		return speeds[i % speeds.size() if line.closed else mini(i, speeds.size() - 1)]


static func plan_line(plan: TownPlan, route: Track) -> Line:
	var maker := LineMaker.new(plan, route)
	while not maker.work(100000):
		pass
	return maker.made


var car: FreeCar
var line: Line
var traffic: Traffic # to drive round
var name := ""
var skill := 1.0 # 1 is as fast as the line allows
var u := 0.0 # metres along the line, counting laps
var laps := 0
var aside := 0.0 # metres off the line, to get past somebody
var pace := 1.0 # set from outside, to keep a race close
var stuck := 0.0
var backing := 0.0
var lost_for := 0.0 # seconds without getting any further
var done := false # has finished: rolls on and stops

var nimble := 2.6 # metres per second that it moves sideways between ploughs

var _wait := 0.0
var _until_over := INF # how fast it may go until it is far enough to the side of something long
var _furthest := -INF
var _tries := 0 # to get free by backing up
var _swing := 0.0 # seconds since it changed direction, rocking itself out of a snowbank
var _ahead := false # which way it is rocking
var _flick := 0.0 # seconds that it still holds the handbrake, and below 0 those since then


## Set down on the line again, where nobody stands: what R does for a person.
func put_back(sim: Sim) -> void:
	var to := sim.room_on(line.line, u, car)
	car.place(line.line.at(to), line.line.heading(to), 0.0, line.line.level(to))
	aside = 0.0
	stuck = 0.0
	backing = 0.0
	lost_for = 0.0
	_furthest = -INF
	_tries = 0


func _init(drives: FreeCar, along: Line, how_good := 1.0) -> void:
	car = drives
	car.races = true
	line = along
	skill = how_good
	car.analog = true
	if line:
		u = line.line.locate(car.at()).x


## Metres driven since the start, for comparing cars.
func distance() -> float:
	return laps * line.line.length + u


func think(dt: float, others: Array[FreeCar]) -> void:
	if car.bank.held: # stuck in the snow, so the hazard lights go on
		car.signals |= HAZARDS
	elif car.signals & HAZARDS == HAZARDS:
		car.signals &= ~HAZARDS
	_wait -= dt
	if _wait > 0.0:
		return
	var since := 1.0 / 30.0
	_wait += since
	var track := line.line
	var here := track.locate(car.at(), u, 30.0)
	if track.closed and here.x < track.length * 0.25 and u > track.length * 0.75:
		laps += 1
	elif track.closed and here.x > track.length * 0.75 and u < track.length * 0.25:
		laps -= 1
	u = here.x
	var speed := car.model.speed
	lost_for = 0.0 if car.held or done else lost_for + since
	if distance() > _furthest + 5.0:
		_furthest = distance()
		lost_for = 0.0
		_tries = 0
	if car.held:
		car.gas = 0.35 + 0.35 * sin(u + Time.get_ticks_msec() * 0.006 * skill)
		return
	var clear := _look_out(others)
	var want := clear.x
	var behind := clear.y
	aside = move_toward(aside, want, since * _sideways(want))
	var goal := _goal(5.5 + speed * 0.52) - car.at()
	var sliding := absf(car.model.drift_angle) > 0.14
	var angle := car.forward().angle_to(goal)
	if sliding: # what counts now is where the car goes, not where it points
		angle = car.model.velocity().angle_to(goal) - car.model.ay / maxf(speed, 4.0) * 0.2
	var allowed := _allowed(speed)
	if absf(aside) > 0.5:
		allowed = minf(allowed, line.speed_at(u) * skill)
	if behind < allowed:
		allowed = behind
		if behind < 1.5: # not stuck, only waiting, but not for ever: whoever is in front may be stuck
			stuck = 0.0
			lost_for -= since * 0.6
	if done:
		allowed = 0.0 if u > 1.0 and speed < 3.0 else maxf(speed - 6.0, 0.0)
	car.handbrake = false
	if car.bank.held:
		_rock(since)
		return
	_swing = 0.0
	_ahead = false
	if backing > 0.0:
		backing -= since
		car.gas = 0.0
		car.brakes = 1.0
		car.steer = -clampf(angle * 2.0, -1.0, 1.0)
		return
	car.steer = clampf(angle * 2.5, -1.0, 1.0)
	if absf(angle) > 1.7 and speed < 8.0: # facing the wrong way
		car.steer = signf(angle)
	car.gas = clampf((allowed - speed) * 0.6 + 0.25, 0.0, 1.0)
	car.brakes = clampf((speed - allowed - 0.6) * 0.45, 0.0, 1.0)
	if car.brakes > 0.0 or car.bank.ploughs > 0.1: # off the gas, or the snow pulls it in
		car.gas = 0.0
	if behind < 0.5:
		car.gas = 0.0
		car.brakes = 0.3
	if speed > 1.0 and car.model.velocity().dot(car.forward()) < -0.7 * speed: # still rolls backwards, where the brake is the gas
		car.gas = 1.0
		car.brakes = 0.0
	if done:
		return
	_throw(since, sliding or absf(aside) > 0.5)
	stuck = stuck + since if speed < 1.2 else maxf(stuck - since * 2.0, 0.0)
	if stuck > 1.6:
		stuck = 0.0
		backing = 1.5 + _tries + (4.0 if _is_at_a_long_one() else 0.0)
		_tries = mini(_tries + 1, 3)


## Does it stand with its nose at a bus or a lorry? To get round that it needs a longer run-up.
func _is_at_a_long_one() -> bool:
	return traffic != null and traffic.near(car.at(), 16.0).any(func(other: Traffic.Car) -> bool:
		var to := other.where - car.at()
		return other.half.x > Traffic.LONG and to.dot(car.forward()) > 2.0 and to.length() < other.half.x + Bump.HALF_LONG + 3.0)


## How fast it moves over to where it wants to be, in metres per second.
func _sideways(want: float) -> float:
	return 4.0 if want != 0.0 else 1.5


## How fast the road and its own courage let it go.
func _allowed(speed: float) -> float:
	return line.speed_at(u + speed * 0.12) * skill * pace


## Somebody in the way? How many metres off the line to drive, and how fast behind whoever cannot be passed.
func _look_out(others: Array[FreeCar]) -> Vector2:
	if traffic and _is_behind_ploughs():
		return _slip(others)
	# Go round on the side with more room.
	var want := 0.0
	_until_over = INF
	for other in others:
		if other != car and absf(other.high - car.high) < 3.0:
			want = _round(other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), want)
	if traffic:
		for other in traffic.near(car.at(), 110.0):
			if absf(other.high - car.high) < 3.0:
				want = _round(other.where, other.velocity, other.half, want)
	return Vector2(want, _until_over)


## The furthest point of the line that it can head for without cutting through the snow on the inside.
func _goal(reach: float) -> Vector2:
	var from := car.at()
	while reach > 6.0:
		var to := line.line.beside(u + reach, aside)
		if car.plan.edge(from.lerp(to, 0.35), car.level) < -1.1 and car.plan.edge(from.lerp(to, 0.65), car.level) < -1.1:
			break
		reach -= 2.0
	return line.line.beside(u + reach, aside)


## Into a tight bend with the handbrake: a slide that is short, quick and good to look at.
func _throw(since: float, busy: bool) -> void:
	_flick -= since
	var speed := car.model.speed
	var from := u + speed * 0.12
	var way := line.line.heading(from)
	if _flick < -2.5 and not busy and skill >= FLICKS and speed > 7.0 and speed < 22.0 and absf(way.angle_to(line.line.heading(from + 16.0))) > 0.75 and absf(way.angle_to(line.line.heading(from + 5.0))) > 0.28:
		_flick = FLICK
	if _flick > 0.0:
		car.handbrake = true
		car.steer = signf(way.angle_to(line.line.heading(from + 16.0)))
		car.gas = 0.0
		car.brakes = 0.0


## Out of a snowbank: back and forth with a light foot, and on backwards as soon as it is free.
func _rock(since: float) -> void:
	_swing += since
	if _swing > 0.4 and absf(car.model.vx) < 0.15 or _swing > 1.6:
		_swing = 0.0
		_ahead = not _ahead
	car.steer = 0.0
	car.gas = 0.6 if _ahead else 0.0
	car.brakes = 0.0 if _ahead else 0.6
	stuck = 0.0
	backing = 0.8


## Where to pass something, in metres off the line, or `otherwise` if it is not in the way.
func _round(there: Vector2, moving: Vector2, half: Vector2, otherwise: float) -> float:
	var speed := car.model.speed
	var away := there - car.at()
	var ahead := away.dot(car.forward())
	var gap := 1.76 + half.y + (0.5 if half.x > Traffic.LONG else 0.0)
	var closing := maxf(speed - moving.dot(car.forward()), speed * 0.5) # what comes towards it has to be seen from further away
	if half.x > Traffic.LONG:
		if ahead < -half.x or ahead > 4.9 + half.x + RUN_UP + closing * SEES_LONG or moving.dot(car.forward()) > speed + 1.0:
			return otherwise
	elif ahead < 1.0 or ahead > 4.9 + half.x + closing * SEES or absf(away.dot(car.right())) > gap - 0.2 or moving.dot(car.forward()) > speed + 1.0:
		return otherwise
	var spot := line.line.locate(there, u + ahead, 30.0)
	if half.x > Traffic.LONG and absf(spot.y) > gap: # its line goes past. Where its nose points says nothing while it steers round something that long
		return otherwise
	var to := spot.y + (-gap if plan_room(spot.x, spot.y - gap) > plan_room(spot.x, spot.y + gap) else gap)
	if half.x > Traffic.LONG:
		var left := absf(to - line.line.locate(car.at(), u, 30.0).y)
		var free := ahead - half.x - Bump.HALF_LONG
		if left > 0.5 and free > 0.0: # no faster than it gets over there
			_until_over = minf(_until_over, maxf(free / left * SWERVES + moving.dot(car.forward()), 4.0))
	return to


## Is somebody on a road that this one could get to, and not on a bridge over it or under it?
func _is_level(_there: Vector2, high: float) -> bool:
	return absf(high - car.high) < 3.0


## Is there a snow plough ahead that will have to be passed?
func _is_behind_ploughs() -> bool:
	return traffic.near(car.at(), 90.0).any(func(other: Traffic.Car) -> bool:
		if other.blade == 0.0 or not _is_level(other.where, other.high) or other.forward().dot(car.forward()) < 0.0: # those that come towards it are traffic like any other
			return false
		var ahead := (other.where - car.at()).dot(car.forward())
		return ahead > -9.0 and ahead < 75.0)


## Ploughs drive side by side but not level with each other, so there is a way through if one looks at when
## each of them will be where. Returns how many metres off the line to drive, and how fast.
func _slip(others: Array[FreeCar]) -> Vector2:
	const LONG := 0.8 # metres of air ahead and behind
	const WIDE := 0.35 # and to the side
	const BLADE := 0.2 # and more beside a plough, which swings its blade about
	const TURNS := 0.5 # how far across the way a plough stands that is turning: nobody tries to slip past that
	const KEEPS := 7.0 # metres that one stays behind it
	var track := line.line
	var mine := track.locate(car.at(), u, 20.0).y
	var waits := INF
	var blocks := [] # each: metres on, metres off the line, its speed, how near it may be along and across
	for other in traffic.near(car.at(), 90.0):
		if _is_level(other.where, other.high):
			_mark(blocks, other.where, other.velocity, other.half + Vector2(LONG, WIDE + (BLADE if other.blade > 0.0 else 0.0)), other.forward())
			if other.blade > 0.0 and other.velocity.length_squared() > 0.3:
				var block: Array = blocks[-1]
				if block[0] > 2.0 and block[0] < 40.0 and absf(mine - block[1]) < 9.0 and absf(other.forward().cross(track.heading(u + block[0]))) > TURNS:
					waits = minf(waits, sqrt(5.0 * maxf(block[0] - block[3] - KEEPS, 0.0)))
	for other in others:
		if other != car and other.at().distance_to(car.at()) < 40.0 and _is_level(other.at(), other.high):
			_mark(blocks, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG + LONG, Bump.HALF_WIDE + WIDE), other.forward())
	var here := waits # how fast it may go as long as it is still behind somebody
	for block: Array in blocks:
		if block[0] > 3.0 and absf(mine - block[1]) < block[4] - WIDE:
			here = minf(here, _close_up(block))
	var best := Vector2(aside, here)
	var longest := -1.0
	for i in range(-14, 15):
		var x := i * 0.75
		if plan_room(u + 8.0, x) < 1.0 or plan_room(u + 25.0, x) < 1.0 or plan_room(u + 12.0 + car.model.speed * 1.4, x) < 1.0:
			continue
		var clear := 5.0 # seconds until it would hit something on the way there
		var pace := here
		for block: Array in blocks:
			var gap: float = block[0] - block[3]
			if block[0] < -block[3]:
				continue
			if gap <= 0.0: # beside it, or right behind: do not come any nearer
				if absf(x - block[1]) < block[4] and absf(x - block[1]) <= absf(mine - block[1]) or (x - block[1]) * (mine - block[1]) < 0.0: # nor to the other side, through it
					clear = 0.0
				continue
			var closing := maxf(car.model.speed - block[2], 0.5)
			var a := move_toward(mine, x, gap / closing * nimble)
			var b := move_toward(mine, x, (block[0] + block[3]) / closing * nimble)
			if maxf(a, b) > block[1] - block[4] and minf(a, b) < block[1] + block[4] and gap / closing < clear:
				clear = gap / closing
				pace = minf(here, _close_up(block))
		var worth := clear - absf(x - mine) * 0.06 - absf(x) * 0.02
		if worth > longest:
			longest = worth
			best = Vector2(x, pace)
	return best


## The speed to come up behind something with, to wait there for the gap beside it.
static func _close_up(block: Array) -> float:
	return maxf(block[2] + sqrt(3.5 * maxf(block[0] - block[3] - 0.5, 0.0)) - 0.4, 1.0)


func _mark(blocks: Array, there: Vector2, moving: Vector2, near: Vector2, facing := Vector2.ZERO) -> void:
	var spot := line.line.locate(there, u + (there - car.at()).dot(car.forward()), 30.0)
	var on := spot.x - u
	if line.line.closed:
		on = wrapf(on, -line.line.length * 0.5, line.line.length * 0.5)
	var along := line.line.heading(spot.x)
	var askew := absf(facing.cross(along)) # one that was knocked round takes up more of the road than it is wide
	if askew > 0.2:
		near = Vector2(lerpf(near.x, near.y, askew), near.y * sqrt(1.0 - minf(askew * askew, 1.0)) + near.x * askew)
	var drifts := clampf(moving.dot(Track.right_of(along)), -3.0, 3.0) * 0.35 # a pack changes its order, and so do those who pass it
	blocks.append([on, spot.y + drifts, moving.dot(along), near.x + Bump.HALF_LONG, near.y + Bump.HALF_WIDE + absf(drifts) * 0.5])


func plan_room(at_u: float, d: float) -> float:
	return -car.plan.edge(line.line.beside(at_u, d), car.level)
