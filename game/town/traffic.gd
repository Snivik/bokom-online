class_name Traffic
extends Node3D
## Other cars. They keep to their lanes, turn at junctions, slow down for
## whatever is in front of them, and can be knocked about. Only the streets
## around the driver have any: cars left far behind start afresh further on.

const NEAREST := 130.0 # new cars appear no closer than this
const FURTHEST := 290.0


class Car:
	const MASS := 1350.0
	const INERTIA := 2050.0
	var lane := [] # [edge, way, lane]
	var track: Track # the lane, or the turn into the next one
	var next := [] # [edge, way, lane, joining track]
	var joining := false
	var u := 0.0 # metres along the track
	var d := 0.0 # sideways offset from its lane, eased away as it drives
	var turn := 0.0 # angle to its lane, positive to the right, eased away too
	var cruise := 12.0
	var target := 12.0
	var speed := 0.0
	var braking := false
	var waited := 0.0
	var loose := false # knocked out of its lane
	var rest := 0.0 # seconds since it came to a stop after a knock
	var where := Vector2.ZERO
	var yaw := 0.0 # positive turns right, as in CarModel
	var velocity := Vector2.ZERO
	var yaw_rate := 0.0
	var rolled := 0.0
	var node: Node3D
	var look: CarLook
	var blink := 0.0
	var in_puddle := false
	var splashed := 0.0 # strength of a splash since last read, 0 to 1
	var ahead := 0.0 # metres in front of the player at the last look

	func at() -> Vector2:
		return where

	func forward() -> Vector2:
		return Vector2(sin(yaw), -cos(yaw))

	func right() -> Vector2:
		return Vector2(cos(yaw), sin(yaw))

	func shift(by: Vector2) -> void:
		where += by

	func velocity_at(arm: Vector2) -> Vector2:
		return velocity + Vector2(-arm.y, arm.x) * yaw_rate

	func shove(impulse: Vector2, arm: Vector2) -> void:
		velocity += impulse / MASS
		yaw_rate += arm.cross(impulse) / INERTIA

	func struck(_speed: float) -> void:
		loose = true
		rest = 0.0

	## The place `far` metres further along its way.
	func ahead_at(far: float) -> Vector2:
		var to := u + far
		if to <= track.length or next.is_empty():
			return track.at(to)
		to -= track.length
		if not joining:
			var turn_in: Track = next[3]
			if to <= turn_in.length:
				return turn_in.at(to)
			to -= turn_in.length
		return track_after.at(to) if track_after else track.at(track.length)

	var track_after: Track


var plan: TownPlan
var cars: Array[Car] = []
var awake := 9 # how many of them are out; events can clear the streets
var rng := RandomNumberGenerator.new()
var _spots := [] # places a car can start from: [edge, way, lane, u, position]
var _held := {} # junction -> the car crossing it
var _thinking := 0
var _others: Array = []


func setup(on: TownPlan, count := 9, eye := Vector2.ZERO, dice := 5) -> void:
	plan = on
	rng.seed = dice
	for e in plan.edges.size():
		if plan.edges[e].road.kind in [TownPlan.LANE, TownPlan.ALLEY]:
			continue
		for way in 2:
			for i in plan.edges[e].lanes[way].size():
				var lane: Track = plan.edges[e].lanes[way][i]
				var u := 8.0
				while u < lane.length - 12.0:
					_spots.append([e, way, i, u, lane.at(u)])
					u += 25.0
	awake = count
	for i in count:
		var car := Car.new()
		car.cruise = 11.0 + (i * 5 % 9) * 0.75
		cars.append(car)
		_start_afresh(car, eye, 45.0)


func put(car: Car, e: int, way: int, lane: int, u: float) -> void:
	car.lane = [e, way, lane]
	car.track = plan.edges[e].lanes[way][lane]
	car.u = u
	car.joining = false
	car.loose = false
	car.d = 0.0
	car.turn = 0.0
	car.yaw_rate = 0.0
	_choose(car)
	car.speed = car.cruise
	car.target = car.cruise
	_follow_lane(car)


