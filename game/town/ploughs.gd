class_name Ploughs
extends Convoy
## A pack of snow ploughs: orange trucks in a slanting line, each one lane further to the right and a
## truck's length behind the one before, so that every blade hands its snow on to the next and the last
## one pushes it over the kerb. They clear one whole direction of a road and are in the way of everybody
## behind them; a good driver slips through between two of them.
##
## Roads that the map calls clean see them often, the others now and then. They come and go out of
## everybody's sight, like a motorcade.

const GAP := 17.5 # metres from the middle of one truck to the next: as much air as truck between them
const TOP := 9.2 # metres per second
const BLADE := 1.68 # half the width of what one of them clears
const BENDS := 2.0 # metres per second squared they take bends with
const PATIENCE := 5.0 # seconds they stand behind a player before the blade moves him aside; far longer behind traffic, which drives on by itself


## A stretch of road in one direction, with its lanes.
class Round:
	extends Convoy.Way
	var lanes := [] # for each point: metres of each lane to the right of the middle, from the left one
	var stops := [] # [metres along, junction]
	var tight := PackedByteArray() # for each point: 1 where a bend is coming that takes them in single file
	var clean := false
	var last := [] # the [edge, way] it ends on

	## Where truck k drives: each in a lane of its own, and who has none left along the kerb.
	func lane(k: int, u: float) -> float:
		var sum := 0.0
		for i in range(-2, 3): # no jumps where a road gets wider or narrower
			var there := spot(clampf(u + i * 6.0, 0.0, track.length - 1.0))
			var here: Array = lanes[there]
			if not tight[there]:
				sum += here[k] if k < here.size() else maxf(here[-1], half[there] - BLADE - 0.4)
		return sum / 5.0

	func most(u: float, far: float) -> int: # trucks it takes, on the next so many metres
		var found := 2
		for i in range(spot(maxf(u, 0.0)), spot(minf(u + far, track.length - 1.0))):
			found = maxi(found, lanes[i].size())
		return found


var gap := GAP
var elsewhere := [240.0, 480.0] # seconds between two on roads that are not kept clean
var _rare := 0.0
var _many := 1 # how many of its trucks are out


# --- Where they drive ---------------------------------------------------------------

## Both directions of every road that is kept clean, each as long as it goes on.
static func rounds_of(plan: TownPlan) -> Array:
	var usual := plan.usual_snow()
	var found := []
	var known := {}
	for e in plan.edges.size():
		for w in 2:
			if known.has(Vector2i(e, w)) or not is_clean(plan, usual, e) or not _can_drive(plan, e, w):
				continue
			var made := round_through(plan, e, w, 6000.0)
			for one: Array in made[1]:
				known[Vector2i(one[0], one[1])] = true
			if made[0].to - made[0].from > 150.0:
				found.append(made[0])
	return found


static func _can_drive(plan: TownPlan, e: int, w: int) -> bool:
	var edge := plan.edges[e]
	if not edge.road.kind.traffic or edge.lanes[w].is_empty():
		return false
	var u := edge.from
	while u < edge.to: # a car turns on the spot there, a pack of trucks does not
		if absf(edge.road.track.bend(u, 8.0)) > 0.18:
			return false
		u += 4.0
	return true


static func is_clean(plan: TownPlan, usual: SnowUsual, e: int) -> bool:
	var edge := plan.edges[e]
	var r := plan.roads.find(edge.road)
	return usual.sorts[usual.first[r] + int((edge.from + edge.to) * 0.5 / edge.road.track.step)] & SnowUsual.CLEAN != 0


