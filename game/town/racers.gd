class_name Racers
extends RefCounted
## The street racers of a town: who of them is out, whom they come past, and who chases whom. Sim ticks it,
## in a game on its own and on a server alike. In a game with others the players only hear about it.

signal news(person: Person, chase: Pursuit) # a chase began, went on or ended: see its state

const FIRST := [18.0, 40.0] # seconds until the first of them comes by
const NEXT := [55.0, 130.0] # and between two, not counting the time that one is around
const SOON := [8.0, 20.0] # and if the last one took another street before anybody met it
const NEAR := 230.0 # metres: that is around
const MEETS := 70.0
const TRIES := 80 # half seconds that it takes to meet somebody, or it goes home as well
const GOES := 260.0 # further away than this it goes home once nobody can see it
const HEARS := 42.0 # metres from which it answers a horn
const EDGE := 60.0 # metres into the haze where one may come out of it
const CRUISES := 21.0 # metres per second that it takes to be on its way, more or less
const WAY := [100.0, 600.0] # metres that it has to go until it meets them
const LOOKS := 2 # places it has a look at in one tick
const PAIRS := 0.3 # how often two of them come together
const BESIDE := 32.0 # metres between them then
const BACK := [[0.35, 0.14, 0.1, 0.24], [0.0, 0.11, 0.09, 0.13]] # silence, beep, silence, beep: "you are on", and "respect"
const HELLO := [0.3, 0.12] # and when it is not in the mood
const APART := 0.4 # seconds between two honks that count
const RESTS := 20.0 # seconds after a chase in which it only greets back
const MOST := 999 # chases that are counted


class Person:
	var car: FreeCar
	var facing := Vector2.ZERO # where they look, if that is known; otherwise straight ahead
	var beaten := PackedInt32Array() # how often, for everybody in the cast
	var chase: Pursuit
	var due := 0.0 # seconds until somebody comes by
	var busy := false # in a race of their own: nobody comes by, and nobody answers
	var elsewhere := Callable() # says whether their horn is meant for somebody else here
	var far_off := 0.0 # metres more from which they are heard: on a slow line things are not where they look
	var _honked := false
	var _since := 9.0 # seconds since they honked

	func looks() -> Vector2:
		return facing if facing else car.forward()


var plan: TownPlan
var sim: Sim: # held loosely: it holds us, and two that hold each other would keep the whole town in memory
	get:
		return _sim.get_ref()
var _sim: WeakRef
var roads: RacingRoads
var cast: Array[Racer] = []
var people: Array[Person] = []
var on := false: # events have the streets to themselves
	set(yes):
		on = yes
		for one in people:
			one.due = rng.randf_range(FIRST[0], FIRST[1])
		if not on:
			for racer in cast:
				_go_home(racer)
var rng := RandomNumberGenerator.new()
var _ticks := 0
var _away := {} # racer -> half seconds that nobody has seen it
var _met := {} # racer -> has it come past anybody yet?
var _last := -1 # who came by the last time
# Somebody is getting ready to come out:
var _next: Racer
var _for: Person
var _places := [] # where they could: [leg, metres along it, legs from there to the person]
var _place := []


func _init(for_sim: Sim, dice := 0) -> void:
	_sim = weakref(for_sim)
	plan = sim.plan
	roads = RacingRoads.new(plan)
	rng.seed = dice
	for i in Racer.CAST.size():
		var racer := Racer.new(plan, i, roads)
		racer.snow = sim.snow
		racer.traffic = sim.traffic
		cast.append(racer)


func add(car: FreeCar) -> Person:
	var one := Person.new()
	one.car = car
	one.beaten.resize(Racer.CAST.size())
	one.due = rng.randf_range(FIRST[0], FIRST[1])
	people.append(one)
	return one


func remove(one: Person) -> void:
	people.erase(one)
	if one == _for:
		_next = null
	one.chase = null


