class_name Racer
extends Rival
## Somebody who races through the town at night for the fun of it. Has no route: chooses the next streets
## while it drives, and works out the line through them a little at a time. Looks further ahead than a
## rival in an event, because it has to get through the traffic for hours. Grip and engine are those of
## every other car; what makes them different is how much of both they dare to use.

## The people one meets, always in the same car. They are known by their place in this list, also over the
## network, so add new ones at the end.
##   bends: share of the possible speed they take bends with      top: metres per second they dare
##   slips: how often a bend goes a bit wrong for them, 0 to 1    roams: how fast they go when nobody chases them, of all that
##   plate: from 1 on one of their own, see plate.gdshader
const CAST := [
	{"name": "Михалыч", "car": "tvaa2", "paint": Color.BLACK, "bends": 0.88, "top": 35.0, "slips": 0.10, "roams": 0.80, "horn": 0.84},
	{"name": "Лёха", "car": "ore", "paint": Color.BLACK, "bends": 0.965, "top": 42.0, "slips": 0.70, "roams": 0.90, "horn": 1.12, "plate": 1.0},
	{"name": "Витёк", "car": "tvaa", "paint": Color(0.018, 0.032, 0.095), "bends": 0.90, "top": 38.0, "slips": 0.25, "roams": 0.80, "horn": 1.0},
	{"name": "Толян", "car": "tvaaled", "paint": Color(0.34, 0.022, 0.012), "bends": 0.92, "top": 42.0, "slips": 0.30, "roams": 0.82, "horn": 0.94},
	{"name": "Серёга", "car": "ore9", "paint": Color.BLACK, "bends": 0.94, "top": 41.0, "slips": 0.12, "roams": 0.84, "horn": 1.05},
]
const SQUEEZE := -0.7 # metres from the edge of the road that the middle of the car may come
const AHEAD := 480.0 # metres of line below which it plans on
const KEEPS := 200.0 # metres ahead that stay as they are then
const BEHIND := 300.0 # and so many behind it, to see where a chaser is
const LEG := 700.0 # metres that it plans on
const WORK := 120 # of LineMaker, in each tick
# While it hunts somebody it drives where they drove: that way is there for sure, whatever they think of.
const TRAIL := 2.5 # metres between two places of theirs that it remembers
const NEAR_TRAIL := 14.0 # metres from which it joins their trail where they were last
const BEYOND := 260.0 # metres of road ahead of them that it expects them to take
const THINKS := 0.2 # seconds between two looks at where they are
const TOP_HUNTING := 42.0 # metres per second
const DIGS := 2.5 # seconds that it tries to get out of the snow, before it does what R does for a person
const CORNERS := 75.0 # metres before a junction in which it waits to see where they go
const ACROSS := 2.4 # metres per second that it moves sideways round others
const STRIP := 0.3 # metres from the snow: nearer than that is a bank that one does not drive over
const APART := 1.0 # metres higher or lower than its line: that is another road
const ROOM := 1.35 # metres from the middle of the car to the snow when it goes round somebody
const HALF := 0.1 # share of the oncoming half that its line may use
const ROAMS := 29.0 # metres per second at most while nobody chases it
const CHASED := 0.88 # of what its line allows while somebody chases it: it gets through the traffic better than it used to
const HUNTS := 0.96 # and while it hunts somebody, for the same reason
const SIGNALS := 0.5 # radians of a turn that it uses its indicators for

var who := 0 # in CAST
var roads: RacingRoads
var way := PackedInt32Array() # legs, see RacingRoads
var starts := [] # metres along the middle of the road where each begins
var turns := [] # [metres along the line, -1 left or 1 right] of every turn at a junction
var out := false # is it on the streets at all?
var seen := false # may somebody be looking?
var gone := false # it got stuck where nobody looks, and is better off somewhere else
var mate: Racer # the one that it is out with, and tries to pass
var chased := false # these are set by Racers
var prey: FreeCar # whom it hunts
var hurries := false
var pressed := 0.0 # how close somebody is on its tail, 0 to 1
var rests := 0.0 # seconds until it wants to be chased again
var hard := 0.0 # and how much harder it tries because they have beaten it, 0 to 1
var snow: Snow
var dice := RandomNumberGenerator.new()

