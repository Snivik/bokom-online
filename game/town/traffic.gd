class_name Traffic
extends Node3D
## Other cars. They keep to their lanes, turn at junctions, slow down for
## whatever is in front of them, and can be knocked about. Only the streets
## around the driver have any. Nobody ever sees one appear or vanish: that
## happens behind houses, far behind the driver's back, or beyond the haze.

const NEAREST := 110.0 # new cars appear no closer than this, even out of sight
const BEHIND := 170.0 # further back than this nobody notices either
const HEARS := 38.0 # metres from which somebody notices who honks or flashes behind them
const LONG := 4.0 # metres: half of a bus or a lorry, which stands still for somebody nose to nose with it
const YIELDS := 3.5 # seconds that they keep to the right then
const GATHERS := 3.5 # seconds after a knock until they drive on
const ASTRAY := 11.0 # metres from its way that it may be thrown and still go on along it
const BUMPED := 6.0 # seconds since the first one until they do even if somebody keeps nudging them, or whole jams begin with them
const CLOSE := 90.0 # metres from which nobody sees its wheels turn, or is splashed by it
const LEFT := 230.0 # cars further away than this may be needed more elsewhere


class Car:
	var MASS := 1350.0
	var INERTIA := 2050.0
	var kind := "saloon" # as Town.fleet knows it, or of CarKit
	var half := Vector2(Bump.HALF_LONG, Bump.HALF_WIDE)
	var lane := [] # [edge, way, lane]
	var track: Track # the lane, or the turn into the next one
	var next := [] # as from TownPlan.onward
	var joining := false
	var out := false # is it on the streets at all?
	var u := 0.0 # metres along the track: its front axle is there, and the rear one trails behind
	var d := 0.0 # sideways offset from its lane, eased away as it drives
	var cruise := 12.0
	var target := 12.0
	var speed := 0.0
	var braking := false # its brake lamps are lit
	var foot := 0.0 # how firmly it is on the brake pedal: they go on at 1 and off at 0
	var slams := false # brakes as hard as it can
	var waited := 0.0
	var loose := false # knocked out of its lane
	var rest := 0.0 # seconds since it came to a stop after a knock
	var dazed := 0.0 # and since the knock itself
	var where := Vector2.ZERO
	var yaw := 0.0 # positive turns right, as in CarModel
	var velocity := Vector2.ZERO
	var yaw_rate := 0.0
	var rolled := 0.0
	var node: Node3D
	var driver: BusDriver # of a city bus, which has stops to go to
	var rounds: Car # the bus at its stop that it is going round, see RoundBuses
	var eases := 9.0 # metres in which most of a step to the side is done
	var look: CarLook
	var bus: BusLife # its passengers and doors, if it is one and is to be seen
	var blink := 0.0
	var in_puddle := false
	var lost := 0 # half seconds that it has been far away and out of sight
	var splashed := 0.0 # strength of a splash since last read, 0 to 1
	var ahead := 0.0 # metres in front of the player at the last look
	var level := 0 # as in FreeCar
	var aside := 0.0 # where it would like to be: like `d`
	var convoy: Convoy # it belongs to a motorcade or a pack of ploughs, which drives it
	var blade := 0.0 # of a plough: metres from its middle to either end of the blade
	var pushes := 0.0 # and how much snow it has before it, 0 to 1
	var flashing := false # has blue lights on
	var mood := 0 # of a motorcade: what it says with its horn and lamps, see Motorcade
	var tough := 2.5 # and metres per second of a knock that it drives on after
	var sway := 0.0 # of a motorcade: metres per second to the right
	var honks := 0.0 # seconds until it is done with its horn
	var over := {} # junctions that it is on -> how far it has to have rolled to be over them
	var came := [] # the lane and the turn by which it came into this lane
	var pushy := 0.0 # seconds that it still squeezes past whoever stands across its way
	var number := 0 # in the traffic
	var yields := 0.0 # seconds that it still keeps to the right, because somebody behind it honks or flashes
	var highway := false # one of those that are only about where somebody drives on a big road
	var life := 0 # goes up whenever it starts afresh somewhere
	var high := 0.0
	var place := Snow.Place.new() # on the roads, when it last pressed a track
	var stirs := 1.0 # powder its wheels throw up here, 1 on a usual packed road, see Surfaces.SPRAY
	var _marked := Vector2.INF
	var _cleared := Vector2i(-1, -1) # road and row that its blade was over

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

	## Whoever follows another car keeps wanting to brake, mostly for less than a tenth of a second.
	## Nobody's foot does that, and lamps that did would make everything behind them flicker.
	func press(brakes: bool, dt: float) -> void:
		foot = clampf(foot + (dt / 0.15 if brakes else -dt / 0.35), 0.0, 1.0)
		braking = foot >= 1.0 or braking and foot > 0.0

	func shove(impulse: Vector2, arm: Vector2) -> void:
		velocity += impulse / MASS
		yaw_rate += arm.cross(impulse) / INERTIA

	func struck(speed_of_it: float) -> void:
		if MASS > 5000.0 and speed_of_it < 7.0 and not loose:
			return # a bus hardly notices, and drives on
		if convoy and speed_of_it < tough and not loose:
			return
		loose = true
		if speed_of_it > 1.0:
			rest = 0.0

	## From its middle to either axle.
	func axle() -> float:
		return half.x * 0.6

	func is_honking() -> bool:
		return honks > 0.0 and honks < 0.45

	func ends() -> float: # where along its track the next one begins
		return track.length if joining or next.is_empty() else next[4]

	## The place `far` metres further along its way than its middle.
	func ahead_at(far: float) -> Vector2:
		var to := u - axle() + far
		var last := ends()
		if to <= last or next.is_empty():
			return track.at(to)
		to -= last
		if not joining:
			var turn_in: Track = next[3]
			if to <= turn_in.length:
				return turn_in.at(to)
			to -= turn_in.length
		return track_after.at(next[5] + to)

	var track_after: Track


