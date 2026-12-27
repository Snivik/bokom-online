extends Check
## Street racers in free roam: how they drive, come and go, and how a chase begins and ends, alone and with others.
##   godot --headless --path game -s res://tests/racers_test.gd -- "roam cats" | rules | chases | meet | game | net

const FRAME := 1.0 / 60.0

var _at := Time.get_ticks_usec()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = ["rules", "chases", "meet", "game", "net", "roam", "estate"]
	for i in args.size():
		if args[i] == "roam":
			_roam(args[i + 1])
			break
		await call("_" + args[i])
	done()


## Six minutes on the streets of a map, by itself.
func _roam(map: String) -> void:
	var plan := TownPlan.of(map)
	var traffic := Traffic.new()
	traffic.setup(plan, 9)
	var sim := Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, 3)
	for who: int in [1, 4]:
		var racer := Pursuer.put(sim.racers, who, Pursuer.any_leg(sim.racers.roads, who), 30.0)
		racer.pace = Racer.CAST[who].roams
		var gone := 0.0
		var stood := 0.0
		var top := 0.0
		var hard := 0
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
			hard += int(racer.car.hit > 4.0)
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
		check(pace > 60.0 and top < 32.0, "%s races through %s at %.0f km/h, %.0f at most" % [racer.name, map, pace, top * 3.6])
		check(stood < 25.0 and back <= 1 and hard <= 2, "and gets along: %.0f s standing, %d hard knocks, %d times lost" % [stood, hard, back])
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
	var stay := func(person: Racers.Person, ahead: float, seconds: float, honks := false, speed := 20.0) -> void:
		for i in int(seconds * 120.0):
			var u := racer.u + ahead
			person.car.place(line.at(u), line.heading(u), speed, line.level(u))
			person.car.signals = FreeCar.HORN if honks else 0
			racers.tick(Sim.TICK)
	stay.call(one, -80.0, 0.5, true)
	check(one.chase == null and heard.is_empty(), "nobody answers a horn from 80 m away")
	stay.call(one, -25.0, 0.3)
	stay.call(one, -25.0, 0.1, true)
	check(heard == [[0, Pursuit.ON]] and absf(one.chase.gap - 25.0) < 0.5 and racer.chased, "from 25 m behind it is a chase, and the gap is right")
	racer.car.signals = 0
	racer._signal(0.4)
	check(racer.car.signals & FreeCar.HORN and racer.car.signals & FreeCar.FLASH, "the racer honks back and flashes")
	stay.call(one, 8.0, 2.5)
	check(one.chase != null and one.chase.progress() > 0.7, "2.5 seconds in front are not enough")
	stay.call(one, -8.0, 1.5)
	check(one.chase != null and one.chase.progress() == 0.0, "and are lost by falling back")
	stay.call(one, 8.0, 3.2)
	check(one.chase == null and heard[-1] == [0, Pursuit.PASSED] and one.beaten[2] == 1, "3 seconds in front settle it, and are remembered")
	stay.call(one, 8.0, 1.0)
	stay.call(one, 8.0, 0.2, true)
	check(one.chase == null, "right after it the racer only greets back")
	racer.rests = 0.0
	stay.call(one, -20.0, 1.6)
	stay.call(one, -20.0, 0.1, true)
	check(one.chase != null and one.chase.pace(0.0) > Pursuit.new(racer, two.car).pace(0.0), "then it goes on, and the racer tries harder than for somebody new")
	racer.car.hit = 6.0
	stay.call(one, 6.0, 3.5)
	check(one.chase != null, "whoever knocks the racer aside has not passed yet")
	stay.call(one, 33.0, 9.0)
	check(one.chase == null and heard[-1] == [0, Pursuit.PASSED], "but may, when that is over")
	racer.rests = 0.0
	stay.call(one, -30.0, 2.0)
	stay.call(one, -30.0, 0.1, true)
	stay.call(one, -150.0, 10.0)
	check(one.chase != null and one.chase.pace(0.0) < 0.75, "far behind the racer waits a little")
	one.car.shift(Vector2(0, 260))
	racers.tick(Sim.TICK)
	check(one.chase == null and heard[-1] == [0, Pursuit.LOST], "260 m away it is over")
	racer.rests = 0.0
	stay.call(one, 30.0, 2.0)
	stay.call(one, 30.0, 0.1, true)
	check(heard[-1] == [0, Pursuit.COMES], "honking at somebody behind: they have to come past first")
	stay.call(one, -10.0, 0.2)
	check(heard[-1] == [0, Pursuit.ON], "and once they have, it begins")
	stay.call(two, -30.0, 2.0)
	stay.call(two, -30.0, 0.1, true)
	stay.call(two, 5.0, 3.3)
	check(two.chase == null and one.chase == null and heard.slice(-2) == [[0, Pursuit.TAKEN], [1, Pursuit.PASSED]], "two after the same one: whoever passes first gets the respect")
	racer.rests = 0.0
	stay.call(one, 30.0, 2.0)
	stay.call(one, 30.0, 0.1, true)
	stay.call(one, 60.0, Pursuit.GIVES)
	check(heard[-1] == [0, Pursuit.PASSED] and one.beaten[2] == 3, "holding them off for %d s at speed counts as well" % int(Pursuit.GIVES))
	racer.rests = 0.0
	stay.call(one, -20.0, 2.0)
	stay.call(one, -20.0, 0.1, true)
	racers.on = false
	check(heard[-1] == [0, Pursuit.OFF] and sim.cars.is_empty() and sim.drivers.is_empty(), "an event sends them all home")
	check(Array(Racers.tallies([2.0, "x", -4, 1e300, NAN, 7, 8])) == [2, 0, 0, Racers.MOST, 0] and Array(Racers.tallies({"a": 1})) == [0, 0, 0, 0, 0] and Array(Racers.tallies(null)) == [0, 0, 0, 0, 0], "nonsense about earlier chases does no harm")
	traffic.free()


