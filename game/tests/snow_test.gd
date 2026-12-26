extends Check
## The living snow, without a window.
##   godot --headless --path game -s res://tests/snow_test.gd -- state maps drive

func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["state", "maps", "drive"]:
		if wanted.is_empty() or part in wanted:
			call("_" + part)
	done()


## A straight piece of a road of this name, away from junctions: [road, metres along it].
func _piece(plan: TownPlan, called: String, long := 60.0) -> Array:
	var usual := plan.usual_snow()
	for r in plan.roads.size():
		var road := plan.roads[r]
		if road.name != called:
			continue
		var u := 20.0
		while u < road.track.length - long - 10.0:
			var plain := true
			for k in int(long / road.track.step):
				var row := usual.first[r] + int(u / road.track.step) + k
				plain = plain and not usual.patches.has(row) and not usual.sorts[row] & (SnowUsual.JOINED | SnowUsual.ROOFED)
				plain = plain and absf(road.track.bend(u + k * road.track.step, 8.0)) < 0.004
			if plain:
				return [r, u]
			u += 10.0
	return []


## Time goes by for somebody who stands there.
func _wait(snow: Snow, from: float, seconds: float, eye: Vector2) -> float:
	for i in int(seconds * 60.0):
		from += 1.0 / 60.0
		snow.tick(from, [eye])
	return from


func _state() -> void:
	var plan := TownPlan.of("cats")
	var snow := Snow.new(plan)
	# Clean at first, and then nobody comes to clean it.
	var spot := _piece(plan, "Ленинградский проспект")
	var r: int = spot[0]
	var road := plan.roads[r]
	var row := snow.row_at(r, spot[1])
	var at := road.track.at(spot[1])
	var lane: float = road.kind.lanes[1]
	var between: float = (road.kind.lanes[0] + road.kind.lanes[1]) * 0.5
	check(Surfaces.mix_of(snow.under(r, row, lane + Snow.TRACK)).x > 0.9 and Surfaces.mix_of(snow.under(r, row, between)).x > 0.7, "Leningradsky prospekt starts as clean asphalt")
	snow.tick(0.0, [at])
	var clock := _wait(snow, 0.0, 60.0, at)
	var soon := snow.under(r, row, between)
	clock = _wait(snow, clock, 240.0, at)
	var later := snow.under(r, row, between)
	check(soon.x > 0.06 and soon.x < 0.16 and later.x > soon.x + 0.12, "snow builds up between its lanes: %.1f cm after a minute, %.1f after five" % [soon.x * 20.0, later.x * 20.0])
	# Traffic drives through it.
	var fresh := snow.under(r, row, lane + 0.1)
	for i in 25:
		snow.press(r, row, lane + 0.1, 0.5)
	var pressed := snow.under(r, row, lane + 0.1)
	check(fresh.x > 0.1 and pressed.x < 0.02 and pressed.y > fresh.y + 0.04, "wheels press loose snow (%.2f) into packed snow (%.2f to %.2f)" % [fresh.x, fresh.y, pressed.y])
	# A plough clears its width and leaves a ridge to its right.
	snow.plough(r, row, lane - 1.7, lane + 1.7)
	var cleared := snow.under(r, row, lane + 0.8)
	var ridge := snow.under(r, row, lane + 2.1)
	check(Surfaces.mix_of(cleared).x > 0.9 and ridge.x > 0.6 and ridge.x > snow.under(r, row, lane - 2.1).x + 0.2, "a plough leaves asphalt, and a ridge of %.0f cm to its right" % (ridge.x * 20.0))
	for one: float in road.kind.lanes.slice(2):
		snow.plough(r, row, one - 1.7, one + 1.7)
	check(snow.under(r, row, lane + 2.1).x < 0.03 and snow.under(r, row, road.half - 0.9).x < 0.35, "the next ones hand it on, and the last one over the kerb")
	clock = _wait(snow, clock, 420.0, at)
	check(snow.under(r, row, between).x > 0.25, "seven minutes later it has snowed over again (%.0f cm)" % (snow.under(r, row, between).x * 20.0))
	# Left alone it is what the ploughs usually make of it.
	clock = _wait(snow, clock, 1500.0, at + Vector2(1000, 0))
	snow.tick(clock + 0.1, [at])
	_wait(snow, clock, 6.0, at)
	check(snow.under(r, row, between).x < 0.1, "half an hour after everybody has left it is clean again")
	# The other streets.
	spot = _piece(plan, "улица Климашкина")
	r = spot[0]
	row = snow.row_at(r, spot[1])
	lane = plan.roads[r].kind.lanes[0]
	var track := snow.under(r, row, lane + Snow.TRACK)
	var middle := snow.under(r, row, 0.0)
	var side := snow.under(r, row, plan.roads[r].half - 0.2)
	check(Surfaces.mix_of(track).z > 0.8 and middle.x > 0.45 and side.x > 0.7 and Surfaces.height_of(middle) > Surfaces.height_of(track) + 0.015, "a side street has packed tracks with a ridge between them and soft snow at its sides")
	var before := snow.line(row).duplicate()
	at = plan.roads[r].track.at(spot[1])
	snow.press(r, row, lane, 0.0)
	_wait(snow, clock, 300.0, at)
	check(snow.line(row) == before, "and stays like that")
	_costs(plan, at)


