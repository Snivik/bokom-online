class_name Sim
extends RefCounted
## Steps every car in the town at one fixed rate, so driving feels the same at
## any frame rate. Has no pictures or sound; a game server can run it as it is.

const PATIENCE := 9.0 # seconds a computer driver may go nowhere
const TICK := 1.0 / 120.0

var plan: TownPlan
var cars: Array[FreeCar] = [] # everything with a driver
var drivers: Array[Rival] = [] # the computer's drivers among them
var traffic: Traffic
var snow: Snow # on the roads: it changes under everybody's wheels
var racers: Racers # who race about the town at night; null where somebody else's computer drives them
var autopilot: Traffic.Car # drives the first car, when you let it
var friends: Array[Friend] = [] # those whose cars are driven on other computers
var shared := 0.0 # the time all computers in one game agree on
var eye := Vector2.ZERO # traffic keeps around this spot
var clock := 0.0
var _left := 0.0
var _steps := 0


func _init(on: TownPlan, with: Traffic = null) -> void:
	plan = on
	traffic = with
	snow = Snow.new(plan)
	if traffic:
		traffic.snow = snow


## Where on a track there is room to put `me` down: at `u`, or somewhat before it if somebody stands there.
func room_on(track: Track, u: float, me: FreeCar) -> float:
	for i in 12:
		var there := track.at(u)
		if not cars.any(func(other: FreeCar) -> bool: return other != me and other.at().distance_to(there) < 7.0) \
				and not (traffic and traffic.cars.any(func(other: Traffic.Car) -> bool: return other.out and other.where.distance_to(there) < 10.0)):
			break
		u = fposmod(u - 6.0, track.length) if track.closed else maxf(u - 6.0, 0.0)
	return u


func advance(delta: float) -> void:
	_left += delta
	while _left >= TICK:
		_left -= TICK
		var from := Time.get_ticks_usec() if Recorder.on else 0
		step()
		Recorder.stepped(from)


func step() -> void:
	clock += TICK
	shared += TICK
	for friend in friends:
		friend.step(TICK, shared)
	if autopilot:
		_steps += 1
		if _steps % 12 == 0:
			traffic.think_for(autopilot, cars[0])
		traffic.move(autopilot, TICK)
		cars[0].tow(autopilot.where, autopilot.forward(), autopilot.speed, TICK)
	if racers:
		racers.tick(TICK)
	for driver in drivers:
		driver.traffic = traffic
		driver.think(TICK, cars)
		if driver.lost_for > PATIENCE:
			driver.put_back(self)
	for car in cars:
		car.snow = snow
		car.tick(TICK)
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			# Two friends hitting each other is between the two of them, and bridges have an under.
			if not (cars[i].mirrored and cars[j].mirrored) and absf(cars[i].high - cars[j].high) < 2.5:
				Bump.touch(cars[i], cars[j])
		if cars[i].mirrored:
			continue
		var here := plan if cars[i].level == 0 else plan.lower[cars[i].level - 1]
		if here.standing:
			var cell := Vector2i((cars[i].at() / Standing.CELL).floor())
			for y in range(-1, 2):
				for x in range(-1, 2):
					for parked: Standing in here.standing.get(cell + Vector2i(x, y), []):
						Bump.touch(cars[i], parked)
	for friend in friends:
		friend.tally()
	if traffic:
		traffic.tick(TICK, cars, eye)
	snow.tick(shared, _eyes())


## Where somebody could see it snow.
func _eyes() -> Array:
	return traffic.watchers.map(func(one: Array) -> Vector2: return one[0]) if traffic and traffic.watchers else [eye]


## How far drawing is between the last two steps, 0 to 1.
func between() -> float:
	return _left / TICK
