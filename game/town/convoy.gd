class_name Convoy
extends RefCounted
## A motorcade: a few cars close behind each other with their lights flashing, fast,
## stopping for no junction. The others pull over for it; it goes round whoever does not,
## and brakes where there is no way round. It belongs to one stretch of the map's
## "convoys" road, comes there now and then from out of everybody's sight, and past the
## end of the stretch goes on only as long as somebody could see it vanish.

const SIDEWAYS := 6.4 # metres per second squared it takes bends with
const HASTE := 1.16 # times the pace that a map gives it
const MASSES := {"long_saloon": 5200.0, "big_saloon": 2300.0, "box_offroader": 2600.0, "big_suv": 2700.0, "escort_van": 3000.0, "patrol_saloon": 1600.0, "patrol_suv": 2000.0, "low_coupe": 1500.0, "estate_dark": 1900.0, "box": 1950.0, "black_box": 2100.0, "long_car": 3200.0} # kilograms
const NEAR := 240.0 # it only comes when somebody is this near its road
const TOO_LATE := 60.0 # what it costs to go for the side of somebody that it cannot reach any more: it had better brake
const SLAMS := 10.5 # metres per second squared that they brake with when it gets tight
const SLANT := 0.3 # metres sideways for each metre ahead, when it is slow
const NIMBLE := 2.0 # and how many metres per second of that at most
const CREEP := 12.0 # seconds one of them stands nose to nose with somebody before it works its way round


## The road in one direction, with what a driver knows by heart about every point of it.
class Way:
	var track: Track
	var liked := PackedFloat32Array() # where to drive: metres to the right of the middle of the road
	var half := PackedFloat32Array()
	var pace := PackedFloat32Array()
	var from := 0.0 # the stretch it belongs to
	var to := 0.0

	func spot(u: float) -> int:
		return posmod(int(u / track.step), liked.size())

	func apart(u: float, before: float) -> float: # metres from `before` on to u
		return wrapf(u - before, -track.length * 0.5, track.length * 0.5) if track.closed else u - before

	func is_on(u: float) -> bool:
		return apart(u, from) > 0.0 and apart(to, u) > 0.0


var traffic: Traffic
var cars: Array[Traffic.Car] = []
var running := false
var ways: Array # of Way: one for each direction
var way: Way
var top := 31.0
var spacing := 14.0 # metres from one to the next when they set out
var gathers := 3.4 # metres per second squared
var brakes := 7.5
var every := [30.0, 90.0] # seconds between two of them, once somebody is near
var rng := RandomNumberGenerator.new()
var brushes := 0.72 # share of its top speed that it goes past somebody with who has pulled over
var wits := 2.5 # seconds that one which was hit stands before it drives on
var _wait := 0.0
var _trail := PackedFloat32Array() # where its first car drove, for those behind it
var _gone := {} # cars that were knocked out for good
var _unseen := 0.0
var _turn := 0


## All motorcades of a map share two of these.
static func ways_of(plan: TownPlan) -> Array:
	var told: Dictionary = plan.map.data.get("convoys", {})
	if not told:
		return []
	var stops: Array = told.way.map(GameMap.spot)
	var closed: bool = told.get("closed", false)
	var there := _known(plan, plan.route(stops, closed), told)
	var other: Array = stops.duplicate()
	other.reverse()
	var back := _known(plan, plan.route(other, closed), told)
	there.from = told.from
	there.to = told.to
	back.from = back.track.locate(there.track.at(there.to)).x
	back.to = back.track.locate(there.track.at(there.from)).x
	for one: Way in [there, back]:
		_pace(one, told.get("pace", 31.0) * HASTE, SIDEWAYS)
	return [there, back]


static func _known(plan: TownPlan, track: Track, _told: Dictionary) -> Way:
	var made := Way.new()
	made.track = track
	var raw := PackedFloat32Array()
	for i in track.points.size() - 1:
		var u := i * track.step
		var kind := plan.kind_at(track.at(u), track.level(u))
		made.half.append(kind.half if kind else 3.4)
		raw.append((float(kind.lanes[0]) * (1.0 if kind.one_way else 0.8)) if kind else 1.5)
	var n := raw.size()
	for i in n: # no jumps where one kind of road ends and the next begins
		var sum := 0.0
		for k in range(-10, 11):
			sum += raw[posmod(i + k, n) if track.closed else clampi(i + k, 0, n - 1)]
		made.liked.append(sum / 21.0)
	return made


