extends Check
## Other cars must look real to somebody who drives through the town: nobody sees
## one appear or vanish, none turns tighter than a car can, and there are always
## some about. Arguments: the map, or none for all, and
## `highways` for the usual traffic with what comes on top on big roads.

const STEP := 1.0 / 120.0


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for id: String in wanted if wanted else GameMap.ids():
		if id != "highways":
			_watch(id, "highways" in wanted)
	done()


## With the cars for the highways there are more junctions at which two turn into each other, so the limits are wider.
func _watch(id: String, highways := false) -> void:
	var plan := TownPlan.of(id)
	var traffic := Traffic.new()
	var way: Track = plan.route(plan.map.data.tour.map(GameMap.spot), true) if plan.map.data.has("tour") else plan.roads[0].track
	traffic.setup(plan, plan.map.busy(), way.at(0.0), 5, 1, false, plan.map.busy_highways() if highways else 0)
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
		var before := traffic.cars.map(func(car: Traffic.Car) -> Array: return [car.where, car.yaw, car.loose, car.out])
		traffic.tick(STEP, [] as Array[FreeCar], eye)
		for k in traffic.cars.size():
			var car := traffic.cars[k]
			var was: Array = before[k]
			near += float(car.out and car.where.distance_to(eye) < 250.0) / (120 * SECONDS)
			if car.where.distance_to(was[0]) > 2.0:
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
