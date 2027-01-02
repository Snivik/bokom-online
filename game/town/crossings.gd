class_name Crossings
extends RefCounted
## Who may drive over a junction: as many at once as can without crossing each other's way, whoever has waited
## much longer first, and nobody who would have to stop in the middle because the street beyond it is full.

const TOGETHER := 45.0 # metres between junctions that are really one: wide roads cross in two places, or in four
const LATELY := 5.0 # seconds longer that somebody has to have waited to go before others
const STUCK := 12.0 # seconds of waiting after which those who stand there themselves no longer count
const STALE := 120.0 # metres from a junction at which nobody can still be on it
const LOOKS := 2.6 # seconds before somebody who races gets there in which most wait for them
const AIR := 3.0 # metres between two cars that stand in a row

var traffic: Traffic
var plan: TownPlan
var now := 0.0 # seconds
var _on := {} # junction -> cars that are on it, or have been let onto it
var _asks := {} # junction -> {car: since when it has been waiting there}
var _ways := {} # turn from lane to lane -> the middle of it and a bit before and after
var _meet := {} # turn -> {another turn: do they cross?}
var _lines := {} # lane -> metres along it where one has to wait, so that nobody who crosses runs into its nose
var _group := PackedInt32Array() # junction -> junctions that belong together have the same number
var _most := {} # that number -> cars that may be among them at once


func _init(of: Traffic) -> void:
	traffic = of
	plan = of.plan
	for i in plan.junctions.size():
		_group.append(i)
	for edge in plan.edges:
		if _is_short(edge):
			var from := _group[edge.b]
			for i in _group.size():
				if _group[i] == from:
					_group[i] = _group[edge.a]
	for edge in plan.edges: # if every bit of road between them is full, and everybody wants to go on to the next, nobody can
		if _is_within(edge):
			for lanes: Array in edge.lanes:
				for lane: Track in lanes:
					_most[_group[edge.a]] = _most.get(_group[edge.a], 0.0) + maxf(lane.length / 8.0, 1.0) * 0.5

	for e in plan.edges.size():
		for way in 2:
			for i in plan.edges[e].lanes[way].size():
				if plan.is_through(e, way, i):
					_look_at_lane(Vector3i(e, way, i))


func _is_short(edge: TownPlan.Edge) -> bool:
	return edge.a >= 0 and edge.b >= 0 and edge.a != edge.b and plan.junctions[edge.a].at.distance_to(plan.junctions[edge.b].at) < TOGETHER and edge.road.kind.traffic


func _is_within(edge: TownPlan.Edge) -> bool:
	return _is_short(edge) and _group[edge.a] == _group[edge.b]


## The junction at the end of the lane that somebody is in.
func next_of(car: Traffic.Car) -> int:
	var edge := plan.edges[car.lane[0]]
	return edge.b if car.lane[1] == 0 else edge.a


## Metres along its lane to where it has to wait if it may not go.
func stops_at(car: Traffic.Car) -> float:
	return minf(_lines.get(Vector3i(car.lane[0], car.lane[1], car.lane[2]), INF), car.ends() - 2.5)


## Works that out for a lane, in a tenth of a millisecond.
func _look_at_lane(lane: Vector3i) -> void:
	var edge := plan.edges[lane.x]
	var junction := edge.b if lane.y == 0 else edge.a
	if junction < 0:
		return
	var mine: Track = edge.lanes[lane.y][lane.z]
	var centre := plan.junctions[junction].at
	var first := INF
	for arm: Array in plan.junctions[junction].arms: # leads away from it, so the other way leads to it
		var way: int = 1 - arm[1]
		if arm[0] == lane.x and way == lane.y:
			continue
		for i in plan.edges[arm[0]].lanes[way].size():
			if not plan.edges[arm[0]].road.kind.traffic:
				continue
			for next: Array in plan.onward(arm[0], way, i):
				var theirs := _way([arm[0], way, i], next)
				var u := maxf(mine.length - 26.0, 2.0)
				if _is_in_way(mine.at(u), mine.heading(u), theirs): # they drive side by side on a narrow road
					continue
				while u < minf(mine.length, first):
					if _is_in_way(mine.at(u), mine.heading(u), theirs):
						first = u
						break
					u += 2.0
	if first < INF:
		_lines[lane] = first - 2.0 # its bumper is a bit in front of its axle


