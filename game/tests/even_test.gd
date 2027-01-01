extends Check
## Nothing may make the whole picture flicker or the drive stutter. Parts: pace, eyes, lamps, recorder.


func _init() -> void:
	match OS.get_cmdline_user_args()[0]:
		"pace": _pace()
		"eyes": _eyes()
		"lamps": await _lamps()
		"recorder": await _recorder()
	done()


# --- An even pace ---------------------------------------------------------------------

## Lets a computer drive for a while whose graphics card needs `card` ms for a picture of 1080 lines, and the
## rest of it `other` ms. Now and then there is a picture of `hitch` ms. Returns how often the lines changed.
func _run(pace: Pace, hz: float, card: float, other := 2.0, hitch := 0.0, seconds := 60.0) -> int:
	var changes := 0
	var time := 0.0
	var next := 5.0
	while time < seconds:
		var busy := card * (1.0 - Pace.BY_LINES + Pace.BY_LINES * pow(Pace.lines / Pace.LINES, 2.0))
		var took := maxf(maxf(busy, other), 1000.0 / Pace.aim() if Pace.share else 0.0)
		if hitch > 0.0 and time > next:
			next += 5.0
			took = hitch
		changes += int(pace.tick(took, busy, hz))
		time += took / 1000.0
	return changes


func _new() -> Pace:
	Pace.forget()
	return Pace.new()


func _pace() -> void:
	for one: Array in [[120.0, 14.0, 60.0], [60.0, 14.0, 60.0], [144.0, 12.0, 72.0], [100.0, 14.0, 50.0], [75.0, 12.0, 75.0]]:
		var same := _run(_new(), one[0], one[1])
		check(Pace.aim() == one[2] and same == 0, "%.0f Hz and %.0f ms a picture: %.0f a second, and the lines never change (%d times)" % [one[0], one[1], Pace.aim(), same])
	var changes := _run(_new(), 120.0, 18.0)
	check(Pace.aim() == 60.0 and changes == 1 and Pace.lines > 850.0, "18 ms a picture: still 60 a second, of %.0f lines after %d change" % [Pace.lines, changes])
	changes = _run(_new(), 120.0, 14.0, 2.0, 120.0)
	check(changes == 0 and Pace.aim() == 60.0, "a hitch now and then is not a slow computer (%d changes)" % changes)
	changes = _run(_new(), 120.0, 10.0, 21.0)
	check(Pace.aim() == 40.0 and changes == 0, "where it is not the picture that is slow, the lines stay and it shows 40 a second evenly (%.0f, %d changes)" % [Pace.aim(), changes])
	var pace := _new()
	_run(pace, 120.0, 10.0, 21.0, 0.0, 10.0)
	_run(pace, 120.0, 10.0)
	check(Pace.aim() == 60.0, "when that is over it is back at %.0f" % Pace.aim())
	_run(_new(), 120.0, 5.0)
	check(Pace.aim() == 120.0, "a fast computer gets every beat of the screen (%.0f)" % Pace.aim())
	_run(_new(), 60.0, 30.0)
	check(Pace.aim() == 60.0 and Pace.lines == Pace.FEWEST, "a slow one on 60 Hz is not held at 30, but draws the fewest lines (%.0f)" % Pace.lines)
	changes = _run(_new(), -1.0, 14.0)
	check(Pace.aim() == 0.0 and changes == 0, "nobody knows how fast the screen is: v-sync alone")
	Pace.forget()


# --- Blinding headlights --------------------------------------------------------------

func _eyes() -> void:
	var eyes := Eyes.new()
	var least := 1.0
	var jump := 0.0
	for i in 60: # a car right before you, for a second
		var was := eyes.open()
		eyes.look(1.0, 1.0 / 60.0)
		least = minf(least, eyes.open())
		jump = maxf(jump, 1.0 - eyes.open() / was)
	check(least < 0.65, "headlights right in your eyes take away a good third of the light (%.2f stays)" % least)
	check(jump < 0.03, "and never more than 3 %% from one picture to the next (%.1f)" % (jump * 100.0))
	for i in 60 * 8:
		eyes.look(0.0, 1.0 / 60.0)
	check(eyes.open() > 0.97, "after eight seconds in the dark they are open again (%.2f)" % eyes.open())
	var turns := 0
	var way := -1.0
	var was := eyes.open()
	for i in 60 * 10: # a line of cars, one a second, each blinds for a third of it
		eyes.look(0.9 if i % 60 < 20 else 0.0, 1.0 / 60.0)
		if i > 60 and signf(eyes.open() - was) == -way and absf(eyes.open() - was) > 0.004:
			way = -way
			turns += 1
		was = eyes.open()
	check(turns <= 2, "a line of cars is one long dazzle, not one for each (%d turns)" % turns)