var _trail := PackedVector2Array() # where they have been since, and up to now
var _road_on: Track # the middle of the road that they are on and what comes after it
var _road_leg := -1
var _prey_u := 0.0 # where on its line they are
var _looked := 0.0 # seconds since it found out
var _mistakes := {} # places of bends on it -> how it takes them, see _nerves
var _idle := 0.0 # seconds that it has hardly moved
var _follows := INF # how fast at most, behind somebody who may turn off any moment
var _turning := false # it turns round
var _keep := KEEPS
var _maker: LineMaker
var _starts_with: Array[Callable] = [] # what comes before the maker can work, one in each step: together they would take 3 ms
var _begins := 0.0 # metres along the middle of the road where its line does
var _afresh := false # that one has nothing to do with the one before
var _first := 0 # in `way`, what the new one begins with
var _from := 0.0 # where on its line the one that is being made begins
var _next_way: PackedInt32Array
var _route: Track # the middle of the road along it
var _next_starts := []
var _seen := Vector2(0.0, INF) # what it last decided about the others
var _look := false
var _across := 0.0 # metres that it is off the line
var _apart := false # on a road beside the line that lies higher or lower: there is a slope in between, and no way back
var stands_off := 0.0 # metres more that it leaves to somebody who stands: room to steer round them
var late := 0.7 # seconds to spare before somebody comes the other way
var keeps := 0.0 # metres off its line that it likes to drive
var exit := WayOut.new() # how it gets going again when it is stuck
var _was_held := false # by the snow
var _again := 0.0 # seconds until it looks for a way out once more
var _shy_now := INF # how fast at most, or it runs into somebody
var _close := false # somebody is right there: no cutting corners
var _tune: Array = [] # seconds of each beep and of the silence before it, for the horn
var _beep := 0.0
var _lights := false # flash with the horn
var _mute := false # or instead of it


func _init(plan: TownPlan, number: int, on: RacingRoads) -> void:
	super(FreeCar.new(plan), null, CAST[number].bends)
	who = number
	name = CAST[number].name
	roads = on
	dice.seed = 40 + number
	_wait = number / 150.0 # not all in the same tick


# --- The way --------------------------------------------------------------------------

## Begin to plan a drive along these legs and on from there. `ready_after` says when it is done.
func set_off_along(legs: PackedInt32Array) -> void:
	_afresh = true
	_plan(legs)


func _plan(legs: PackedInt32Array) -> void:
	var follows := mate.way.rfind(legs[-1]) if mate and mate.out else -1
	if follows >= 0 and follows < mate.way.size() - 1:
		legs.append_array(mate.way.slice(follows + 1))
	else:
		roads.wander(legs, LEG, dice)
	_next_way = legs
	_next_starts = []
	_maker = null
	_from = 0.0
	_starts_with = [_find_route, _begin_line]
	if not _afresh:
		_starts_with.append(_go_on)


func _find_route() -> void:
	_route = roads.line(_next_way, _next_starts)


func _begin_line() -> void:
	_maker = LineMaker.new(car.plan, _route, HALF)
	_maker.ground = snow


## From the line that it is driving on.
func _go_on() -> void:
	_from = maxf(u - BEHIND, 0.0)
	_maker.go_on_from(line.line, _from, u + _keep, maxf(_on_road(_from).x - starts[_first], 0.0))


## Works on the next line. True when that is there.
func ready_after(work: int) -> bool:
	if _starts_with:
		_starts_with.pop_front().call()
		return false
	return _maker.work(work) and _is_clear()


func _is_planning() -> bool:
	return _maker != null or not _starts_with.is_empty()


## Some corners are only open for those who keep to a lane: a line through the middle of them leads over an
## island. If the new one does, that corner is left out from now on, and it has to be made again.
func _is_clear() -> bool:
	var new := _maker.made.line
	for i in range(0 if _afresh else int((BEHIND + _keep + 60.0) / new.step), new.points.size()):
		if car.plan.edge(new.points[i], new.level(i * new.step)) < SQUEEZE:
			continue
		var road := _maker.made.track
		var there := road.locate(new.points[i], _maker.begins + i * new.step * road.length / (new.length + _maker.begins), 90.0).x
		var leg := 0
		while leg < _next_way.size() - 1 and _next_starts[leg + 1] < there:
			leg += 1
		if leg < _next_way.size() - 1 and _next_starts[leg + 1] - there < minf(45.0, there - _next_starts[leg]):
			leg += 1 # just before the corner
		if leg == 0:
			return true # it is there already, and has to get through
		if absf(there - _next_starts[leg]) < 45.0:
			roads.forget(_next_way[leg - 1], _next_way[leg])
		else:
			roads.shut(_next_way[leg])
		while leg > 1 and roads.next[_next_way[leg - 1]].is_empty():
			leg -= 1
		_plan(_next_way.slice(0, leg))
		return false
	return true


