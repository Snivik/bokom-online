extends Check
## Street racers in free roam: how they drive, come and go, and how a chase begins and ends, alone and with others.
##   godot --headless --path game -s res://tests/racers_test.gd -- "roam cats" | "chases ore good" | rules | meet | game | net

const FRAME := 1.0 / 60.0

var _at := Time.get_ticks_usec()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = ["rules", "meet", "game", "net", "roam", "estate"]
	for i in args.size():
		if args[i] == "roam":
			_roam(args[i + 1])
			break
		if args[i] == "chases":
			_chases(args[i + 1], args[i + 2])
			break
		await call("_" + args[i])
	done()


## Six minutes on the streets of a map, by itself.
func _roam(map: String) -> void:
	var plan := TownPlan.of(map)
	var traffic := Traffic.new()
	traffic.setup(plan, plan.map.busy(), Vector2.ZERO, 5, 1, false, plan.map.busy_highways())
	var sim := Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, 3)
	for who: int in [1, 4]:
		var racer := Pursuer.put(sim.racers, who, Pursuer.any_leg(sim.racers.roads, who), 30.0)
		racer.pace = Racer.CAST[who].roams
		var gone := 0.0
		var stood := 0.0
		var top := 0.0
		var hard := 0
		var calm := 9.0 # seconds since the last one
		var back := 0
		var spent := 0
		var over := 0 # steps in which it was in the snow beside the road
		for i in 120 * 360:
			sim.eye = racer.car.at()
			traffic.facing = racer.car.forward()
			var from := Time.get_ticks_usec()
			racer.think(Sim.TICK, sim.cars)
			spent += Time.get_ticks_usec() - from
			sim.drivers.clear()
			sim.step()
			gone += racer.car.model.speed * Sim.TICK
			top = maxf(top, racer.car.model.speed)
			stood += Sim.TICK if racer.car.model.speed < 1.0 else 0.0
			over += int(racer.car.bank.held)
			calm += Sim.TICK
			if racer.car.hit > 4.0:
				hard += int(calm > 2.0) # one crash is several knocks
				calm = 0.0
			racer.car.hit = 0.0
			if racer.lost_for > Sim.PATIENCE:
				racer.put_back(sim)
			if racer.gone:
				back += 1
				racer.leave()
				racer.set_off_along(PackedInt32Array([Pursuer.any_leg(sim.racers.roads, i)]))
				while not racer.ready_after(1000000):
					pass
				racer.appear(sim.racers.roads.at(racer._next_way[0] if racer.way.is_empty() else racer.way[0], 30.0))
		var pace := gone / 360.0 * 3.6
		check(pace > 50.0 and top < 32.0, "%s races through %s at %.0f km/h, %.0f at most" % [racer.name, map, pace, top * 3.6])
		check(stood < 40.0 and back <= 3 and hard <= 4, "and gets along: %.0f s standing, %d hard knocks, %d times lost" % [stood, hard, back])
		check(spent / (120 * 360) < 400, "thinking for %d us in a step" % (spent / (120 * 360)))
		sim.racers.on = false
		sim.cars.clear()
	traffic.free()


