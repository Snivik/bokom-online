extends Check
## Plays the errands and races of a map in the real game, without a window, with a computer driver at your wheel.
##   godot --headless --path game -s res://tests/map_test.gd -- cats [gathering ...]

const FRAME := 1.0 / 60.0


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	var map := wanted[0] if wanted else "cats"
	for meet in GameMap.open(map).meets:
		var kind := Meet.kind_of(meet)
		if not kind in ["errand", "race"] or wanted.size() > 1 and not meet.id in wanted.slice(1):
			continue
		var records := "user://records_test_%s_%s.cfg" % [map, meet.id]
		DirAccess.remove_absolute(records)
		var game := await open_game(map, records)
		game.set_process(false) # stepped here, as fast as it goes
		gather(game, meet.id)
		await call("_" + kind, game)
		await close_game(game)
	done()


func _errand(game: Node3D) -> void:
	var event: Errand = game.event
	check(game.player.at().distance_to(GameMap.spot(event.data.at)) < 20.0, "somebody asks, and one drives off from there")
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, event.route), 0.8)
	driver.u = driver.line.line.locate(game.player.at(), event.mine.u).x # it ends where it begins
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
	check(fed_at > 0.0, "the errand is done after %s" % Look.time(fed_at))
	check(event.over and event.mine.u > 0.0, "and home after %s with %d bumps, put back on the road %d times" % [Look.time(event.clock), event.bumps, rescued])
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(game.event == null and not game.hud.table.is_empty() and game.hud.table.title == event.data.ending if is_instance_valid(event) else game.hud.table.title != "", "%s: %s" % [game.hud.table.get("title"), game.hud.table.get("line")])
	check(not is_nan(game.records.best("cats/cats")), "the best time is remembered")


func _race(game: Node3D) -> void:
	var run: RaceRun = game.event
	var i := run.number
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, run.route), 0.92)
	driver.u = driver.line.line.locate(game.player.at()).x
	driver.traffic = game.traffic
	var time := 0.0
	while game.event and time < 1200.0:
		driver.think(FRAME, game.sim.cars)
		if driver.lost_for > 14.0:
			driver.lost_for = 0.0
			game._back_on_the_road()
		game._step(FRAME, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": false, "analog": true})
		time += FRAME
		if int(time * 60.0) % 600 == 0:
			await process_frame
	var table: Dictionary = game.hud.table
	check(game.event == null and not table.is_empty() and table.title != "Not finished", "%s ends after %s: %s" % [game.plan.map.meets[i].name, Look.time(time), table.get("rows", []).map(func(row: Array) -> String: return "%s %s" % [row[1], row[2]])])