## Now it is there, at the place on its line that is nearest to this one.
func appear(there: Vector2) -> void:
	_take()
	_afresh = false
	u = line.line.locate(there).x
	var at := line.line.at(u)
	car.place(at, line.line.heading(u), minf(line.speed_at(u) * 0.6, 20.0), line.line.level(u))
	car.signals = 0
	aside = 0.0
	stuck = 0.0
	backing = 0.0
	lost_for = 0.0
	_furthest = -INF
	_tries = 0
	_tune = []
	_seen = Vector2(0.0, INF)
	gone = false
	out = true


func leave() -> void:
	out = false
	mate = null
	prey = null
	_turning = false
	chased = false
	rests = 0.0
	_maker = null
	_starts_with = []
	line = null
	way = PackedInt32Array()


## Knows the way as well as this other one does.
func see_with(other: Racer) -> void:
	_maker = null # whatever it was planning began on another line
	_starts_with = []
	line = other.line
	way = other.way
	starts = other.starts
	turns = other.turns
	_begins = other._begins


func _take() -> void:
	line = _maker.made
	_begins = _maker.begins
	way = _next_way
	starts = _next_starts
	_maker = null
	turns = []
	var before := 0.0 # metres along the line, and along the road
	var there := _begins
	for i in range(1, way.size()):
		if starts[i] > _begins:
			before = line.line.locate(line.track.at(starts[i]), before + starts[i] - there, 50.0).x
			there = starts[i]
			var turn := roads.turn(way[i - 1], way[i])
			if absf(turn) > SIGNALS:
				turns.append([before, signf(turn)])


## Where a place on its line is on the middle of the road.
func _on_road(at_u: float) -> Vector2:
	return line.track.locate(line.line.at(at_u), _begins + at_u * line.track.length / (line.line.length + _begins), 90.0)


## Keeps the line long enough, a bit of work at a time.
func _plan_on() -> void:
	if _is_planning():
		if ready_after(WORK * 4 if _afresh else WORK):
			_take()
			u = line.line.locate(car.at(), -1.0 if _afresh else maxf(u - _from, 0.0), 60.0).x
			_furthest = -INF
			_afresh = false
			if line.line.length - u < 60.0: # it turned out to lead nowhere
				gone = not seen
				if seen:
					set_off_along(PackedInt32Array([way[-1] ^ 1]))
	elif way.is_empty(): # after a hunt it may stand where no street is
		gone = not start_over() and not seen
	elif line.line.length - u < AHEAD:
		_keep = KEEPS
		_go_on_along(_on_road(u).x)


## Another line that begins with a bit of this one. `legs` come after the first `many` of its way, or all of it.
func _go_on_along(here: float, many := -1, legs := PackedInt32Array()) -> void:
	_first = 0
	while _first < way.size() - 1 and starts[_first + 1] < here - BEHIND - 20.0:
		_first += 1
	_plan(way.slice(_first, many if many >= 0 else way.size()) + legs)


# --- The hunt -------------------------------------------------------------------------

## Goes after somebody from now on, or after nobody any more.
func hunt(whom: FreeCar) -> void:
	if whom == prey or not out:
		return
	prey = whom
	_trail.clear()
	_mistakes.clear()
	_turning = false
	_follows = INF
	_road_leg = -1
	if not prey:
		start_over()
		return
	_maker = null
	_starts_with = []
	_afresh = false
	mate = null
	var spot := line.line.locate(prey.at(), u + prey.at().distance_to(car.at()), 60.0)
	if absf(spot.y) < 16.0 and spot.x > u: # from here to where they are now: the way it was going to take anyway
		var x := maxf(u - 15.0, 0.0)
		while x < spot.x - 4.0:
			_trail.append(line.line.at(x))
			x += TRAIL
	else:
		_trail.append(car.at() - car.forward() * 12.0)
		_trail.append(car.at())
	_trail.append(prey.at())
	_look_after_them()


func _hunt(dt: float) -> void:
	if prey.at().distance_to(_trail[-1]) > TRAIL:
		_trail.append(prey.at())
	_looked += dt
	if _looked > THINKS:
		_look_after_them()
	_idle = _idle + dt if car.model.speed < 2.0 and car.wait <= 0.0 and prey.at().distance_to(car.at()) > 25.0 else 0.0
	if _idle > DIGS and not seen:
		lost_for = Sim.PATIENCE + 1.0 # see put_back


