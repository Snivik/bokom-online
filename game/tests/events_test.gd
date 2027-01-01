extends Check
## Plays every event from countdown to results in the real game, without a
## window, with a computer driver at your wheel.
##   godot --headless --path game -s res://tests/events_test.gd -- race rally drift menu

const FRAME := 1.0 / 60.0

var best_place := 6 # the furthest forward during a race


## Counts the mouse movements that nothing on the screen has taken.
class Unhandled extends Node:
	var moves := 0

	func _unhandled_input(event: InputEvent) -> void:
		moves += int(event is InputEventMouseMotion)


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["race", "rally", "drift", "menu"]:
		if wanted.is_empty() or part in wanted:
			var game := await open_game()
			DirAccess.remove_absolute("user://records_test.cfg")
			game.records = Records.new("user://records_test.cfg")
			game.set_process(false) # stepped here, as fast as it goes
			await call("_" + part, game)
			await close_game(game)
	done()


## Drive the event with a computer driver until the results or a time limit.
func play(game: Node3D, what: String, skill: float, limit: float) -> float:
	game.play(what)
	var route: Track = game.event.route
	var driver := Rival.new(game.player, Rival.plan_line(game.plan, route), skill)
	var time := 0.0
	best_place = 6
	while not game.event.over and time < limit:
		if what == "race" and game.event.clock > 10.0:
			best_place = mini(best_place, game.event.place_now())
		driver.think(FRAME, game.sim.cars)
		game._step(FRAME, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": false, "analog": true})
		time += FRAME
		if int(time * 60.0) % 600 == 0:
			await process_frame
	return time


func _race(game: Node3D) -> void:
	game.play("race")
	var at: Vector2 = game.player.at()
	for i in 60 * 3:
		game._step(FRAME, {"steer": 0.0, "gas": 1.0, "brake": 0.0, "handbrake": false, "analog": false})
	check(game.player.at().distance_to(at) < 0.1 and game.event.place_now() == 6, "nobody can jump the start, and you start last of six")
	await play(game, "race", 0.90, 400.0)
	var event: NightRace = game.event
	var rows: Array = game.menu.results.rows
	var times := event.theirs.map(func(rival: Array) -> float: return rival[1].distance())
	check(event.over and event.mine.laps == event.laps and rows.size() == 6 and game.menu.page == "results", "a race of %d laps ends with a table of six (%s, %s)" % [event.laps, game.menu.results.title, Look.time(event.clock)])
	check(times.min() > event.laps * event.route.length * 0.72, "and nobody was left behind (last one %.0f m from the finish)" % (event.laps * event.route.length - times.min()))
	check(not is_nan(game.records.best("race")), "the best time is remembered")
	var races := 1
	while best_place > 4 and races < 3: # traffic decides a lot: one race in six goes badly
		await play(game, "race", 0.90, 400.0)
		races += 1
	check(best_place <= 4, "a good driver can fight from 6th up to place %d (race %d of at most 3)" % [best_place, races])
	game.to_main_menu()
	check(game.sim.cars.size() == 1 and game.looks.is_empty() and game.traffic.awake == game.plan.map.busy() + game.plan.map.busy_highways(), "leaving the race clears it away")


func _rally(game: Node3D) -> void:
	await play(game, "rally", 0.92, 400.0)
	var event: RallyStage = game.event
	check(event.over and event.passed == 3, "the stage ends after three splits: %s, %s" % [game.menu.results.title, Look.time(event.clock)])
	var grades := event.notes.map(func(note: Dictionary) -> int: return note.grade)
	check(event.notes.size() > 12 and grades.min() <= 2 and grades.max() >= 4, "%d bends are called, from grade %d to %d" % [event.notes.size(), grades.min(), grades.max()])
	# Leaving the stage does not count, and going back costs time.
	game.play("rally")
	event = game.event
	for i in 60 * 6:
		game._step(FRAME, game.NOTHING)
	game.player.place(event.route.at(1500.0), Vector2.UP)
	game._step(FRAME, game.NOTHING)
	check(event.mine.off and event.mine.u < 100.0, "a shortcut does not count")
	var before := event.clock
	game._back_on_the_road()
	var back: Vector2 = game.player.at()
	while game.player.at().distance_to(back) < 0.5 and event.clock < before + 20.0:
		game._step(FRAME, {"steer": 0.0, "gas": 1.0, "brake": 0.0, "handbrake": false, "analog": false})
		if event.clock < before + 3.0:
			game._back_on_the_road() # pressing it again does not help
	var cost := event.clock - before
	check(back.distance_to(event.route.at(event.mine.u)) < 2.0 and cost > FreeCar.DUG_OUT and cost < FreeCar.DUG_OUT + 1.5, "R puts you back on the stage, and drives on after %.1f seconds" % cost)


func _drift(game: Node3D) -> void:
	game.play("drift")
	var event: DriftContest = game.event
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
	check(event.over and absf(event.clock - event.lasts) < 0.1, "the contest ends after %.0f seconds" % event.clock)
	check(event.score > 3000.0 and bound > 500.0, "circles round a lamp post score %d, best slide %d, longest %.1f s: %s" % [event.score, bound, event.longest, game.menu.results.title])
	event.over = false
	event.pot = 900.0
	event.knocked(1.5) # the tail in the snow
	var kept := event.pot
	event.knocked(5.0)
	check(kept == 900.0 and event.pot == 0.0, "a hard knock takes the points of the slide, a touch of the tail does not")


func _menu(game: Node3D) -> void:
	check(game.in_menu and game.menu.page == "main" and game.menu._list.get_child_count() == 9, "the game opens with a menu of nine")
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
	for what: String in ["race", "drift", "rally", "roam"]:
		game.play(what)
		for i in 10:
			game._step(FRAME)
	check(game.event == null and game.sim.cars.size() == 1, "events can be started one after another")