## How fast each point can be driven, with room to brake before the next bend.
static func _pace(way_: Way, most: float, sideways: float) -> void:
	var track := way_.track
	var n := way_.liked.size()
	for i in n:
		var u := i * track.step
		var bend := absf(track.bend(u, 10.0))
		way_.pace.append(minf(most if way_.is_on(u) else most * 0.8, sqrt(sideways / maxf(bend, 0.001))))
	for i in range(n * 2 - 1, -1, -1):
		if track.closed or i < n - 1:
			way_.pace[i % n] = minf(way_.pace[i % n], sqrt(pow(way_.pace[(i + 1) % n], 2.0) + 2.0 * 3.2 * track.step))


func _init(on: Traffic, both_ways: Array, kinds: Array, told: Dictionary, dice: int) -> void:
	traffic = on
	ways = both_ways
	top = told.get("pace", top)
	every = told.get("every", every)
	rng.seed = dice
	_wait = rng.randf_range(6.0, 20.0)
	for kind: String in kinds:
		var car := Traffic.Car.new()
		car.convoy = self
		car.flashing = true
		traffic.dress_car(car, kind)
		cars.append(car)


func rest(seconds := -1.0) -> void:
	running = false
	_gone.clear()
	_wait = seconds if seconds >= 0.0 else rng.randf_range(every[0], every[1])
	for car in cars:
		traffic._send_away(car)


func tick(dt: float, others: Array, eye: Vector2) -> void:
	_turn += 1
	if not running:
		_wait -= dt
		if _wait < 0.0:
			_wait = 0.5
			_come(eye, others)
		return
	for k in cars.size():
		var car := cars[k]
		if not car.out:
			continue
		if car.loose:
			traffic.glide(car, dt)
			if car.rest > wits and not _gone.has(k):
				_back_in_line(k)
			elif car.rest > 9.0: # nobody wants to see the road blocked for good
				_back_in_line(k, PI)
			continue
		if (_turn + k * 3) % 12 == 0:
			_think(k, others)
		_drive(car, dt)
	if _turn % 30 == 0:
		_unseen = _unseen + 0.25 if _may_go(eye) else 0.0
		if _unseen > 1.0:
			rest()


# --- Coming and going ---------------------------------------------------------------

func _eyes(eye: Vector2) -> Array:
	return traffic.watchers.map(func(one: Array) -> Vector2: return one[0]) if traffic.watchers else [eye]


## Metres along the way of the place on its stretch that is nearest to p, or -1 if none is near.
static func nearest_on(way_: Way, p: Vector2, most := NEAR) -> float:
	var best := (most + 30.0) * (most + 30.0)
	var found := -1.0
	var u := way_.from
	var long := way_.apart(way_.to, way_.from)
	var gone := 0.0
	while gone < long:
		var away := way_.track.at(u + gone).distance_squared_to(p)
		if away < best:
			best = away
			found = u + gone
		gone += 40.0
	return way_.track.locate(p, fposmod(found, way_.track.length), 60.0).x if found >= 0.0 else -1.0


func _come(eye: Vector2, others: Array) -> void:
	var eyes := _eyes(eye)
	var first := rng.randi() % eyes.size()
	for k in eyes.size():
		var one: Vector2 = eyes[(first + k) % eyes.size()]
		var side := rng.randi() % ways.size()
		for turn in ways.size():
			way = ways[(side + turn) % ways.size()]
			var here := nearest_on(way, one)
			if here < 0.0 or traffic.has_twin_of(cars[0], one):
				continue
			if traffic.convoys.any(func(other: Convoy) -> bool: return other.running and not other is Ploughs and other.cars.any(func(car: Traffic.Car) -> bool: return car.out and car.where.distance_to(one) < traffic.reach * 2.0)):
				continue # one at a time, and that means its last car too
			var away := Traffic.NEAREST + 50.0
			while away < traffic.reach + 70.0:
				if way.apart(here - away, way.from) > -350.0 and _is_free(here - away, eye, others):
					_start(here - away)
					return
				away += 30.0


