extends Check
## Can one drive what is gathered on a map? Goes along the route of each: is it road all the way, is it
## even, and how steep. Also names the lanes without a way on. Arguments: the map, or none for all of them.
##   godot --headless --path game -s res://tests/ride_test.gd -- cats

const PACE := 16.7 # m/s, 60 km/h
const STEEP := 0.14 # up or down along the way
const LEAN := 0.09 # to the side, across the road
const KNOWN := ["cats, begovaya"] # of the two below: where the slip road by the third ring (-790, 128) meets the street, it drops 1.3 m within 8 m
const JOLT := 6.0 # m/s2 up and down; more is a step in the road, and one feels it as a hit


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for id: String in wanted if wanted else GameMap.ids():
		var plan := TownPlan.of(id)
		_lanes(plan)
		for event in plan.map.meets:
			if event.has("stops"):
				var way := TownEvent.route_of(plan, event)
				_ride(plan, way, "%s, %s" % [id, event.id])
				print("      takes ", _streets(plan, way))
				if event.has("metres"): # as measured on the street data, so a shortcut shows
					check(absf(way.length / event.metres - 1.0) < 0.06, "%s, %s: %.0f m, and the drive that was drawn has %.0f" % [id, event.id, way.length, event.metres])
		check(GameMap.spot(plan.map.data.start.facing).length() > 0.1, "%s: the start looks somewhere" % id)
		check(plan.lost.is_empty(), "%s: roads join all stops of its ways %s" % [id, "; ".join(plan.lost)])
		TownPlan.forget()
	done()


func _lanes(plan: TownPlan) -> void:
	var stuck := PackedStringArray()
	for e in plan.edges.size():
		var edge := plan.edges[e]
		for way in 2:
			for lane in edge.lanes[way].size():
				if edge.flows[way] and edge.road.kind.traffic and plan.onward(e, way, lane).is_empty():
					stuck.append("%s %s" % [edge.road.name, (edge.lanes[way][lane] as Track).at(INF).round()])
	print("      %s: %d lanes lead nowhere, so traffic keeps off them: %s" % [plan.map.id, stuck.size(), ", ".join(stuck)])


## The streets a route takes, to hold against the turn list of the drive.
func _streets(plan: TownPlan, way: Track) -> String:
	var found := [] # [name, metres]
	var u := 5.0
	while u < way.length:
		var name := ""
		var least := INF
		for road in plan.roads:
			var s := road.track.locate(way.at(u))
			var away := absf(s.y) + (1.0 - absf(road.track.heading(s.x).dot(way.heading(u)))) * 30.0
			if s.x > 0.0 and s.x < road.track.length and not road.paving and away < least:
				least = away
				name = road.name_at(s.x)
		if found.is_empty() or found[-1][0] != name:
			found.append([name, 0.0])
		found[-1][1] += 10.0
		u += 10.0
	return ", ".join(found.filter(func(one: Array) -> bool: return one[1] > 25.0).map(func(one: Array) -> String: return "%s %.0f" % [one[0] if one[0] else "-", one[1]]))


func _ride(plan: TownPlan, way: Track, what: String) -> void:
	var off := []
	var steep := [0.0, 0.0]
	var lean := [0.0, 0.0]
	var jolt := [0.0, 0.0]
	var bumpy := PackedStringArray()
	var high := 0.0
	var was := Vector2.ZERO
	var climb := [0.0, 0.0]
	var in_part := [0.0, 0.0]
	var u := 0.0
	var n := 0
	var aside := 1.6
	while u < way.length:
		var level := way.level(u)
		var ahead := way.heading(u)
		aside = move_toward(aside, minf(1.6, plan.kind_at(way.at(u), level).half - 1.7), 0.02) # a jump to the side would be one in height, too
		var at := way.beside(u, aside)
		if plan.edge(way.at(u), level) > -1.2 and (off.is_empty() or u - off[-1] > 20.0):
			off.append(u)
		var pose := plan.settle(Transform3D(Basis(Vector3.UP, -atan2(ahead.x, -ahead.y)), Vector3(at.x, 0, at.y)), level)
		if n > 0: # by the way it really makes: beside the middle of a bend that is not the same at every step
			climb = [climb[1], (pose.origin.y - high) / maxf(at.distance_to(was), 0.01)]
		high = pose.origin.y
		was = at
		if absf(pose.basis.z.y) > steep[0]:
			steep = [absf(pose.basis.z.y), u]
		if absf(pose.basis.x.y) > lean[0]:
			lean = [absf(pose.basis.x.y), u]
		var bend := absf(ahead.angle_to(way.heading(minf(u + 12.0, way.length)))) / 12.0
		var g := absf(climb[1] - climb[0]) * PACE * 60.0 * minf(1.0, 6.0 / maxf(bend, 0.001) / PACE / PACE) # nobody takes a hairpin at that pace
		if n > 3 and way.level(maxf(u - 1.0, 0.0)) == level and g > in_part[0]:
			in_part = [g, u]
		u += PACE / 60.0
		n += 1
		if fmod(u, 250.0) < PACE / 60.0 or u >= way.length:
			if in_part[0] > jolt[0]:
				jolt = in_part
			if in_part[0] > JOLT * 0.5:
				bumpy.append("%.0f at %.0f m %s" % [in_part[0], in_part[1], way.at(in_part[1]).round()])
			in_part = [0.0, 0.0]
	var spot := func(found: Array) -> String: return "%.0f m %s" % [found[1], way.at(found[1]).round()]
	check(off.is_empty(), "%s: %.0f m, on the road all the way %s" % [what, way.length, off.map(func(v: float) -> String: return spot.call([0, v]))])
	if what in KNOWN:
		print("KNOWN  %s: %.0f in 100 at %s, a step of %.1f m/s2 at %s" % [what, steep[0] * 100.0, spot.call(steep), jolt[0], spot.call(jolt)])
		return
	check(steep[0] < STEEP, "%s: never steeper than %.0f in 100, %s" % [what, steep[0] * 100.0, spot.call(steep)])
	check(lean[0] < LEAN, "%s: never leans more than %.0f in 100, %s" % [what, lean[0] * 100.0, spot.call(lean)])
	check(jolt[0] < JOLT, "%s: no steps in the road, worst %.1f m/s2 at %s" % [what, jolt[0], spot.call(jolt)])
	if bumpy:
		print("      felt: ", "; ".join(bumpy))
