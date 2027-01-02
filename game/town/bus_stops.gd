class_name BusStops
extends RefCounted
## Where buses stop, and where a lane is theirs. Both come from the map's data: `stops` are places beside a road, as on the real
## map, and `bus_lanes` lines along the real ones. A stop belongs to the lane next to the kerb on whose right it lies.
## Nothing here is random and nothing needs the scenery, so the server and every player find the same.

const BESIDE := 16.0 # metres from the kerb lane that a stop may be written down
const ROOM := 15.0 # metres that a bus needs before and behind it, clear of junctions: it has to come to lie along the kerb
const TWINS := 30.0 # metres: two entries this near are one stop (on real maps every shelter and every post is one)
const BUS := 12.0 # metres of it

## One of them.
class Stop:
	var at := Vector2.ZERO # where it is written down
	var lane := Vector3i.ZERO # edge, way, lane
	var u := 0.0 # metres along that lane, where the bus has its front axle
	var number := 0
	var spot := Vector2.ZERO # where the front axle stands when the bus lies along the kerb
	var ahead := Vector2.ZERO # and which way it looks


var plan: TownPlan
var all: Array[Stop] = []
var left_out := PackedStringArray() # those no bus can get to, and why
var _on := {} # lane -> its stops, sorted
var _lanes := {} # lane -> [[from, to], ...] metres that are for buses

static var _known := {} # plan -> BusStops, for the plans that are in use


static func of(on: TownPlan) -> BusStops:
	for old: WeakRef in _known.keys():
		if not old.get_ref():
			_known.erase(old)
		elif old.get_ref() == on:
			return _known[old]
	var made := BusStops.new(on)
	_known[weakref(on)] = made
	return made


func _init(on: TownPlan) -> void:
	plan = on
	for pair: Array in on.map.data.get("stops", []) + on.map.data.get("bus_stops", []):
		_add(GameMap.spot(pair))
	for lane: Vector3i in _on:
		_on[lane].sort_custom(func(a: Stop, b: Stop) -> bool: return a.u < b.u)
	_find_lanes()
	plan = null # it holds nobody


func _add(at: Vector2) -> void:
	var best := Vector3i(-1, 0, 0)
	var score := INF
	var found := 0.0
	var why := "no road with traffic beside it"
	for e in plan.edges.size():
		var edge := plan.edges[e]
		if not edge.road.kind.traffic or not edge.box.grow(BESIDE + 12.0).has_point(at):
			continue
		for way in 2:
			var last: int = edge.lanes[way].size() - 1
			if last < 0:
				continue
			var lane: Track = edge.lanes[way][last]
			var spot := lane.locate(at)
			if spot.y < 0.3 or spot.y > BESIDE or spot.y > score or lane.at(spot.x).distance_to(at) > BESIDE:
				continue
			if not plan.is_through(e, way, last):
				why = "traffic has no way on from there"
				continue
			if edge.road.half < 3.0 or lane.length < ROOM * 2.0 + 1.0:
				why = "no room for a bus"
				continue
			score = spot.y
			best = Vector3i(e, way, last)
			found = spot.x
	if best.x < 0:
		left_out.append("%.0f, %.0f: %s" % [at.x, at.y, why])
		return
	var lane: Track = plan.edges[best.x].lanes[best.y][best.z]
	var one := Stop.new()
	one.at = at
	one.lane = best
	one.u = clampf(found + 2.5, ROOM, lane.length - ROOM * 0.7)
	for other: Stop in _on.get(best, []):
		if absf(other.u - one.u) < TWINS:
			return
	one.number = all.size()
	one.ahead = lane.heading(one.u)
	one.spot = lane.at(one.u) + Track.right_of(one.ahead) * BusDriver.kerb(plan.edges[best.x].road, best.y)
	all.append(one)
	_on.get_or_add(best, []).append(one)


## The next stop along a lane from `u` on, or null.
func next_on(lane: Array, u: float) -> Stop:
	for one: Stop in _on.get(Vector3i(lane[0], lane[1], lane[2]), []):
		if one.u > u:
			return one
	return null


func has_any(lane: Array) -> bool:
	return _on.has(Vector3i(lane[0], lane[1], lane[2]))


## Is this lane, here, for buses?
func is_bus_lane(lane: Array, u: float) -> bool:
	for part: Array in _lanes.get(Vector3i(lane[0], lane[1], lane[2]), []):
		if u >= part[0] and u <= part[1]:
			return true
	return false


func has_bus_lane(lane: Array) -> bool:
	return _lanes.has(Vector3i(lane[0], lane[1], lane[2]))


## Metres of bus lane on the whole map.
func metres() -> float:
	var sum := 0.0
	for lane: Vector3i in _lanes:
		for part: Array in _lanes[lane]:
			sum += part[1] - part[0]
	return sum


## The same rule as the paint has (RoadMarks._find_bus_lanes): only where there is a lane to spare.
func _find_lanes() -> void:
	for flat: Array in plan.map.data.get("bus_lanes", []):
		var line := GameMap.line(flat)
		var box := Rect2(line[0], Vector2.ZERO)
		for p in line:
			box = box.expand(p)
		for e in plan.edges.size():
			var edge := plan.edges[e]
			var last: int = edge.lanes[0].size() - 1
			if not edge.road.kind.one_way or last < 2 or not edge.box.grow(14.0).intersects(box):
				continue
			var lane: Track = edge.lanes[0][last]
			var from := INF
			var to := -INF
			var u := 0.0
			while u < lane.length:
				var p := lane.at(u)
				for i in line.size() - 1:
					var near := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
					if near.distance_to(p) < 9.0 and (line[i + 1] - line[i]).normalized().dot(lane.heading(u)) > 0.9 and near != line[0] and near != line[-1]:
						from = minf(from, u)
						to = maxf(to, u)
				u += 4.0
			if to - from > 12.0:
				_lanes.get_or_add(Vector3i(e, 0, last), []).append([from, to])