## A good driver wins most chases, an average one some.
func _chases() -> void:
	var plan := TownPlan.of("cats")
	var won := [0, 0]
	var long := 0.0
	const MANY := 5
	for k in 2:
		for who: int in [0, 3, 4]:
			for dice in MANY:
				var chase := Pursuer.go(plan, who, [Pursuer.GOOD, Pursuer.AVERAGE][k], dice)
				won[k] += int(chase.state == Pursuit.PASSED)
				long += chase.time / (6.0 * MANY)
	check(won[0] >= 8 and won[1] >= 2 and won[0] > won[1], "of %d chases a good driver wins %d, an average one %d" % [3 * MANY, won[0], won[1]])
	check(long > 40.0 and long < 140.0, "and they take %.0f s" % long)


## Somebody drives about for twelve minutes. Nobody may see a racer come or go.
func _meet() -> void:
	var plan := TownPlan.of("cats")
	var traffic := Traffic.new()
	traffic.setup(plan, 9)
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
	var racers: Racers = game.sim.racers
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
	var look: CarLook = game.looks[racer.car]
	check(look.node.visible and game.hud.tags.size() == 1 and game.hud.tags[0][1] == "Лёха" and "honk" in game.hud.tags[0][4], "a racer ahead has a name, and the display says what to do")
	behind.call(25.0, 0.2, true)
	check(person.chase != null and game.hud.chase.get("name") == "Лёха" and absf(game.hud.chase.gap - 25.0) < 3.0 and "Лёха" in game.hud._words, "G begins the chase: %s" % game.hud._words)
	var flashed := false
	for i in 40:
		behind.call(25.0, FRAME)
		flashed = flashed or look.flashes
	check(flashed, "with a flash of the lamps")
	behind.call(-9.0, 3.4)
	check(game.hud._title == "Respect" and game.hud.chase.is_empty() and Array(game.racers.beaten) == [0, 1, 0, 0, 0], "in front for three seconds: %s, %s" % [game.hud._title, game.hud._words])
	check(Racers.tallies(Records.new(KEPT).remembered("beaten", [])) == game.racers.beaten and game.racers.respect() == "Лёха 1", "that is kept for the next evening")
	game.pause(true)
	check(game.menu.page == "pause", "and stands on the page of the pause")
	game.pause(false)
	var car: Traffic.Car = game.traffic.cars[0]
	for i in 60 * 20: # somebody in the traffic honks back sooner or later
		car.out = true
		car.convoy = null
		car.where = game.player.at() + game.player.forward() * 12.0
		game._step(FRAME, game.NOTHING.merged({"horn": i % 40 < 10}, true))
		racer.rests = 9.0
		if car.is_honking():
			break
	check(car.is_honking(), "the traffic honks back now and then")
	game.play("race" if game.plan.map.event("race") else game.plan.map.events[0].id)
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(racers.cast.all(func(one: Racer) -> bool: return not one.out) and not look.node.visible and not game.looks.has(racer.car), "no racers in an event")
	game.play("roam")
	for i in 30:
		game._step(FRAME, game.NOTHING)
	check(racers.on and is_instance_valid(look.node), "and in free roam they are back")
	await close_game(game)