## How many metres ahead of it they are, along their trail. Less than 0 if it is past them.
func to_prey() -> float:
	return _prey_u + prey.model.speed * _looked - u


## The line of the hunt: their trail from here on, and then the road that they will probably take.
func _look_after_them() -> void:
	_looked = 0.0
	var here := car.at()
	var joins := 0
	var least := INF
	for i in range(_trail.size() - 1, -1, -1):
		var far := _trail[i].distance_to(here)
		if far < NEAR_TRAIL and _is_open(here, _trail[i]):
			joins = i # where they were last: no need to go round the block after them
			break
		if far < least:
			least = far
			joins = i
	var from := joins # and a bit of it that lies behind, unless they came back from there
	var then_on := _trail[joins + 1] - _trail[joins] if joins < _trail.size() - 1 else prey.forward()
	while from > maxi(joins - 8, 0) and (_trail[from] - _trail[from - 1]).dot(then_on) > 0.0:
		then_on = _trail[from] - _trail[from - 1]
		from -= 1
	_trail = _trail.slice(from)
	var points := _trail.duplicate()
	if points[-1].distance_to(prey.at()) > 0.5:
		points.append(prey.at())
	for k in 3: # nobody has to copy their wobbling
		for i in range(1, points.size() - 1):
			points[i] = (points[i - 1] + points[i] * 2.0 + points[i + 1]) * 0.25
	for i in points.size():
		var deep := car.plan.edge(points[i], car.level) + 1.4
		if deep > 0.0 and deep < 3.0:
			points[i] -= car.plan.outward(points[i], car.level) * deep
	var theirs := Track.even(points, false, 3.0).length if points.size() > 1 else 0.0
	_expect(points)
	var found := Line.new()
	found.line = car.plan.trace(Track.even(points, false, 3.0), car.level)
	found.track = found.line
	_hold_back(found)
	line = found
	_begins = 0.0
	way = PackedInt32Array()
	starts = []
	u = line.line.locate(here, 20.0, 45.0).x
	_prey_u = theirs
	_furthest = -INF
	_mark_bends()


## Is there only road between two places?
func _is_open(a: Vector2, b: Vector2) -> bool:
	for i in range(1, 4):
		if car.plan.edge(a.lerp(b, i * 0.25), car.level) > -0.6:
			return false
	return true


## The road beyond them, as far as one can guess. And how fast to come up behind them where they may turn off.
func _expect(points: PackedVector2Array) -> void:
	_follows = INF
	var at := prey.at()
	var there := roads.near(at, prey.forward())
	if there.is_empty():
		return
	if there[0] != _road_leg:
		_road_leg = there[0]
		var legs := PackedInt32Array([_road_leg])
		roads.straight_on(legs, BEYOND)
		_road_on = roads.line(legs, [])
	var spot := _road_on.locate(at, there[1], 60.0)
	if absf(spot.y) > 14.0 or _road_on.heading(spot.x).dot(prey.forward()) < 0.3: # in a yard, or across the road
		points.append(at + prey.forward() * 6.0)
		return
	var x := spot.x + 9.0
	while x < minf(spot.x + BEYOND, _road_on.length):
		points.append(_road_on.beside(x, clampf(spot.y, -3.5, 3.5)))
		x += 6.0
	if (roads.length(_road_leg) - there[1] < CORNERS or there[1] < 12.0) and (at - car.at()).dot(car.forward()) > 0.0:
		_follows = sqrt(pow(prey.model.speed + 2.0, 2.0) + 9.0 * maxf(at.distance_to(car.at()) - 7.0, 0.0))


## How fast each part of a line can be taken, as LineMaker does it for the others.
func _hold_back(on: Line) -> void:
	var track := on.line
	var many := track.points.size() - 1
	on.speeds.resize(many)
	for i in many:
		var at_u := i * track.step
		var bends := absf(track.bend(at_u, 9.0))
		if bends < 0.008: # at that speed nobody follows every wobble of theirs
			bends = minf(bends, absf(track.bend(at_u, 32.0)))
		on.speeds[i] = minf(TOP, sqrt(snow.grip(track.points[i], track.level(at_u)) * 9.81 * HOLDS / maxf(bends, 0.0004)))
	for i in range(many - 2, -1, -1):
		on.speeds[i] = minf(on.speeds[i], sqrt(on.speeds[i + 1] * on.speeds[i + 1] + 2.0 * STOPS * track.step))