## A chase on an empty road, with cars that are put where they are needed.
func _rules() -> void:
	var plan := TownPlan.of("estate")
	var traffic := Traffic.new()
	traffic.setup(plan, 1)
	traffic.awake = 0
	var sim := Sim.new(plan, traffic)
	var racers := Racers.new(sim, 1)
	sim.racers = racers
	var racer := Pursuer.put(racers, 2, Pursuer.any_leg(racers.roads, 4), 90.0)
	var line := racer.line.line
	racer.u = 300.0
	racer.car.place(line.at(racer.u), line.heading(racer.u))
	var one := racers.add(FreeCar.new(plan))
	var two := racers.add(FreeCar.new(plan))
	racers.on = true
	for person in racers.people:
		person.due = INF
		person.car.shift(Vector2(5000, 5000))
	var heard := []
	racers.news.connect(func(who: Racers.Person, chase: Pursuit) -> void: heard.append([racers.people.find(who), chase.state]))
	var first := racer.line
	# The racer stands still: others are so many metres ahead of it for so long.
	var stay := func(person: Racers.Person, ahead: float, seconds: float, honks := false, speed := 20.0) -> void:
		for i in int(seconds * 120.0):
			var u := 300.0 + ahead
			person.car.place(line.at(u), line.heading(u), speed, line.level(u))
			person.car.signals = FreeCar.HORN if honks else 0
			if racer.prey:
				racer._hunt(Sim.TICK)
			racers.tick(Sim.TICK)
	var afresh := func() -> void:
		racer.rests = 0.0
		racer.line = first
		racer.u = 300.0
		racer.car.place(line.at(300.0), line.heading(300.0))
	var passes := func(ahead: float) -> void: # it drives on to there
		racer.car.place(line.at(300.0 + ahead), line.heading(300.0 + ahead))
	two.car.becomes(CarKit.numbers("ore"))
	stay.call(one, -80.0, 0.5, true)
	check(one.chase == null and heard.is_empty(), "nobody answers a horn from 80 m away")
	stay.call(one, -25.0, 0.3)
	stay.call(one, -25.0, 0.1, true)
	check(heard == [[0, Pursuit.ON]] and absf(one.chase.gap - 25.0) < 0.5 and racer.chased, "from 25 m behind it is a chase, and the gap is right")
	check(racer.car.model.numbers.is_empty() and racer.car.MASS == 1420.0, "it has the engine of whoever chases it, here that of the 2105")
	racer.car.signals = 0
	racer._signal(0.4)
	check(racer.car.signals & FreeCar.HORN and racer.car.signals & FreeCar.FLASH, "the racer honks back and flashes")
	stay.call(one, 8.0, Pursuit.PAST - 0.1)
	check(one.chase.state == Pursuit.ON and racer.prey == null, "a moment in front is not enough")
	stay.call(one, 8.0, 0.3)
	check(one.chase.state == Pursuit.SHAKES and heard[-1] == [0, Pursuit.SHAKES] and racer.prey == one.car, "then it has been passed, and hunts them")
	stay.call(one, Pursuit.GAP - 12.0, Pursuit.HOLDS + 3.0)
	check(one.chase.state == Pursuit.SHAKES and one.chase.progress() == 0.0 and absf(-one.chase.gap - Pursuit.GAP + 12.0) < 6.0, "with the racer %.0f m behind nobody has shaken it off" % -one.chase.gap)
	stay.call(one, Pursuit.GAP + 10.0, Pursuit.HOLDS * 0.6)
	var most: float = one.chase.progress()
	stay.call(one, Pursuit.GAP - 20.0, 2.0)
	check(most > 0.5 and absf(most - one.chase.progress() - 2.0 * Pursuit.DRAINS / Pursuit.HOLDS) < 0.1, "a gap counts up to %.0f%%, and when it closes the time runs back to %.0f%%" % [most * 100.0, one.chase.progress() * 100.0])
	passes.call(Pursuit.GAP - 12.0)
	stay.call(one, Pursuit.GAP - 20.0, Pursuit.BACK + 0.4)
	check(one.chase.state == Pursuit.ON and heard[-1] == [0, Pursuit.ON] and one.chase.progress() == 0.0 and racer.prey == null, "past them again it is the one to catch, and everything begins anew")
	afresh.call()
	stay.call(one, 8.0, 1.0)
	stay.call(one, Pursuit.GAP + 10.0, Pursuit.HOLDS + 0.5)
	check(one.chase == null and heard[-1] == [0, Pursuit.PASSED] and one.beaten[2] == 1 and racer.prey == null, "%.0f m for %.0f seconds settle it, and are remembered" % [Pursuit.GAP, Pursuit.HOLDS])
	racers.tick(Sim.TICK)
	check(racer.rests > 0.0, "then the racer has had enough for a while")
	stay.call(one, -20.0, 1.0)
	stay.call(one, -20.0, 0.2, true)
	check(one.chase == null, "right after it the racer only greets back")
	afresh.call()
	stay.call(one, -20.0, 1.6)
	stay.call(one, -20.0, 0.1, true)
	check(one.chase != null and one.chase.pace(0.0) > Pursuit.new(racer, two.car).pace(0.0), "then it goes on, and the racer tries harder than for somebody new")
	racer.car.hit = 6.0
	stay.call(one, 6.0, 3.5)
	check(one.chase.state == Pursuit.ON, "whoever knocks the racer aside has not passed yet")
	racer.car.hit = 0.0
	stay.call(one, 20.0, 6.0)
	check(one.chase.state == Pursuit.SHAKES, "but has, when that is over")
	check(one.chase.pace(0.0) == Pursuit.HUNTS and racer.car.model.torque == one.car.model.torque, "the racer hunts with all it has, and no more")
	one.chase.half = 1000.0
	check(one.chase.pace(0.0) < Pursuit.HUNTS - 0.1, "and tires in the end")
	passes.call(28.0)
	stay.call(one, 20.0, 1.5)
	afresh.call()
	stay.call(one, -150.0, 10.0)
	check(one.chase != null and one.chase.pace(0.0) < 0.75, "far behind the racer waits a little")
	one.car.shift(Vector2(0, 260))
	racers.tick(Sim.TICK)
	check(one.chase == null and heard[-1] == [0, Pursuit.LOST], "260 m away it is over")
	afresh.call()
	stay.call(one, 30.0, 2.0)
	stay.call(one, 30.0, 0.1, true)
	check(heard[-1] == [0, Pursuit.SHAKES], "honking at somebody behind: they hunt at once")
	stay.call(one, Pursuit.GAP + 10.0, Pursuit.HOLDS + 0.5)
	check(heard[-1] == [0, Pursuit.PASSED] and one.beaten[2] == 2, "and who gets away from them has beaten them")
	afresh.call()
	stay.call(one, -30.0, 2.0)
	stay.call(one, -30.0, 0.1, true)
	stay.call(two, -30.0, 2.0)
	stay.call(two, -30.0, 0.1, true)
	check(one.chase != null and two.chase != null, "two can be after the same one")
	stay.call(two, 8.0, 1.0)
	check(racer.prey == two.car and one.chase.state == Pursuit.ON, "it hunts the one who is past it")
	stay.call(two, Pursuit.GAP + 10.0, Pursuit.HOLDS + 0.5)
	check(two.chase == null and one.chase == null and heard.slice(-2) == [[0, Pursuit.TAKEN], [1, Pursuit.PASSED]], "whoever shakes it off first gets the respect")
	afresh.call()
	stay.call(two, -20.0, 2.0)
	stay.call(two, -20.0, 0.1, true)
	check(racer.car.MASS == 1030.0 and racer.car.model.torque < two.car.model.torque and racer.car.model.gears.size() == 4, "chased by a weaker car it has that one's engine, and holds some of it back")
	stay.call(two, 8.0, 1.0)
	check(racer.car.model.torque == two.car.model.torque, "but not when it hunts")
	two.chase = null
	afresh.call()
	stay.call(one, -20.0, 2.0)
	stay.call(one, -20.0, 0.1, true)
	racers.on = false
	check(heard[-1] == [0, Pursuit.OFF] and sim.cars.is_empty() and sim.drivers.is_empty(), "an event sends them all home")
	check(Array(Racers.tallies([2.0, "x", -4, 1e300, NAN, 7, 8])) == [2, 0, 0, Racers.MOST, 0] and Array(Racers.tallies({"a": 1})) == [0, 0, 0, 0, 0] and Array(Racers.tallies(null)) == [0, 0, 0, 0, 0], "nonsense about earlier chases does no harm")
	traffic.free()