var plan: TownPlan
var snow: Snow # where its cars leave their tracks
var cars: Array[Car] = []
var convoys: Array[Convoy] = [] # their cars are the last ones of `cars`
var awake := 9: # how many of the others may be out; events can clear the streets
	set(many):
		if slots == 0 and convoys:
			many = mini(many, cars.size() - _of_convoys())
		for i in range(awake, mini(many, cars.size())): # they come back like any new car
			_send_away(cars[i])
		awake = many
		escorted = many > 0
var escorted := true: # may motorcades come?
	set(yes):
		if escorted and not yes:
			for one in convoys:
				one.rest()
		escorted = yes
var facing := Vector2.ZERO # where the player looks; zero if that is not known
var watchers: Array = [] # on a server, which has many players: [place, facing] of each
var slots := 0 # on a server: car n and car n + slots look alike, and nobody has both around
var shared: SharedTraffic # in a game with others, where the server moves the cars
var reach := 420.0 # metres from which everything is lost in the haze
var rng := RandomNumberGenerator.new()
var _spots := {} # 64 m cell -> places a car can start from: [edge, way, lane, u, position]
var _highway_spots := {} # the same for big roads only
var _eye := Vector2.ZERO # where the player is now
var _was := Vector2.INF # where the player was a tick ago
var crossings: Crossings # who may drive over a junction
var _cells := {} # 72 m cell -> cars that are out there, a moment ago
var _lanes := {} # the same for every lane
var _pairs := [] # cars that are so near that they might touch before the next look
var _thinking := 0
var _others: Array = []


## The Bukhanka shares the streets with four generations of Zhiguli. A map can name others.
const KINDS := ["saloon", "crossover", "kabluk", "minivan", "saloon", "taxi", "crossover", "saiga", "crossover", "saloon"]


## `count` cars and the motorcades of the map, and `more` for its big roads. A server wants a few `groups` of them.
func setup(on: TownPlan, count := 9, eye := Vector2.ZERO, dice := 5, groups := 1, on_server := false, more := 0) -> void:
	plan = on
	rng.seed = dice
	reach = plan.map.view()
	for e in plan.edges.size():
		for way in 2:
			for i in plan.edges[e].lanes[way].size():
				if not plan.is_through(e, way, i):
					continue
				plan.onward(e, way, i) # now, and not in the middle of a drive
				var lane: Track = plan.edges[e].lanes[way][i]
				var u := 8.0
				while u < lane.length - 12.0:
					var at := lane.at(u)
					_spots.get_or_add(Vector2i((at / 64.0).floor()), []).append([e, way, i, u, at])
					if more > 0 and plan.map.is_highway(plan.edges[e].road):
						_highway_spots.get_or_add(Vector2i((at / 64.0).floor()), []).append([e, way, i, u, at])
					u += 25.0
	var told: Dictionary = plan.map.data.get("convoys", {})
	var both := Convoy.ways_of(plan)
	var rounds := Ploughs.rounds_of(plan)
	for group in groups:
		for i in count + more:
			var car := Car.new()
			car.highway = i >= count
			car.cruise = 11.0 + (i * 5 % 9) * 0.75
			var kinds: Array = plan.map.data.get("traffic", KINDS)
			dress_car(car, KitEscort.instead_of(LightLorries.drawn(kinds[i % kinds.size()], i), i))
			cars.append(car)
		var here: Array[Convoy] = []
		for i in told.get("groups", []).size():
			here.append(Motorcade.new(self, both, told.groups[i], told, dice * 31 + group * 7 + i))
		for many: int in plan.map.data.get("snow", {}).get("packs", [2]):
			here.append(Ploughs.new(self, rounds, many, dice * 31 + group * 7 + here.size()))
		for one in here:
			convoys.append(one)
			cars.append_array(one.cars)
	crossings = Crossings.new(self)
	if groups > 1 or on_server:
		slots = cars.size() / groups
	for i in cars.size():
		cars[i].number = i
	awake = cars.size()
	_was = eye
	if not on_server:
		_fill(eye)


