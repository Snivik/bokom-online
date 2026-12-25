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
	for loop in 260:
		for i in (n - 1 if route.closed else n):
			if not route.closed and (i == 0 or i == n - 1):
				continue
			var before := points[i - 1] if i > 0 else points[n - 2]
			var after := points[i + 1]
			var p := points[i].lerp((before + after) * 0.5, 0.9)
			if loop % 4 == 0:
				var e := plan.edge(p) + DEEPEST
				if e > 0.0:
					p -= plan.outward(p) * e
			points[i] = p
		if route.closed:
			points[n - 1] = points[0]
	made.line = Track.even(points, route.closed, 3.0)
	var line := made.line
	var count := line.points.size() - 1
	made.speeds.resize(count)
	for i in count:
		made.speeds[i] = minf(38.0, sqrt(plan.grip(line.points[i]) * 9.81 * 0.80 / maxf(absf(line.bend(i * line.step, 9.0)), 0.0004)))
	# Slow down early enough: work backwards from every bend.
	for i in range(count * (2 if route.closed else 1) - 2, -1, -1):
		var next := made.speeds[(i + 1) % count]
		made.speeds[i % count] = minf(made.speeds[i % count], sqrt(next * next + 2.0 * 3.4 * line.step))
	return made


var car: FreeCar
var line: Line
var name := ""
var skill := 1.0 # 1 is as fast as the line allows
var u := 0.0 # metres along the line, counting laps
var laps := 0
var aside := 0.0 # metres off the line, to get past somebody
var pace := 1.0 # set from outside, to keep a race close
var stuck := 0.0
var backing := 0.0
var done := false # has finished: rolls on and stops

var _wait := 0.0


func _init(drives: FreeCar, along: Line, how_good := 1.0) -> void:
	car = drives
	line = along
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
	var speed := car.model.speed
	if car.held:
		car.gas = 0.35 + 0.35 * sin(u + Time.get_ticks_msec() * 0.006 * skill)
		return
	# Somebody slower in the way? Go round on the side with more room.
	var want := 0.0
	for other in others:
		if other == car:
			continue
		var away := other.at() - car.at()
		var ahead := away.dot(car.forward())
		if ahead > 1.0 and ahead < 7.0 + speed * 0.7 and absf(away.dot(car.right())) < 2.4 and other.model.velocity().dot(car.forward()) < speed + 1.0:
			var spot := track.locate(other.at(), u + ahead, 30.0)
			var left := plan_room(spot.x, spot.y - 2.6)
			var right := plan_room(spot.x, spot.y + 2.6)
			want = (spot.y - 2.6) if left > right else (spot.y + 2.6)
	aside = move_toward(aside, want, since * (4.0 if want != 0.0 else 1.5))
	var reach := 5.5 + speed * 0.52
	var goal := track.beside(u + reach, aside)
	var angle := car.forward().angle_to(goal - car.at())
	var allowed := line.speed_at(u + speed * 0.12) * skill * pace
	if absf(aside) > 0.5:
		allowed = minf(allowed, line.speed_at(u) * skill)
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
	if done:
		return
	stuck = stuck + since if speed < 1.2 else maxf(stuck - since * 2.0, 0.0)
	if stuck > 1.6:
		stuck = 0.0
		backing = 1.5


func plan_room(at_u: float, d: float) -> float:
	return -car.plan.edge(line.line.beside(at_u, d))