## The corners on it, for the mistakes it makes there.
func _mark_bends() -> void:
	turns = []
	var x := maxf(u - 6.0, 0.0)
	while x < minf(line.line.length - 20.0, u + 90.0):
		var turn := line.line.heading(x).angle_to(line.line.heading(x + 18.0))
		if absf(turn) > SIGNALS:
			var place := Vector2i((line.line.at(x + 9.0) / 24.0).floor())
			if not _mistakes.has(place):
				_mistakes[place] = _takes_it()
			turns.append([x + 9.0, signf(turn), _mistakes[place]])
			x += 24.0
		x += 4.0


## Is it still pointing the other way? Then with the handbrake, and slowly.
func _swing_round() -> void:
	_turning = prey != null and car.forward().dot(line.line.heading(u)) < (0.4 if _turning else -0.4)
	if not _turning:
		return
	var way_on := line.line.heading(u)
	if car.model.speed > 5.0 and car.model.speed < 16.0 and car.model.vx > 0.0:
		car.handbrake = true
		car.gas = 0.0
		car.brakes = 0.0
		car.steer = signf(car.forward().angle_to(way_on)) if absf(car.model.yaw_rate) < 0.4 else signf(car.model.yaw_rate)


## Far off its line, or stuck: a new one from here, as soon as it is made. False if there is no road that way.
func start_over() -> bool:
	var spot := roads.leg_at(car.at(), car.forward(), car.level)
	if spot.is_empty() or roads.worth[spot[0]] == 0.0:
		return false
	set_off_along(PackedInt32Array([spot[0]]))
	return true


# --- Driving --------------------------------------------------------------------------

func think(dt: float, others: Array[FreeCar]) -> void:
	if prey:
		_hunt(dt)
	else:
		_plan_on()
	_signal(dt)
	super(dt, others)
	_swing_round()
	_get_out(dt, others)


## Nobody stands with the nose against something for long: whoever gets nowhere looks for a way round it, backs off with
## the wheel turned, and drives on past it.
func _get_out(dt: float, others: Array[FreeCar]) -> void:
	backing = 0.0 # what a rival does without looking
	stuck = 0.0
	var idles := car.held or car.wait > 0.0 or done or _turning
	if idles:
		exit.reset()
		_was_held = false
		return
	if car.bank.held: # it has to rock free first
		exit.busy = false
		_was_held = true
		return
	exit.watch(dt, car, false)
	exit.patience = _patience()
	if exit.busy:
		if not exit.drive(dt, car, line.line, u, traffic, others):
			_again = 0.0
		return
	_again -= dt
	if _was_held or exit.since > exit.patience and _again <= 0.0:
		_was_held = false
		_again = 0.4
		if exit.look(car, line.line, u, traffic, others):
			exit.drive(dt, car, line.line, u, traffic, others)


## How long it waits before it looks for a way round.
func _patience() -> float:
	return exit.patience


func _allowed(speed: float) -> float:
	var rest := maxf(line.line.length - u - 6.0, 0.0) # as long as it does not know how to go on
	if _turning:
		return 7.0
	var dares := super(speed)
	if prey: # on a straight everybody puts their foot down, and a long bend is wide enough to cut it a bit
		var could := line.speed_at(u + speed * 0.12)
		dares = minf(lerpf(dares, could * pace * 1.1, smoothstep(24.0, 34.0, could)), _follows) * HUNTS
	elif chased:
		dares *= CHASED
	return minf(minf(dares * _nerves(), TOP_HUNTING if prey else CAST[who].top if chased or hurries else ROAMS), sqrt((10.0 if prey else 7.0) * rest))


## Now and then it gets a corner wrong, and more often with somebody on its tail: it brakes too late and
## goes wide, or too early. Decided once for each corner.
func _nerves() -> float:
	for turn: Array in turns:
		var to := _on(turn[0])
		if to > -5.0 and to < 70.0:
			if turn.size() == 2:
				turn.append(_takes_it())
			return turn[2]
	return 1.0


func _takes_it() -> float:
	var often: float = CAST[who].slips * (0.35 + pressed) * (1.0 - hard * 0.4)
	return (1.14 if dice.randf() < 0.5 else 0.80) if dice.randf() < often else 1.0