## What the body of this kind means for the way it drives.
func dress_car(car: Car, kind: String) -> void:
	car.kind = kind
	if kind == CityBus.KIND:
		car.driver = BusDriver.new(plan)
		car.eases = BusDriver.EASES
	var size := Town.about_car(kind)
	if size:
		car.half = Vector2(size.length, size.width) * 0.5
		if size.has("mass"):
			car.MASS = size.mass
			if size.mass > 1800: # a taxi is as quick as any other car
				car.cruise = minf(car.cruise, 12.5)
		elif size.length > 7.0:
			car.MASS = 11000.0
			car.cruise = 9.5
		elif Convoy.MASSES.has(kind):
			car.MASS = Convoy.MASSES[kind]
		if car.MASS != 1350.0:
			car.INERTIA = car.MASS * size.length * size.length / 12.0


func _of_convoys() -> int:
	var sum := 0
	for one in convoys:
		sum += one.cars.size()
	return sum


func put(car: Car, e: int, way: int, lane: int, u: float) -> void:
	if car.driver:
		lane = BusDriver.kerb_lane(plan, e, way, lane)
	var track: Track = plan.edges[e].lanes[way][lane]
	var f := track.heading(u)
	car.where = track.at(u)
	car.yaw = atan2(f.x, -f.y)
	join(car, [e, way, lane])
	car.speed = car.cruise
	car.target = car.cruise
	car.life = (car.life + 1) % 4
	car.velocity = car.forward() * car.speed
	var road := plan.edges[e].road
	car.level = 0
	for i in plan.lower.size():
		if road.is_low(road.track.locate(car.where).x) and plan.lower[i].sheltered(car.where):
			car.level = i + 1
	car.high = plan.height(car.where, car.level)


## Take a car into a lane from wherever it stands. It steers there as it drives.
func join(car: Car, lane: Array) -> void:
	car.lane = lane.slice(0, 3)
	car.track = plan.edges[lane[0]].lanes[lane[1]][lane[2]]
	var spot := car.track.locate(car.where + car.forward() * car.axle())
	car.u = spot.x
	car.d = spot.y
	car.out = true
	car.joining = false
	car.loose = false
	car.rest = 0.0
	car.dazed = 0.0
	car.waited = 0.0
	car.yaw_rate = 0.0
	_choose(car)
	if car.next and car.u > car.next[4]: # already past where it should have begun to turn
		var to: Track = car.track_after
		car.next = car.next.slice(0, 3) + [Track.turn_between(car.track.at(car.u), car.track.heading(car.u), to.at(car.next[5]), to.heading(car.next[5])), car.u, car.next[5]]


func _send_away(car: Car) -> void:
	_release(car)
	car.out = false
	car.loose = false
	car.speed = 0.0
	car.velocity = Vector2.ZERO
	car.where = Vector2(1e6, 1e6)


## Would somebody at `eye` notice a car that appears or vanishes there?
func is_seen(there: Vector2, eye: Vector2, looking := facing) -> bool:
	var to := there - eye
	var far := to.length()
	if far > reach + 10.0:
		return false
	if far > BEHIND and to.dot(looking) < -0.15 * far:
		return false
	return not plan.cover.hides(there, eye)


## The same for everybody there is, but for one of them if wanted.
func _is_seen_by_any(there: Vector2, eye: Vector2, but := Vector2.INF) -> bool:
	if watchers.is_empty():
		return is_seen(there, eye) and eye != but
	return watchers.any(func(one: Array) -> bool: return one[0] != but and is_seen(there, one[0], one[1]))


## Where somebody who is at `eye` looks. Zero if nobody knows.
func _facing_of(eye: Vector2) -> Vector2:
	for one: Array in watchers:
		if one[0] == eye:
			return one[1]
	return facing if watchers.is_empty() else Vector2.ZERO


func _nearest(there: Vector2, eye: Vector2) -> float:
	if watchers.is_empty():
		return there.distance_to(eye)
	var found := INF
	for one: Array in watchers:
		found = minf(found, there.distance_to(one[0]))
	return found


func has_twin_of(car: Car, there: Vector2) -> bool:
	return slots > 0 and _has_twin(cars.find(car), there)


## Is a car that looks like this one already around there?
func _has_twin(i: int, there: Vector2) -> bool:
	for k in range(i % slots, awake, slots):
		if k != i and cars[k].out and cars[k].where.distance_to(there) < reach + 60.0:
			return true
	return false


## On a server: a car goes when nobody has it around, and comes to whoever lacks one like it.
func _share_out(i: int) -> void:
	var car := cars[i]
	if car.out:
		var away := _nearest(car.where, Vector2.ZERO)
		var hidden := away > NEAREST and not _is_seen_by_any(car.where, Vector2.ZERO)
		car.lost = car.lost + 1 if hidden and away > LEFT else 0
		if away > reach + 60.0 or car.lost > 5 or (hidden and (_has_twin(i, car.where) or car.highway and not watchers.any(func(one: Array) -> bool: return one[0].distance_to(car.where) < reach + 60.0 and is_by_highway(one[0])))):
			_send_away(car)
	if not car.out:
		var first := rng.randi() % watchers.size()
		for k in watchers.size():
			var eye: Vector2 = watchers[(first + k) % watchers.size()][0]
			if not _has_twin(i, eye):
				_start_afresh(car, eye)
				return