## Two real players on a server: they have the same racer, and the server says how a chase goes.
func _net() -> void:
	var port := 25000 + OS.get_process_id() * 3 % 20000 # as in net_test.gd
	var host := Host.new()
	host.map_id = "cats"
	host.port = port
	host.quiet = true
	root.add_child(host)
	await process_frame
	host.set_process(false)
	var game := await open_game("cats", "user://records_racers_net.cfg")
	game.set_process(false)
	game.records.remember("name", "Я")
	game.go_online("127.0.0.1", port)
	var bot := Bot.new(host.plan, "Лена", GameMap.spot(host.plan.map.data.start.at), 3)
	bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bot, game, 2.0)
	check(game.online.inside and host.sim.racers.people.size() == 2, "the server knows whom its racers may meet")
	for person in host.sim.racers.people:
		person.due = INF
	var racers := host.sim.racers
	var racer := Pursuer.put(racers, 4, Pursuer.any_leg(racers.roads, 6), 60.0)
	racers._met[racer] = true
	var follow := func(metres: float, seconds: float, honks := false) -> void:
		var until := Time.get_ticks_usec() + seconds * 1e6
		while Time.get_ticks_usec() < until:
			var ahead: Friend = game.online.racers.out.get(4)
			var u := racer.u - metres
			game.player.place(racer.line.line.at(u), racer.line.line.heading(u), racer.car.model.speed)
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
	await follow.call(-9.0, 4.0)
	check(game.racers.chase.is_empty() and game.hud._title == "Respect" and game.racers.beaten[4] == before_it + 1, "and the server says who has won it")
	var apart := snow_apart(host.sim.snow, game.sim.snow, game.player.at())
	check(apart < 0.08, "the racer leaves about the same tracks there and here: %.1f%% of the snow lies differently until the server has told about it" % (apart * 100.0))
	# What the player's car gives a racer arrives there.
	var hits := 0
	var before := racer.car.model.velocity()
	var me: Host.Player = host.players.values().filter(func(one: Host.Player) -> bool: return one.name == "Я")[0]
	host._hit(me, Wire.hit(SharedRacers.FIRST + 4, Vector2(0, 900.0), 0.0))
	hits = int(racer.car.model.velocity().distance_to(before) > 0.3)
	host._hit(me, Wire.hit(SharedRacers.FIRST + 9, Vector2(0, 900.0), 0.0))
	check(hits == 1 and not SharedRacers.is_one(SharedRacers.FIRST + 5), "a hit reaches the racer, and one for nobody does nothing")
	# And one drives into a racer that stands there.
	host.sim.drivers.erase(racer)
	var there := racer.line.line.at(racer.u)
	racer.car.gas = 0.0
	racer.car.place(there, racer.line.line.heading(racer.u))
	await _pass_time(host, bot, game, 0.6)
	game.player.place(there - racer.car.forward() * 9.0, racer.car.forward(), 11.0)
	await _pass_time(host, bot, game, 1.2)
	check(game.player.model.vx < 9.5 and racer.car.model.vx > 1.5 and racer.car.at().distance_to(there) > 0.8, "a bump is felt on both sides (I go %.1f, the racer %.1f m/s)" % [game.player.model.vx, racer.car.model.vx])
	host.sim.drivers.append(racer)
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
