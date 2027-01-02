class_name BusDriver
extends RefCounted
## How somebody drives a city bus: along the kerb, rather where there are stops and bus lanes than elsewhere, and in to every stop on the way.
## Traffic asks it where it asks for other cars by itself. Doors and indicators are not its business: BusLife sees them from where the bus
## stands, so they are the same in a game with others and nothing has to be sent.

const PULLS_IN := 46.0 # metres before a stop from which it goes to the kerb
const EASES := 15.0 # metres in which most of a step to the side is done; cars take 9
const BRAKES := 1.5 # metres per second squared: people stand in it
const LETS_BY := 24.0 # metres behind it in which somebody faster is let past before it pulls out
const PATIENT := 5.0 # seconds that it does so at most
const BESIDE := 9.0 # metres from its middle to the back: whoever is there when its patience ends is let past all the same
const NARROW := 4.0 # half a street that is no place for a bus: it has no stops, and who comes the other way has no room at its corners
const LIKES := 5.0 # times as likely as another way is one with stops or a lane of its own

var stands := 0.0 # seconds at this stop
var _stops: BusStops
var _at: BusStops.Stop # it is on the way to this one, or stands there
var _served := -1 # number of the last one
var _wants_on := false # has been there long enough
var _looked := 0.0


## Seconds that this bus stands at this stop, doors and all: the same for everybody.
static func dwell(bus: int, stop: int) -> float:
	return 9.0 + absi(hash(Vector2i(bus, stop))) % 50 * 0.1


## Metres to the right of the kerb lane at which a bus lies along the kerb.
static func kerb(road: TownPlan.Road, way: int) -> float:
	return clampf(road.half - absf(road.kind.ways[way][-1]) - 1.27 - 0.30, 0.0, 2.6)


func _init(plan: TownPlan) -> void:
	_stops = BusStops.of(plan)


## Out of the ways on from here, one that suits a bus. `dice` from 0 to 1.
func prefer(plan: TownPlan, choices: Array, dice: float) -> Array:
	var sum := 0.0
	var worth := PackedFloat32Array()
	for one: Array in choices:
		var last: int = plan.edges[one[0]].lanes[one[1]].size() - 1
		var lane := [one[0], one[1], last]
		var value := LIKES if _stops.has_any(lane) or _stops.has_bus_lane(lane) else 1.0
		if plan.edges[one[0]].road.half < NARROW:
			value = 0.05
		worth.append(value)
		sum += value
	var left := dice * sum
	for i in choices.size():
		left -= worth[i]
		if left <= 0.0:
			return choices[i]
	return choices[-1]


## The lane that it should be in: the one at the kerb, if that leads on.
static func kerb_lane(plan: TownPlan, e: int, way: int, lane: int) -> int:
	var last: int = plan.edges[e].lanes[way].size() - 1
	return last if plan.is_through(e, way, last) else lane


## May a bus appear in this lane? Only where it stays: whoever put it there has looked whether anybody sees this lane, not the next.
static func starts_in(plan: TownPlan, e: int, way: int, lane: int) -> bool:
	return plan.edges[e].road.half >= NARROW and lane == kerb_lane(plan, e, way, lane)


## Traffic has worked out how fast it may go for everything else. Returns how fast it goes, and sets how far to the side.
func think(traffic: Traffic, car: Traffic.Car, target: float) -> float:
	var plan := traffic.plan
	var dt := clampf(traffic.crossings.now - _looked, 0.0, 0.2)
	_looked = traffic.crossings.now
	if car.joining:
		_at = null
		return target
	if not _at:
		_to_the_kerb(traffic, car)
		stands = 0.0
		var next := _stops.next_on(car.lane, car.u - 1.0)
		if next and next.number != _served and next.u - car.u < PULLS_IN:
			_at = next
			_wants_on = false
		else:
			return target
	var left := _at.u - car.u
	if left < -4.0 or _at.lane != Vector3i(car.lane[0], car.lane[1], car.lane[2]):
		_served = _at.number # past it, or knocked away from it
		_at = null
		return target
	var side := maxf(kerb(plan.edges[car.lane[0]].road, car.lane[1]), car.aside)
	if left < 0.6 and car.speed < 0.6:
		stands += dt
		car.waited = 0.0 # it is not in anybody's way without knowing
		var rest := stands - dwell(car.number % traffic.slots if traffic.slots else car.number, _at.number) # on a server, cars that look alike are as patient
		_wants_on = rest > 0.0
		if rest > 0.0 and (rest > PATIENT and not _somebody_comes(traffic, car, BESIDE) or not _somebody_comes(traffic, car, LETS_BY + 6.0)):
			_served = _at.number
			_at = null
			return target
		car.aside = side
		return 0.0
	car.aside = side
	return minf(target, sqrt(2.0 * BRAKES * maxf(left - 0.15, 0.0)))


## Does it pull in to a stop, or stand there, and not want to go on yet? Then others may go round it.
func keeps_standing(car: Traffic.Car) -> bool:
	return _at != null and car.speed < 4.0 and _at.u - car.u < 8.0 and not _wants_on


## After a turn to the left it is in the wrong lane.
func _to_the_kerb(traffic: Traffic, car: Traffic.Car) -> void:
	var lane := kerb_lane(traffic.plan, car.lane[0], car.lane[1], car.lane[2])
	if lane == car.lane[2] or car.speed < 3.0 or car.u < 12.0 or car.ends() - car.u < 55.0 or absf(car.d) > 0.4:
		return
	var aside := car.right() * 3.4
	for other in traffic.near(car.where, 30.0):
		if other != car and _is_beside(car, aside, other.where, other.velocity):
			return
	for other: FreeCar in traffic._others:
		if _is_beside(car, aside, other.at(), other.model.velocity()):
			return
	var life := car.speed
	traffic.join(car, [car.lane[0], car.lane[1], lane])
	car.speed = life


static func _is_beside(car: Traffic.Car, aside: Vector2, there: Vector2, moves: Vector2) -> bool:
	var to := there - car.where
	var along := to.dot(car.forward())
	var closes := maxf((moves - car.velocity).dot(car.forward()), 0.0) * 2.5
	return (to - aside).dot(car.right()) > -2.2 and to.dot(car.right()) < 7.0 and along > -11.0 - closes and along < 14.0


func _somebody_comes(traffic: Traffic, car: Traffic.Car, back: float) -> bool:
	for other in traffic.near(car.where, back + 4.0):
		if other != car and _is_coming(car, other.where, other.velocity, back):
			return true
	for other: FreeCar in traffic._others:
		if _is_coming(car, other.at(), other.model.velocity(), back):
			return true
	return false


static func _is_coming(car: Traffic.Car, there: Vector2, moves: Vector2, back: float) -> bool:
	var to := there - car.where
	var along := to.dot(car.forward())
	return along < 8.0 and along > -back and absf(to.dot(car.right()) + 2.0) < 3.5 and moves.dot(car.forward()) > 2.5