## Is there a big road right here?
func is_by_highway(there: Vector2) -> bool:
	var cell := Vector2i((there / 64.0).floor())
	for y in range(-1, 2):
		for x in range(-1, 2):
			for spot: Array in _highway_spots.get(cell + Vector2i(x, y), []):
				if there.distance_squared_to(spot[4]) < 625.0:
					return true
	return false


## On a server: somebody has just come to this place, or was put there.
func arrive(eye: Vector2) -> void:
	for i in awake:
		if not cars[i].out and not cars[i].convoy and not _has_twin(i, eye):
			_start_afresh(cars[i], eye, 45.0, false)


## The player has just been put here: give the streets around their cars.
func _fill(eye: Vector2) -> void:
	for i in awake:
		if not cars[i].convoy and cars[i].where.distance_to(eye) > LEFT:
			_start_afresh(cars[i], eye, 45.0, false)


## Somewhere on the streets around `eye`, and out of sight unless told otherwise.
## If there is no such place just now it stays where it is, if that is near enough,
## or else away for a while.
func _start_afresh(car: Car, eye: Vector2, nearest := NEAREST, unseen := true) -> void:
	car.lost = 0
	if car.out and (car.loose or car.where.distance_to(eye) > reach + 60.0):
		_send_away(car)
	if car.highway and not is_by_highway(eye):
		if car.out and not _is_seen_by_any(car.where, eye):
			_send_away(car)
		return
	var near := []
	var cell := Vector2i((eye / 64.0).floor())
	var far := reach + 30.0 if unseen else minf(LEFT + 30.0, reach)
	var wide := ceili(far / 64.0)
	for y in range(-wide, wide + 1):
		for x in range(-wide, wide + 1):
			near.append_array((_highway_spots if car.highway else _spots).get(cell + Vector2i(x, y), []))
	var second := [] # a place in the haze will do if there is none nearer, or one that they have behind them
	var looking := _facing_of(eye)
	for attempt in mini(near.size(), 20):
		var spot: Array = near[rng.randi() % near.size()]
		var away: float = eye.distance_to(spot[4])
		var but := Vector2.INF if unseen else eye
		if minf(away, _nearest(spot[4], eye)) < nearest or away > far or _is_seen_by_any(spot[4], eye, but):
			continue
		if car.driver and not BusDriver.starts_in(plan, spot[0], spot[1], spot[2]):
			continue
		var lane: Track = plan.edges[spot[0]].lanes[spot[1]][spot[2]]
		if _is_seen_by_any(lane.at(spot[3] + 4.0), eye, but): # nor a moment later
			continue
		if in_lane(spot).any(func(other: Car) -> bool: return other.out and other.speed < 1.0): # there is a queue already
			continue
		if cars.any(func(other: Car) -> bool: return other.out and other != car and other.where.distance_squared_to(spot[4]) < 900.0) or _others.any(func(other: FreeCar) -> bool: return other.at().distance_squared_to(spot[4]) < 3600.0):
			continue
		if (spot[4] - eye).dot(looking) < 0.5 * away if looking else away > LEFT + 40.0:
			if not second or second[4].distance_to(eye) > LEFT + 40.0 and away < LEFT + 40.0:
				second = spot
			continue
		_release(car)
		put(car, spot[0], spot[1], spot[2], spot[3])
		return
	if second and not car.out:
		put(car, second[0], second[1], second[2], second[3])


func _choose(car: Car) -> void:
	var choices := plan.onward(car.lane[0], car.lane[1], car.lane[2])
	if car.driver and choices:
		car.next = car.driver.prefer(plan, choices, rng.randf())
	else:
		car.next = choices[rng.randi() % choices.size()] if choices else []
	car.track_after = plan.edges[car.next[0]].lanes[car.next[1]][car.next[2]] if choices else null


func _release(car: Car) -> void:
	if crossings:
		crossings.release(car)


const CELL := 72.0
const TOUCHING := 15.0 # metres between the middles of two cars that could touch within a tenth of a second

## Who is where. Ten times a second is enough: nobody gets far in between.
func _look_round() -> void:
	_cells.clear()
	_lanes.clear()
	_pairs.clear()
	for car in cars:
		if not car.out or not (car.number < awake or car.convoy):
			continue
		for other in near(car.where, TOUCHING):
			_pairs.append([car, other])
		_cells.get_or_add(Vector2i((car.where / CELL).floor()), []).append(car)
		if car.lane and not car.convoy:
			_lanes.get_or_add(Vector3i(car.lane[0], car.lane[1], car.lane[2]), []).append(car)