static func _is_in_way(at: Vector2, along: Vector2, theirs: PackedVector2Array) -> bool:
	for k in theirs.size() - 1:
		var far := theirs[k].distance_squared_to(at)
		if far < 11.5 and far < (4.0 if absf(along.dot((theirs[k + 1] - theirs[k]).normalized())) > 0.95 else 11.5):
			return true
	return false


## May it go? Then it is on the junction from now on, until it has left it.
func may_go(car: Traffic.Car, junction: int) -> bool:
	var here := on(junction)
	if here.has(car):
		return true
	var asks: Dictionary = _asks.get_or_add(junction, {})
	if not _is_first(car, here) or not _has_room(car, junction, here):
		asks.erase(car)
		return false
	var since: float = asks.get_or_add(car, now)
	if car.waited < 6.0 and car.number % 4 > 0 and _somebody_races(car, junction): # one in four does not look
		return false
	for other in here:
		if _crosses(car, other, junction) and not (car.waited > STUCK and other.speed < 0.3):
			return false
	for other: Traffic.Car in asks.keys():
		if not other.out or _is_gone(other, junction) or asks[other] > -INF and (other.joining or next_of(other) != junction or not _is_first(other, here)):
			asks.erase(other) # also one that has somebody in front of it by now: those wait for the others, and the others would wait for it
		elif other != car and asks[other] < since - 1.0 and asks[other] < now - LATELY and _crosses(car, other, junction):
			return false
	take(car, junction)
	return true


## Is one of those who drive as they like about to come over it, at a speed that nobody pulls out in front of?
func _somebody_races(car: Traffic.Car, junction: int) -> bool:
	var at := plan.junctions[junction].at
	for other: FreeCar in traffic._others:
		var fast := other.model.speed
		if fast > 15.0 and absf(other.high - car.high) < 4.0:
			var to := at - other.at()
			if to.length_squared() < pow(fast * LOOKS + 12.0, 2.0) and to.dot(other.forward()) > to.length() * 0.9 and other.forward().dot(car.forward()) < 0.8: # from behind they can see what it does
				return true
	return false


## Everybody who is on it.
func on(junction: int) -> Array[Traffic.Car]:
	if not _on.has(junction):
		_on[junction] = [] as Array[Traffic.Car]
	var here: Array[Traffic.Car] = _on[junction]
	for i in range(here.size() - 1, -1, -1):
		if not here[i].out or _is_gone(here[i], junction) or here[i].rolled > here[i].over.get(junction, INF):
			here[i].over.erase(junction)
			here.remove_at(i)
	return here


func take(car: Traffic.Car, junction: int) -> void:
	var here := on(junction)
	if not here.has(car):
		here.append(car)
	car.over[junction] = INF
	if _asks.has(junction):
		_asks[junction].erase(car)


## Somebody for whom everybody makes room is coming.
func announce(car: Traffic.Car, junction: int) -> void:
	_asks.get_or_add(junction, {})[car] = -INF


## It is over the junction as soon as its tail is.
func leaves(car: Traffic.Car) -> void:
	for junction: int in car.over:
		if car.over[junction] == INF:
			car.over[junction] = car.rolled + car.half.x + car.axle() + 3.0


func release(car: Traffic.Car) -> void:
	for junction: int in car.over:
		if _on.has(junction):
			_on[junction].erase(car)
	car.over.clear()


func _is_gone(car: Traffic.Car, junction: int) -> bool:
	return car.where.distance_squared_to(plan.junctions[junction].at) > STALE * STALE


## Nobody in its lane between it and the junction who has not been let on yet.
func _is_first(car: Traffic.Car, here: Array[Traffic.Car]) -> bool:
	for other: Traffic.Car in traffic.in_lane(car.lane):
		if other != car and not other.joining and other.u > car.u and not here.has(other):
			return false
	return true