## Somebody races elsewhere now, or is back from it.
func busy(one: Person, now: bool) -> void:
	one.busy = now
	if now and one.chase:
		one.chase.state = Pursuit.OFF
		news.emit(one, one.chase)
		one.chase = null
	one.due = maxf(one.due, rng.randf_range(FIRST[0], FIRST[1]))


## How often somebody has beaten everybody in the cast, as they or a file say. That may be nonsense.
static func tallies(said: Variant) -> PackedInt32Array:
	var found := PackedInt32Array()
	found.resize(Racer.CAST.size())
	if said is Array or said is PackedInt32Array:
		for i in mini(found.size(), said.size()):
			var many: Variant = said[i]
			if many is int or (many is float and is_finite(many)):
				found[i] = clampi(int(clampf(many, 0.0, MOST)), 0, MOST)
	return found


func tick(dt: float) -> void:
	_ticks += 1
	roads.look()
	if not on:
		return
	for one in people:
		_listen(one, dt)
	for racer in cast:
		if not racer.out:
			continue
		_drive(racer, dt)
		if (_ticks + racer.who * 11) % 60 == 0:
			_see_off(racer)
	for one in people:
		if one.chase:
			_follow(one, dt)
	for racer in cast:
		racer.car.hit = 0.0
	_bring_out(dt)


# --- Chases ---------------------------------------------------------------------------

## Somebody touches the horn: is there a racer near who takes it up?
func _listen(one: Person, dt: float) -> void:
	one._since += dt
	var honks := one.car.signals & FreeCar.HORN != 0
	if honks and not one._honked and one._since > APART:
		one._since = 0.0
		if not one.busy and not (one.elsewhere.is_valid() and one.elsewhere.call()) and not _challenge(one):
			_wake(one)
	one._honked = honks


func _challenge(one: Person) -> bool:
	if one.chase:
		return true
	var best: Racer
	var least := HEARS + one.far_off
	for racer in cast:
		if racer.out and absf(racer.car.high - one.car.high) < 4.0:
			var far := racer.car.at().distance_to(one.car.at())
			if far < least and racer.line and (far < 15.0 or absf(racer.line.line.locate(one.car.at(), racer.u, 60.0).y) < 14.0):
				least = far
				best = racer
	if not best:
		return false
	if best.rests > 0.0:
		best.honk(HELLO)
		return true
	if not people.any(func(other: Person) -> bool: return other.chase and other.chase.racer == best):
		best.car.becomes(_engine_for(one.car.model.numbers, Pursuit.ENGINE))
	one.chase = Pursuit.new(best, one.car, one.beaten[best.who])
	best.mate = null
	best.honk(BACK[0], true)
	news.emit(one, one.chase)
	return true


## They have the engine of whoever chases them, or a weaker car would never win. One with its own numbers gets a little less:
## uphill a weak engine runs flat out, and then nothing is left of what they hold back for the chase (see Pursuit.SPARES).
## While they hunt they hold nothing back.
func _engine_for(numbers: Dictionary, share: float) -> Dictionary:
	if numbers.is_empty():
		return numbers
	var theirs := numbers.duplicate()
	theirs.TORQUE = numbers.get("TORQUE", CarModel.TORQUE) * share
	return theirs


## Somebody in the traffic may honk back.
func _wake(one: Person) -> void:
	if not sim.traffic or rng.randf() > 0.45:
		return
	for car in sim.traffic.cars:
		var to := car.where - one.car.at()
		if car.out and not car.convoy and car.honks <= 0.0 and to.length() < 24.0 and to.dot(one.car.forward()) > -3.0:
			car.honks = rng.randf_range(0.7, 1.3)
			return


func _follow(one: Person, dt: float) -> void:
	var chase := one.chase
	var was := chase.state
	chase.tick(dt, plan.cover)
	if chase.state == was:
		return
	if chase.state == Pursuit.PASSED:
		one.beaten[chase.racer.who] = mini(one.beaten[chase.racer.who] + 1, MOST)
		chase.racer.honk(BACK[1], true)
		for other in people: # they were after it too
			if other != one and other.chase and other.chase.racer == chase.racer:
				other.chase.state = Pursuit.TAKEN
				news.emit(other, other.chase)
				other.chase = null
	news.emit(one, chase)
	if chase.is_over():
		chase.racer.rests = RESTS
		one.chase = null
		one.due = rng.randf_range(NEXT[0], NEXT[1])


