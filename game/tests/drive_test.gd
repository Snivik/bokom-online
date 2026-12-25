extends Check
## The town and everything that drives in it, without a window.
##   godot --headless --path game -s res://tests/drive_test.gd -- roads banks traffic crashes rivals long

const FRAME := 1.0 / 60.0

var plan := TownPlan.of(GameMap.DEFAULT)


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["roads", "banks", "traffic", "crashes", "rivals", "long"]:
		if wanted.is_empty() or part in wanted:
			call("_" + part)
	done()


## Steer for a point ahead on a track.
func hold(car: FreeCar, track: Track, about := -1.0) -> float:
	var u := track.locate(car.at(), about).x
	var goal := track.at(u + 6.0 + car.model.speed * 0.55)
	return clampf(car.forward().angle_to(goal - car.at()) * 2.5, -1.0, 1.0)


func _roads() -> void:
	# Every place can be reached from every other.
	var seen := {0: true}
	var open := [0]
	while open:
		for arm: Array in plan.junctions[open.pop_back()].arms:
			for next: int in [plan.edges[arm[0]].a, plan.edges[arm[0]].b]:
				if next >= 0 and not seen.has(next):
					seen[next] = true
					open.append(next)
	check(seen.size() == plan.junctions.size(), "all %d junctions are connected" % seen.size())
	var km := 0.0
	var middle := -INF
	for road in plan.roads:
		km += road.track.length / 1000.0
		for i in range(3, int(road.track.length / 5.0) - 3): # the ends run into other, narrower roads
			middle = maxf(middle, plan.edge(road.track.at(i * 5.0)) + road.half)
	check(km > 15.0, "%.1f km of road" % km)
	check(middle < 0.6, "the middle of every road is clear (closest edge is %.1f m nearer than it should be)" % middle)
	var worst := -INF
	var stranded := 0
	for e in plan.edges.size():
		for way in 2:
			for i in plan.edges[e].lanes[way].size():
				var lane: Track = plan.edges[e].lanes[way][i]
				if not plan.edges[e].road.kind.traffic:
					continue
				for k in int(lane.length / 4.0):
					worst = maxf(worst, plan.edge(lane.at(k * 4.0)))
				var choices := plan.onward(e, way, i)
				stranded += int(choices.is_empty())
				for choice: Array in choices:
					for k in int((choice[3] as Track).length):
						worst = maxf(worst, plan.edge(choice[3].at(float(k))))
	check(worst < -1.2 and stranded == 0, "every lane and every turn stays %.1f m from the snowbanks, and none is a dead end" % -worst)
	var off := 0.0
	var ring := plan.roads[0].track
	for i in 300:
		var u := i * 17.3
		var spot := ring.locate(ring.beside(u, sin(i) * 6.0), u)
		off = maxf(off, maxf(absf(wrapf(spot.x - u, -ring.length / 2.0, ring.length / 2.0)), absf(spot.y - sin(i) * 6.0)))
	check(off < 0.6, "finding a place on a road works (off by %.2f m)" % off)
	var again := TownPlan.new(GameMap.open(GameMap.DEFAULT))
	check(again.edge(Vector2(12, 34)) == plan.edge(Vector2(12, 34)) and again.puddles.size() == plan.puddles.size(), "the plan comes out the same every time")