## Somewhere on the streets around `eye`, but out of sight.
func _start_afresh(car: Car, eye: Vector2, nearest := NEAREST) -> void:
	_release(car)
	for attempt in 60:
		var spot: Array = _spots[rng.randi() % _spots.size()]
		var away: float = eye.distance_to(spot[4])
		if (away > nearest and away < FURTHEST - 30.0 or attempt > 50) and cars.all(func(other: Car) -> bool: return other == car or not other.track or other.where.distance_to(spot[4]) > 30.0):
			if _others.all(func(other: FreeCar) -> bool: return other.at().distance_to(spot[4]) > 60.0):
				put(car, spot[0], spot[1], spot[2], spot[3])
				return


func _choose(car: Car) -> void:
	var choices := plan.onward(car.lane[0], car.lane[1], car.lane[2])
	car.next = choices[rng.randi() % choices.size()] if choices else []
	car.track_after = plan.edges[car.next[0]].lanes[car.next[1]][car.next[2]] if choices else null


func _release(car: Car) -> void:
	for junction: int in _held.keys():
		if _held[junction] == car:
			_held.erase(junction)


func _follow_lane(car: Car) -> void:
	var f := car.track.heading(car.u)
	car.where = car.track.at(car.u) + Track.right_of(f) * car.d
	car.yaw = atan2(f.x, -f.y) + car.turn
	car.velocity = car.forward() * car.speed


## One fixed step. `others` are the cars with a driver; `eye` is where the player is.
func tick(dt: float, others: Array, eye: Vector2) -> void:
	_others = others
	_thinking += 1
	for i in awake:
		var car := cars[i]
		if car.where.distance_to(eye) > FURTHEST:
			_start_afresh(car, eye)
		if car.loose:
			_slide(car, dt, eye)
			continue
		if (_thinking + i * 2) % 12 == 0:
			_think(car)
		move(car, dt)
		var deep := maxf(plan.puddle_at(car.where + car.right() * 0.7), plan.puddle_at(car.where - car.right() * 0.7))
		if deep > 0.1 and not car.in_puddle:
			car.splashed = maxf(car.splashed, clampf(deep * car.speed / 12.0, 0.0, 1.0))
		car.in_puddle = deep > 0.1
	for i in awake:
		for j in range(i + 1, awake):
			if cars[i].where.distance_squared_to(cars[j].where) < 25.0:
				Bump.touch(cars[i], cars[j])
		for other: FreeCar in others:
			if cars[i].where.distance_squared_to(other.at()) < 25.0:
				Bump.touch(cars[i], other)


## The same for a car that is not one of ours: the player's, driving itself.
func think_for(car: Car, itself: FreeCar) -> void:
	var others := _others
	_others = others.filter(func(other: FreeCar) -> bool: return other != itself)
	_think(car)
	_others = others


## How fast to go now: slower for bends, for whoever is in front, and for a busy junction.
func _think(car: Car) -> void:
	var road := plan.edges[car.lane[0]].road
	var target: float = car.cruise * [1.25, 1.0, 0.8, 1.2, 0.6][road.kind]
	target = minf(target, sqrt(2.6 / maxf(absf(car.track.bend(car.u + car.speed * 0.6)), 0.001)))
	if not car.joining:
		var left := car.track.length - car.u
		if left < 60.0:
			if car.next.is_empty():
				target = minf(target, sqrt(5.0 * maxf(left - 2.0, 0.0)))
			else:
				var turn_in: Track = car.next[3]
				target = minf(target, sqrt(2.6 / maxf(absf(turn_in.bend(turn_in.length * 0.5)), 0.001) + 5.0 * left))
				if left < 26.0:
					var junction: int = plan.edges[car.lane[0]].b if car.lane[1] == 0 else plan.edges[car.lane[0]].a
					var holder: Car = _held.get(junction)
					if not holder or holder == car or holder.where.distance_to(plan.junctions[junction].at) > 45.0:
						_held[junction] = car
					else:
						target = minf(target, sqrt(5.0 * maxf(left - 1.0, 0.0)))
	for i in awake:
		if cars[i] != car:
			target = minf(target, _room(car, cars[i].where, cars[i].velocity))
	for other: FreeCar in _others:
		target = minf(target, _room(car, other.at(), other.model.velocity()))
	car.target = target


## The speed that still lets it stop behind something.
func _room(car: Car, there: Vector2, moving: Vector2) -> float:
	var away := there - car.where
	var far := away.length()
	if far > 70.0 or away.dot(car.forward()) <= 0.0:
		return INF
	var on_way := car.ahead_at(far)
	if on_way.distance_to(there) > 1.95:
		return INF
	return sqrt(6.0 * maxf(far - 7.5, 0.0)) + maxf(moving.dot((on_way - car.ahead_at(far - 2.0)).normalized()), 0.0) * 0.95