## It is hard: a very good driver wins about every second chase, an average one hardly any.
func _chases(car: String, how: String) -> void:
	const MANY := 5
	var plan := TownPlan.of("cats")
	OpenField.numbers = CarKit.numbers(car)
	var won := 0
	var passed := 0
	var back := 0 # times that a racer got past them again
	var long := 0.0
	for who: int in [0, 3, 4]:
		for dice in MANY:
			var chase := Pursuer.go(plan, who, Pursuer.GOOD if how == "good" else Pursuer.AVERAGE, dice)
			won += int(chase.state == Pursuit.PASSED)
			passed += int(chase.turns > 0)
			back += chase.turns / 2
			long += chase.time / (3.0 * MANY)
	OpenField.numbers = {}
	var said := "%s: of %d chases a driver who is %s wins %d. They get past in %d, and %d times the racer comes past again. %.0f s" % [car, 3 * MANY, how, won, passed, back, long]
	if how == "good":
		check(won >= 4 and won <= 12 and passed >= won and back >= 1 and long > 60.0 and long < 280.0, said)
	else:
		# With branches on the roof these 15 happen to go well (6). In 48 others it won 11, and number 9 without them 16: see docs/cars/2101/fir.md.
		# The estate has 6 too. In 45 others it won 11, and the Öre 16: see docs/cars/2102/parts.md.
		check(won <= (6 if car in ["ore9fir", "tvaa", "tvaaled"] else 5) and long > 40.0, said)