func _drive(racer: Racer, dt: float) -> void:
	var pace: float = Racer.CAST[racer.who].roams
	racer.rests = maxf(racer.rests - dt, 0.0)
	racer.pressed = 0.0
	racer.chased = false
	var prey: FreeCar
	var near := INF
	racer.hurries = not _met.get(racer, true) # until it is where somebody can see it
	if racer.hurries:
		pace = 1.0
	racer.hard = 0.0
	for one in people:
		if one.chase and one.chase.racer == racer:
			pace = maxf(one.chase.pace(dt), pace if racer.chased else 0.0)
			racer.pressed = maxf(racer.pressed, one.chase.pressure())
			racer.hard = maxf(racer.hard, float(one.chase.beaten) / Pursuit.MOST)
			racer.chased = true
			if one.chase.state == Pursuit.SHAKES and -one.chase.gap < near:
				near = -one.chase.gap
				prey = one.car
	if prey != racer.prey and racer.chased:
		racer.car.becomes(_engine_for((prey if prey else racer.prey).model.numbers, Pursuit.ENGINE_HUNTING if prey else Pursuit.ENGINE))
	racer.hunt(prey)
	if not racer.chased and racer.mate:
		var before := racer.mate.car.at() - racer.car.at()
		var far := before.length()
		if not racer.mate.out or racer.mate.chased or far > 150.0:
			racer.mate = null
		elif before.dot(racer.car.forward()) < -5.0: # past it: now the other one follows
			racer.mate.mate = racer
			racer.mate = null
		else:
			pace *= 1.12 if far > 14.0 else 1.05
	racer.pace = pace


# --- Coming and going -----------------------------------------------------------------

func _is_seen(there: Vector2) -> bool:
	return people.any(func(one: Person) -> bool: return sim.traffic.is_seen(there, one.car.at(), one.looks()))


func _nearest(there: Vector2) -> float:
	var found := INF
	for one in people:
		found = minf(found, there.distance_to(one.car.at()))
	return found


## Goes home when nobody has it around any more, or when it got stuck and nobody looks.
func _see_off(racer: Racer) -> void:
	var there := racer.car.at()
	racer.seen = _is_seen(there)
	if racer.chased:
		racer.gone = false
		return
	var far := _nearest(there)
	_met[racer] = _met.get(racer, false) or far < MEETS
	_away[racer] = _away.get(racer, 0) + 1 if far > GOES and not racer.seen else 0
	if _away[racer] > (5 if _met[racer] else TRIES) or far > sim.traffic.reach + EDGE * 2.0 or (racer.gone and not racer.seen):
		_go_home(racer)
		if not _met[racer]:
			for one in people:
				one.due = minf(one.due, rng.randf_range(SOON[0], SOON[1]))


func _go_home(racer: Racer) -> void:
	if racer == _next:
		_next = null
	for one in people:
		if one.chase and one.chase.racer == racer:
			one.chase.state = Pursuit.OFF
			news.emit(one, one.chase)
			one.chase = null
	if racer.out:
		racer.leave()
		sim.cars.erase(racer.car)
		sim.drivers.erase(racer)
	racer.leave()


func _bring_out(dt: float) -> void:
	if _next:
		_get_ready()
		return
	for one in people:
		if one.chase or one.busy or cast.any(func(racer: Racer) -> bool: return racer.out and racer.car.at().distance_to(one.car.at()) < NEAR):
			continue
		one.due -= dt
		if one.due > 0.0:
			continue
		one.due = 4.0 # again, if nothing comes of it
		var free := cast.filter(func(racer: Racer) -> bool: return not racer.out and racer.who != _last)
		if free and _find_places(one):
			_next = free[rng.randi() % free.size()]
			_for = one
			_place = []
			return


