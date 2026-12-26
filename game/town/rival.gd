class_name Rival
extends RefCounted
## Drives a FreeCar round a route as fast as its skill allows: cuts corners,
## brakes in time, steers round slower cars, keeps off the snowbanks and rocks itself out of them.

const DEEPEST := 2.0 # keeps this far from the snowbanks
const TOP := 42.0 # metres per second that it tries for on a straight
const HOLDS := 0.92 # share of the grip that it counts on in bends
const STOPS := 6.0 # metres per second squared that it counts on when it brakes
const SEES := 1.3 # seconds before it would hit somebody it starts to steer round them
const FLICKS := 0.75 # skill from which it throws the car into tight bends with the handbrake


## The quickest line through a route, and how fast each part of it can be taken.
class Line:
	var track: Track # the middle of the road
	var line: Track
	var speeds := PackedFloat32Array()

	func speed_at(u: float) -> float:
		var i := int(u / line.step)
		return speeds[i % speeds.size() if line.closed else mini(i, speeds.size() - 1)]


static func plan_line(plan: TownPlan, route: Track) -> Line:
	var made := Line.new()
	made.track = route
	# Pull the line tight like a rubber band, but keep it off the snowbanks.
	var points := Track.even(route.points, route.closed, 4.0).points
	var n := points.size()
	var on := plan.trace_points(points)
	on.resize(n) # all 0 where no road runs over another
	var along := PackedFloat32Array() # where on the route each point is, on real streets
	for i in n:
		along.append(i * 4.0)
	for loop in 261:
		if plan.network and loop % 10 == 0:
			# The oncoming half of a wide road may be open at a junction, but it is not a short cut.
			for i in n - 1:
				var spot := route.locate(points[i], along[i], 24.0)
				along[i] = spot.x
				var room := maxf(plan.kind_at(route.at(spot.x), on[i]).half, 4.5) - 1.4
				if absf(spot.y) > room and absf(spot.y) < room + 6.0:
					points[i] = route.beside(spot.x, clampf(spot.y, -room, room))
			if route.closed:
				points[n - 1] = points[0]
		for i in (n - 1 if route.closed else n):
			if not route.closed and (i == 0 or i == n - 1):
				continue
			var before := points[i - 1] if i > 0 else points[n - 2]
			var after := points[i + 1]
			var p := points[i].lerp((before + after) * 0.5, 0.9)
			# Never step into the snow: islands are thin, and the line would slip through.
			var deep := plan.edge(p, on[i]) + DEEPEST
			if deep > 0.0:
				p -= plan.outward(p, on[i]) * deep
				if plan.edge(p, on[i]) + DEEPEST > 0.2 or p.distance_to(points[i]) > 1.2:
					p = points[i]
			points[i] = p
		if route.closed:
			points[n - 1] = points[0]
	made.line = plan.trace(Track.even(points, route.closed, 3.0))
	var line := made.line
	var count := line.points.size() - 1
	made.speeds.resize(count)
	var ground := Snow.new(plan)
	for i in count:
		made.speeds[i] = minf(TOP, sqrt(ground.grip(line.points[i], line.level(i * line.step)) * 9.81 * HOLDS / maxf(absf(line.bend(i * line.step, 9.0)), 0.0004)))
	# Slow down early enough: work backwards from every bend.
	for i in range(count * (2 if route.closed else 1) - 2, -1, -1):
		var next := made.speeds[(i + 1) % count]
		made.speeds[i % count] = minf(made.speeds[i % count], sqrt(next * next + 2.0 * STOPS * line.step))
	return made


var car: FreeCar
var line: Line
var then: Line # the line to go on with at the end of this one: until there they drive in single file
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

var _wait := 0.0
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


func _init(drives: FreeCar, along: Line, how_good := 1.0, out: Line = null) -> void:
	car = drives
	line = out if out else along
	then = along if out else null
	skill = how_good
	car.analog = true
	u = line.line.locate(car.at()).x


## Metres driven since the start, for comparing cars.
func distance() -> float:
	return laps * line.line.length + u


func think(dt: float, others: Array[FreeCar]) -> void:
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
	if then and u > track.length - 2.0:
		line = then
		then = null
		track = line.line
		u = track.locate(car.at()).x
		_furthest = -INF
	var speed := car.model.speed
	lost_for = 0.0 if car.held or done else lost_for + since
	if distance() > _furthest + 5.0:
		_furthest = distance()
		lost_for = 0.0
		_tries = 0
	if car.held:
		car.gas = 0.35 + 0.35 * sin(u + Time.get_ticks_msec() * 0.006 * skill)
		return
	# Somebody slower in the way? Go round on the side with more room.
	var want := 0.0
	for other in others:
		if other != car and absf(other.high - car.high) < 3.0:
			want = _round(other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), want)
	if traffic:
		for other in traffic.cars:
			if other.out and absf(other.high - car.high) < 3.0:
				want = _round(other.where, other.velocity, other.half, want)
	var behind := INF
	if traffic and _is_behind_ploughs():
		var found := _slip(others)
		want = found.x
		behind = found.y
	if then: # in single file: wait for the one in front instead
		want = 0.0
		behind = _behind(others)
	aside = move_toward(aside, want, since * (4.0 if want != 0.0 else 1.5))
	var goal := _goal(5.5 + speed * 0.52) - car.at()
	var sliding := absf(car.model.drift_angle) > 0.14
	var angle := car.forward().angle_to(goal)
	if sliding: # what counts now is where the car goes, not where it points
		angle = car.model.velocity().angle_to(goal) - car.model.ay / maxf(speed, 4.0) * 0.2
	var allowed := line.speed_at(u + speed * 0.12) * skill * pace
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
	if done:
		return
	_throw(since, sliding or absf(aside) > 0.5)
	stuck = stuck + since if speed < 1.2 else maxf(stuck - since * 2.0, 0.0)
	if stuck > 1.6:
		stuck = 0.0
		backing = 1.5 + _tries
		_tries = mini(_tries + 1, 3)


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
		_flick = 0.25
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