## The round that leads over an edge, straight on at every junction, and the [edge, way] pairs of it that
## are of the same sort. A clean road is followed to its end, and then on for as long as it takes to vanish.
static func round_through(plan: TownPlan, e: int, w: int, most: float) -> Array:
	var usual := plan.usual_snow()
	var clean := is_clean(plan, usual, e)
	var own := [[e, w]]
	var way := [[e, w]]
	var before := 0.0 # metres that are not of its own sort
	for back: bool in [true, false]:
		var long := plan.edges[e].length()
		var over := 0.0
		var here := [e, w]
		while long < most and over < 700.0:
			here = _beyond(plan, usual, here, back, clean)
			if here.is_empty():
				break
			var edge := plan.edges[here[0]]
			long += edge.length()
			if over > 0.0 or is_clean(plan, usual, here[0]) != clean or here in way: # or it goes round in a ring
				over += edge.length()
			else:
				own.append(here)
			if back:
				way.push_front(here)
				before = over
			else:
				way.append(here)
	var made := Round.new()
	var starts := []
	made.track = plan.trace(plan.line_along(way, false, starts))
	made.clean = clean
	made.last = way[-1]
	made.from = before
	var k := 0
	for i in made.track.points.size() - 1:
		while k < way.size() - 1 and i * made.track.step >= starts[k + 1]:
			k += 1
			var edge := plan.edges[way[k][0]]
			made.stops.append([starts[k], edge.a if way[k][1] == 0 else edge.b])
			if way[k] in own:
				made.to = starts[k + 1] if k < way.size() - 1 else made.track.length
		var kind := plan.edges[way[k][0]].road.kind
		made.lanes.append(kind.ways[way[k][1]])
		made.half.append(kind.half)
		made.liked.append(0.0)
	made.to = maxf(made.to, made.from + plan.edges[e].length())
	Convoy._pace(made, TOP, BENDS)
	made.tight.resize(made.lanes.size())
	for i in made.lanes.size():
		if absf(made.track.bend(i * made.track.step, 8.0)) > 1.0 / 14.0:
			for near in range(maxi(i - 22, 0), mini(i + 6, made.lanes.size())):
				made.tight[near] = 1
	return [made, own]


## The edge that goes on most nearly straight from this one, or comes to it from behind.
static func _beyond(plan: TownPlan, usual: SnowUsual, here: Array, back: bool, clean: bool) -> Array:
	var edge := plan.edges[here[0]]
	var first: bool = (here[1] == 0) == back # which end of it: where its road's metres begin?
	var junction := edge.a if first else edge.b
	if junction < 0:
		return []
	var turned := -1.0 if here[1] == 1 else 1.0
	var going := edge.road.track.heading(edge.from if first else edge.to) * turned
	var best := []
	var most := -0.2
	for arm: Array in plan.junctions[junction].arms:
		var w: int = 1 - arm[1] if back else arm[1]
		if arm[0] == here[0] or not _can_drive(plan, arm[0], w):
			continue
		var other := plan.edges[arm[0]]
		var straight := going.dot(other.road.track.heading(other.from if arm[1] == 0 else other.to) * (-1.0 if w == 1 else 1.0))
		if straight < -0.2:
			continue
		if straight > 0.4:
			straight += 0.8 * float(clean and is_clean(plan, usual, arm[0])) + 0.2 * float(other.road == edge.road)
		if straight > most:
			most = straight
			best = [arm[0], w]
	return best


# --- Coming and going ---------------------------------------------------------------

func _init(on: Traffic, rounds: Array, many: int, dice: int) -> void:
	var told: Dictionary = on.plan.map.data.get("snow", {})
	super(on, rounds, [], {"pace": TOP, "every": told.get("every", [30, 90])}, dice)
	elsewhere = told.get("elsewhere", elsewhere)
	_rare = rng.randf_range(elsewhere[0], elsewhere[1]) * 0.5
	spacing = gap
	gathers = 1.3
	brakes = 4.5
	for k in many:
		var car := Traffic.Car.new()
		car.convoy = self
		car.blade = BLADE
		traffic.dress_car(car, "truck")
		cars.append(car)