## Heads a bit further aside than it wants to be as long as it is not there yet.
func _goal(reach: float) -> Vector2:
	var want := aside
	aside += clampf((aside - _across) * 0.7, -1.2, 1.2)
	var to := super(maxf(reach * 0.7, 6.0) if _close else reach)
	aside = want
	return to


## Nobody may see how it gets back on the road. If somebody is looking it tries again by itself.
func put_back(sim: Sim) -> void:
	lost_for = 0.0
	_idle = 0.0
	if prey and not seen:
		super(sim)
		car.wait = FreeCar.DUG_OUT # the same as it costs a person
	elif not seen:
		gone = true
	elif not _is_planning():
		start_over()


## Where everybody ahead will be by the time it gets there, and the way through them that stays clear for longest.
func _look_out(others: Array[FreeCar]) -> Vector2:
	_across = line.line.locate(car.at(), u, 20.0).y
	var apart := absf(_across) > 4.5 and absf(car.plan.height(line.line.at(u), car.level) - car.high) > APART
	if apart and not _apart:
		aside = _across
	_apart = apart
	_look = not _look
	if not _look:
		return _seen
	_close = false
	if _is_behind_ploughs():
		_seen = _slip(others)
		return _seen
	var speed := car.model.speed
	var blocks := []
	var reach := 40.0 + speed * 5.0
	var shy := INF
	for other in traffic.near(car.at(), reach):
		if _is_level(other.where, other.high):
			_notice(blocks, other.where, _where_to(other), other.half, other.forward())
			shy = minf(shy, _shy(other.where, other.velocity, other.half, other.forward()))
	for other in others:
		if other != car and other.at().distance_squared_to(car.at()) < reach * reach and _is_level(other.at(), other.high):
			_notice(blocks, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward())
			shy = minf(shy, _shy(other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward()))
	_seen = Vector2(keeps if keeps and plan_room(u + 6.0 + speed * 0.5, keeps) > ROOM + 0.3 and plan_room(u + 12.0 + speed * 1.2, keeps) > ROOM + 0.3 else 0.0, INF) if blocks.is_empty() and not _apart else _through(blocks, speed)
	_seen.y = minf(_seen.y, shy)
	_shy_now = shy
	return _seen


## It looks so far ahead that they may be well up a hill.
func _is_level(there: Vector2, high: float) -> bool:
	return absf(high - car.high) < 3.0 + 0.1 * there.distance_to(car.at())


## Back in lane as quickly as out of it: somebody may be coming.
func _sideways(_want: float) -> float:
	return 2.0 if _seen.y == INF and not _close else 4.5


## How somebody in the traffic will move until they meet: along their lane, and round the corner if they turn.
func _where_to(other: Traffic.Car) -> Vector2:
	if other.loose: # slides to a stop
		var until := clampf(other.where.distance_to(car.at()) / maxf((car.model.velocity() - other.velocity).length(), 6.0), 0.2, 4.0)
		return other.velocity * minf(other.velocity.length() / (2.0 * 3.6 * until), maxf(1.0 - 1.8 * until / maxf(other.velocity.length(), 0.1), 0.5))
	if other.loose or other.convoy or other.speed < 1.0 or not (other.joining or other.ends() - other.u < 30.0):
		return other.velocity
	var when := clampf(other.where.distance_to(car.at()) / maxf((car.model.velocity() - other.velocity).length(), 6.0), 0.6, 2.5)
	return (other.ahead_at(maxf(other.speed, 4.0) * when) - other.where) / when


## How many metres further along its line a place on it is. A line that runs in a circle begins again at 0.
func _on(there: float) -> float:
	var long := line.line.length
	return wrapf(there - u, -long * 0.5, long * 0.5) if line.line.closed else there - u


