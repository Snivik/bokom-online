class_name LineMaker
extends RefCounted
## Works out the quickest line through a route for a computer driver, and how fast each part of it can
## be taken. Pulls it tight like a rubber band, but keeps it off the snowbanks. That is a lot of work,
## so it can be done a little at a time: `work()` until that says true, then `made` is ready.

const ROUNDS := 261 # of pulling
const APART := 4.0 # metres between the points that are pulled

enum {PULL, KEEP, TRACE, HOLDS, BRAKES, DONE}

var made := Rival.Line.new()
var begins := 0.0 # metres along the route where the line does
var plan: TownPlan
var ground: Snow
var left := 1.0 # share of the oncoming half that it may use where the road is not one-way
var holds := Rival.HOLDS
var stops := Rival.STOPS
var top := Rival.TOP

var _points: PackedVector2Array
var _along := PackedFloat32Array() # where on the route each point is
var _on: PackedByteArray
var _begins_on := 0 # which of the roads above each other
var _still := 0 # so many points at the start stay where they are
var _slips := 24.0 # metres that a point may have moved along the route since it was last looked up
var _on_roads := false # keep to the road itself, and not only off the snow
var _stage := PULL
var _round := 0
var _i := 0


func _init(for_plan: TownPlan, route: Track, keeps_left := 1.0) -> void:
	plan = for_plan
	made.track = route
	left = keeps_left
	_points = Track.even(route.points, route.closed, APART).points
	_on_roads = plan.network or left < 1.0
	_stage = KEEP if _on_roads else PULL
	for i in _points.size():
		_along.append(i * APART)
	_levels()


func _levels() -> void:
	_on = plan.trace_points(_points, _begins_on)
	_on.resize(_points.size()) # all 0 where no road runs over another


## Begin with a line that is there already: its metres `from` to `to` stay as they are. On the route it
## starts at about `where`.
func go_on_from(line: Track, from: float, to: float, where: float) -> void:
	var many := int((to - from) / APART)
	_begins_on = line.level(from)
	begins = made.track.locate(line.at(from), where, 70.0).x
	where = begins
	_points = PackedVector2Array()
	_along = PackedFloat32Array()
	for i in many:
		_points.append(line.at(from + i * APART))
		where = made.track.locate(_points[i], where + APART * float(i > 0), 24.0).x
		_along.append(where)
	var rest := Track.even(made.track.cut(where + APART, made.track.length).points, false, APART)
	for i in rest.points.size():
		_points.append(rest.points[i])
		_along.append(where + APART + i * rest.step)
	_still = many - 6 # the last few may still move, so that there is no kink
	_i = _still
	_slips = 9.0
	_levels()


## Do about so much of it: one point, one time, counts as one. True when it is all done.
func work(much: int) -> bool:
	while much > 0 and _stage != DONE:
		match _stage:
			PULL:
				much -= _pull(much)
			KEEP:
				much -= 4 * _keep_to_the_road(ceili(much / 4.0))
			TRACE:
				made.line = plan.trace(Track.even(_points, made.track.closed, 3.0), _begins_on)
				made.speeds.resize(made.line.points.size() - 1)
				if not ground:
					ground = Snow.new(plan)
				_i = 0
				_stage = HOLDS
				much -= 300
			HOLDS:
				_hold()
				much -= 8
			BRAKES:
				_brake()
				_stage = DONE
	return _stage == DONE


## Goes on with a round, for `most` points of it. Returns how many it did.
func _pull(most: int) -> int:
	var route := made.track
	var points := _points
	var n := points.size()
	var from := _i
	var to := mini(_i + most, n - 1 if route.closed else n)
	for i in range(from, to):
		if not route.closed and (i == 0 or i == n - 1):
			continue
		var before := points[i - 1] if i > 0 else points[n - 2]
		var after := points[i + 1]
		var p := points[i].lerp((before + after) * 0.5, 0.9)
		# Never step into the snow: islands are thin, and the line would slip through.
		var deep := plan.edge(p, _on[i]) + Rival.DEEPEST
		if deep > 0.0:
			p -= plan.outward(p, _on[i]) * deep
			if plan.edge(p, _on[i]) + Rival.DEEPEST > 0.2 or p.distance_to(points[i]) > 1.2:
				p = points[i]
		points[i] = p
	_points = points
	_i = to
	if _i >= (n - 1 if route.closed else n):
		if route.closed:
			_points[n - 1] = _points[0]
		_i = _still
		_round += 1
		if _round == ROUNDS:
			_stage = TRACE
		elif _on_roads and _round % 10 == 0:
			_stage = KEEP
	return maxi(to - from, 1)


## The oncoming half of a wide road may be open at a junction, but it is not a short cut.
func _keep_to_the_road(most: int) -> int:
	var route := made.track
	var n := _points.size()
	var from := _i
	_i = mini(from + most, n - 1)
	for i in range(from, _i):
		var spot := route.locate(_points[i], _along[i], _slips)
		_along[i] = spot.x
		var kind := plan.kind_at(route.at(spot.x), _on[i])
		var room := maxf(kind.half, 4.5) - 1.4
		var room_left := room * (1.0 if kind.one_way else left)
		if spot.y > room and spot.y < room + 6.0 or -spot.y > room_left and -spot.y < room_left + 6.0:
			_points[i] = route.beside(spot.x, clampf(spot.y, -room_left, room))
	var did := maxi(_i - from, 1)
	if _i == n - 1:
		if route.closed:
			_points[n - 1] = _points[0]
		_i = _still
		_stage = PULL
	return did


func _hold() -> void:
	var line := made.line
	var u := _i * line.step
	made.speeds[_i] = minf(top, sqrt(ground.grip(line.points[_i], line.level(u)) * 9.81 * holds / maxf(absf(line.bend(u, 9.0)), 0.0004)))
	_i += 1
	if _i == made.speeds.size():
		_stage = BRAKES


## Slow down early enough: work backwards from every bend.
func _brake() -> void:
	var count := made.speeds.size()
	for i in range(count * (2 if made.line.closed else 1) - 2, -1, -1):
		var next := made.speeds[(i + 1) % count]
		made.speeds[i % count] = minf(made.speeds[i % count], sqrt(next * next + 2.0 * stops * made.line.step))