func _is_free(u: float, eye: Vector2, others: Array) -> bool:
	for k in cars.size():
		var p := _spot(k, u - k * spacing - cars[k].axle())
		if traffic._is_seen_by_any(p, eye) or traffic._nearest(p, eye) < Traffic.NEAREST:
			return false
		if traffic.cars.any(func(car: Traffic.Car) -> bool: return car.out and car.where.distance_squared_to(p) < 400.0):
			return false
		if others.any(func(other: FreeCar) -> bool: return other.at().distance_squared_to(p) < 3600.0):
			return false
	return true


func _spot(_k: int, u: float) -> Vector2:
	return way.track.at(u)


func _start(u: float) -> void:
	running = true
	_unseen = 0.0
	_gone.clear()
	_trail.resize(way.liked.size())
	_trail.fill(INF)
	for k in cars.size():
		var there := fposmod(u - k * spacing, way.track.length)
		_put(cars[k], there, way.liked[way.spot(there)])


func _put(car: Traffic.Car, u: float, d: float) -> void:
	car.u = u
	car.d = d
	car.sway = 0.0
	car.aside = d
	car.speed = way.pace[way.spot(u)]
	car.target = car.speed
	car.out = true
	car.loose = false
	car.rest = 0.0
	car.waited = 0.0
	car.yaw_rate = 0.0
	car.life = (car.life + 1) % 4
	var f := way.track.heading(u)
	car.yaw = atan2(f.x, -f.y)
	car.where = way.track.beside(u, d) - f * car.axle()
	car.velocity = f * car.speed
	car.level = way.track.level(u)
	car.high = traffic.plan.height(car.where, car.level)


## Would nobody miss it now? Either it is far beyond all sight, or it has passed everybody.
func _may_go(eye: Vector2) -> bool:
	for car in cars:
		if not car.out:
			continue
		var away := traffic._nearest(car.where, eye)
		if away > traffic.reach + 80.0:
			continue
		if away < Traffic.LEFT or traffic._is_seen_by_any(car.where, eye):
			return false
		if way.is_on(car.u) and _eyes(eye).any(func(one: Vector2) -> bool: return one.distance_to(car.where) < traffic.reach + 80.0 and (one - car.where).dot(car.velocity) > 0.0):
			return false # still on its way to somebody
	return true


## A car that was hit gathers its wits and hurries after the others, unless it faces the wrong way.
func _back_in_line(k: int, askew := 1.2) -> void:
	var car := cars[k]
	var u := way.track.locate(car.where, car.u, 60.0)
	var f := way.track.heading(u.x)
	if absf(wrapf(car.yaw - atan2(f.x, -f.y), -PI, PI)) > askew or absf(u.y) > way.half[way.spot(u.x)] + 1.0:
		_gone[k] = true
		return
	_gone.erase(k)
	var front := way.track.locate(car.where + car.forward() * car.axle(), u.x, 30.0)
	car.u = front.x
	car.d = front.y
	car.sway = 0.0
	car.loose = false
	car.rest = 0.0
	car.yaw_rate = 0.0
	car.speed = 0.0


# --- Driving ------------------------------------------------------------------------

func _drive(car: Traffic.Car, dt: float) -> void:
	car.press(car.target < car.speed - 0.6, dt)
	car.speed = move_toward(car.speed, car.target, ((SLAMS if car.slams else brakes) if car.target < car.speed else gathers) * dt)
	car.u = fposmod(car.u + car.speed * dt, way.track.length)
	car.rolled += car.speed * dt
	var hands := _hands(car)
	car.sway += ((car.aside - car.d) * hands.x - car.sway * hands.y) * dt
	var most := _sideways(car)
	car.sway = clampf(car.sway, -most, most)
	car.d += car.sway * dt
	var front := way.track.beside(car.u, car.d)
	var rear := car.where - car.forward() * car.axle()
	var line := (front - rear).normalized()
	car.yaw = atan2(line.x, -line.y)
	car.where = front - line * car.axle()
	car.velocity = line * car.speed
	if k_of(car) == _first():
		_trail[way.spot(car.u)] = car.d


## How it is steered: how hard towards where it wants to be, how calmly, and how many metres per second sideways at most.
func _hands(_car: Traffic.Car) -> Vector3:
	return Vector3(3.2, 3.4, 3.2)