## Into the snowbank at many angles and speeds: must stay near the road, and be able to get out.
func _banks() -> void:
	var road := plan.roads[3].track # улица Победы
	var car := FreeCar.new(plan)
	var deepest := 0.0
	var stuck: Array[String] = []
	var knocked := 0.0
	var start := 330.0
	for speed: float in [6.0, 14.0, 24.0, 38.0]:
		for angle: float in [8.0, 25.0, 50.0, 90.0, 150.0]:
			for side: float in [-1.0, 1.0]:
				car.place(road.at(start), road.heading(start).rotated(deg_to_rad(angle) * side), speed)
				car.steer = 0.0
				car.gas = 0.0
				car.brakes = 0.0
				car.analog = false
				for i in 120 * 3:
					car.tick(Sim.TICK)
					deepest = maxf(deepest, car.edge)
				knocked = maxf(knocked, car.hit)
				var parked := car.at()
				var free := false
				for back: bool in [true, false, true, false]:
					for i in 120 * 3:
						# Aim along the road while rocking backwards and forwards.
						var u := road.locate(car.at(), start, 120.0).x
						var facing := 1.0 if car.forward().dot(road.heading(u)) > 0.0 else -1.0
						var want := clampf(car.forward().angle_to(road.at(u + 9.0 * facing) - car.at()) * 2.0, -1.0, 1.0)
						car.steer = -want if back else want
						car.gas = 0.0 if back else 0.8
						car.brakes = 1.0 if back else 0.0
						car.tick(Sim.TICK)
						deepest = maxf(deepest, car.edge)
						if parked.distance_to(car.at()) > 3.0 and car.edge < -1.8:
							free = true
				if not free:
					stuck.append("%.0f m/s at %.0f degrees" % [speed, angle * side])
	check(deepest < 2.6 and knocked > 3.0, "snowbanks hold the car (furthest %.1f m into the snow, lamp posts stand at 3.0)" % deepest)
	check(stuck.is_empty(), "the car can always get out of a snowbank %s" % [stuck if stuck else ""])
	# Glancing the bank at speed should cost some speed, not stop the car.
	car.place(road.beside(start, 2.0), road.heading(start).rotated(deg_to_rad(7.0)), 22.0)
	car.analog = true
	for i in 180:
		car.steer = hold(car, road, start) if i > 40 else 0.0
		car.gas = 0.7
		car.brakes = 0.0
		car.tick(Sim.TICK)
	check(car.model.speed > 13.0, "brushing the bank at 79 km/h leaves %.0f km/h" % (car.model.speed * 3.6))
	# Slides on purpose.
	car.place(road.at(start), road.heading(start), 14.0)
	car.analog = false
	var drift := 0.0
	var held := 0.0
	for i in 120 * 6:
		var t := i * Sim.TICK
		car.steer = 1.0 if t < 1.0 else -0.2
		car.gas = 1.0
		car.handbrake = t > 0.3 and t < 0.7
		car.tick(Sim.TICK)
		drift = maxf(drift, absf(car.model.drift_angle))
		held += Sim.TICK * float(absf(car.model.drift_angle) > 0.2)
	check(rad_to_deg(drift) > 20.0 and held > 0.6, "a handbrake flick slides to %.0f degrees and lasts %.1f s" % [rad_to_deg(drift), held])


func _with_traffic(count: int, eye: Vector2) -> Sim:
	var traffic := Traffic.new()
	traffic.setup(plan, count, eye)
	var sim := Sim.new(plan, traffic)
	sim.eye = eye
	return sim


func _traffic() -> void:
	# Five minutes at a busy corner.
	var eye := Vector2(4, 40)
	var sim := _with_traffic(9, eye)
	var crashed := 0
	var waited := 0.0
	var gone := 0.0
	var near := 0
	var from := Time.get_ticks_msec()
	for i in 120 * 300:
		sim.step()
		for car in sim.traffic.cars:
			if car.loose:
				crashed += 1
				sim.traffic._start_afresh(car, eye)
			waited = maxf(waited, car.waited)
			gone += car.speed * Sim.TICK
		near += int(i % 120 == 0 and sim.traffic.cars.any(func(car: Traffic.Car) -> bool: return car.where.distance_to(eye) < 120.0))
	check(crashed == 0 and waited < 9.5 and gone > 20000.0, "5 minutes of traffic: %.0f km, no crashes (%d), nobody stands longer than %.0f s" % [gone / 1000.0, crashed, waited])
	check(near > 150, "there is somebody about: a car within 120 m for %d of 300 seconds" % near)
	check((Time.get_ticks_msec() - from) / 18000.0 < 1.0, "traffic costs %.2f ms per frame" % ((Time.get_ticks_msec() - from) / 18000.0))
	# Stand in the lane: whoever comes up behind has to stop too.
	var lane: Track = plan.edges[0].lanes[0][0]
	for edge in plan.edges:
		if edge.road.name == "улица Победы" and edge.lanes[0] and (edge.lanes[0][0] as Track).length > 180.0:
			lane = edge.lanes[0][0]
	var car := FreeCar.new(plan)
	car.place(lane.at(130.0), lane.heading(130.0))
	sim.cars.append(car)
	sim.eye = car.at()
	var spot := plan.lane_at(lane.at(20.0), lane.heading(20.0))
	sim.traffic.put(sim.traffic.cars[0], spot[0], spot[1], spot[2], spot[3])
	for i in 120 * 20:
		sim.step()
	var behind := car.at().distance_to(sim.traffic.cars[0].where)
	check(car.hit == 0.0 and behind < 12.0, "a car stops %.1f m behind a parked player" % behind)
	sim.traffic.free()


