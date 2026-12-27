class_name Wake
extends RefCounted
## The powder snow that moving cars leave hanging behind them, and how much of
## it flies at your windscreen. A trail follows the path a car really took, so it
## bends with the road, and moving out of it helps. Only numbers, no pictures:
## SnowSpray draws the same cloud, from the same `thrown`. Racers throw up so much that it also holds back
## whoever sits in it: to pass one you have to get out of its snow, into another lane.

const LASTS := 1.3 # seconds the powder hangs in the air; the plumes live as long
const REACH := 26.0 # metres behind a car where nothing is left of it
const WIDE := 1.15 # metres from the middle of a trail to where it gets thin
const ROLLING := 0.50 # share a racer throws up just by driving fast; the rest takes a slide
const WORSE := 3.2 # times as much from a racer, to make passing one harder
const CLEARED := 0.6 # and at least so much of it even where the road is clean, see Surfaces.SPRAY
const MOST := 2.6 # that a racer can throw up; everybody else 1
const HEAVY := 1.4 # more than that does not hold anybody back any harder
const TRAFFIC := 0.24 # the same for ordinary cars, which keep to the beaten tracks
const BLADE := 0.55 # and the blade of a plough that has little to push
const TAIL := 1.9 # metres from the middle of a car back to the wheels that throw it
const EVERY := 0.08 # seconds between two points of a trail
const NEAR := 75.0 # cars further away are left out


class Trail:
	var points := PackedVector4Array() # x, z, when, how much; the last one moves with the car


var arriving := 0.0 # powder flying at the windscreen, about 1 behind a car in a slide
var holds := 0.0 # how much of it comes from racers, without the gusts: what slows you down, see FreeCar.through
var side := 0.0 # which side of you the cloud is on, -1 left to 1 right
var _trails := {} # car -> Trail
var _clock := 0.0


## How much powder a car throws up now, 0 to 1, or to MOST for a racer: a lot in loose snow, little on a cleared road.
static func thrown(car: Variant) -> float:
	if car is FreeCar:
		var stirs := Surfaces.SPRAY.dot(car.tread.mix)
		var much := ROLLING * _pace(car.model.speed) + sliding(car)
		return minf(much * WORSE * maxf(stirs, CLEARED), MOST) if car.races else minf(much * stirs, 1.0)
	if car.blade > 0.0:
		return minf(BLADE + car.pushes, 1.0) * clampf(car.speed / Ploughs.TOP, 0.0, 1.0)
	return minf((TRAFFIC * _pace(car.speed) + 0.5 * sliding(car)) * car.stirs, 1.0)


## Spinning or sideways wheels dig up far more than rolling ones, 0 to 1.
static func sliding(car: Variant) -> float:
	if car is FreeCar:
		var m: CarModel = car.model
		return clampf((m.rear_slip - 0.15) * 2.4, 0.0, 1.0) * clampf(maxf(m.speed, absf(m.wheel_speed)) / 9.0, 0.0, 1.0)
	return clampf(car.speed / 9.0, 0.0, 1.0) if car.loose else 0.0


static func _pace(speed: float) -> float:
	return clampf((speed - 3.0) / 20.0, 0.0, 1.0)


## `others` holds pairs of a CarLook and what moves it, `me` is where your car
## stands and `speed` how fast it goes.
func tick(dt: float, others: Array, me: Transform3D, speed: float) -> void:
	_clock += dt
	var windscreen := me * Vector3(0, 0, -0.9)
	var glass := Vector2(windscreen.x, windscreen.z)
	var right := Vector2(me.basis.x.x, me.basis.x.z)
	var cloud := 0.0
	var pull := 0.0
	var racers := 0.0
	for pair: Array in others:
		var car: Variant = pair[1]
		if car.at().distance_squared_to(glass) > NEAR * NEAR:
			_trails.erase(car)
			continue
		if not _trails.has(car):
			_trails[car] = Trail.new()
		var trail: Trail = _trails[car]
		_leave(trail, car.at() - car.forward() * TAIL, thrown(car))
		var here := _thickest(trail.points, glass, right)
		cloud += here.x
		pull += here.x * here.y
		if car.get("races"):
			racers += here.x
	for car: Variant in _trails.keys():
		var points: PackedVector4Array = _trails[car].points
		if points.is_empty() or _clock - points[-1].z > LASTS:
			_trails.erase(car) # it left the game
	# You drive into it, so it hits harder at speed. It comes in gusts.
	var gust := 1.0 + 0.45 * sin(_clock * 2.3) * sin(_clock * 5.1)
	var hitting := minf(cloud, MOST) * (0.25 + 0.75 * clampf(speed / 18.0, 0.0, 1.2)) * gust
	arriving = lerpf(arriving, hitting, 1.0 - exp(-dt * 6.0))
	holds = lerpf(holds, minf(racers, HEAVY), 1.0 - exp(-dt * 6.0))
	side = lerpf(side, pull / cloud if cloud > 0.01 else 0.0, 1.0 - exp(-dt * 6.0))


func _leave(trail: Trail, tail: Vector2, much: float) -> void:
	var now := Vector4(tail.x, tail.y, _clock, much)
	var points := trail.points
	if points.size() < 2 or _clock - points[-2].z >= EVERY:
		points.append(now)
	else:
		points[-1] = now
	while _clock - points[0].z > LASTS:
		points.remove_at(0)
	trail.points = points


## How thick a trail is at the windscreen, and on which side of you it is.
func _thickest(points: PackedVector4Array, glass: Vector2, right: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var tail := Vector2(points[-1].x, points[-1].y)
	for i in range(1, points.size()):
		var a := Vector2(points[i - 1].x, points[i - 1].y)
		var b := Vector2(points[i].x, points[i].y)
		if a.distance_squared_to(b) > 64.0:
			continue # it was put somewhere else
		var near := Geometry2D.get_closest_point_to_segment(glass, a, b)
		var t := a.distance_to(near) / maxf(a.distance_to(b), 0.001)
		var age := _clock - lerpf(points[i - 1].z, points[i].z, t)
		var much := lerpf(points[i - 1].w, points[i].w, t)
		var gone := maxf(age / LASTS, near.distance_to(tail) / REACH)
		var wide := WIDE * (0.8 + 0.6 * age + 0.3 * minf(much, 1.0)) # it spreads, and a slide throws it wider, but the next lane stays clear
		var off := glass.distance_to(near) / wide
		var thick := much * maxf(1.0 - gone, 0.0) * exp(-off * off)
		if thick > best.x:
			best = Vector2(thick, clampf((near - glass).dot(right) / WIDE, -1.0, 1.0))
	return best
