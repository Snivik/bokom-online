class_name RoundBuses
## Nobody sits behind a bus that stands at its stop: they go round it as soon as there is room beside it, in the lane to its left or
## over the middle of the road. Traffic asks for every car of its own, and for whoever lets the car drive itself.
## On most of our two lane streets a bus at the kerb leaves so much of its lane that two cars still get past each other beside it.

const SEES := 34.0 # metres before its tail from which one moves over
const AIR := 0.4 # metres between the two
const COMES := 0.5 # and to somebody who comes the other way; twice that to people, who do not keep to their lane
const WAITS := 3.5 # metres more than behind a car that one stays back, to be able to turn out
const TURNS_OUT := 3.0 # metres per second at most while the nose is not clear of its tail yet


## The bus that this car goes round, or would like to; sets `car.aside` if it goes. To be asked before it looks at anybody else.
static func look(traffic: Traffic, car: Traffic.Car) -> Traffic.Car:
	if car.joining or car.driver or car.convoy:
		car.rounds = null
		return null
	var bus := car.rounds
	if bus and (not bus.out or bus.loose or bus.lane != car.lane or bus.u - bus.axle() + bus.half.x + car.half.x + 1.5 < car.u - car.axle() or bus.speed > 1.0 and _tail(bus) > _nose(car) - 2.0):
		bus = null # it is past, or the bus has gone off before
	if bus:
		car.rounds = bus
		car.aside = _beside(car, bus)
		return bus
	car.rounds = null
	for other: Traffic.Car in traffic.in_lane(car.lane):
		if other.driver and other.driver.keeps_standing(other) and other.lane == car.lane and _tail(other) > _nose(car) - 0.5 and _tail(other) < _nose(car) + SEES and (not bus or other.u < bus.u):
			bus = other
	if not bus:
		return null
	var aside := _beside(car, bus)
	if _is_free(traffic, car, bus, aside):
		car.rounds = bus
		car.aside = aside
	return bus


## How fast it may go for the bus itself.
static func pace(car: Traffic.Car, bus: Traffic.Car) -> float:
	var gap := _tail(bus) - _nose(car)
	if car.rounds == bus:
		return INF if car.d < car.aside + 0.3 or gap > 14.0 else TURNS_OUT + 0.4 * maxf(gap, 0.0)
	return sqrt(7.0 * maxf(gap - 2.8 - WAITS - car.speed * 0.35, 0.0))


## Metres in which most of the step to the side is done: fewer where it has come to a stop behind it.
static func eases(car: Traffic.Car) -> float:
	return clampf((_tail(car.rounds) - _nose(car)) * 0.4, 1.8, car.eases)


static func _nose(car: Traffic.Car) -> float:
	return car.u - car.axle() + car.half.x


static func _tail(car: Traffic.Car) -> float:
	return car.u - car.axle() - car.half.x


## How far to the side of its lane it gets past: by where the bus stands, whose tail may not be at the kerb yet.
static func _beside(car: Traffic.Car, bus: Traffic.Car) -> float:
	var left := INF
	for end: float in [-1.0, 1.0]:
		left = minf(left, car.track.locate(bus.where + bus.forward() * bus.half.x * end).y)
	return clampf(left - bus.half.y - AIR - car.half.y, -3.6, 0.0)


## Is there nobody where it would drive until it is past?
static func _is_free(traffic: Traffic, car: Traffic.Car, bus: Traffic.Car, aside: float) -> bool:
	var road := traffic.plan.edges[car.lane[0]].road
	var lane: float = road.kind.ways[car.lane[1]][car.lane[2]]
	if (lane if car.lane[1] == 0 or road.kind.one_way else absf(lane)) + aside - car.half.y < 0.4 - road.half:
		return false
	var until := _tail(bus) + bus.half.x * 2.0 + car.half.x * 2.0 + 2.0 # its nose is there when it is past
	var takes := (until - _nose(car)) / clampf(car.speed, 5.0, 12.0) + 0.5
	for other in traffic.near(car.where, 130.0):
		if other != car and other != bus and absf(other.high - car.high) < 4.0 and _is_in_the_way(car, aside, until, takes, other.where, other.velocity, other.half, COMES):
			return false
	for other: FreeCar in traffic._others:
		if absf(other.high - car.high) < 4.0 and other.at().distance_to(car.where) < 130.0 and _is_in_the_way(car, aside, until, takes, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), COMES * 2.0):
			return false
	return true


static func _is_in_the_way(car: Traffic.Car, aside: float, until: float, takes: float, there: Vector2, moves: Vector2, half: Vector2, air: float) -> bool:
	var spot := car.track.locate(there)
	if absf(spot.y - aside) > car.half.y + half.y + air:
		return false
	var along := moves.dot(car.track.heading(spot.x))
	var middle := car.u - car.axle()
	if spot.x < middle + 1.0: # from behind: whoever is in its own lane stays there, and is seen once they pull out
		return along > 0.0 and spot.y < -0.9 and spot.x + half.x + maxf(along - car.speed, 0.0) * 3.0 > middle - car.half.x - 2.0
	if along > 1.0: # drives on before it
		return false
	return spot.x - half.x + minf(along, 0.0) * takes < until
