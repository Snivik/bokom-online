extends Check
## What the bots of a race can do: care about how far away the people are, get out of a tight spot, and get past a pack of
## ploughs without a pile-up. How whole races go is measured by field_test.gd.
##   godot --headless --path game -s res://tests/race_bots_test.gd -- heart | stuck | ridge | missed | ploughs

var plan: TownPlan


func _init() -> void:
	plan = TownPlan.of("estate")
	var wanted := OS.get_cmdline_user_args()
	for part: String in wanted if wanted else ["heart", "stuck", "ridge", "missed", "ploughs"]:
		call("_" + part)
	done()


func _line() -> Rival.Line:
	return Rival.plan_line(plan, Meet.way_of(plan, plan.map.meets[0]))


# --- Where the people are ------------------------------------------------------------------

func _heart() -> void:
	var line := _line()
	var car := FreeCar.new(plan)
	car.place(line.line.at(100.0), line.line.heading(100.0))
	var bot := RaceBot.new(car, line, 0.86, 1, 3)
	var torque := car.model.torque
	var after := func(gaps: Array, left := 5000.0, unseen := false) -> float:
		bot.left = left
		bot.unseen = unseen
		for i in 60 * 20:
			bot.feel(PackedFloat32Array(gaps), 1.0 / 60.0)
		return bot.heart
	var steps := [-300.0, -80.0, -40.0, 0.0, 60.0, 110.0, 300.0].map(func(gap: float) -> float: return after.call([gap]))
	var rises := true
	for i in steps.size() - 1:
		rises = rises and steps[i] <= steps[i + 1] + 0.01
	check(rises and steps[0] < -0.95 and absf(steps[3]) < 0.1 and steps[-1] > 0.95, "the further behind the harder it tries: %s" % [steps.map(func(one: float) -> float: return snappedf(one, 0.01))])
	check(car.model.torque == torque, "without a stronger engine as long as somebody could see it")
	after.call([300.0], 5000.0, true)
	check(car.model.torque > torque and car.model.torque <= torque * 1.0601, "and far behind, unseen, with %.0f%% more at most" % ((car.model.torque / torque - 1.0) * 100.0))
	after.call([0.0], 5000.0, true)
	check(car.model.torque == torque, "but never in a fight")
	check(absf(after.call([5.0, 900.0])) < 0.1, "somebody far ahead does not pull it away from whoever is beside it")
	check(absf(after.call([-400.0, 400.0])) < 0.35, "right between two it belongs to neither")
	check(after.call([300.0], 10.0) < 0.4 and after.call([-300.0], 10.0) > -0.4, "near the end it no longer matters: nobody is given a win")
	var slow := bot._allowed(20.0)
	after.call([-800.0], 5000.0, true)
	check(bot._allowed(20.0) < slow, "far ahead and out of sight it dawdles")
	check(after.call([]) == 0.0 or absf(bot.heart) < 0.01, "with nobody left it just drives")


# --- Tight spots ------------------------------------------------------------------------------

## Somebody stands there and does not move.
func _wreck(sim: Sim, at: Vector2, along: Vector2) -> void:
	var car := FreeCar.new(plan)
	car.place(at, along)
	car.held = true
	sim.cars.append(car)


func _seconds_to_get_going(called: String, off: float, turn: float, wrecks: Array) -> void:
	var line := _line()
	var traffic := Traffic.new()
	traffic.setup(plan, 1)
	traffic.awake = 0
	var sim := Sim.new(plan, traffic)
	var on := line.line
	var u := 330.0
	var car := FreeCar.new(plan)
	car.place(on.beside(u, off), on.heading(u).rotated(turn), 0.0, on.level(u))
	sim.cars.append(car)
	for one: Array in wrecks:
		_wreck(sim, on.beside(u + one[0], off + one[1]), on.heading(u).rotated(one[2]))
	var bot := RaceBot.new(car, line, 0.86, 3, 1)
	bot.u = u
	bot._off = 99.0
	sim.drivers.append(bot)
	var clock := 0.0
	var jumped := false
	var was := car.at()
	while clock < 30.0 and bot.u < u + 25.0:
		clock += Sim.TICK
		sim.eye = car.at() - on.heading(u) * 30.0 # somebody is right behind it and looks
		traffic.facing = on.heading(u)
		sim.step()
		jumped = jumped or car.at().distance_to(was) > 1.0
		was = car.at()
	check(clock < 12.0 and not jumped, "%s: on its way after %.1f s, %d tries%s" % [called, clock, bot.exit.tries, ", set down somewhere else" if jumped else ""])
	traffic.free()


func _stuck() -> void:
	_seconds_to_get_going("the nose against a wreck", 0.0, 0.0, [[4.4, 0.0, 0.0]])
	_seconds_to_get_going("one across the way", 0.0, 0.0, [[3.4, 0.3, PI * 0.5]])
	_seconds_to_get_going("one in front and one behind", 0.0, 0.0, [[4.6, 0.3, 0.1], [-7.5, 0.0, 0.0]])
	_seconds_to_get_going("the nose in a snowbank", 3.4, 0.9, [])
	_seconds_to_get_going("across the road", 1.0, 1.6, [])