## Somebody drives about for twelve minutes. Nobody may see a racer come or go.
func _meet() -> void:
	var plan := TownPlan.of("cats")
	var traffic := Traffic.new()
	traffic.setup(plan, plan.map.busy(), Vector2.ZERO, 5, 1, false, plan.map.busy_highways())
	var sim := Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, 2)
	while not sim.racers.roads.look():
		pass
	var me := FreeCar.new(plan)
	sim.cars.append(me)
	var pilot := Traffic.Car.new()
	pilot.where = GameMap.spot(plan.map.data.start.at)
	pilot.yaw = Vector2.UP.angle_to(GameMap.spot(plan.map.data.start.facing))
	pilot.cruise = 13.0
	traffic.join(pilot, plan.lane_at(pilot.where, pilot.forward()))
	sim.autopilot = pilot
	sim.racers.on = true
	sim.racers.add(me)
	var out := {}
	var met := {}
	var many := 0
	var seen := 0
	for i in 120 * 720:
		sim.eye = me.at()
		traffic.facing = me.forward()
		sim.step()
		for racer in sim.racers.cast:
			if racer.out != out.get(racer, false):
				out[racer] = racer.out
				met[racer] = false
				seen += int(traffic.is_seen(racer.car.at(), me.at()) or racer.car.at().distance_to(me.at()) < 100.0)
			if racer.out and not met[racer] and racer.car.at().distance_to(me.at()) < 60.0:
				met[racer] = true
				many += 1
	check(many >= 3 and many <= 12, "one meets %d of them in 12 minutes" % many)
	check(seen == 0, "and nobody sees them come or go")
	traffic.free()


## The real game: a racer near, the horn, the chase on the display, respect, and what is left of it.
func _game() -> void:
	const KEPT := "user://records_racers.cfg" # other tests run at the same time
	DirAccess.remove_absolute(KEPT)
	var game := await open_game("cats", KEPT)
	game.set_process(false)
	game.play("roam")
	var racers: Racers = game.online.own.rooms.cats.sim.racers
	for i in 60: # until the server inside the game has let it in
		if racers.people:
			break
		game._step(FRAME, game.NOTHING)
	var person: Racers.Person = racers.people[0]
	person.due = INF
	var leg := Pursuer.any_leg(racers.roads, 6)
	var racer := Pursuer.put(racers, 1, leg, 60.0)
	var behind := func(metres: float, seconds: float, honks := false) -> void:
		for i in int(seconds * 60.0):
			var u := racer.u - metres
			game.player.place(racer.line.line.at(u), racer.line.line.heading(u), racer.car.model.speed)
			game.last_position = game.player.pose(1.0).origin
			game._step(FRAME, game.NOTHING.merged({"horn": honks}, true))
	behind.call(25.0, 0.6)
	var theirs: FreeCar = game.online.racers.out[1].car # as it is shown here
	var look: CarLook = game.looks[theirs]
	check(look.node.visible and game.hud.tags.size() == 1 and game.hud.tags[0][1] == "Лёха" and "honk" in game.hud.tags[0][4], "a racer ahead has a name, and the display says what to do")
	behind.call(25.0, 0.2, true)
	check(person.chase != null and game.hud.chase.get("name") == "Лёха" and absf(game.hud.chase.gap - 25.0) < 3.0 and "Лёха" in game.hud._words, "G begins the chase: %s" % game.hud._words)
	var flashed := false
	for i in 40:
		behind.call(25.0, FRAME)
		flashed = flashed or look.flashes
	check(flashed, "with a flash of the lamps")
	behind.call(-9.0, 1.2)
	check(person.chase.state == Pursuit.SHAKES and "shake" in game.hud._words and game.hud.chase.state == Pursuit.SHAKES, "past it the display says what comes now: %s" % game.hud._words)
	behind.call(-Pursuit.GAP - 15.0, Pursuit.HOLDS * 0.5)
	check(game.hud.chase.progress > 0.3 and game.hud.chase.progress < 0.7, "and how far that is: %.0f%%" % (game.hud.chase.progress * 100.0))
	behind.call(-Pursuit.GAP - 15.0, Pursuit.HOLDS * 0.5 + 2.5)
	check(game.hud._title == "Respect" and game.hud.chase.is_empty() and Array(game.racers.beaten) == [0, 1, 0, 0, 0], "far enough in front for long enough: %s, %s" % [game.hud._title, game.hud._words])
	check(Racers.tallies(Records.new(KEPT).remembered("beaten", [])) == game.racers.beaten and game.racers.respect() == "Лёха 1", "that is kept for the next evening")
	game.pause(true)
	check(game.menu.page == "pause", "and stands on the page of the pause")
	game.pause(false)
	var car: Traffic.Car = racers.sim.traffic.cars[0]
	for i in 60 * 20: # somebody in the traffic honks back sooner or later
		car.out = true
		car.convoy = null
		car.where = game.player.at() + game.player.forward() * 12.0
		game._step(FRAME, game.NOTHING.merged({"horn": i % 40 < 10}, true))
		racer.rests = 9.0
		if car.is_honking():
			break
	check(car.is_honking(), "the traffic honks back now and then")
	gather(game, "ring")
	check(game.event is RaceRun and person.busy and person.chase == null, "in a race the street racers leave you alone")
	game.meets.quit()
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(not person.busy, "and after it they may come by again")
	await close_game(game)