## Everybody in the traffic within so many metres.
func near(there: Vector2, far: float) -> Array[Car]:
	var found: Array[Car] = []
	if shared or _cells.is_empty(): # nobody looks round here: the server does, or has not yet
		found.assign(cars.filter(func(car: Car) -> bool: return car.out and car.where.distance_squared_to(there) < far * far))
		return found
	var from := Vector2i(((there - Vector2(far, far)) / CELL).floor())
	var to := Vector2i(((there + Vector2(far, far)) / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			for car: Car in _cells.get(Vector2i(x, y), []):
				if car.out and car.where.distance_squared_to(there) < far * far:
					found.append(car)
	return found


func in_lane(lane: Array) -> Array:
	return _lanes.get(Vector3i(lane[0], lane[1], lane[2]), [])


## The front axle follows the lane, the rear one is drawn along behind it.
func _follow_lane(car: Car) -> void:
	var front := car.track.at(car.u)
	if absf(car.d) > 0.01:
		front += Track.right_of(car.track.heading(car.u)) * car.d
	var rear := car.where - car.forward() * car.axle()
	var line := (front - rear).normalized()
	car.yaw = atan2(line.x, -line.y)
	car.where = front - line * car.axle()
	car.velocity = line * car.speed


## One fixed step. `others` are the cars with a driver; `eye` is where the player is.
func tick(dt: float, others: Array, eye: Vector2) -> void:
	_others = others
	_eye = eye
	if shared:
		shared.step(dt, others)
		return
	_thinking += 1
	crossings.now += dt
	if _thinking % 12 == 1 or _cells.is_empty():
		_look_round()
	if watchers.is_empty():
		if _was.distance_to(eye) > 60.0:
			_fill(eye)
		_was = eye
	if escorted:
		for one in convoys:
			one.tick(dt, others, eye)
			for car in one.cars:
				if car.out:
					_climb(car)
					if watchers.is_empty():
						splash(car)
	for i in awake:
		var car := cars[i]
		if car.convoy:
			continue
		if watchers:
			if (_thinking + i * 9) % 60 == 0:
				_share_out(i)
		elif (_thinking + i * 9) % 60 == 0:
			var away := car.where.distance_to(eye)
			car.lost = car.lost + 1 if away > LEFT and not is_seen(car.where, eye) else 0
			if not car.out or away > reach + 60.0 or car.lost > 5:
				_start_afresh(car, eye)
		if not car.out:
			continue
		car.honks = maxf(car.honks - dt, 0.0)
		car.yields = maxf(car.yields - dt, 0.0)
		if car.loose:
			_slide(car, dt, eye)
			_climb(car)
			continue
		if (_thinking + i * 2) % 12 == 0:
			_think(car)
		move(car, dt)
		if watchers.is_empty(): # a server has nobody to splash
			splash(car)
		if (_thinking + i) % 2: # a hand's breadth further on the road is no higher
			_climb(car)
	for car in cars:
		if not car.out or not (car.number < awake or car.convoy):
			continue
		if snow:
			mark(car)
		for other: FreeCar in others:
			if car.where.distance_squared_to(other.at()) < 100.0 and absf(car.high - other.high) < 2.5:
				Bump.touch(car, other)
	for pair: Array in _pairs:
		var car: Car = pair[0]
		var other: Car = pair[1]
		if car.out and other.out and car.where.distance_squared_to(other.where) < 100.0 and absf(car.high - other.high) < 2.5:
			# Who only creeps past another is let through, or two that got caught would never part.
			if car.velocity.distance_squared_to(other.velocity) > (10.0 if car.pushy > 0.0 or other.pushy > 0.0 else 1.5):
				Bump.touch(car, other)


## Its wheels press the snow, once for every two metres. The rear ones follow the front ones.
func mark(car: Car) -> void:
	if car.where.distance_squared_to(car._marked) < 4.0:
		return
	car._marked = car.where
	if car.blade > 0.0:
		_clear(car)
	snow.find(car.where, car.level, car.place)
	if car.place.road < 0:
		return
	var row := snow.row_at(car.place.road, car.place.u)
	var heavy := car.MASS > 5000.0
	var side := Track.right_of(car.place.ahead).dot(car.right()) * (car.half.y - 0.25 if heavy else Snow.TRACK)
	var most := 0.0
	for d: float in [car.place.d - side, car.place.d + side]:
		most = maxf(most, Surfaces.SPRAY.dot(Surfaces.mix_of(snow.under(car.place.road, row, d))))
		snow.press(car.place.road, row, d, 0.75 if heavy else 0.5)
	car.stirs = lerpf(car.stirs, most, 0.4)


## The blade of a plough has moved on: over every row since the last one, or a strip would be left.
func _clear(car: Car) -> void:
	snow.find(car.where + car.forward() * car.half.x, car.level, car.place)
	var along := car.place.ahead.dot(car.forward())
	if car.place.road < 0 or absf(along) < 0.8: # crosses a wider road
		car._cleared.x = -1
		return
	var row := snow.row_at(car.place.road, car.place.u)
	var from := row
	if car._cleared.x == car.place.road and absi(car._cleared.y - row) < 6:
		from = car._cleared.y + signi(row - car._cleared.y)
	car._cleared = Vector2i(car.place.road, row)
	car.pushes = lerpf(car.pushes, smoothstep(0.0, 0.12, snow.under(car.place.road, row, car.place.d + signf(along) * 0.6).x), 0.25)
	var side := signf(along) * car.blade
	for one in range(mini(from, row), maxi(from, row) + 1):
		snow.plough(car.place.road, one, car.place.d - side, car.place.d + side)


func splash(car: Car) -> void:
	if car.where.distance_squared_to(_eye) > CLOSE * CLOSE:
		return
	var deep := maxf(plan.puddle_at(car.where + car.right() * 0.7, car.level), plan.puddle_at(car.where - car.right() * 0.7, car.level))
	if deep > 0.1 and not car.in_puddle:
		car.splashed = maxf(car.splashed, clampf(deep * car.speed / 12.0, 0.0, 1.0))
	car.in_puddle = deep > 0.1


## Between solo play and a game with others: nobody is on the streets any more.
func clear() -> void:
	for car in cars:
		_send_away(car)
	for one in convoys:
		one.rest(12.0)
	_was = Vector2.INF


func _climb(car: Car) -> void:
	car.level = plan.level_at(car.where, car.high)
	car.high = plan.height(car.where, car.level)


## The same for a car that is not one of ours: the player's, driving itself.
func think_for(car: Car, itself: FreeCar) -> void:
	var others := _others
	_others = others.filter(func(other: FreeCar) -> bool: return other != itself)
	_think(car)
	_others = others


## How fast to go now: slower for bends, for whoever is in front, and for a busy junction.
func _think(car: Car) -> void:
	var road := plan.edges[car.lane[0]].road
	var target: float = car.cruise * road.kind.pace
	# Every bend within sight of its brakes.
	var before := car.ahead_at(car.axle() - 3.0)
	var here := car.ahead_at(car.axle())
	for k in range(1, 4 + int(car.speed)):
		var after := car.ahead_at(car.axle() + k * 3.0)
		var bend := absf((here - before).angle_to(after - here)) / 3.0
		if bend > 0.004:
			target = minf(target, sqrt(2.4 / bend + 4.0 * maxf(k * 3.0 - 6.0, 0.0)))
		before = here
		here = after
	if not car.joining:
		var left := car.ends() - car.u
		if left < 60.0:
			if car.next.is_empty():
				target = minf(target, sqrt(5.0 * maxf(left - 2.0, 0.0)))
			else:
				var junction := crossings.next_of(car)
				left = crossings.stops_at(car) - car.u
				if left < -2.0 and junction >= 0: # it is there already
					crossings.take(car, junction)
				elif left < 12.0 + car.speed * car.speed / 8.0 and junction >= 0 and not crossings.may_go(car, junction):
					target = minf(target, sqrt(7.0 * maxf(left, 0.0)))
	if car.next:
		target = minf(target, crossings.behind_others(car))
	var bus := RoundBuses.look(self, car)
	if bus:
		target = minf(target, RoundBuses.pace(car, bus))
	for other in near(car.where, 70.0):
		if other != car and other != car.rounds and absf(other.high - car.high) < 4.0:
			if car.pushy > 0.0 and other.speed < 1.0 and other.forward().dot(car.forward()) < 0.7:
				continue
			target = minf(target, _room(car, other.where, other.velocity, other.half.x, other.forward()))
	if car.pushy > 0.0:
		target = minf(target, 2.5)
	if car.half.x > LONG and car.speed < 9.0 and _is_faced(car): # too wide to make room. It stays where it is, or it would follow whoever backs off to get round it
		target = 0.0
	for other: FreeCar in _others:
		if absf(other.high - car.high) < 4.0:
			target = minf(target, _room(car, other.at(), other.model.velocity(), Bump.HALF_LONG, other.forward()))
	if not car.rounds:
		car.aside = 0.0
	var pressed := false
	if escorted and not car.joining and not car.rounds: # one that is just crossing had better hurry
		pressed = convoys.any(func(one: Convoy) -> bool: return one.presses(car))
	if pressed: # to the edge of the road, and wait there; not into a junction now
		var lane: Array = road.kind.ways[car.lane[1]]
		car.aside = clampf(road.kind.half - absf(lane[mini(car.lane[2], lane.size() - 1)]) - car.half.y - 0.2, 0.0, 1.9)
		var straight := absf(car.forward().cross(car.track.heading(car.u)))
		target = minf(target, 2.0 if car.d > car.aside * 0.85 and straight < 0.05 else 6.0)
		target = minf(target, sqrt(8.0 * maxf(car.ends() - car.u - 3.0, 0.0)))
	if not pressed and not car.rounds and not car.joining and car.lane[2] == road.kind.ways[car.lane[1]].size() - 1:
		if _is_hurried(car) or car.speed < 1.0 and _is_faced(car):
			car.yields = YIELDS
		if car.yields > 0.0 and car.ends() - car.u > 15.0:
			car.aside = clampf(road.kind.half - absf(road.kind.ways[car.lane[1]][-1]) - car.half.y - 0.5, 0.0, 1.3)
			target = minf(target, car.cruise * road.kind.pace * 0.8)
	car.target = car.driver.think(self, car, target) if car.driver and not pressed else target


## Does somebody right behind it honk or flash?
func _is_hurried(car: Car) -> bool:
	for other: FreeCar in _others:
		if other.signals & (FreeCar.HORN | FreeCar.FLASH) and absf(other.high - car.high) < 4.0:
			var back := car.where - other.at()
			if back.length_squared() < HEARS * HEARS and back.dot(car.forward()) > 3.0 and absf(back.dot(car.right())) < 4.5 and other.forward().dot(car.forward()) > 0.7:
				return true
	return false


## Nose to nose with somebody who got past the others and cannot go on: if nobody makes room, nobody gets home.
func _is_faced(car: Car) -> bool:
	for other: FreeCar in _others:
		var to := other.at() - car.where
		var far := car.half.x + 14.0
		var slow := other.model.speed < (7.0 if car.half.x > LONG else 3.0) or other.model.velocity().dot(car.forward()) > 0.0 # or backs off
		if to.length_squared() < far * far and absf(other.high - car.high) < 4.0 and slow and other.forward().dot(car.forward()) < -0.3 and to.dot(car.forward()) > 0.0 and absf(to.dot(car.right())) < 3.5:
			return true
	return false


## The speed that still lets it stop behind something that long, whose nose points `along`.
func _room(car: Car, there: Vector2, moving: Vector2, long: float, along: Vector2) -> float:
	var away := there - car.where
	var far := away.length()
	if far > 70.0 or away.dot(car.forward()) <= 0.0:
		return INF
	var found := INF
	for part: float in ([0.0] if far > 30.0 else [-0.8, 0.0, 0.8] if long < 4.0 else [-0.8, -0.4, 0.0, 0.4, 0.8]): # up close its corners count too, and the long side of a bus
		var p := there + along * long * part - car.right() * clampf(car.d, minf(car.aside, 0.0), maxf(car.aside, 0.0)) # it may be keeping to the edge of the road, or going round a bus
		var to := p.distance_to(car.where)
		var on_way := car.ahead_at(to)
		if on_way.distance_to(p) > 1.95:
			continue
		var gap := to - 2.8 - car.half.x - (long if part == 0.0 else long * 0.2) - car.speed * 0.35
		var pace := maxf(moving.dot((on_way - car.ahead_at(to - 2.0)).normalized()), 0.0) * 0.95
		found = minf(found, sqrt(maxf(pace * pace + 7.0 * gap, 0.0)))
	return found


func move(car: Car, dt: float) -> void:
	car.press(car.target < car.speed - 0.4 or car.speed < 0.3, dt)
	car.speed = move_toward(car.speed, car.target, (6.0 if car.target < car.speed else 2.0) * dt)
	car.waited = car.waited + dt if car.speed < 0.3 else 0.0
	car.pushy = maxf(car.pushy - dt, 0.0)
	if car.waited > 20.0: # everybody is waiting for everybody
		car.pushy = 5.0
		car.waited = 0.0
	var gone := car.speed * dt
	car.u += gone
	car.rolled += gone
	car.d = car.aside + (car.d - car.aside) * exp(-(gone if car.aside <= 0.0 else maxf(gone, dt * 3.0)) / (RoundBuses.eases(car) if car.rounds else car.eases))
	var last := car.ends()
	if car.u >= last and not car.next.is_empty():
		car.u -= last
		if car.joining:
			crossings.leaves(car)
			car.came = [car.lane, car.next]
			car.u += car.next[5]
			car.lane = car.next.slice(0, 3)
			car.track = car.track_after
			_choose(car)
		else:
			car.track = car.next[3]
		car.joining = not car.joining
	_follow_lane(car)


## From wherever it stands on a junction into the lane `to`.
func _drive_out(car: Car, to: Array) -> void:
	var lane: Track = plan.edges[to[0]].lanes[to[1]][to[2]]
	var front := car.where + car.forward() * car.axle()
	var goal := lane.at(0.0)
	join(car, to.slice(0, 3))
	if (goal - front).dot(car.forward()) < 2.0: # it is there already
		return
	car.next = to.slice(0, 3) + [Track.turn_between(front, car.forward(), goal, lane.heading(0.0)), 0.0, 0.0]
	car.track_after = lane
	car.track = car.next[3]
	car.joining = true
	car.u = 0.0
	car.d = 0.0


## Knocked out of its lane it slides where it was thrown.
func glide(car: Car, dt: float) -> void:
	car.where += car.velocity * dt
	car.yaw += car.yaw_rate * dt
	car.velocity = car.velocity.move_toward(Vector2.ZERO, 3.6 * dt)
	car.yaw_rate = move_toward(car.yaw_rate * exp(-0.9 * dt), 0.0, 0.8 * dt)
	var out := plan.edge(car.where, car.level) - 0.15
	if out > 0.0: # a snowbank stops it
		var side := plan.outward(car.where, car.level)
		car.where -= side * out
		var pace := car.velocity.dot(side)
		if pace > 0.0:
			car.velocity -= side * pace * 1.15
			car.velocity *= 0.98
	car.speed = car.velocity.length()
	car.blink += dt
	if car.speed > 0.4 or absf(car.yaw_rate) > 0.1:
		car.rest = 0.0
	else:
		car.rest += dt


func _slide(car: Car, dt: float, eye: Vector2) -> void:
	glide(car, dt)
	car.dazed += dt
	var nudged := car.dazed > BUMPED and car.speed < 1.5 and fmod(car.dazed, 1.0) < dt
	var again := (car.rest > 9.0 and fmod(car.rest, 4.0) < dt) or (nudged and car.dazed > BUMPED + 3.0) # it turns round on the spot rather than block the road
	if again or nudged or (car.rest > GATHERS and car.rest - dt <= GATHERS):
		var spot := plan.lane_at(car.where, car.forward(), car.level)
		if spot and absf(spot[4]) < 6.0 and plan.edges[spot[0]].road.kind.traffic:
			var lane: Track = plan.edges[spot[0]].lanes[spot[1]][spot[2]]
			var choices := plan.onward(spot[0], spot[1], spot[2]) if spot[3] > lane.length - 3.0 else []
			if choices: # in the middle of a junction: it is as good as in the next street
				spot = choices[0].slice(0, 3) + [0.0, 0.0]
				lane = plan.edges[spot[0]].lanes[spot[1]][spot[2]]
			var f := lane.heading(spot[3])
			if absf(wrapf(car.yaw - atan2(f.x, -f.y), -PI, PI)) < (1.8 if again else 1.0) and spot[3] < lane.length - 1.0: # gathers its wits and drives on
				_release(car)
				if choices or spot[3] < 1.0: # on a junction
					_drive_out(car, spot)
				else:
					join(car, spot)
				car.speed = 0.0
				car.pushy = 6.0
				return
		if _takes_up(car, 1.8 if again else 1.0):
			return
	if car.rest > 12.0 and _nearest(car.where, eye) > NEAREST and not _is_seen_by_any(car.where, eye):
		if watchers:
			_send_away(car)
		else:
			_start_afresh(car, eye)


## In the middle of a junction there is no lane near it: it goes on with the turn that it was making.
func _takes_up(car: Car, askew: float) -> bool:
	if not car.track or car.next.is_empty():
		return false
	var spot := car.track.locate(car.where + car.forward() * car.axle())
	var f := car.track.heading(spot.x)
	if absf(spot.y) > ASTRAY or absf(wrapf(car.yaw - atan2(f.x, -f.y), -PI, PI)) > askew:
		if car.joining and car.track != car.track_after: # or with the street after it
			var lane := car.next.slice(0, 3)
			car.track = car.track_after
			car.joining = false
			car.lane = lane
			_choose(car)
			return _takes_up(car, askew)
		return false
	car.u = spot.x
	car.d = spot.y
	car.loose = false
	car.rest = 0.0
	car.dazed = 0.0
	car.waited = 0.0
	car.yaw_rate = 0.0
	car.speed = 0.0
	car.pushy = 6.0
	return true


## Give every car a body and lamps.
func build(town: Town, beam_pattern: Texture2D) -> void:
	for i in cars.size():
		var car := cars[i]
		car.look = town.look_of(self, car.kind, CarKit.PAINTS[i % CarKit.PAINTS.size()], i / 9.0 + 0.05, beam_pattern, car.flashing)
		car.node = car.look.node
		if car.kind == CityBus.KIND:
			car.bus = BusLife.new(car, plan)
	draw()


func draw() -> void:
	for i in cars.size():
		var car := cars[i]
		car.node.visible = car.out and (i < awake or car.convoy != null)
		if not car.node.visible:
			continue
		if car.bus:
			car.bus.show(_others, _eye, KitEscort.clock)
		var bright := 2.4 if car.braking else 1.0
		var blinkers := 0.0
		if car.loose: # the amber ones only: were the red ones to flash too, so would your whole cabin when you are right behind
			blinkers = CarLook.BOTH if fmod(car.blink, 0.8) < 0.4 else 0.0
		elif car.bus:
			blinkers = car.bus.blinkers(KitEscort.clock)
		elif car.mood == Motorcade.RAMS: # about to ram somebody: it can be seen coming
			blinkers = CarLook.BOTH if fposmod(KitEscort.time(), 0.22) < 0.12 else 0.0
		car.look.show_at(plan.settle(Transform3D(Basis(Vector3.UP, -car.yaw), Vector3(car.where.x, 0.0, car.where.y)), car.level), bright, car.rolled, blinkers, NAN, car.where.distance_squared_to(_eye) < CLOSE * CLOSE)