## Across the snow between the way and a road two metres below it: four wheels in it, and no way up.
func _ridge() -> void:
	plan = TownPlan.of("cats")
	var ring: Dictionary = plan.map.meets.filter(func(one: Dictionary) -> bool: return one.id == "ring")[0]
	var line := Rival.plan_line(plan, Meet.way_of(plan, ring))
	var u := 2857.0
	for turn: float in [-1.35, 1.35]:
		for off: float in [-7.1, -5.2]:
			var traffic := Traffic.new()
			traffic.setup(plan, 1)
			traffic.awake = 0
			var sim := Sim.new(plan, traffic)
			var car := FreeCar.new(plan)
			car.place(line.line.beside(u, off), line.line.heading(u).rotated(turn))
			sim.cars.append(car)
			var bot := RaceBot.new(car, line, 0.86, 3, 1)
			bot.u = u
			bot._off = 99.0
			sim.drivers.append(bot)
			var clock := 0.0
			while clock < 20.0 and bot.u < u + 25.0:
				clock += Sim.TICK
				sim.eye = car.at() - line.line.heading(u) * 30.0
				traffic.facing = line.line.heading(u)
				sim.step()
			check(clock < 10.0, "over the snow between two roads, the nose %s: drives on after %.1f s" % ["down" if turn < 0.0 else "up", clock])
			traffic.free()
	plan = TownPlan.of("estate")


## Whoever left out a part of the way goes back to it: what comes after that does not count for the race.
func _missed() -> void:
	var line := _line()
	var traffic := Traffic.new()
	traffic.setup(plan, 1)
	traffic.awake = 0
	var sim := Sim.new(plan, traffic)
	var on := line.line
	var car := FreeCar.new(plan)
	car.place(on.at(700.0), on.heading(700.0), 12.0, on.level(700.0))
	sim.cars.append(car)
	var bot := RaceBot.new(car, line, 0.86, 3, 1)
	bot._off = 99.0
	sim.drivers.append(bot)
	var run := func(seconds: float, seen: bool) -> void:
		for i in int(seconds * 120.0):
			sim.eye = car.at() + Vector2(25.0, 0.0) if seen else car.at() + Vector2(3000.0, 0.0)
			traffic.facing = Vector2.LEFT
			bot.misses(true, on.at(450.0), Sim.TICK)
			var was := car.at()
			sim.step()
			if car.at().distance_to(was) > 5.0:
				return
	run.call(8.0, true)
	check(bot._missed > RaceBot.MISSES and car.at().distance_to(on.at(450.0)) > 60.0, "a bot that missed a part is not moved while somebody looks")
	run.call(8.0, false)
	check(car.at().distance_to(on.at(450.0)) < 60.0, "and then goes on where it left the way, %.0f m from there" % car.at().distance_to(on.at(450.0)))
	traffic.free()


# --- Ploughs --------------------------------------------------------------------------------------

func _ploughs() -> void:
	plan = TownPlan.of("cats") # the widest packs are there
	var rounds := Ploughs.rounds_of(plan)
	var way: Ploughs.Round = rounds[0]
	for one: Ploughs.Round in rounds:
		if one.most(400.0, 500.0) > way.most(400.0, 500.0):
			way = one
	var traffic := Traffic.new()
	traffic.setup(plan, 1)
	traffic.awake = 0
	traffic.escorted = true
	var pack: Ploughs = traffic.convoys.filter(func(one: Convoy) -> bool: return one is Ploughs)[0]
	pack.way = way
	pack._start(520.0)
	var line := Rival.plan_line(plan, way.track)
	var sim := Sim.new(plan, traffic)
	var bots: Array[RaceBot] = []
	for i in 6:
		var car := FreeCar.new(plan)
		var u := 430.0 - i * 9.0
		car.place(way.track.beside(u, way.lane(i % 2, u)), way.track.heading(u), 14.0)
		sim.cars.append(car)
		var bot := RaceBot.new(car, line, RaceBot.SORTS[i % 4].skill, i, i % 4)
		bot._off = 99.0
		sim.drivers.append(bot)
		bots.append(bot)
	var past := {}
	var knocks := 0
	var hardest := 0.0
	var clock := 0.0
	while clock < 60.0 and past.size() < bots.size():
		clock += Sim.TICK
		sim.eye = pack.cars[0].where
		sim.step()
		for bot in bots:
			if bot.car.hit > 3.0:
				knocks += 1
				hardest = maxf(hardest, bot.car.hit)
			bot.car.hit = 0.0
			if not past.has(bot) and way.track.locate(bot.car.at(), pack.cars[0].u, 200.0).x > pack.cars[0].u + 12.0:
				past[bot] = snappedf(clock, 0.1)
	check(past.size() == bots.size() and clock < 40.0, "six bots get past a pack of %d, the last one after %.0f s: %s" % [pack._many, clock, past.values()])
	check(knocks <= 2 and hardest < 7.0, "one after the other and not in a heap: %d knocks, the hardest %.1f m/s" % [knocks, hardest])
	traffic.free()