## What it costs a player's computer, and a server with players all over the map.
func _costs(plan: TownPlan, at: Vector2) -> void:
	var memory := OS.get_static_memory_usage()
	var snow := Snow.new(plan)
	var worst := 0
	var from := Time.get_ticks_usec()
	var place := Snow.Place.new()
	for i in 120 * 60:
		var t := Time.get_ticks_usec()
		snow.tick(i / 120.0, [at])
		worst = maxi(worst, Time.get_ticks_usec() - t)
	var each := (Time.get_ticks_usec() - from) / 7200.0
	for row in snow.usual.sorts.size(): # as if somebody had been everywhere
		snow._touch(row)
	var full := (OS.get_static_memory_usage() - memory) / 1048576.0
	check(each < 60.0 and worst < 3000 and full < 16.0, "it costs %.1f µs a tick (at most %d), and %.1f MB when somebody has been everywhere" % [each, worst, full])
	from = Time.get_ticks_usec()
	for i in 1000:
		snow.find(at + Vector2(i * 0.02, 0), 0, place)
		snow.press(maxi(place.road, 0), i, 1.0, 0.5)
	check(Time.get_ticks_usec() - from < 60000, "and %.0f µs for a wheel that presses it" % ((Time.get_ticks_usec() - from) / 1000.0))


func _maps() -> void:
	for id: String in ["cats", "rublevka", "estate"]:
		var plan := TownPlan.of(id)
		var usual := plan.usual_snow()
		var count := {"clean": 0, "ice": 0, "joined": 0, "roofed": 0}
		for row in usual.sorts.size():
			count.clean += int(usual.sorts[row] & SnowUsual.CLEAN != 0)
			count.joined += int(usual.sorts[row] & SnowUsual.JOINED == 3)
			count.roofed += int(usual.sorts[row] & SnowUsual.ROOFED != 0)
			count.ice += int(usual.patches.has(row))
		var all := float(usual.sorts.size())
		print("      %s: %.0f%% kept clean, %.0f%% junctions, %.1f%% patches of ice, %d m under a roof" % [id, count.clean / all * 100.0, count.joined / all * 100.0, count.ice / all * 100.0, count.roofed * 2])
		check(count.clean > 0 and count.ice / all < 0.08 and count.ice > 50, "%s has clean roads, and ice is the exception" % id)
		check(SnowUsual.new(plan).patches == usual.patches, "%s: the ice lies in the same places every time" % id)
		check(count.roofed > 0 or plan.lower.is_empty(), "%s: nothing lies in its tunnels" % id)
	# A crossing of two streets is ice, in the middle at least.
	var plan := TownPlan.of("estate")
	var snow := Snow.new(plan)
	var junction := plan.junctions[plan.nearest_junction(Vector2(410, -260))]
	var there := snow.look(junction.at + Vector2(1.0, 1.0))
	check(there.z > 0.3 and there.x < 0.15, "where streets cross, the tracks turn into ice")


## A car alone on a straight road, on one surface.
func _on(plan: TownPlan, spot: Array, snow: Vector3, speed: float) -> Array:
	var ground := Snow.new(plan)
	var r: int = spot[0]
	for i in 260:
		var row := ground.row_at(r, spot[1] - 20.0 + i * 2.0)
		var cells := ground._touch(row)
		for c in Snow.ACROSS:
			for part in 3:
				cells[c * 4 + part] = int(snow[part] * 255.0)
	var car := FreeCar.new(plan)
	car.snow = ground
	car.analog = true
	var track := plan.roads[r].track
	car.place(track.at(spot[1]), track.heading(spot[1]), speed)
	return [car, ground]