## Head-on, from behind and from the side.
func _crashes() -> void:
	var road := plan.roads[3].track
	for title: String in ["head-on", "from behind", "from the side"]:
		var sim := _with_traffic(1, Vector2.ZERO)
		var other := sim.traffic.cars[0]
		var u := 560.0
		var spot := plan.lane_at(road.beside(u, -2.0 if title == "head-on" else 2.0), road.heading(u) * (-1.0 if title == "head-on" else 1.0))
		sim.traffic.put(other, spot[0], spot[1], spot[2], spot[3])
		var car := FreeCar.new(plan)
		match title:
			"head-on": car.place(road.beside(u - 45.0, -2.05), road.heading(u - 45.0), 20.0)
			"from behind": car.place(road.beside(u - 25.0, 2.05), road.heading(u - 25.0), 28.0)
			"from the side": car.place(road.beside(u + 13.0, -3.2), Track.right_of(road.heading(u)), 8.0)
		sim.cars.append(car)
		sim.eye = car.at()
		var wild := 0.0
		for i in 120 * 25:
			sim.step()
			wild = maxf(wild, maxf(car.model.speed, other.speed))
		check(car.hit > 2.0 and wild < 40.0 and is_finite(car.model.x) and is_finite(other.where.x) and car.edge < 2.6 and plan.edge(other.where) < 0.5,
			"%s crash: knock %.1f m/s, fastest %.0f km/h, both still on the road, other car drives on: %s" % [title, car.hit, wild * 3.6, not other.loose])
		sim.traffic.free()


## The computer's drivers get round without help.
func _rivals() -> void:
	for what: String in ["race", "rally"]:
		var data := plan.map.event(what)
		var route := TownEvent.route_of(plan, data)
		var start: float = data.start if what == "rally" else 24.0
		var line := Rival.plan_line(plan, route)
		var sim := Sim.new(plan)
		var car := FreeCar.new(plan)
		car.place(route.at(start), route.heading(start))
		var driver := Rival.new(car, line, 1.0)
		sim.cars.append(car)
		sim.drivers.append(driver)
		var stuck := 0.0
		var knock := 0.0
		while sim.clock < 400.0 and not (driver.laps > 0 or (what == "rally" and driver.u > line.line.length - data.end)):
			sim.step()
			stuck = maxf(stuck, driver.backing)
			knock = maxf(knock, car.hit)
			car.hit = 0.0
		var known := float(data.par) if what == "rally" else 86.0
		check(absf(sim.clock / known - 1.0) < 0.08 and stuck == 0.0 and knock < 4.0, "%s: %.1f km in %.0f s (expected %.0f), hardest knock %.1f m/s, never stuck" % [what, route.length / 1000.0, sim.clock, known, knock])
	# Put one into the snow, facing the wrong way.
	var route := TownEvent.route_of(plan, plan.map.event("race"))
	var car := FreeCar.new(plan)
	car.place(route.beside(300.0, 8.0), Track.right_of(route.heading(300.0)).rotated(0.6), 9.0)
	var driver := Rival.new(car, Rival.plan_line(plan, route), 0.9)
	var sim := Sim.new(plan)
	sim.cars.append(car)
	sim.drivers.append(driver)
	for i in 120 * 25:
		sim.step()
	check(driver.u > 380.0, "a rival in a snowbank facing the wrong way gets out and drives on (%.0f m in 25 s)" % (driver.u - 300.0))


## A long random drive must never produce nonsense.
func _long() -> void:
	var sim := _with_traffic(9, Vector2(4, 40))
	var car := FreeCar.new(plan)
	var road := plan.roads[3].track
	car.place(road.beside(700.0, 2.05), road.heading(700.0))
	sim.cars.append(car)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var fine := true
	var from := Time.get_ticks_msec()
	const MINUTES := 8
	for i in 60 * 60 * MINUTES:
		if i % 40 == 0:
			var lane := plan.lane_at(car.at(), car.forward()) if i % 120 == 0 else []
			car.steer = [-1.0, 0.0, 0.0, 1.0][dice.randi() % 4]
			if lane:
				var track: Track = plan.edges[lane[0]].lanes[lane[1]][lane[2]]
				car.steer = hold(car, track, lane[3])
			car.gas = 1.0 if dice.randf() < 0.75 else 0.0
			car.brakes = 1.0 if dice.randf() < 0.15 else 0.0
		car.handbrake = dice.randf() < 0.02
		sim.eye = car.at()
		sim.advance(FRAME)
		fine = fine and is_finite(car.model.x) and is_finite(car.model.yaw_rate) and car.edge < 2.7 and car.model.speed < 60.0 and absf(car.model.yaw_rate) < 12.0
	var cost := (Time.get_ticks_msec() - from) / float(60 * 60 * MINUTES)
	check(fine, "%d minutes of wild random driving stay sane (%.1f km)" % [MINUTES, car.rolled / 1000.0])
	check(cost < 1.5, "simulation costs %.2f ms per frame" % cost)
	sim.traffic.free()
