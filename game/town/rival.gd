class_name Rival
extends RefCounted
## Drives a FreeCar round a route as fast as its skill allows: cuts corners,
## brakes in time, steers round slower cars, and reverses out of snowbanks.

const DEEPEST := 1.55 # keeps this far from the snowbanks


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
			if plan.network:
				# Islands are thin there: never step into the snow, or the line would slip through.
				var deep := plan.edge(p, on[i]) + DEEPEST
				if deep > 0.0:
					p -= plan.outward(p, on[i]) * deep
					if plan.edge(p, on[i]) + DEEPEST > 0.2 or p.distance_to(points[i]) > 1.2:
						p = points[i]
			elif loop % 4 == 0:
				var e := plan.edge(p) + DEEPEST
				if e > 0.0:
					p -= plan.outward(p) * e
			points[i] = p
		if route.closed:
			points[n - 1] = points[0]
	made.line = plan.trace(Track.even(points, route.closed, 3.0))
	var line := made.line
	var count := line.points.size() - 1
	made.speeds.resize(count)
	for i in count:
		made.speeds[i] = minf(38.0, sqrt(plan.grip(line.points[i], line.level(i * line.step)) * 9.81 * 0.80 / maxf(absf(line.bend(i * line.step, 9.0)), 0.0004)))
	# Slow down early enough: work backwards from every bend.
	for i in range(count * (2 if route.closed else 1) - 2, -1, -1):
		var next := made.speeds[(i + 1) % count]
		made.speeds[i % count] = minf(made.speeds[i % count], sqrt(next * next + 2.0 * 3.4 * line.step))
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


## Set down on the line again, where nobody stands: what R does for a person.
func put_back(others: Array[FreeCar]) -> void:
	var to := u
	var taken := func(there: Vector2) -> bool:
		for other in others:
			if other != car and other.at().distance_to(there) < 7.0:
				return true
		if traffic:
			for i in traffic.awake:
				if traffic.cars[i].where.distance_to(there) < 10.0:
					return true
		return false
	for i in 12:
		if not taken.call(line.line.at(to)):
			break
		to = fposmod(to - 6.0, line.line.length) if line.line.closed else maxf(to - 6.0, 0.0)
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
		for i in traffic.awake:
			var other := traffic.cars[i]
			if absf(other.high - car.high) < 3.0:
				want = _round(other.where, other.velocity, other.half, want)
	var behind := INF
	if then: # in single file: wait for the one in front instead
		want = 0.0
		behind = _behind(others)
	aside = move_toward(aside, want, since * (4.0 if want != 0.0 else 1.5))
	var reach := 5.5 + speed * 0.52
	var goal := track.beside(u + reach, aside)
	var angle := car.forward().angle_to(goal - car.at())
	var allowed := line.speed_at(u + speed * 0.12) * skill * pace
	if absf(aside) > 0.5:
		allowed = minf(allowed, line.speed_at(u) * skill)
	if behind < allowed:
		allowed = behind
		if behind < 1.0: # not stuck, only waiting
			stuck = 0.0
			lost_for = 0.0
	if done:
		allowed = 0.0 if u > 1.0 and speed < 3.0 else maxf(speed - 6.0, 0.0)
	car.handbrake = false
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
	if car.brakes > 0.0:
		car.gas = 0.0
	if behind < 0.5:
		car.gas = 0.0
		car.brakes = 0.3
	if done:
		return
	stuck = stuck + since if speed < 1.2 else maxf(stuck - since * 2.0, 0.0)
	if stuck > 1.6:
		stuck = 0.0
		backing = 1.5 + _tries
		_tries = mini(_tries + 1, 3)


## How fast to go behind whoever is in front on a way that is too narrow to pass.
func _behind(others: Array[FreeCar]) -> float:
	var allowed := INF
	for other in others:
		if other != car:
			allowed = minf(allowed, _follow(other.at(), other.model.velocity(), Bump.HALF_LONG))
	if traffic:
		for i in traffic.awake:
			allowed = minf(allowed, _follow(traffic.cars[i].where, traffic.cars[i].velocity, traffic.cars[i].half.x))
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
	if ahead < 1.0 or ahead > 4.9 + half.x + speed * 0.7 or absf(away.dot(car.right())) > gap - 0.2 or moving.dot(car.forward()) > speed + 1.0:
		return otherwise
	var spot := line.line.locate(there, u + ahead, 30.0)
	return spot.y + (-gap if plan_room(spot.x, spot.y - gap) > plan_room(spot.x, spot.y + gap) else gap)


func plan_room(at_u: float, d: float) -> float:
	return -car.plan.edge(line.line.beside(at_u, d), car.level)
