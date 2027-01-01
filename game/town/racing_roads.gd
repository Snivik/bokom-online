class_name RacingRoads
extends RefCounted
## The streets that street racers use, and how one leads on to the next. They like them wide, because
## a chase in a narrow one is about walls, and never go where they would have to turn round.
##
## A `leg` is one direction of the road between two junctions: its number is edge * 2 + way.

const TURNS := 1.95 # radians: nobody turns sharper than this at a junction
const LIKES := [[8.0, 2.4], [5.5, 2.0], [4.6, 1.0], [4.0, 0.7], [0.0, 0.04]] # from this half width on, how gladly they take it
const AGAIN := 0.15 # how gladly they drive where they have just been

var plan: TownPlan
var worth := PackedFloat32Array() # of each leg, 0 where they never go
var next: Array[PackedInt32Array] = []
var before: Array[PackedInt32Array] = []
var _seen := 0 # legs that somebody has had a look at, see `look`
var _corners: Array[PackedInt32Array] = [] # and those after the last of them, still to be looked at: [leg, the next]


func _init(on: TownPlan) -> void:
	plan = on
	worth.resize(plan.edges.size() * 2)
	for leg in worth.size():
		next.append(PackedInt32Array())
		before.append(PackedInt32Array())
		var edge := plan.edges[leg / 2]
		if not edge.road.kind.traffic or edge.lanes[leg % 2].is_empty() or not edge.flows[leg % 2]:
			continue
		for like: Array in LIKES:
			if edge.road.half >= like[0]:
				worth[leg] = like[1]
				break
	for leg in worth.size():
		if worth[leg] > 0.0:
			next[leg] = _from(leg)
	_tidy()


## Leaves out whatever leads nowhere, and notes for each leg how one gets there.
func _tidy() -> void:
	var ended := true
	while ended:
		ended = false
		for leg in worth.size():
			if worth[leg] > 0.0 and next[leg].is_empty():
				worth[leg] = 0.0
				ended = true
		for leg in worth.size():
			for i in range(next[leg].size() - 1, -1, -1):
				if worth[next[leg][i]] == 0.0:
					next[leg].remove_at(i)
	for leg in worth.size():
		before[leg].clear()
	for leg in worth.size():
		for to in next[leg]:
			before[to].append(leg)