## Two real players on a server: they have the same racer, and the server says how a chase goes.
func _net() -> void:
	var port := 25000 + OS.get_process_id() * 3 % 20000 # as in net_test.gd
	var host := Host.new()
	host.only = PackedStringArray(["cats"])
	host.port = port
	host.quiet = true
	root.add_child(host)
	await process_frame
	host.set_process(false)
	var room: Room = host.rooms.cats
	var game := await open_game("cats", "user://records_racers_net.cfg")
	game.set_process(false)
	game.records.remember("name", "Я")
	game.go_online("127.0.0.1", port)
	var bot := Bot.new(room.plan, "Лена", GameMap.spot(room.plan.map.data.start.at), 3)
	bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bot, game, 2.0)
	check(game.online.inside and room.sim.racers.people.size() == 2, "the server knows whom its racers may meet")
	for person in room.sim.racers.people:
		person.due = INF
	var racers := room.sim.racers
	var racer := Pursuer.put(racers, 4, Pursuer.any_leg(racers.roads, 6), 60.0)
	racers._met[racer] = true
	var follow := func(metres: float, seconds: float, honks := false) -> void:
		var until := Time.get_ticks_usec() + seconds * 1e6
		while Time.get_ticks_usec() < until:
			var ahead: Friend = game.online.racers.out.get(4)
			var u := racer.u - metres
			var facing := racer.line.line.heading(u)
			var beyond := maxf(u - racer.line.line.length, 0.0) # its line ends at whoever it hunts
			game.player.place(racer.line.line.at(u) + facing * beyond, facing, racer.car.model.speed)
			game.last_position = game.player.pose(1.0).origin
			if ahead and ahead.is_here():
				_off = maxf(_off, ahead.car.at().distance_to(racer.car.at()) if _count else 0.0)
			await _pass_time(host, bot, game, 0.0, honks)
	await follow.call(25.0, 1.0)
	_count = true
	await follow.call(25.0, 1.0)
	_count = false
	check(game.online.racers.out.has(4) and _off < 1.5 and game.looks.size() >= 1, "the racer of the server is on my street, %.2f m off at most" % _off)
	await follow.call(25.0, 0.3, true)
	await follow.call(25.0, 0.3)
	check(game.racers.chase.get("who") == 4 and game.racers.chase.state == Pursuit.ON and absf(game.racers.chase.gap - 25.0) < 8.0, "a horn on the wire begins a chase, %.0f m behind" % game.racers.chase.get("gap", 0.0))
	var before_it: int = game.racers.beaten[4]
	await follow.call(-9.0, 1.5)
	check(game.racers.chase.get("state") == Pursuit.SHAKES and racer.prey != null, "past it, it hunts me")
	await follow.call(-Pursuit.GAP - 15.0, Pursuit.HOLDS + 1.0)
	for i in 40: # a busy computer plays slower than the clock
		if game.racers.chase.is_empty():
			break
		await follow.call(-Pursuit.GAP - 15.0, 0.5)
	check(game.racers.chase.is_empty() and game.hud._title == "Respect" and game.racers.beaten[4] == before_it + 1, "and the server says who has won it")
	var apart := snow_apart(room.sim.snow, game.sim.snow, game.player.at())
	check(apart < 0.08, "the racer leaves about the same tracks there and here: %.1f%% of the snow lies differently until the server has told about it" % (apart * 100.0))
	# What the player's car gives a racer arrives there.
	await follow.call(8.0, 0.4)
	var hits := 0
	var before := racer.car.model.velocity()
	var me: Room.Player = host.players.values().filter(func(one: Room.Player) -> bool: return one.name == "Я")[0]
	for i in 60: # the server has to have heard that I am near
		if me.friend.car.at().distance_to(racer.car.at()) < Friend.NEAR - 1.0:
			break
		await follow.call(8.0, 0.05)
	before = racer.car.model.velocity()
	room._hit(me, Wire.hit(SharedRacers.FIRST + 4, Vector2(0, 900.0), 0.0))
	hits = int(racer.car.model.velocity().distance_to(before) > 0.3)
	room._hit(me, Wire.hit(SharedRacers.FIRST + 9, Vector2(0, 900.0), 0.0))
	check(hits == 1 and not SharedRacers.is_one(SharedRacers.FIRST + 5), "a hit reaches the racer, and one for nobody does nothing")
	# And one drives into another that stands there, on a straight street without anybody else.
	var street := Pursuer.any_leg(racers.roads, 6)
	var there := racers.roads.at(street, 60.0)
	var along := there.direction_to(racers.roads.at(street, 62.0))
	game.player.place(there - along * 9.0, along)
	for i in 100: # the server has to have heard it, or it takes the racer away again
		if me.friend.car.at().distance_to(there) < 10.0:
			break
		await _pass_time(host, bot, game, 0.05)
	var stands := Pursuer.put(racers, 3, street, 60.0)
	racers._met[stands] = true
	room.sim.drivers.erase(stands)
	stands.car.place(there, along)
	for other in room.sim.traffic.near(there, 40.0):
		other.out = false
	await _pass_time(host, bot, game, 0.6)
	game.player.place(there - along * 9.0, along, 11.0)
	await _pass_time(host, bot, game, 1.2)
	check(game.player.model.vx < 9.5 and stands.car.model.vx > 1.5 and stands.car.at().distance_to(there) > 0.8, "a bump is felt on both sides (I go %.1f, the racer %.1f m/s)" % [game.player.model.vx, stands.car.model.vx])
	room.sim.drivers.append(stands)
	var dice := RandomNumberGenerator.new()
	var fine := 0
	for i in 5000:
		var junk := PackedByteArray([Wire.CHASE])
		for k in dice.randi() % 9:
			junk.append(dice.randi() % 256)
		var read := Wire.read_chase(junk)
		fine += int(read.is_empty() or (read[0] < Racer.CAST.size() and read[1] <= Pursuit.OFF and is_finite(read[2]) and read[3] <= 1.0))
	check(fine == 5000 and Wire.read_chase(Wire.chase(3, Pursuit.ON, -12.34, 0.5))[2] == -12.3, "nonsense about chases is not believed")
	game.to_main_menu()
	await _pass_time(host, bot, game, 0.5)
	check(game.looks.is_empty() and game.sim.cars.size() == 1 and racers.people.size() == 1, "leaving clears it all away, here and there")
	bot.leave()
	host.link.hang_up()
	host.queue_free()
	await close_game(game)


var _off := 0.0
var _count := false


func _pass_time(host: Host, bot: Bot, game: Node3D, seconds: float, honks := false) -> void:
	var from := Time.get_ticks_usec()
	while true:
		await process_frame
		OS.delay_usec(maxi(int(FRAME * 1e6) - (Time.get_ticks_usec() - _at), 0))
		var gone := minf((Time.get_ticks_usec() - _at) / 1e6, 0.1)
		_at = Time.get_ticks_usec()
		host.tick(gone)
		bot.tick(gone)
		game._step(gone, game.NOTHING.merged({"horn": honks}, true))
		if (_at - from) / 1e6 >= seconds:
			return