func move(car: Car, dt: float) -> void:
	car.braking = car.target < car.speed - 0.4 or car.speed < 0.3
	car.speed = move_toward(car.speed, car.target, (6.0 if car.target < car.speed else 2.0) * dt)
	car.waited = car.waited + dt if car.speed < 0.3 else 0.0
	if car.waited > 9.0: # everybody is waiting for everybody
		var junction: int = plan.edges[car.lane[0]].b if car.lane[1] == 0 else plan.edges[car.lane[0]].a
		_held.erase(junction)
		car.waited = 0.0
	var gone := car.speed * dt
	car.u += gone
	car.rolled += gone
	car.d *= exp(-gone / 9.0)
	car.turn *= exp(-gone / 5.0)
	if car.u >= car.track.length and not car.next.is_empty():
		car.u -= car.track.length
		if car.joining:
			_release(car)
			car.lane = car.next.slice(0, 3)
			car.track = car.track_after
			_choose(car)
		else:
			car.track = car.next[3]
		car.joining = not car.joining
	_follow_lane(car)


func _slide(car: Car, dt: float, eye: Vector2) -> void:
	car.where += car.velocity * dt
	car.yaw += car.yaw_rate * dt
	car.velocity = car.velocity.move_toward(Vector2.ZERO, 3.6 * dt)
	car.yaw_rate = move_toward(car.yaw_rate * exp(-0.9 * dt), 0.0, 0.8 * dt)
	var out := plan.edge(car.where) - 0.15
	if out > 0.0: # a snowbank stops it
		var side := plan.outward(car.where)
		car.where -= side * out
		var pace := car.velocity.dot(side)
		if pace > 0.0:
			car.velocity -= side * pace * 1.15
			car.velocity *= 0.98
	car.speed = car.velocity.length()
	car.blink += dt
	if car.speed > 0.4 or absf(car.yaw_rate) > 0.1:
		car.rest = 0.0
		return
	car.rest += dt
	if car.rest > 5.0 and car.rest - dt <= 5.0:
		var spot := plan.lane_at(car.where, car.forward())
		if spot and absf(spot[4]) < 6.0 and not plan.edges[spot[0]].road.kind in [TownPlan.LANE, TownPlan.ALLEY]:
			var lane: Track = plan.edges[spot[0]].lanes[spot[1]][spot[2]]
			var f := lane.heading(spot[3])
			var turned := wrapf(car.yaw - atan2(f.x, -f.y), -PI, PI)
			if absf(turned) < 1.0 and spot[3] < lane.length - 1.0: # gathers its wits and drives on
				_release(car)
				put(car, spot[0], spot[1], spot[2], spot[3])
				car.speed = 0.0
				car.d = spot[4]
				car.turn = turned
				_follow_lane(car)
				return
	if car.rest > 12.0 and car.where.distance_to(eye) > 140.0:
		_start_afresh(car, eye)


## Give every car a body and lamps.
func build(town: Town, beam_pattern: Texture2D) -> void:
	# The Bukhanka shares the streets with four generations of Zhiguli.
	var kinds := ["2101", "2108", "uaz452", "2105", "2105", "uaz469", "2108", "2101", "2105"]
	var paints := [Color.BLACK, Color.BLACK, Color.BLACK, CarKit.PAINTS[2], CarKit.PAINTS[3], Color.BLACK, Color.BLACK, CarKit.PAINTS[8], CarKit.PAINTS[4]] # black: as it came
	for i in cars.size():
		var car := cars[i]
		car.look = CarLook.new(town, self, kinds[i % kinds.size()], paints[i % paints.size()], i / 9.0 + 0.05, beam_pattern)
		car.node = car.look.node
	draw()


func draw() -> void:
	for i in cars.size():
		var car := cars[i]
		car.node.visible = i < awake
		if i >= awake:
			continue
		var level := 2.4 if car.braking else 1.0
		var blinkers := 0.0
		if car.loose:
			level = 2.4 if fmod(car.blink, 0.8) < 0.4 else 0.35 # hazard lights
			blinkers = 9.0 if fmod(car.blink, 0.8) < 0.4 else 0.0
		car.look.show_at(Transform3D(Basis(Vector3.UP, -car.yaw), Vector3(car.where.x, 0.0, car.where.y)), level, car.rolled, blinkers)