## How somebody is in the way: metres on, metres off the line, how fast along it and across, how near one may come,
## and whether there is a way past them at all: before the next corner, on the left, on the right.
func _notice(blocks: Array, there: Vector2, moving: Vector2, half: Vector2, facing: Vector2) -> void:
	var to := (there - car.at()).dot(car.forward())
	if to < -14.0:
		return
	var spot := line.line.locate(there, maxf(u + to, 0.0), 40.0)
	var along := line.line.heading(spot.x)
	var across := Track.right_of(along)
	var side := moving.dot(across)
	if absf(spot.y) > 9.0 and absf(spot.y - _across) > 5.0 and absf(spot.y + side * clampf(to / maxf(car.model.speed, 5.0), 0.5, 2.5)) > 6.0: # another road, and does not come here
		return
	var askew := absf(facing.dot(across))
	var long := lerpf(half.x, half.y, askew) + Bump.HALF_LONG
	var wide := half.y * sqrt(1.0 - minf(askew * askew, 1.0)) + half.x * askew + Bump.HALF_WIDE
	var on := _on(spot.x)
	var pace_of_it := moving.dot(along)
	var stays := 0.0 # behind it: they get to the next corner before it could be past
	if pace_of_it > 1.0 and on > 0.0:
		for turn: Array in turns:
			var to_turn := _on(turn[0])
			if to_turn > 4.0:
				var takes := (on + long) / maxf(car.model.speed - pace_of_it, 1.5)
				stays = float(to_turn < 90.0 and takes * maxf(car.model.speed, pace_of_it) > to_turn - 8.0)
				break
	var left := 1.0
	var right := 1.0
	if absf(pace_of_it) < 3.0 and on > 0.0: # the road may be narrower there than here
		left = float(plan_room(spot.x, spot.y - wide - 0.35) > ROOM)
		right = float(plan_room(spot.x, spot.y + wide + 0.35) > ROOM)
	blocks.append(PackedFloat32Array([on, spot.y, pace_of_it, side if absf(side) > 0.7 else 0.0, long, wide, stays, left, right]))


func _through(blocks: Array, speed: float) -> Vector2:
	const SEES_ON := 5.0 # seconds
	var near := u + 6.0 + speed * 0.5
	var far := u + 12.0 + speed * 1.2
	var kind := car.plan.kind_at(line.line.at(far), car.level)
	var middle := 0.0 if kind.one_way else 1.5 if prey else _on_road(far).y # how far right of it the line runs
	var blind := clampf(absf(line.line.heading(u + 10.0).angle_to(line.line.heading(u + 75.0))) * 1.2, 0.0, 1.0)
	var wish := clampf(_allowed(speed), 6.0, speed + 7.0) # it would be faster without them
	var best := Vector2(_across if _apart else aside, INF)
	var most := -INF
	var rooms := PackedFloat32Array()
	var base := _across if _apart else 0.0
	for i in range(-16, 17):
		rooms.append(minf(plan_room(near, base + i * 0.7), plan_room(far, base + i * 0.7)))
	var reach := _reach(rooms, 0.7)
	for i in range(-16, 17):
		var x := base + i * 0.7
		if (_apart or absf(x) > 0.1) and (rooms[i + 16] < ROOM or i < reach.x or i > reach.y):
			continue
		var clear := SEES_ON
		var allowed := INF
		var comes := INF # seconds until it meets somebody there
		var passes := 0.0 # and until it is past everybody that it passes there
		for block: PackedFloat32Array in blocks:
			if block[0] < -block[4]: # behind it
				continue
			var gap := block[0] - block[4] - 1.0
			var wide := block[5] + 0.35 + 0.02 * maxf(-block[2], 0.0) # more room for who comes fast: motorcades keep to the middle
			if gap <= 0.0:
				_close = true
				var free := absf(x - block[1]) > wide and (x - block[1]) * (_across - block[1]) > 0.0 # and not on the other side of them
				if block[0] > block[4] - 0.8 and absf(_across - block[1]) < wide - 0.3: # its nose is at their tail
					clear = minf(clear, 2.0 if free else 0.5)
					allowed = minf(allowed, maxf(block[2] - 1.5, 0.0))
				elif not free: # beside it
					clear = minf(clear, 0.0 if absf(x - block[1]) <= absf(_across - block[1]) or (x - block[1]) * (_across - block[1]) < 0.0 else 1.5)
					if clear == 0.0:
						allowed = minf(allowed, maxf(block[2] - 1.0, 1.0 if absf(_across - block[1]) < wide - 0.3 else 4.5)) # past a mirror one need not creep
				continue
			var closing := maxf(wish - block[2], 0.4)
			var from := gap / closing
			if from > SEES_ON:
				continue
			var then_at := block[1] + block[3] * from
			var last_at := block[1] + block[3] * minf((block[0] + block[4]) / closing, 6.0)
			var low := minf(then_at, last_at) - wide if block[7] else -INF
			var high := maxf(then_at, last_at) + wide if block[8] else INF
			var meets := gap * minf(speed / closing, 1.0) if block[2] < 0.0 else gap # who comes towards it uses up the rest
			var behind := _up_to(maxf(block[2], 0.0), meets)
			if x > low and x < high or block[6] > 0.0:
				clear = minf(clear, from)
				if block[2] < -1.0:
					comes = minf(comes, from)
				allowed = minf(allowed, behind)
				continue
			var there := move_toward(_across, x, from * ACROSS)
			if there > low and there < high: # it takes longer to get over there
				var takes := ((low - _across) if x <= low else (_across - high)) / -ACROSS
				clear = minf(clear, SEES_ON - 0.4 - takes * 0.3)
				allowed = minf(allowed, maxf(gap / maxf(takes, 0.1) + block[2], minf(behind, 2.0)))
			if block[2] > -1.0:
				passes = maxf(passes, (gap + block[4] * 2.0 + 3.0) / closing)
		if comes < passes + late:
			clear = minf(clear, 0.3) # better behind them
		var worth := clear - absf(x - _seen.x) * 0.16 - absf(x - keeps) * 0.07 - maxf(absf(x - base) - 4.0, 0.0) * 0.25 # so far off it cannot be sure of the road
		if not kind.one_way and middle + x < 0.7:
			worth -= 0.25 + 1.6 * blind # who knows who comes round there
		if worth > most:
			most = worth
			best = Vector2(x, allowed)
	return best