func _has_room(car: Traffic.Car, junction: int, here: Array[Traffic.Car]) -> bool:
	var needs := car.half.x * 2.0 + AIR
	for other in here: # they will be there before it
		if other.next and _same(other.next, car.next) and _same(other.lane, car.lane):
			needs += other.half.x * 2.0 + AIR
	var edge := plan.edges[car.next[0]]
	var begins: float = car.next[5]
	for other: Traffic.Car in traffic.in_lane(car.next):
		if other != car and not other.joining and other.u > begins - 2.0 and other.u - other.axle() - other.half.x - begins + other.speed * 2.0 < needs:
			return false
	var then_on: int = edge.b if car.next[1] == 0 else edge.a
	if then_on < 0:
		return true
	if car.track_after.length - begins < needs: # it cannot stop between the two: both or none
		for other in on(then_on):
			if other != car and other.speed < 3.0:
				return false
	var group := _group[junction]
	if _most.has(group) and not _is_within(plan.edges[car.lane[0]]):
		var many := 0
		for other in traffic.near(plan.junctions[junction].at, TOGETHER * 2.0):
			if other != car and other.lane and not other.convoy and (other.joining and _group[next_of(other)] == group or _is_within(plan.edges[other.lane[0]])):
				many += 1
		if many >= maxf(_most[group], 1.0):
			return false
	return true


static func _same(a: Array, b: Array) -> bool:
	return a[0] == b[0] and a[1] == b[1] and a[2] == b[2]


func _crosses(car: Traffic.Car, other: Traffic.Car, junction: int) -> bool:
	if car.convoy or other.convoy:
		return true
	if not car.next or not other.next:
		return false
	# One that is over this turn already has its next one in `next`. Another junction that it has left says nothing about this one.
	var theirs: Array = other.came if other.over.get(junction, INF) < INF and other.came else [other.lane, other.next]
	if _same(car.lane, theirs[0]) or _is_zip(car.lane, car.next, theirs[0], theirs[1]):
		return false
	var mine: Track = car.next[3]
	var those: Track = theirs[1][3]
	var known: Dictionary = _meet.get_or_add(mine, {})
	if not known.has(those):
		known[those] = _do_meet(_way(car.lane, car.next), _way(theirs[0], theirs[1]))
		_meet.get_or_add(those, {})[mine] = known[those]
	return known[those]


## Two lanes of the same road that become one: they go in turn, without stopping.
static func _is_zip(from: Array, to: Array, other_from: Array, other_to: Array) -> bool:
	return from[0] == other_from[0] and from[1] == other_from[1] and _same(to, other_to)


## How fast it may go behind those from other lanes who will be in its next lane before it.
func behind_others(car: Traffic.Car) -> float:
	var found := INF
	var mine := _to_go(car)
	for other in on(next_of(car)):
		if other == car or other.loose or not other.next or _same(other.lane, car.lane) or not _is_zip(car.lane, car.next, other.lane, other.next):
			continue
		var theirs := _to_go(other)
		if theirs < mine or theirs == mine and other.cruise > car.cruise:
			var gap := mine - theirs - (car.half.x - car.axle()) - other.axle() - other.half.x - 2.0 - car.speed * 0.35
			found = minf(found, sqrt(maxf(other.speed * other.speed * 0.9 + 7.0 * gap, 0.0)))
	return found


static func _to_go(car: Traffic.Car) -> float:
	return car.track.length - car.u if car.joining else car.next[4] - car.u + (car.next[3] as Track).length


func _way(from: Array, next: Array) -> PackedVector2Array:
	if not _ways.has(next[3]):
		var points := PackedVector2Array()
		var before: Track = plan.edges[from[0]].lanes[from[1]][from[2]]
		var after: Track = plan.edges[next[0]].lanes[next[1]][next[2]]
		for k in range(8, 0, -1):
			points.append(before.at(maxf(next[4] - k * 2.0, 0.0)))
		var turn: Track = next[3]
		for k in ceili(turn.length / 2.0):
			points.append(turn.at(k * 2.0))
		for k in 9:
			points.append(after.at(minf(next[5] + k * 2.0, after.length)))
		_ways[next[3]] = points
	return _ways[next[3]]


## Would two cars on these touch? Side by side in the same direction they need less room than across.
static func _do_meet(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for i in a.size() - 1:
		var along := (a[i + 1] - a[i]).normalized()
		for k in b.size() - 1:
			var to := b[k].distance_squared_to(a[i])
			if to < 12.0 and to < (6.0 if absf(along.dot((b[k + 1] - b[k]).normalized())) > 0.95 else 12.0):
				return true
	return false