func _from(leg: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	var edge := plan.edges[leg / 2]
	var junction := edge.b if leg % 2 == 0 else edge.a
	if junction < 0:
		return found
	for arm: Array in plan.junctions[junction].arms:
		var to: int = arm[0] * 2 + arm[1]
		if arm[0] != leg / 2 and worth[to] > 0.0 and absf(turn(leg, to)) < TURNS:
			found.append(to)
	return found


## Has a look at one more leg, and at the corners after it, for snow lying across. A bit at a time, because
## all of them together would take a tenth of a second. True when there is nothing left to look at.
func look() -> bool:
	if _corners:
		_look_at_corner(_corners.pop_back())
		return false
	if _seen == worth.size():
		return true
	var leg := _seen
	_seen += 1
	if worth[leg] == 0.0:
		return false
	var edge := plan.edges[leg / 2]
	for i in range(8, int(edge.length()) - 8, 2):
		var u := edge.from + i
		if not edge.road.is_low(u) and plan.edge(edge.road.track.at(u)) > -0.7:
			shut(leg)
			return false
	for to in next[leg]:
		_corners.append(PackedInt32Array([leg, to]))
	return false


func _look_at_corner(legs: PackedInt32Array) -> void:
	var starts := []
	var corner := line(legs, starts)
	var u: float = maxf(starts[1] - 40.0, 0.0)
	while u < minf(starts[1] + 40.0, corner.length):
		if plan.edge(corner.at(u), corner.level(u)) > 0.0:
			forget(legs[0], legs[1])
			return
		u += 2.0


## Somebody found out that there is no getting round that corner without ploughing through an island.
func forget(leg: int, to: int) -> void:
	var i := next[leg].find(to)
	if i >= 0: # two racers may find out at the same time
		next[leg].remove_at(i)
		_tidy()


## Or that there is snow lying right across it.
func shut(leg: int) -> void:
	worth[leg] = 0.0
	_tidy()


## Radians from one leg into the next, positive to the right.
func turn(leg: int, to: int) -> float:
	return _way(leg, true).angle_to(_way(to, false))


## Which way a leg runs at its end, or where it begins: beyond the corner, where the road is straight again.
func _way(leg: int, at_end: bool) -> Vector2:
	var edge := plan.edges[leg / 2]
	var on := at_end == (leg % 2 == 0)
	var u := edge.to - edge.gaps.y - 2.0 if on else edge.from + edge.gaps.x + 2.0
	return edge.road.track.heading(clampf(u, edge.from, edge.to)) * (1.0 if leg % 2 == 0 else -1.0)


func length(leg: int) -> float:
	return plan.edges[leg / 2].length()


## Somewhere on a leg, `far` metres from its beginning.
func at(leg: int, far: float) -> Vector2:
	var edge := plan.edges[leg / 2]
	return edge.road.track.at(edge.from + far if leg % 2 == 0 else edge.to - far)


## The leg under somebody who looks that way, and how far along it they are; empty if there is none near.
func leg_at(p: Vector2, facing: Vector2, level := 0) -> Array:
	var spot := plan.lane_at(p, facing, level)
	if spot.is_empty() or absf(spot[4]) > 12.0:
		return []
	var leg: int = spot[0] * 2 + spot[1]
	var edge := plan.edges[spot[0]]
	var u := edge.road.track.locate(p, (edge.from + edge.to) * 0.5, edge.length() * 0.5 + 10.0).x
	return [leg, clampf(u - edge.from if spot[1] == 0 else edge.to - u, 0.0, edge.length())]


## The same, or the nearest place from which one could see a racer go by.
func near(p: Vector2, facing: Vector2) -> Array:
	var here := leg_at(p, facing)
	if here and worth[here[0]] > 0.0:
		return here
	var best := 180.0
	var found := []
	for leg in range(0, worth.size(), 2):
		var edge := plan.edges[leg / 2]
		if maxf(worth[leg], worth[leg + 1]) == 0.0 or not edge.box.grow(best).has_point(p):
			continue
		var spot := edge.road.track.locate(p, (edge.from + edge.to) * 0.5, edge.length() * 0.5)
		if absf(spot.y) < best:
			best = absf(spot.y)
			var one := leg if worth[leg + 1] == 0.0 or (worth[leg] > 0.0 and edge.road.track.heading(spot.x).dot(facing) > 0.0) else leg + 1
			found = [one, spot.x - edge.from if one == leg else edge.to - spot.x]
	return found


## Lengthens a way by at least so many metres, as somebody would who is out for fun.
func wander(way: PackedInt32Array, metres: float, dice: RandomNumberGenerator) -> void:
	while metres > 0.0:
		var choices := next[way[-1]]
		if choices.is_empty():
			return
		var likes := PackedFloat32Array()
		var sum := 0.0
		for leg in choices:
			var like := worth[leg]
			var on := 0.0 # what comes after it counts too
			for after in next[leg]:
				on = maxf(on, worth[after])
			like *= 0.1 + on
			if way.rfind(leg) >= maxi(way.size() - 14, 0):
				like *= AGAIN
			likes.append(like)
			sum += like
		var pick := dice.randf() * sum
		var k := 0
		while k < choices.size() - 1 and pick > likes[k]:
			pick -= likes[k]
			k += 1
		way.append(choices[k])
		metres -= length(choices[k])


## Lengthens a way by at least so many metres, straight on wherever that is possible: what one expects of somebody else.
func straight_on(way: PackedInt32Array, metres: float) -> void:
	while metres > 0.0 and next[way[-1]]:
		var best := next[way[-1]][0]
		for leg in next[way[-1]]:
			if absf(turn(way[-1], leg)) < absf(turn(way[-1], best)):
				best = leg
		way.append(best)
		metres -= length(best)


## All legs from which one gets to the beginning of `goal` within so many metres: leg -> [metres from its end, the leg after it].
func towards(goal: int, reach: float) -> Dictionary:
	var found := {goal: [0.0, -1]}
	var open := {goal: true}
	while open:
		var here := -1
		for leg: int in open:
			if here < 0 or found[leg][0] < found[here][0]:
				here = leg
		open.erase(here)
		var far: float = found[here][0] + (length(here) if here != goal else 0.0)
		if far > reach:
			continue
		for leg in before[here]:
			if far < (found[leg][0] if found.has(leg) else INF) and leg != goal:
				found[leg] = [far, here]
				open[leg] = true
	return found


## The middle of the road along a way, and at which metre each of its legs begins.
func line(way: PackedInt32Array, starts: Array) -> Track:
	var pairs := []
	for leg in way:
		pairs.append([leg / 2, leg % 2])
	return plan.trace(plan.line_along(pairs, false, starts))