func tick(dt: float, others: Array, eye: Vector2) -> void:
	_rare -= dt
	super(dt, others, eye)
	if running and _turn % 120 == 0 and way.track.length - cars[0].u < 150.0:
		_go_on()


## Still in somebody's sight at the end of its round: it goes on along the road rather than stop there.
func _go_on() -> void:
	var next: Round = round_through(traffic.plan, way.last[0], way.last[1], 900.0)[0]
	var spots := []
	for k in _many:
		var spot := next.track.locate(way.track.beside(cars[k].u, cars[k].d), nearest_on(next, cars[k].where), 40.0)
		if absf(spot.y - cars[k].d) > 2.0:
			return # it came another way
		spots.append(spot)
	if next.track.length - spots[0].x < 200.0:
		return
	way = next
	_trail.resize(way.liked.size())
	for k in _many:
		cars[k].u = spots[k].x
		cars[k].d = spots[k].y


## Tries one player at a time, because looking for a place takes a while.
func _come(eye: Vector2, others: Array) -> void:
	_wait = 1.5
	var eyes := _eyes(eye)
	var i := rng.randi() % eyes.size()
	var one: Vector2 = eyes[i]
	if traffic.has_twin_of(cars[0], one):
		return
	var looking: Vector2 = traffic.watchers[i][1] if traffic.watchers else traffic.facing
	var side := rng.randi() % maxi(ways.size(), 1)
	var near := false
	for turn in ways.size():
		way = ways[(side + turn) % ways.size()]
		var here := nearest_on(way, one)
		if here >= 0.0:
			near = true
			if _set_out(here, looking, eye, others):
				return
	if not near and _rare < 0.0:
		_rare = 5.0
		var spot := traffic.plan.lane_at(one, looking)
		if spot and absf(spot[4]) < 100.0 and _can_drive(traffic.plan, spot[0], spot[1]):
			way = round_through(traffic.plan, spot[0], spot[1], 900.0)[0]
			if _set_out(nearest_on(way, one), looking, eye, others):
				_rare = rng.randf_range(elsewhere[0], elsewhere[1])


## Look for a place out of sight from where the pack meets somebody at `here` metres: before them, so that
## it is caught up with, or behind.
func _set_out(here: float, looking: Vector2, eye: Vector2, others: Array) -> bool:
	if here < 0.0:
		return false
	var before := 1.0 if way.track.heading(here).dot(looking) > 0.2 and rng.randf() < 0.8 else -1.0
	_many = mini(way.most(here, 1200.0), cars.size())
	for turn: float in [before, -before]:
		var away := Traffic.NEAREST + 40.0
		while away < traffic.reach + 75.0:
			var u := here + away * turn + (gap * (cars.size() - 1) if turn > 0.0 else 0.0)
			away += 25.0
			if u - gap * cars.size() < 5.0 or u > way.to - 60.0:
				continue
			var there := way.track.at(u)
			if traffic.convoys.any(func(other: Convoy) -> bool: return other != self and other is Ploughs and other.running and other.cars[0].where.distance_to(there) < (300.0 if mini(_many, other._many) > 2 else 1500.0)):
				continue # and where two of them would not get past each other, one at a time
			if _is_free(u, eye, others):
				_start(u)
				return true
	return false


func _spot(k: int, u: float) -> Vector2:
	return way.track.beside(u, way.lane(mini(k, _many - 1), u))


func _start(u: float) -> void:
	running = true
	_unseen = 0.0
	_gone.clear()
	_trail.resize(way.liked.size())
	_many = mini(way.most(u - gap * cars.size(), 1200.0), cars.size())
	for k in _many:
		var there := u - k * gap
		_put(cars[k], there, _on_road(there, way.lane(k, there), [0.0, 6.0, 14.0, 22.0, 32.0]))