## How fast to go behind whoever is in front on a way that is too narrow to pass.
func _behind(others: Array[FreeCar]) -> float:
	var allowed := INF
	for other in others:
		if other != car:
			allowed = minf(allowed, _follow(other.at(), other.model.velocity(), Bump.HALF_LONG))
	if traffic:
		for other in traffic.cars:
			if other.out:
				allowed = minf(allowed, _follow(other.where, other.velocity, other.half.x))
	return allowed


func _follow(there: Vector2, moving: Vector2, half: float) -> float:
	var spot := line.line.locate(there, u, 24.0)
	if spot.x < u + 1.0 or spot.x > u + 24.0 or line.line.at(spot.x).distance_to(there) > 2.7:
		return INF
	return maxf(moving.dot(line.line.heading(spot.x)), 0.0) + (spot.x - u - Bump.HALF_LONG - half - 4.0) * 0.8


## Where to pass something, in metres off the line, or `otherwise` if it is not in the way.
func _round(there: Vector2, moving: Vector2, half: Vector2, otherwise: float) -> float:
	var speed := car.model.speed
	var away := there - car.at()
	var ahead := away.dot(car.forward())
	var gap := 1.76 + half.y
	var closing := maxf(speed - moving.dot(car.forward()), speed * 0.5) # what comes towards it has to be seen from further away
	if ahead < 1.0 or ahead > 4.9 + half.x + closing * SEES or absf(away.dot(car.right())) > gap - 0.2 or moving.dot(car.forward()) > speed + 1.0:
		return otherwise
	var spot := line.line.locate(there, u + ahead, 30.0)
	return spot.y + (-gap if plan_room(spot.x, spot.y - gap) > plan_room(spot.x, spot.y + gap) else gap)


## Is there a snow plough ahead that will have to be passed?
func _is_behind_ploughs() -> bool:
	return traffic.cars.any(func(other: Traffic.Car) -> bool:
		if other.blade == 0.0 or not other.out or absf(other.high - car.high) > 3.0:
			return false
		var ahead := (other.where - car.at()).dot(car.forward())
		return ahead > -9.0 and ahead < 75.0 and other.where.distance_to(car.at()) < 90.0)


## Ploughs drive side by side but not level with each other, so there is a way through if one looks at when
## each of them will be where. Returns how many metres off the line to drive, and how fast.
func _slip(others: Array[FreeCar]) -> Vector2:
	const LONG := 0.8 # metres of air ahead and behind
	const WIDE := 0.25 # and to the side
	const ACROSS := 2.6 # metres per second it moves sideways
	var track := line.line
	var mine := track.locate(car.at(), u, 20.0).y
	var blocks := [] # each: metres on, metres off the line, its speed, how near it may be along and across
	for other in traffic.cars:
		if other.out and absf(other.high - car.high) < 3.0 and other.where.distance_to(car.at()) < 90.0:
			_mark(blocks, other.where, other.velocity, other.half + Vector2(LONG, WIDE))
	for other in others:
		if other != car and absf(other.high - car.high) < 3.0 and other.at().distance_to(car.at()) < 40.0:
			_mark(blocks, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE + WIDE))
	var here := INF # how fast it may go as long as it is still behind somebody
	for block: Array in blocks:
		if block[0] > 3.0 and absf(mine - block[1]) < block[4] - WIDE:
			here = minf(here, _close_up(block))
	var best := Vector2(aside, here)
	var longest := -1.0
	for i in range(-14, 15):
		var x := i * 0.75
		if plan_room(u + 8.0, x) < 1.0 or plan_room(u + 25.0, x) < 1.0:
			continue
		var clear := 5.0 # seconds until it would hit something on the way there
		var pace := here
		for block: Array in blocks:
			var gap: float = block[0] - block[3]
			if block[0] < -block[3]:
				continue
			if gap <= 0.0: # beside it, or right behind: do not come any nearer
				if absf(x - block[1]) < block[4] and absf(x - block[1]) <= absf(mine - block[1]):
					clear = 0.0
				continue
			var closing := maxf(car.model.speed - block[2], 0.5)
			var a := move_toward(mine, x, gap / closing * ACROSS)
			var b := move_toward(mine, x, (block[0] + block[3]) / closing * ACROSS)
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


func _mark(blocks: Array, there: Vector2, moving: Vector2, near: Vector2) -> void:
	var spot := line.line.locate(there, u + (there - car.at()).dot(car.forward()), 30.0)
	var on := spot.x - u
	if line.line.closed:
		on = wrapf(on, -line.line.length * 0.5, line.line.length * 0.5)
	blocks.append([on, spot.y, moving.dot(line.line.heading(spot.x)), near.x + Bump.HALF_LONG, near.y + Bump.HALF_WIDE])


func plan_room(at_u: float, d: float) -> float:
	return -car.plan.edge(line.line.beside(at_u, d), car.level)