## All places from which one gets to where this person is or will be soon.
func _find_places(one: Person) -> bool:
	_places.clear()
	var here := roads.near(one.car.at(), one.car.forward())
	if here.is_empty():
		return false
	var speed := one.car.model.speed
	var goals := [] # [leg, least and most metres to it]
	if roads.worth[here[0] ^ 1] > 0.0:
		goals.append([here[0] ^ 1, WAY[0], WAY[1]]) # comes towards them
	if speed < 13.0:
		goals.append([here[0], WAY[0], WAY[1]]) # from behind
	else: # out of a side street in front of them
		var leg: int = here[0]
		var far: float = roads.length(leg) - here[1]
		for i in 3:
			var after := roads.next[leg]
			if after.is_empty():
				break
			var straight := after[0]
			for to in after:
				if absf(roads.turn(leg, to)) < absf(roads.turn(leg, straight)):
					straight = to
			goals.append([straight, maxf((far / speed - 7.0) * CRUISES, 60.0), minf((far / speed - 0.5) * CRUISES, WAY[1])])
			leg = straight
			far += roads.length(leg)
	_shuffle(goals)
	for goal: Array in goals:
		var ways := roads.towards(goal[0], goal[2])
		for leg: int in ways:
			var u := 10.0
			while leg != goal[0] and u < roads.length(leg) - 10.0:
				var far: float = ways[leg][0] + roads.length(leg) - u
				if far > goal[1] and far < goal[2]:
					_places.append([leg, u, ways])
				u += 24.0
		_shuffle(_places)
		if _places:
			return true
	return false


func _shuffle(what: Array) -> void:
	for i in range(what.size() - 1, 0, -1):
		var k := rng.randi() % (i + 1)
		var other: Variant = what[i]
		what[i] = what[k]
		what[k] = other


## A place out of everybody's sight, and then the line from there: a bit of work in each tick.
func _get_ready() -> void:
	if _place:
		var mate := _next.mate
		if mate and not mate.out:
			_next = null
		elif _next.ready_after(Racer.WORK * 3):
			var there := roads.at(_place[0], _place[1]) if not mate else mate.line.line.at(mate.u - BESIDE)
			var drives := _next._maker.made.line
			there = drives.at(drives.locate(there).x) # where it really will be: that may be some metres nearer to somebody
			_place = []
			if _is_free(there):
				_come(there)
			elif mate:
				_next = null
		return
	for i in LOOKS:
		if _places.is_empty():
			_next = null
			return
		var place: Array = _places.pop_back()
		if _is_free(roads.at(place[0], place[1])):
			_place = place
			var legs := PackedInt32Array([place[0]])
			while place[2][legs[-1]][1] >= 0:
				legs.append(place[2][legs[-1]][1])
			_next.mate = null
			_next.set_off_along(legs)
			return


func _is_free(there: Vector2) -> bool:
	var far := _nearest(there)
	if far < Traffic.NEAREST or far > sim.traffic.reach + EDGE:
		return false
	return not _is_seen(there) and not sim.traffic.cars.any(func(car: Traffic.Car) -> bool: return car.out and car.where.distance_squared_to(there) < 400.0) \
			and not sim.cars.any(func(car: FreeCar) -> bool: return car.at().distance_squared_to(there) < 400.0)


## One whose line is ready is on the streets from now on, here.
func enter(racer: Racer, there: Vector2) -> void:
	racer.appear(there)
	sim.cars.append(racer.car)
	sim.drivers.append(racer)
	_away[racer] = 0
	_met[racer] = false
	_last = racer.who


func _come(there: Vector2) -> void:
	enter(_next, there)
	_for.due = rng.randf_range(NEXT[0], NEXT[1])
	var first := _next
	_next = null
	if first.mate or rng.randf() > PAIRS:
		return
	for racer in cast:
		if not racer.out and racer.who != _last: # somebody comes along with it
			_next = racer
			racer.mate = first
			racer.set_off_along(first.way.duplicate())
			_place = [first.way[0], 0.0]
			return