## Metres per second that it can move sideways just now: at a walk it turns in sharply, fast it only leans over.
func _sideways(car: Traffic.Car) -> float:
	var most := _hands(car).z
	return minf(car.speed * 0.45 if car.waited > CREEP else maxf(car.speed * 0.13 * most / 3.2, minf(car.speed * SLANT, NIMBLE)), most)


func k_of(car: Traffic.Car) -> int:
	return cars.find(car)


## The one of its own cars that drives next in front of car k, or -1. They leave in the order of `cars`,
## but one that was hit may come back in behind the others.
func _before(k: int) -> int:
	var found := -1
	var least := INF
	for j in cars.size():
		if j == k or _is_away(j):
			continue
		var gap := way.apart(cars[j].u, cars[k].u)
		if (gap > 0.0 or (gap == 0.0 and j < k)) and gap < least:
			least = gap
			found = j
	return found


## Has this one no place in the line just now?
func _is_away(k: int) -> bool:
	return _gone.has(k) or not cars[k].out or cars[k].loose


func _first() -> int:
	for k in cars.size():
		if not _is_away(k) and _before(k) < 0:
			return k
	return 0


## Ten times a second: where across the road to drive, and how fast.
func _think(k: int, others: Array) -> void:
	var car := cars[k]
	var here := way.spot(car.u)
	var target := way.pace[here]
	var liked := way.liked[way.spot(car.u + car.speed * 0.6)]
	var before := _before(k)
	if before >= 0:
		if _trail[here] < INF:
			liked = _trail[way.spot(car.u + car.speed * 0.3)] if _trail[way.spot(car.u + car.speed * 0.3)] < INF else _trail[here]
		var gap := way.apart(cars[before].u, car.u) - car.half.x - cars[before].half.x
		target = minf(target + 5.0, cars[before].speed + (gap - 5.0 - car.speed * 0.32) * 0.55)
	else:
		for j in cars.size():
			if not _gone.has(j) and cars[j].out and way.apart(car.u, cars[j].u) > 60.0 + 16.0 * cars.size():
				target = minf(target, way.pace[here] * 0.75) # wait for those behind
	_steer(car, liked, target, others)


## Is somebody in the traffic in the way of this one of its cars?
func _minds(_car: Traffic.Car, other: Traffic.Car) -> bool:
	return other.convoy != self or other.loose


