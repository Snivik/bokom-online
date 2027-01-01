extends Check
## Plays the rally stage and the drift contest from the lads at the roadside to the table, changes the car, and looks at the menu, all in the
## real game without a window, with a computer driver at your wheel.
##   godot --headless --path game -s res://tests/events_test.gd -- rally drift errand car menu

const FRAME := 1.0 / 60.0


## Counts the mouse movements that nothing on the screen has taken.
class Unhandled extends Node:
	var moves := 0

	func _unhandled_input(event: InputEvent) -> void:
		moves += int(event is InputEventMouseMotion)


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["rally", "drift", "errand", "car", "menu"]:
		if wanted.is_empty() or part in wanted:
			var kept := "user://records_events_%s.cfg" % part # they run side by side
			DirAccess.remove_absolute(kept)
			var game := await open_game("cats" if part == "errand" else "estate", kept)
			game.set_process(false) # stepped here, as fast as it goes
			await call("_" + part, game)
			await close_game(game)
	done()


func _nothing(use := {}) -> Dictionary:
	return {"steer": 0.0, "gas": 0.0, "brake": 0.0, "handbrake": false, "analog": true}.merged(use, true)


func _rally(game: Node3D) -> void:
	var event: RallyStage = gather(game, "rally")
	var start := event.route.at(event.start)
	check(game.player.at().distance_to(start) < 0.5 and game.player.held, "the stage begins on its line")
	check(event.route.length - event.start > 4600.0, "%.0f m of it" % (event.route.length - event.start))
	check(game.sim.cars.size() == 1 and game.online.own.rooms.estate.meets.bots().is_empty(), "nobody else on it but you")
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, event.route), 0.92)
	driver.traffic = game.traffic
	driver.u = driver.line.line.locate(game.player.at()).x
	var time := 0.0
	while is_instance_valid(event) and not event.over and time < 500.0:
		driver.think(FRAME, game.sim.cars)
		if driver.lost_for > 14.0:
			driver.lost_for = 0.0
			game._back_on_the_road()
		game._step(FRAME, _nothing({"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes}))
		time += FRAME
		if int(time * 60.0) % 600 == 0:
			await process_frame
	check(event.over and event.passed == 3, "the stage ends after three splits, %s" % Look.time(event.clock))
	var grades := event.notes.map(func(note: Dictionary) -> int: return note.grade)
	check(event.notes.size() > 12 and grades.min() <= 2 and grades.max() >= 4, "%d bends are called, from grade %d to %d" % [event.notes.size(), grades.min(), grades.max()])
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(game.event == null and game.online.inside and not game.in_menu and game.hud.table.get("rows", []).size() == 6, "then there is a table of six, and the night goes on: %s, %s" % [game.hud.table.title, game.hud.table.line])
	check(not is_nan(game.records.best("rally")), "the best time is remembered under its old name")
	check(is_equal_approx(game.headlights[0].spot_range, 95.0) and game.more_lamps == 1.0, "and the extra lamps are gone")
	# Leaving the stage does not count, and going back costs time.
	event = gather(game, "rally")
	while event.clock < 1.0:
		game._step(FRAME, game.NOTHING)
	game.player.place(event.route.at(2000.0), Vector2.UP)
	game._step(FRAME, game.NOTHING)
	check(event.mine.off and event.mine.u < event.start + 80.0, "a shortcut does not count")
	var before := event.clock
	game._back_on_the_road()
	var back: Vector2 = game.player.at()
	while game.player.at().distance_to(back) < 0.5 and event.clock < before + 20.0:
		game._step(FRAME, _nothing({"gas": 1.0}))
		if event.clock < before + 3.0:
			game._back_on_the_road() # pressing it again does not help
	var cost := event.clock - before
	check(back.distance_to(event.route.at(event.mine.u)) < 20.0 and cost > FreeCar.DUG_OUT and cost < FreeCar.DUG_OUT + 1.5, "R puts you back on the stage, and drives on after %.1f seconds" % cost)


func _drift(game: Node3D) -> void:
	var event: DriftContest = gather(game, "drift")
	var i := 0
	var bound := 0.0
	var backing := 0.0
	while not event.over and i < 60 * 120:
		# Circles round the middle lamp post, on the gas, with a dab of handbrake to start.
		var car: FreeCar = game.player
		var from := car.at() - Vector2(-200, 128)
		var tangent := Vector2(-from.y, from.x).normalized()
		var goal := from.normalized() * 15.0 + tangent * 13.0 - from
		var angle := car.model.velocity().angle_to(goal) if car.model.speed > 3.0 else car.forward().angle_to(goal)
		var t: float = event.clock
		if car.bank.held:
			backing = 1.5
		backing -= FRAME
		if backing > 0.0: # out of the snow
			game._step(FRAME, {"steer": 0.0, "gas": 0.0, "brake": 1.0, "handbrake": false, "analog": true})
		else:
			game._step(FRAME, {"steer": clampf(angle * 1.4 + 0.25, -1.0, 1.0), "gas": 0.95 if car.model.speed < 13.0 else 0.4, "brake": 0.0, "handbrake": fmod(t, 9.0) > 4.0 and fmod(t, 9.0) < 4.35, "analog": true})
		bound = maxf(bound, event.pot)
		i += 1
		if i % 600 == 0:
			await process_frame
	var score := event.score
	check(event.over and absf(event.clock - event.lasts) < 0.1, "the contest ends after %.0f seconds" % event.clock)
	check(event.score > 3000.0 and bound > 500.0, "circles round a lamp post score %d, best slide %d, longest %.1f s" % [event.score, bound, event.longest])
	for k in 30:
		game._step(FRAME, game.NOTHING)
	check(game.event == null and game.hud.table.rows.size() == 6 and game.hud.table.rows.any(func(row: Array) -> bool: return row[3] and row[2] == "%d" % roundi(score)), "the table has it: %s" % game.hud.table.title)
	check(absf(game.records.best("drift") - score) < 1.0, "and it is the best so far")
	event = gather(game, "drift")
	event.pot = 900.0
	event.knocked(1.5) # the tail in the snow
	var kept := event.pot
	event.knocked(5.0)
	check(kept == 900.0 and event.pot == 0.0, "a hard knock takes the points of the slide, a touch of the tail does not")


func _menu(game: Node3D) -> void:
	check(game.in_menu and game.menu.page == "main" and game.menu._list.get_children().map(func(one: Button) -> String: return one.text) == ["Free roam", "With friends", "Settings", "Quit"], "the game opens with a menu of four")
	var at: Vector2 = game.player.at()
	for i in 60:
		game._step(FRAME)
	check(game.player.at().distance_to(at) < 0.1, "the car stays parked behind the menu")
	(game.menu._list.get_child(0) as Button).pressed.emit()
	var world := WorldMap.of(self)
	check(world != null and world.chosen == world.home and not game.menu.visible, "Free roam begins on the world map")
	for i in 90:
		world.step(FRAME)
	world.pick()
	for i in 600:
		if is_instance_valid(world) and not world.is_queued_for_deletion():
			world.step(FRAME)
			game._step(FRAME)
	check(not game.in_menu and game.menu.page == "" and game.menu.visible and game.event == null and game.online.own != null, "and goes on in the car")
	# Without a window the mouse is never captured, so see whether its movement gets past the menu and the words.
	var seen := Unhandled.new()
	root.add_child(seen)
	for on: bool in [false, true]:
		game.hud.show_map(on)
		game.hud.show_controls(on)
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(-30, 0)
		move.position = root.get_visible_rect().size / 2.0
		root.push_input(move)
	game.hud.show_map(false)
	game.hud.show_controls(false)
	check(seen.moves == 2, "moving the mouse reaches the driver's head, also with the map and the keys shown")
	seen.queue_free()
	game.pause(true)
	check(game.paused and game.menu.page == "pause", "the game pauses with a menu")
	(game.menu._list.get_child(0) as Button).pressed.emit()
	check(not game.paused and game.menu.page == "", "and carries on")
	# Nobody has shown this player anything yet.
	for i in 120:
		game._step(FRAME, game.NOTHING)
	var way: Track = game.navigator.route
	check(way != null and way.length > 60.0 and way.length < 1200.0, "the phone draws the way to the nearest lads (%.0f m)" % (way.length if way else 0.0))
	for what: String in ["drift", "rally", "drift"]:
		var event := gather(game, what)
		check(event != null and event.data.id == what, "%s can be begun" % what)
		game.meets.quit()
		for i in 30:
			game._step(FRAME, game.NOTHING)
	check(game.event == null and game.sim.cars.size() == 1 and game.navigator.route == null, "one after another, and after the first the phone leads nowhere any more")


## There and back again, without the city in between: map_test.gd drives all of it.
func _errand(game: Node3D) -> void:
	var event: Errand = gather(game, "cats")
	for i in 60 * 5:
		game._step(FRAME, game.NOTHING)
	check(event.clock > 0.0 and not game.player.held and event.mine.u < 60.0, "somebody asks, and one may drive off from there")
	check(game.navigator.route == event.route, "the phone knows the way")
	event.mine.u = event.stop_u - 20.0 # as if one had driven there
	game.player.place(event.stop_at, event.route.heading(event.stop_u), 0.0, event.route.level(event.stop_u))
	for i in 60 * 6:
		game._step(FRAME, game.NOTHING)
	check(event.fed(), "the cats are fed after %s" % Look.time(event.there_at))
	event.mine.u = event.route.length - 60.0
	game.player.place(event.route.at(event.route.length - 3.0), event.route.heading(event.route.length - 3.0), 0.0, event.route.level(event.route.length - 3.0))
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(game.event == null and game.hud.table.get("title", "") == "Котаны накормлены, все довольны", "and all are happy: %s" % game.hud.table.get("line", ""))
	check(not is_nan(game.records.best("cats/cats")), "the time is remembered under its old name")


## Into another car in the middle of the street.
func _car(game: Node3D) -> void:
	game.play("roam")
	for i in 60:
		game._step(FRAME, game.NOTHING)
	var was: String = game.car_id
	var other: String = CarKit.DRIVEN.keys().filter(func(id: String) -> bool: return id != was)[-1]
	var at: Vector2 = game.player.at()
	var facing: Vector2 = game.player.forward()
	var nodes := 0
	game.pause(true)
	(game.menu._list.get_children().filter(func(one: Button) -> bool: return one.text.begins_with("Car: "))[0] as Button).pressed.emit()
	check(game.menu.page == "cars" and game.menu._list.get_child_count() == CarKit.DRIVEN.size() + 1, "the pause leads to the cars")
	var from := Time.get_ticks_msec()
	(game.menu._list.get_children().filter(func(one: Button) -> bool: return one.text == CarKit.DRIVEN[other][0])[0] as Button).pressed.emit()
	print("      takes %d ms" % (Time.get_ticks_msec() - from))
	await process_frame
	check(game.car_id == other and not game.paused and game.menu.page == "", "one click, and one sits in it")
	check(game.player.at().distance_to(at) < 0.1 and game.player.forward().dot(facing) > 0.999, "where the other one stood")
	check(game.player.model.numbers == CarKit.numbers(other) and game.camera.is_inside_tree() and game.camera.get_parent() == game.cabin and game.headlights.size() == 2 and game.navigator.is_inside_tree(), "with its engine, its lamps and the phone")
	for i in 5:
		game._step(FRAME, game.NOTHING)
	check(game.online.inside and (game.online.own.players.values()[0] as Room.Player).friend.kind == other, "and the server knows")
	check(game.records.remembered("car", "") == other, "it is the one of the next evening as well")
	for i in 90:
		game._step(FRAME, _nothing({"gas": 1.0}))
	check(game.player.model.speed > 3.0, "it drives")
	check(game.stays_in_car() == "Stop first.", "one does not get out at speed")
	game.change_car(was)
	check(game.car_id == other, "also not if somebody tries")
	for i in 600:
		game._step(FRAME, _nothing({"brake": 1.0 if game.player.model.vx > 0.5 else 0.0}))
	for k in 6: # again and again, and nothing of the old ones may stay
		game.player.place(at, facing)
		game.change_car(was if k % 2 == 0 else other)
		for i in 5:
			game._step(FRAME, game.NOTHING)
		await process_frame
		await process_frame
		if k == 1:
			nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	check(absi(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes) < 5, "the old cars are gone for good")
	var event := gather(game, "drift")
	check(event != null and game.stays_in_car() != "", "and not in the middle of a contest")
