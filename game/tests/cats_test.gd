extends Check
## Plays the events of the real-streets map in the real game, without a window.
##   godot --headless --path game -s res://tests/cats_test.gd -- start errand ring

const FRAME := 1.0 / 60.0


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["start", "errand", "ring"]:
		if wanted.is_empty() or part in wanted:
			var game := await open_game("cats")
			DirAccess.remove_absolute("user://records_test_%s.cfg" % part)
			game.records = Records.new("user://records_test_%s.cfg" % part)
			game.set_process(false) # stepped here, as fast as it goes
			await call("_" + part, game)
			await close_game(game)
	done()


## The race leaves the yard in single file.
func _start(game: Node3D) -> void:
	game.play("ring")
	var event: NightRace = game.event
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, event.route), 0.85, NightRace.lead_line_for(game.plan, event.lead, event.data))
	driver.traffic = game.traffic
	var cars: Array[FreeCar] = game.sim.cars
	var length := event.lead.length
	var nearest := INF
	var time := 0.0
	while cars.any(func(car: FreeCar) -> bool: return event.lead.locate(car.at()).x < length - 1.0 and event.lead.at(event.lead.locate(car.at()).x).distance_to(car.at()) < 8.0) and time < 45.0:
		for i in cars.size():
			for k in i:
				nearest = minf(nearest, cars[i].at().distance_to(cars[k].at()))
		driver.think(FRAME, cars)
		game._step(FRAME, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": false, "analog": true})
		time += FRAME
	check(time < 30.0, "%d cars are out of the yard after %.1f s" % [cars.size(), event.clock])
	check(nearest > 5.0, "and nobody touches anybody: never nearer than %.1f m" % nearest)


func _errand(game: Node3D) -> void:
	game.play("cats")
	var event: Errand = game.event
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, event.route), 0.8)
	driver.traffic = game.traffic
	var car: FreeCar = game.player
	var time := 0.0
	var fed_at := 0.0
	var standing := 0.0
	var rescued := 0
	while not event.over and time < 620.0:
		driver.think(FRAME, game.sim.cars)
		var held := {"steer": car.steer, "gas": car.gas, "brake": car.brakes, "handbrake": false, "analog": true}
		var left := car.at().distance_to(event.stop_at)
		if not event.fed() and event.stop_u - event.mine.u < 60.0: # pull in to the bay
			held.steer = clampf(car.forward().angle_to(event.stop_at - car.at()) * 2.0, -1.0, 1.0) if left > 6.0 else 0.0
			var allowed := sqrt(4.0 * maxf(left - 5.0, 0.0))
			held.gas = clampf((allowed - car.model.speed) * 0.5, 0.0, 0.6)
			held.brake = clampf((car.model.speed - allowed) * 0.6, 0.0, 1.0)
		game._step(FRAME, held)
		if event.fed() and fed_at == 0.0:
			fed_at = event.clock
		standing = standing + FRAME if car.model.speed < 0.5 and event.clock > 5.0 and (event.fed() or event.stop_u - event.mine.u > 80.0) else 0.0
		if standing > 12.0 or driver.lost_for > 14.0 and left > 60.0:
			driver.lost_for = 0.0
			print("stood at ", event.mine.u, " ", car.at())
			rescued += 1
			standing = 0.0
			game._back_on_the_road()
		time += FRAME
		if int(time * 60.0) % 600 == 0:
			await process_frame
	check(fed_at > 0.0, "the cats are fed after %s" % Look.time(fed_at))
	check(event.over and event.mine.u > 0.0, "and home after %s with %d bumps, put back on the road %d times" % [Look.time(event.clock), event.bumps, rescued])
	check(not is_nan(game.records.best("cats/cats")) or not is_nan(game.records.best(event.record_name())), "the best time is remembered")


func _ring(game: Node3D) -> void:
	game.play("ring")
	var event: NightRace = game.event
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, event.route), 0.88, NightRace.lead_line_for(game.plan, event.lead, event.data))
	driver.traffic = game.traffic
	var time := 0.0
	while not event.over and time < 560.0:
		driver.think(FRAME, game.sim.cars)
		game._step(FRAME, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": false, "analog": true})
		time += FRAME
		if int(time * 60.0) % 600 == 0:
			await process_frame
	var theirs := event.theirs.map(func(rival: Array) -> int: return int(rival[1].distance()))
	check(event.over, "a lap of the ring ends after %s (%s)" % [Look.time(event.clock), game.menu.results.get("title", "not finished")])
	check(theirs.min() > event.route.length * 0.7, "nobody got lost: %s of %d m" % [theirs, event.route.length])