## How far to both sides it gets from where it is without crossing snow: beyond a strip of it lies another road, where
## nobody stands in the way, but it is not the way. `rooms` are metres to the snow, for every `step` metres across.
func _reach(rooms: PackedFloat32Array, step: float) -> Vector2i:
	var half := rooms.size() / 2
	var from := 0 if _apart else clampi(roundi(_across / step), -half, half)
	var low := from
	while low > -half and rooms[low - 1 + half] > STRIP:
		low -= 1
	var high := from
	while high < half and rooms[high + 1 + half] > STRIP:
		high += 1
	return Vector2i(low, high) if _apart or low <= 0 and high >= 0 else Vector2i(-half, half) # it is over there already, and has to come back


## The speed to come up behind somebody with, so many metres from their tail.
func _up_to(theirs: float, gap: float) -> float:
	var spare := gap - 1.5 - theirs * 0.4 - stands_off * (1.0 - smoothstep(0.5, 3.0, theirs))
	return sqrt(theirs * theirs + (9.6 if chased else 7.2) * spare) if spare > 0.0 else maxf(theirs + spare, 0.0)


## Whatever it had in mind: is it about to run into somebody? Then so fast at most.
func _shy(there: Vector2, moving: Vector2, half: Vector2, facing: Vector2) -> float:
	var to := there - car.at()
	var towards := moving - car.model.velocity()
	var ahead := to.dot(car.forward())
	if ahead < 1.0 or towards.length_squared() < 1.0:
		return INF
	var when := -to.dot(towards) / towards.length_squared()
	if when < 0.0 or when > 2.5:
		return INF
	var askew := absf(facing.dot(car.right()))
	var long := lerpf(half.x, half.y, askew) + Bump.HALF_LONG
	var wide := lerpf(half.y, half.x, askew) + Bump.HALF_WIDE
	var past := to + towards * when
	if absf(past.dot(car.right())) > wide + 0.1 or absf(past.dot(car.forward())) > long + 0.5:
		return INF
	return maxf(moving.dot(car.forward()), 0.0) + sqrt(8.0 * maxf(ahead - long - 0.5, 0.0))


# --- Horn and lamps -------------------------------------------------------------------

## Sounds the horn: silence, beep, silence, beep ... in seconds. With `lights` the lamps flash along.
func honk(tune: Array, lights := false, mute := false) -> void:
	_mute = mute
	_tune = tune.duplicate()
	_beep = 0.0
	_lights = lights


func _signal(dt: float) -> void:
	var on := 0
	if _tune:
		_beep += dt
		var part := 0
		var left := _beep
		while part < _tune.size() and left > _tune[part]:
			left -= _tune[part]
			part += 1
		if part == _tune.size():
			_tune = []
		elif part % 2 == 1:
			on = (0 if _mute else FreeCar.HORN) | (FreeCar.FLASH if _lights else 0)
	for turn: Array in turns:
		var to := _on(turn[0])
		if to > -6.0 and to < maxf(45.0, car.model.speed * 2.6):
			on |= FreeCar.LEFT if turn[1] < 0.0 else FreeCar.RIGHT
			break
	car.signals = on