## As near to where it would like to drive, and to how fast, as those before it allow. `others` have a driver.
func _steer(car: Traffic.Car, liked: float, target: float, others: Array) -> void:
	var blocks := [] # [metres to it, right of the middle, its speed this way, half its width, half the road there, is it past their middle?]
	for other in traffic.cars:
		if other.out and other != car and _minds(car, other) and absf(other.high - car.high) < 4.0:
			_notice(blocks, car, other.where, other.velocity, other.half, other.forward(), true)
	for other: FreeCar in others:
		if absf(other.high - car.high) < 4.0:
			_notice(blocks, car, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward(), true)
	var shifts := maxf(minf(_sideways(car) * 0.7, 1.9), 0.05) # metres per second that it gets out of the way, from now until it is there
	var room := way.half[way.spot(car.u + car.speed)] - car.half.y - 0.25
	liked = clampf(liked, -room, room)
	var best := liked
	var nose := false # is there somebody right before it?
	if blocks:
		var least := INF
		var x := -room
		while x <= room + 0.2:
			var cost := absf(x - liked) + absf(x - car.d) * 0.4 + absf(x - car.aside) * (2.0 if car.waited > 2.0 else 0.4) # who squeezes past somebody does not change their mind
			for block: Array in blocks:
				var over: float = maxf(car.half.y + block[3] + 0.55 - absf(x - block[1]), absf(x) + car.half.y - block[4])
				if over > 0.0:
					cost += 4.0 + over * 7.0
				if (x - block[1]) * (car.d - block[1]) < 0.0 and absf(car.d - block[1]) > 0.3: # it would have to cross right before them
					if (car.half.y + block[3] + 0.3 + absf(car.d - block[1])) / shifts > block[0] / maxf(car.speed - block[2], 0.1):
						cost += TOO_LATE
			if cost < least:
				least = cost
				best = x
			x += 0.4
		for block: Array in blocks:
			if block[0] == 0.0: # level with them: no nearer than it is
				var off: float = car.d - block[1]
				var least_off: float = minf(car.half.y + block[3] + 0.3, absf(off))
				best = maxf(best, block[1] + least_off) if off > 0.0 else minf(best, block[1] - least_off)
		car.slams = false
		for block: Array in blocks:
			if block[5]:
				continue
			var need: float = car.half.y + block[3] + 0.3
			var closing: float = maxf(car.speed - block[2], 0.1)
			var stuck: bool = absf(best - block[1]) < need or absf(best) + car.half.y > block[4]
			if not stuck and absf(car.d - block[1]) < need: # is there time to get past it?
				stuck = (need - absf(car.d - block[1])) / shifts > block[0] / closing
			if stuck:
				var mine: float = block[0] * (minf(car.speed / closing, 1.0) if block[2] < -0.5 else 1.0) # who comes towards it uses up the rest
				target = minf(target, sqrt(pow(maxf(block[2], 0.0), 2.0) + 9.0 * maxf(mine - 5.0, 0.0)))
				nose = nose or block[0] < 6.0
				car.slams = car.slams or car.speed * car.speed - pow(maxf(block[2], 0.0), 2.0) > 2.0 * 6.0 * maxf(mine - 3.0, 0.5)
			elif absf(best - block[1]) < need + 0.5 or (absf(block[1]) < 2.5 and absf(block[2]) < 3.0 and block[0] > 0.0): # who stands in the middle leaves little choice, should somebody come
				target = minf(target, maxf(top * (brushes if absf(block[1]) > 2.5 else 0.66), block[2] + 6.0)) # past somebody, but not brushing by
	else:
		car.slams = false
	car.aside = best
	if car.waited > CREEP:
		car.waited += 0.1
		target = maxf(target, 1.0)
		if car.waited > CREEP + 8.0:
			car.waited = CREEP * 0.5
	else:
		car.waited = car.waited + 0.1 if nose and car.speed < 0.3 else 0.0
	car.target = maxf(target, 0.0)


## With `tail` it also minds whoever it is just leaving behind, until its tail is clear of them: before that it must not steer back in.
func _notice(blocks: Array, car: Traffic.Car, at: Vector2, moving: Vector2, half: Vector2, facing: Vector2, tail := false) -> void:
	var to := at - car.where
	var far := to.length()
	var ahead := to.dot(car.forward())
	if far > 150.0 or ahead < (-car.half.x - half.x - 1.0 if tail else 0.0):
		return
	var spot := way.track.locate(at, fposmod(car.u - car.axle() + (far * 0.95 if ahead > 0.0 else ahead), way.track.length), 24.0 + far * 0.2)
	if absf(spot.y) > way.half[way.spot(spot.x)] + half.y:
		return
	var pace := moving.dot(way.track.heading(spot.x))
	var askew := absf(facing.cross(way.track.heading(spot.x))) # who stands across the road takes more of it
	half = Vector2(half.x, half.y * sqrt(1.0 - minf(askew * askew, 1.0)) + half.x * askew)
	var gap := way.apart(spot.x, car.u) + car.axle() - car.half.x - half.x
	var past := gap < -half.x * 2.0 or ahead < 0.0
	if past and (not tail or pace > car.speed or gap < -2.0 * (half.x + car.half.x) - 0.5) or gap > 12.0 + maxf(car.speed - pace, 0.0) * 3.6 or (gap > 14.0 and pace > car.speed):
		return
	blocks.append([maxf(gap, 0.0), spot.y, pace, half.y, way.half[way.spot(spot.x)], past])


## For the others: does it want this car out of the way? True from well before it comes until its last car has passed.
func presses(car: Traffic.Car) -> bool:
	if not running:
		return false
	var first := cars[_first()]
	if not first.out or first.speed < 4.0:
		return false
	var to := car.where - first.where
	var f := first.forward()
	var along := to.dot(f)
	if along > 0.0:
		return along < 220.0 and absf(to.cross(f)) < 10.0 + along * 0.2
	for one in cars:
		if one.out and not one.loose and one.speed > 1.0: # one that got stuck needs the room they stand in
			to = car.where - one.where
			if absf(to.dot(one.forward())) < 26.0 and absf(to.cross(one.forward())) < 11.0:
				return true
	return false