## The same place across the road, or as far in as the road needs it: where two roads part there is less room than their kinds say.
func _on_road(u: float, aside: float, ahead: Array) -> float:
	for far: float in ahead:
		var over := traffic.plan.edge(way.track.beside(u + far, aside), way.track.level(u + far)) + BLADE + 0.1
		if over > 0.0:
			aside -= signf(aside) * minf(over, absf(aside))
	return aside


# --- Driving ------------------------------------------------------------------------

## Ten times a second: keep the lane and the place in the line, and stop for whoever stands there.
func _think(k: int, others: Array) -> void:
	var car := cars[k]
	var target: float = way.pace[way.spot(car.u)]
	var lead := _first()
	if k != lead:
		var late := way.apart(cars[lead].u, car.u) - (k - lead) * gap
		target = clampf(cars[lead].speed + late * 0.4, 0.0, TOP * 1.4)
	else:
		for j in range(k + 1, _many):
			if not _gone.has(j) and not cars[j].loose and way.apart(car.u, cars[j].u) > (j - k) * gap + 8.0:
				target = minf(target, TOP * 0.5) # wait for those behind
	target = minf(target, sqrt(3.0 * maxf(way.track.length - 8.0 - car.u, 0.0)))
	target = minf(target, _cross(car))
	# A motorcade gets past on the left; for everybody else the pack stays as it is.
	var pressed := traffic.convoys.any(func(one: Convoy) -> bool: return one.presses(car))
	car.aside = way.lane(99 if pressed else k, car.u + car.speed * 0.8)
	car.aside = _on_road(car.u, car.aside, [6.0, 14.0, 22.0, 32.0])
	var blocks := []
	var patient := [] # how fast its patience with each of them runs out
	for other in traffic.cars:
		if other.out and (other.loose or other.convoy != self or cars.find(other) < k) and other != car and absf(other.high - car.high) < 4.0:
			_notice(blocks, car, other.where, other.velocity, other.half, other.forward())
			patient.resize(blocks.size())
			if patient and patient[-1] == null: # who can still drive should do so by itself, and nobody pushes a minister
				patient[-1] = 0.03 if other.loose else (0.025 if not other.convoy else (0.008 if other.convoy != self else 0.0))
	for other: FreeCar in others:
		if absf(other.high - car.high) < 4.0:
			_notice(blocks, car, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward())
	var held := INF
	for i in blocks.size():
		var block: Array = blocks[i]
		var far: float = block[0]
		var there := clampf(way.lane(99 if pressed else k, car.u + far), car.d - far * 0.25, car.d + far * 0.25)
		if absf(block[1] - there) < BLADE + block[3]:
			held = minf(held, patient[i] if i < patient.size() else 0.1)
			target = minf(target, sqrt(pow(maxf(block[2], 0.0), 2.0) + 5.0 * maxf(block[0] - 3.0, 0.0)))
	if car.waited > PATIENCE:
		car.waited += 0.1
	else:
		car.waited = car.waited + held if car.speed < 0.4 and held < INF else 0.0
	if car.waited > PATIENCE: # now it creeps on, whatever stands there
		target = maxf(target, 2.2)
		if car.waited > PATIENCE + 3.0:
			car.waited = 0.0
	car.target = target


## The junction that comes next is taken like any driver takes it, only that the pack goes over it as one.
func _cross(car: Traffic.Car) -> float:
	for stop: Array in way.stops:
		var left: float = stop[0] - car.u
		if left > 12.0 + car.speed * car.speed / 5.0:
			break
		if left < -6.0:
			continue
		var others := traffic.crossings.on(stop[1]).filter(func(other: Traffic.Car) -> bool: return other.convoy != self)
		if others.is_empty():
			traffic.crossings.take(car, stop[1])
			continue
		traffic.crossings.announce(car, stop[1])
		if left > 6.0 and others.any(func(other: Traffic.Car) -> bool: return other.speed > 0.5):
			return sqrt(4.0 * (left - 6.0))
	return INF


## Nobody has to pull over for a plough.
func presses(_car: Traffic.Car) -> bool:
	return false
