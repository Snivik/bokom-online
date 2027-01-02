extends Check
## Does everything in the real-streets map stand where it can stand? Goes through the list of
## taken ground (Town.taken) and finds what stands in something else or on a road, looks for
## the land of an upper road hanging into the space of a lower one, for bridges without a
## railing and for rails that climb over a road.
##   godot --headless --path game -s res://tests/places_test.gd -- [map] [list]

# Metres into the road; other things keep off it. Walls that hold up the land stand right beside
# the lane, the columns of a tunnel between its two halves.
const MAY_REACH := {"car": 0.45, "snow": 0.55, "crown": 0.6, "house": 0.05, "trench_wall": 0.75, "tunnel wall": 0.55, "wing": 0.55, "portal": 0.55, "columns": 1.2, "deck": 0.5, RoadHelp.NAME: 2.2} # the last has a lay-by of its own, which counts as road; _on_wheels() sees that it keeps off the lanes

func _init() -> void:
	var words := OS.get_cmdline_user_args()
	var game := await open_game(words[0] if words else "cats")
	var town: Town = game.town
	var plan := town.plan
	var all := words.size() > 1
	var counts := {}
	for one in town.taken.things:
		counts[one.what] = counts.get(one.what, 0) + 1
	print("things: ", counts)

	var pairs := {}
	var seen := {}
	for pair: Array in town.taken.clashes():
		var a: Taken.Thing = pair[0]
		var b: Taken.Thing = pair[1]
		var key := Vector2i(mini(a.whole, b.whole), maxi(a.whole, b.whole))
		if seen.has(key):
			continue
		seen[key] = true
		pairs.get_or_add("%s in %s" % [_called(a), _called(b)], []).append(a.middle())
	_tell(pairs, all)
	check(pairs.is_empty(), "nothing stands in something else: %d do" % seen.size())

	var out := {}
	var count := 0
	seen.clear()
	for one in town.taken.things:
		if one.what == "rail" or one.low >= Taken.CLEAR - 0.15 or seen.has(one.whole):
			continue
		var may: float = MAY_REACH.get(one.name, MAY_REACH.get(one.what, 0.03))
		var deep := Taken.on_road(plan, one.ring, one.level)
		if deep > may:
			seen[one.whole] = true
			count += 1
			out.get_or_add("%s, %.1f m%s" % [_called(one), deep, ", %.1f above it" % one.low if one.low > 0.2 else ""], []).append(one.middle())
	_tell(out, all)
	check(count == 0, "nothing stands on a road: %d do" % count)

	_on_wheels(town)

	if plan.map.data.get("rules", {}).get("cars", 1.0) == 0.0: # a highway: who stops there stands in a car park
		var beside := []
		for one in town.taken.things:
			if one.what == "car" and _to_a_street(plan, one) < 3.0 and one.name != RoadHelp.NAME:
				beside.append(str(one.middle().round()))
		check(beside.is_empty(), "nobody has parked at the edge of a highway%s" % (": " + ", ".join(beside) if beside else ""))

	var faults := MapLists.faults(plan.map)
	check(faults.is_empty(), "the lists use words the game knows%s" % "".join(faults.map(func(what: String) -> String: return "\n      " + what)))
	var missing := []
	for row: Dictionary in plan.map.data.get("far", []): # asked for, no complaint, and yet nothing is there
		var what: String = row.get("put", row.get("mark", ""))
		if (row.has("mark") and not KitLandmarks.FEET.has(what)) or what == "crossing_plates":
			continue # stands far off or lies flat, and tells nobody what ground it covers
		if what and not town.taken.things.any(func(one: Taken.Thing) -> bool: return one.name == what and one.middle().distance_to(GameMap.spot(row.at)) < 90.0):
			missing.append("%s at %s" % [what, GameMap.spot(row.at).round()])
	check(missing.is_empty(), "everything of the list `far` stands there: %s" % ", ".join(missing))
	for what in town.taken.thin:
		print("  little of a row is there: ", what)
	if town.taken.unbuilt:
		print("  not built, for they stand across a road: ", ", ".join(town.taken.unbuilt))
	var lost := town.taken.left_out.filter(func(what: String) -> bool: return not what.begins_with("snow_heap"))
	check(lost.is_empty(), "all that the lists ask for has found a place: %s" % ", ".join(lost))

	for i in plan.lower.size():
		var worst := _headroom(plan, i)
		check(worst[2] < 0.0, "the skirts of the ground's tiles end beside road no %d below" % (i + 1))
		check(worst[0] > -0.05, "nothing hangs into the road that runs under others, no %d: %.2f m to spare at %s" % [i + 1, worst[0], worst[1]])

	var bare := _bare_edges(plan, town.taken)
	_tell(bare, all)
	check(bare.is_empty(), "every road high above its surroundings has a railing on that side")

	var over := 0
	for one in town.taken.things:
		if one.what == "rail" and one.high > 0.0 and Taken.on_road(plan, one.ring) > -0.4:
			over += 1
			print("  rails at %s, %.2f above the road" % [one.middle().round(), one.low])
	check(over == 0, "no rails lie across a road: %d pieces do" % over)
	done()