# --- Lamps of other cars --------------------------------------------------------------

func _lamps() -> void:
	var car := Traffic.Car.new()
	var lit := 0
	for i in 600: # wants to brake for one step in four, as whoever follows another car does
		car.press(i % 4 == 0, 1.0 / 120.0)
		lit += int(car.braking)
	check(lit == 0, "a touch on the brakes does not light the lamps (%d steps)" % lit)
	for i in 24:
		car.press(true, 1.0 / 120.0)
	check(car.braking, "braking does, within 0.2 s")
	var game := await open_game("rublevka")
	game.set_process(false)
	game.play("roam")
	game.leave_online() # so that the traffic is worked out here, step by step
	var traffic: Traffic = game.traffic
	_drive_past(game)
	var one: Traffic.Car
	for other in traffic.cars:
		if other.out and other.node.visible and not other.convoy:
			one = other
	one.loose = true
	one.braking = false
	var least := INF
	var most := 0.0
	var amber := {}
	for i in 240:
		one.blink = i / 60.0
		traffic.draw()
		await process_frame
		if i > 30:
			least = minf(least, one.look._tail.light_energy)
			most = maxf(most, one.look._tail.light_energy)
			amber[(one.look._glasses[0] as MeshInstance3D).get_instance_shader_parameter("own_lamps").z] = true
	check(most < least * 1.05, "a car that was hit does not flash red light into yours (%.1f to %.1f)" % [least, most])
	check(amber.size() == 2, "its amber lamps blink")
	await close_game(game)


## Three minutes behind and between the traffic: how long do its brake lamps burn?
func _drive_past(game: Node3D) -> void:
	var sim: Sim = game.sim
	var route: Track = game.plan.route((game.plan.map.data.tour as Array).map(GameMap.spot), true)
	var player: FreeCar = game.player
	player.towed = true
	var since := {} # car -> [whether they burn, picture in which that began]
	var lit := 0
	var short := 0
	var u := 14600.0
	for i in 60 * 180:
		u += 14.0 / 60.0
		player.high = game.plan.height(route.at(u), route.level(u))
		player.tow(route.beside(u, 2.05), route.heading(u), 14.0, 1.0 / 60.0)
		sim.eye = player.at()
		game.traffic.facing = player.forward()
		sim.advance(1.0 / 60.0)
		for car: Traffic.Car in game.traffic.cars:
			if not car.out or car.loose:
				since.erase(car)
			elif not since.has(car) or since[car][0] != car.braking:
				if since.has(car) and since[car][1] > 0:
					lit += int(not car.braking)
					short += int((i - since[car][1]) / 60.0 < (0.3 if since[car][0] else 0.13))
				since[car] = [car.braking, i if since.has(car) else 0]
	check(lit > 5 and short == 0, "brake lamps of the traffic never burn for less than 0.3 s or rest for less than 0.13 s (%d of %d did)" % [short, lit])


# --- The recorder ---------------------------------------------------------------------

func _recorder() -> void:
	var game := await open_game("rublevka")
	game.play("roam")
	for i in 5:
		await process_frame
	check(not Recorder.on and Recorder._noted.is_empty() and game.find_children("*", "Recorder", true, false).is_empty(), "there is no recorder until somebody asks for one, and nobody tells it anything")
	game._do("recorder")
	for i in 30:
		await process_frame
	var recorder: Recorder = game.recorder
	check(Recorder.on and recorder.pictures.size() >= 28, "one press starts it (%d pictures)" % recorder.pictures.size())
	var steps := 0.0
	for one in recorder.pictures:
		steps += one.steps
		if one.size() != Recorder.COLUMNS.size():
			check(false, "every picture has all columns")
			break
	check(steps > 0.0, "it hears of the steps of the simulation (%.0f)" % steps)
	var path := recorder.save("user://recorder_test.csv")
	var lines := FileAccess.get_file_as_string(path).split("\n", false)
	var table := Array(lines).filter(func(line: String) -> bool: return not line.begins_with("#"))
	check(table.size() == recorder.pictures.size() + 1 and (table[0] as String).split(",").size() == (table[-1] as String).split(",").size(), "and it writes a table with a line for each (%d)" % table.size())
	DirAccess.remove_absolute(path)
	var pictures: Array[Dictionary] = []
	for i in 100:
		pictures.append({"ms": 40.0 if i == 50 else 16.0, "blink": 20.0 if i in [20, 21] else 0.2})
	var sum := Recorder.sum_up(pictures)
	check(sum.long == 1 and sum.longest == 40.0 and sum.blinks == 2 and sum.strongest == 20.0, "it counts long pictures and blinks: %s" % Recorder.in_words(sum))
	recorder.free()
	check(not Recorder.on, "gone, it costs nothing again")
	Recorder.wanted = false
	await close_game(game)
