extends Check
## Other cars must look real to somebody who drives through the town: nobody sees
## one appear or vanish, none turns tighter than a car can, and there are always
## some about. Arguments: the map, or none for all, and
## `highways` for the usual traffic with what comes on top on big roads, or `knocked` for those that somebody ran into.
## dice=7 gives other traffic than the usual dice=5.

const STEP := 1.0 / 120.0

var dice := 5


func _init() -> void:
	var wanted := Array(OS.get_cmdline_user_args())
	for word: String in wanted.duplicate():
		if word.begins_with("dice="):
			dice = word.to_int()
			wanted.erase(word)
	for id: String in wanted if wanted else GameMap.ids():
		if id == "knocked":
			_knock()
		elif id != "highways":
			_watch(id, "highways" in wanted)
	done()


## Whoever was hit drives on by itself, in the middle of a junction as well, and if others keep nudging it. They used to
## stand there for good, with everybody behind them.
func _knock() -> void:
	var plan := TownPlan.of("cats")
	var way: Track = plan.route(plan.map.data.tour.map(GameMap.spot), true)
	var hit := 0
	var gone := 0
	var longest := 0.0
	for k in 16:
		var traffic := Traffic.new()
		var eye := way.at(k * 450.0)
		traffic.setup(plan, plan.map.busy(), eye, k + 1)
		traffic.facing = way.heading(k * 450.0)
		var car: Traffic.Car
		for i in 120 * 60: # until somebody is right in a turn
			traffic.tick(STEP, [] as Array[FreeCar], eye)
			var turning := traffic.cars.filter(func(one: Traffic.Car) -> bool: return one.out and one.joining and not one.convoy and one.speed > 3.0 and absf(one.u - one.track.length * 0.5) < 2.0 and one.where.distance_to(eye) < 200.0)
			if turning:
				car = turning[0]
				break
		if car:
			hit += 1
			car.shove(car.right() * 4200.0 * (1.0 if k % 2 else -1.0), car.forward() * 0.6)
			car.struck(4.0)
			var took := 0.0
			while took < 30.0 and car.loose:
				traffic.tick(STEP, [] as Array[FreeCar], eye)
				took += STEP
				if fmod(took, 1.5) < STEP and car.loose: # those who want to get past
					car.shove(car.forward() * 900.0, Vector2.ZERO)
					car.struck(1.2)
			gone += int(not car.loose)
			longest = maxf(longest, took)
		traffic.free()
	check(hit >= 8 and gone == hit and longest < 16.0, "%d cars were hit in the middle of a turn and nudged on, %d of them drove on, the last after %.1f s" % [hit, gone, longest])


## In a sharp bend of a road its lanes are made rounder, and that must not take them into the snow.
func _lanes(id: String, plan: TownPlan) -> void:
	var many := 0
	var worst := -INF
	var there := Vector2.ZERO
	for e in plan.edges.size():
		for way in 2:
			for i in plan.edges[e].lanes[way].size():
				if not plan.is_through(e, way, i):
					continue
				many += 1
				var lane: Track = plan.edges[e].lanes[way][i]
				var high := plan.height(lane.at(0.0))
				for k in int(lane.length * 2.0) + 1:
					var p := lane.at(k * 0.5)
					var level := plan.level_at(p, high)
					high = plan.height(p, level)
					if plan.edge(p, level) > worst:
						worst = plan.edge(p, level)
						there = p
	check(many > 50 and worst < 0.5, "%s: the middle of each of %d lanes stays on the road (nearest to leaving it at %s, %.1f m)" % [id, many, there.round(), worst])


## With the cars for the highways there are more junctions at which two turn into each other, so the limits are wider.
func _watch(id: String, highways := false) -> void:
	var plan := TownPlan.of(id)
	if not highways:
		_lanes(id, plan)
	var traffic := Traffic.new()
	var way: Track = plan.route(plan.map.data.tour.map(GameMap.spot), true) if plan.map.data.has("tour") else plan.roads[0].track
	traffic.setup(plan, plan.map.busy(), way.at(0.0), dice, 1, false, plan.map.busy_highways() if highways else 0)
	var caught := 0
	var moved := 0
	var spun := 0
	var sharpest := 0.0
	var near := 0.0
	var knocked := 0
	var off := 0
	const SECONDS := 300
	for i in 120 * SECONDS:
		var u := i * STEP * 15.0
		var eye := way.at(u)
		traffic.facing = way.heading(u)
		var before := traffic.cars.map(func(car: Traffic.Car) -> Array: return [car.where, car.yaw, car.loose, car.out, car.life])
		traffic.tick(STEP, [] as Array[FreeCar], eye)
		for k in traffic.cars.size():
			var car := traffic.cars[k]
			var was: Array = before[k]
			near += float(car.out and car.where.distance_to(eye) < 250.0) / (120 * SECONDS)
			if car.where.distance_to(was[0]) > 2.0 or car.life != was[4]: # it may start afresh right where it was
				moved += 1
				caught += int(was[3] and traffic.is_seen(was[0], eye)) + int(car.out and traffic.is_seen(car.where, eye))
			elif car.out and not car.loose:
				var rate := absf(wrapf(car.yaw - was[1], -PI, PI)) / STEP
				sharpest = maxf(sharpest, rate * STEP)
				spun += int(rate > maxf(car.speed, 0.5) / 3.4)
				off += int(i % 60 == 0 and plan.edge(car.where, car.level) > 0.9)
			knocked += int(car.loose and not was[2])
	if highways:
		id += " with highways"
	check(caught == 0 and moved > 20, "%s: %d cars came and went in %d minutes, %d of them in plain sight" % [id, moved, SECONDS / 60, caught])
	check(spun < 40 and sharpest < deg_to_rad(5.0 if highways else 3.0), "%s: cars turn like cars (%d steps too tight, at most %.1f degrees at once)" % [id, spun, rad_to_deg(sharpest)])
	check(near > plan.map.busy() * 0.3, "%s: %.1f of %d cars are within 250 m" % [id, near, plan.map.busy()])
	check(knocked <= (6 if highways else 2) and off <= (4 if highways else 0), "%s: %d knocks among themselves, %d looks at a car off the road" % [id, knocked, off])
	traffic.free()