static func _called(one: Taken.Thing) -> String:
	return one.what if one.name == "" or one.name == one.what else "%s (%s)" % [one.what, one.name]


func _tell(what: Dictionary, all: bool) -> void:
	var names := what.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return what[a].size() > what[b].size())
	for i in names.size() if all else mini(names.size(), 24):
		var places: Array = what[names[i]]
		print("  %3d x %s at %s" % [places.size(), names[i], ", ".join(places.slice(0, 40 if all else 4).map(func(p: Vector2) -> String: return "(%.0f, %.0f)" % [p.x, p.y]))])


## How far the land above stays over the roof of a road below, at the worst place: [metres,
## where, how far the road strays from the strip between its mouths where tiles have no skirts]
## (see the vertex part of ground.gdshaderinc).
## Metres from the nearest corner of a thing to the edge of the nearest road that is more than a way into a yard.
func _to_a_street(plan: TownPlan, one: Taken.Thing) -> float:
	var best := INF
	for road in plan.roads:
		if road.paving or road.kind.name in RoadMarks.PLAIN:
			continue
		for corner in one.ring:
			var foot := road.track.locate(corner)
			best = minf(best, corner.distance_to(road.track.at(foot.x)) - road.half)
	return best


func _headroom(plan: TownPlan, i: int) -> Array:
	var under := plan.lower[i]
	var roof: float = under.words.clear + 0.85 # as KitFlyovers.tunnel builds it
	var worst := [INF, Vector2.ZERO, -INF]
	for road in under.roads:
		var u := road.trim.x
		while u < road.track.length - road.trim.y:
			for d in range(-int(road.half) - 1, int(road.half) + 2):
				var p := road.track.beside(u, d)
				if under.sheltered(p) and under.mouths.all(func(mouth: Array) -> bool: return (p - mouth[0]).dot(mouth[1]) < -0.2):
					var spare := plan.height(p) - under.height(p) - roof
					if spare < worst[0]:
						worst[0] = spare
						worst[1] = p.round()
					var between := Geometry2D.get_closest_point_to_segment(p, under.mouths[0][0], under.mouths[1][0])
					worst[2] = maxf(worst[2], p.distance_to(between) - under.mouths[0][2] - 4.0)
			u += 1.0
	return worst


func _bare_edges(plan: TownPlan, taken: Taken) -> Dictionary:
	var found := {}
	for road in plan.roads:
		if road.paving:
			continue
		for side: float in [-1.0, 1.0]:
			var u := 6.0
			while u < road.track.length - 6.0:
				var at := [Vector2.ZERO, Vector2.ZERO]
				if RealCity.brink(plan, road, u, side, at) < INF and not RealCity.has_wall(taken, at[0] + at[1] * 1.4, 2.6):
					found.get_or_add("bare edge of %s" % (road.name_at(u) if road.name_at(u) else road.kind.name), []).append(at[0])
				u += 3.0
	return found


## The road patrol, the cars it covers and its cones stand on the ground that one sees, and beside the lanes.
func _on_wheels(town: Town) -> void:
	var plan := town.plan
	var helps := town.find_children("*", "RoadHelp", true, false)
	var off := [0.0, 0.0] # the most that a wheel or a cone is above and below it
	var wheels := 0
	var nearest := INF
	for help: RoadHelp in helps:
		var feet: Array[Vector3] = []
		for car in help.cars:
			for hub in RoadHelp.HUBS:
				var wheel: Node3D = car.get_node(hub)
				feet.append(wheel.global_position - car.global_basis.y.normalized() * wheel.position.y)
			wheels += 4
			for edge in plan.edges:
				for lane: Track in edge.lanes[0] + edge.lanes[1]:
					for p in lane.points:
						if absf(p.x - car.global_position.x) < 12.0 and absf(p.y - car.global_position.z) < 12.0:
							var away := car.global_transform.affine_inverse() * Vector3(p.x, car.global_position.y, p.y)
							nearest = minf(nearest, absf(away.x))
		for cone in help.cones:
			feet.append(cone.global_position)
		for foot in feet:
			var p := Vector2(foot.x, foot.z)
			off[0] = maxf(off[0], foot.y - plan.height(p))
			off[1] = maxf(off[1], plan.height(p) + plan.heaped(p) - foot.y)
	check(helps.size() == int(plan.map.data.get("help", RoadHelp.USUAL)) and off[0] < 0.04 and off[1] < 0.04, "%d times help stands at the roadside, with %d wheels and the cones at most %.0f mm above the ground and %.0f mm in the snow" % [helps.size(), wheels, off[0] * 1000, off[1] * 1000])
	check(nearest > 2.0, "they stand %.1f m from the middle of the nearest lane" % nearest)