const ONES := {"asphalt": Vector3(0, 0, 0), "loose snow": Vector3(0.8, 0.1, 0), "packed snow": Vector3(0.05, 0.75, 0.05), "ice": Vector3(0, 0.1, 1.0)}


func _drive() -> void:
	var plan := TownPlan.of("estate")
	var spot := _piece(plan, "проспект Космонавтов", 160.0)
	var track := plan.roads[spot[0]].track
	var far := {}
	var side := {}
	var gains := {}
	for name_: String in ONES:
		# Brakes from 60 km/h.
		var car: FreeCar = _on(plan, spot, ONES[name_], 16.7)[0]
		car.brakes = 1.0
		car.steer = 0.0
		while car.model.speed > 0.5 and car.rolled < 200.0:
			car.tick(Sim.TICK)
		far[name_] = car.at().distance_to(track.at(spot[1]))
		# The hardest corner it holds at 50 km/h, before it leaves the road.
		car = _on(plan, spot, ONES[name_], 13.9)[0]
		var most := 0.0
		for i in 100:
			car.steer = minf(i / 50.0, 1.0)
			car.gas = 0.3
			car.tick(Sim.TICK)
			if car.edge < -2.5:
				most = maxf(most, absf(car.model.ay))
		side[name_] = most
		car = _on(plan, spot, ONES[name_], 5.0)[0]
		car.gas = 1.0
		for i in 120 * 5:
			car.steer = clampf(car.forward().angle_to(track.at(track.locate(car.at(), spot[1] + 40.0, 160.0).x + 15.0) - car.at()) * 2.5, -1.0, 1.0)
			car.tick(Sim.TICK)
		gains[name_] = car.model.speed * 3.6
		print("      %s: stops from 60 km/h in %.0f m, holds %.1f m/s² in a corner, reaches %.0f km/h in 5 s from 18" % [name_, far[name_], side[name_], gains[name_]])
	check(far.asphalt < far["packed snow"] * 0.92 and far["packed snow"] * 1.25 < far.ice, "asphalt bites and ice hardly brakes")
	check(side.asphalt > side["packed snow"] * 1.08 and side["packed snow"] > side["loose snow"] * 1.03 and side["loose snow"] > side.ice, "every surface holds a corner differently")
	check(gains["loose snow"] < gains["packed snow"] - 8.0, "loose snow drags")
	_ridge()


## From one pair of tracks into the next, over what lies between them.
func _ridge() -> void:
	var plan := TownPlan.of("cats")
	var spot := _piece(plan, "улица Новая Башиловка", 60.0)
	var road := plan.roads[spot[0]]
	var felt := {}
	for way: String in ["straight", "over"]:
		var car := FreeCar.new(plan)
		car.snow = Snow.new(plan)
		car.analog = true
		var lane: float = road.kind.lanes[1]
		car.place(road.track.beside(spot[1], lane), road.track.heading(spot[1]), 15.0)
		var kick := 0.0
		var splash := 0.0
		for i in 120 * 3:
			var aim: float = lane if way == "straight" else road.kind.lanes[2]
			var u := road.track.locate(car.at(), spot[1] + 20.0, 80.0).x
			car.steer = clampf(car.forward().angle_to(road.track.beside(u + 12.0, aim) - car.at()) * 2.5, -1.0, 1.0)
			car.gas = 0.4
			car.tick(Sim.TICK)
			kick = maxf(kick, car.tread.kick)
			splash = maxf(splash, car.tread.splash)
		felt[way] = [kick, splash]
	check(felt.straight[0] < 0.1 and felt.over[0] > 0.2 and felt.over[1] > 0.2, "changing lanes kicks (%.2f) and splashes (%.2f), staying in the tracks does not (%.2f)" % [felt.over[0], felt.over[1], felt.straight[0]])
	# Without steering, tracks lead a car that is a little off them back.
	var car := FreeCar.new(plan)
	car.snow = Snow.new(plan)
	var lane: float = road.kind.lanes[1]
	car.place(road.track.beside(spot[1], lane + 0.25), road.track.heading(spot[1]), 9.0)
	car.gas = 0.2
	for i in 120 * 4:
		car.tick(Sim.TICK)
	var off := road.track.locate(car.at(), spot[1] + 30.0, 80.0).y - lane
	check(absf(off) < 0.6, "hands off the wheel it stays in the tracks for 4 seconds (%.2f m off)" % off)
