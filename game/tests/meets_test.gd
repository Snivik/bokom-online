extends Check
## Races that gather at the roadside: who leads, who is in, what runs, and what becomes of it when people go.
## Scripted people drive their own cars here, as they do on their own computers, and the room only hears their states.
##   godot --headless --path game -s res://tests/meets_test.gd -- places estate | waits | race | crossing | trials | game

const FRAME := 1.0 / 60.0


## Hears what the server tells everybody.
class Ear extends Link:
	var said := {} # line -> everything that came, newest last

	func tell(who: int, packet: PackedByteArray, _sure := false) -> void:
		said.get_or_add(who, []).append(packet)

	## The last message of a kind for somebody, as [it, how many there were].
	func last(who: int, kind: int) -> Array:
		var all: Array = said.get(who, []).filter(func(one: PackedByteArray) -> bool: return one[0] == kind)
		return [all[-1] if all else PackedByteArray(), all.size()]


class Person:
	var player := Room.Player.new()
	var car: FreeCar
	var sim: Sim
	var driver: Rival
	var honks := false
	var waits := 0.0
	var run := {} # what START said
	var _streets := Traffic.new()

	func _init(plan: TownPlan, number: int, at: Vector2) -> void:
		player.id = number
		player.line = number + 100
		player.name = "Person %d" % number
		player.friend = Friend.new(plan, number)
		_streets.setup(plan, 0, at, 1)
		sim = Sim.new(plan, _streets)
		car = FreeCar.new(plan)
		sim.cars.append(car)
		car.place(at, Vector2.UP)

	func gone() -> void:
		_streets.free()


var room: Room
var ear := Ear.new()
var people: Array[Person] = []
var now := 1.0


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	match wanted[0] if wanted else "waits":
		"places": _places(wanted[1])
		"waits": _waits()
		"race": _race()
		"crossing": _crossing()
		"trials": _trials()
		"game": await _game()
	for one in people:
		one.gone()
	done()


func _open(map: String) -> void:
	room = Room.new(TownPlan.of(map), ear, 16, 5)
	root.add_child(room)


func _come(number: int, at: Vector2) -> Person:
	var one := Person.new(room.plan, number, at)
	people.append(one)
	room.enter(one.player, {})
	return one


func _pass(seconds: float, until := Callable()) -> bool:
	for i in int(seconds / FRAME):
		now += FRAME
		for one in people:
			one.car.signals = FreeCar.HORN if one.honks else 0
			if one.driver:
				if one.run and now >= one.run.at:
					one.car.held = false
				one.sim.advance(FRAME)
			if room.players.has(one.player.line):
				var s := Friend.state_of(one.car, now)
				s.time = now
				one.player.states = 0
				room.heard(one.player, Wire.state(s))
		room.tick(FRAME, now)
		for one in people:
			_obey(one)
		if until.is_valid() and until.call():
			return true
	return false


## Does what the game of a player does when a race starts: puts the car on the grid and lets somebody drive it.
func _obey(one: Person) -> void:
	var packet: PackedByteArray = ear.last(one.player.line, Wire.START)[0]
	if packet.is_empty() or one.run.get("raw") == packet:
		return
	one.run = Wire.heard(packet)
	one.run["raw"] = packet
	var meet := room.meets.all[int(one.run.i)]
	var spot := Meet.stand(room.plan, meet.about, meet.route, one.run.grid.map(func(id: Variant) -> int: return int(id)).find(one.player.id))
	one.car.place(spot[0], spot[1], 0.0, spot[2])
	one.car.held = true
	if not meet.line: # nothing to follow: it stays there
		return
	one.driver = Rival.new(one.car, meet.line, 0.80 + 0.04 * (one.player.id % 5))
	one.driver.u = one.driver.line.line.locate(one.car.at()).x
	one.sim.drivers.assign([one.driver])


func _wish(one: Person, what: String, n := 0) -> void:
	room.heard(one.player, Wire.talk(Wire.WISH, {"do": what, "n": n}))


func _beside(which: int, metres := 6.0, turn := 0.0) -> Vector2:
	return room.meets.all[which].at() + Vector2.from_angle(turn) * metres


# --- The places of a map --------------------------------------------------------------

func _places(map: String) -> void:
	_open(map)
	check(room.meets.all.size() >= 2, "%s: %d places to gather" % [map, room.meets.all.size()])
	var from := Time.get_ticks_msec()
	for meet in room.meets.all:
		if Meet.kind_of(meet.about) != "race":
			_other_place(meet)
			continue
		var way := meet.route
		var worst := -INF
		for u in range(0, int(way.length), 2):
			worst = maxf(worst, room.plan.edge(way.at(u), way.level(u)))
		var line := way.at(Meet.line_at(way))
		check(worst < -0.8 and way.length > 1500.0, "%s: %.1f km, all of it on roads (%.1f m from the edge at the narrowest)" % [meet.about.name, way.length / 1000.0, -worst])
		check(room.plan.edge(meet.at()) > 1.5 and line.distance_to(meet.at()) < Meet.GOES, "the lads stand beside the road, %.0f m from the line" % line.distance_to(meet.at()))
		var fits := true
		for i in Meet.MOST:
			var spot := Meet.place(way, i, meet.about.get("file", false))
			fits = fits and room.plan.edge(way.beside(spot.x, spot.y), way.level(spot.x)) < -0.9
		check(fits, "and %d cars have room on the grid" % Meet.MOST)
		while not meet.is_ready():
			meet.prepare(room.plan, room.sim.snow, Meets.WORK[1])
	print("lines worked out in %d ms" % (Time.get_ticks_msec() - from))
	for i in room.meets.all.size():
		for k in i:
			check(room.meets.all[i].at().distance_to(room.meets.all[k].at()) > Meets.HEARS * 2.0, "%s and %s are not within one horn" % [room.meets.all[i].about.id, room.meets.all[k].about.id])


## Somebody who has no race to offer.
func _other_place(meet: Meet) -> void:
	var at := meet.at()
	check(room.plan.edge(at) > 1.0 and meet.is_ready(), "%s: they stand %.1f m beside the road" % [meet.about.name, room.plan.edge(at)])
	var fits := PackedFloat32Array()
	for i in 16:
		var stand := Meet.stand(room.plan, meet.about, meet.route, i)
		if stand:
			fits.append(room.plan.edge(stand[0], stand[2]))
	check(Array(fits).all(func(edge: float) -> bool: return edge < -0.9), "and there is room for everybody who may be on a server")
	if meet.route:
		check(meet.route.at(maxf(float(meet.about.get("start", 0.0)), 0.0)).distance_to(at) < Meet.GOES, "where it begins")


# --- Several at once in what has no bots: a stage, a contest --------------------------------------

func _trials() -> void:
	_open("estate")
	var ids := room.plan.map.meets.map(func(one: Dictionary) -> String: return one.id)
	var rally := ids.find("rally")
	var drift := ids.find("drift")
	for i in 3:
		var one := _come(i + 1, _beside(rally, 6.0 + i, i * 1.5))
		_pass(0.2)
		one.honks = true
		_pass(0.2)
		one.honks = false
	_wish(people[0], "go")
	_pass(0.2)
	var starts := people.map(func(one: Person) -> float: return Wire.heard(ear.last(one.player.line, Wire.START)[0]).at)
	check(absf(starts[1] - starts[0] - Trial.APART) < 0.01 and absf(starts[2] - starts[1] - Trial.APART) < 0.01, "on the stage one starts after the other")
	_wish(people[0], "done", 1000)
	_pass(0.1)
	check(ear.last(people[0].player.line, Wire.RESULTS)[1] == 0, "nobody is done before it began")
	_pass(60.0)
	_wish(people[0], "done", 1000) # one second, says somebody who cheats
	_pass(0.1)
	var table := Wire.heard(ear.last(people[0].player.line, Wire.RESULTS)[0])
	var mine: Array = table.rows.filter(func(row: Array) -> bool: return int(row[3]) == 1)[0]
	check(float(mine[2]) > 50.0 and table.rows.size() == 8 and not table.end, "and nobody is faster than the clock (%.1f s)" % mine[2])
	# Meanwhile others begin something else.
	var four := _come(4, _beside(drift))
	var five := _come(5, _beside(drift, 9.0, 2.0))
	_pass(0.3)
	five.honks = true
	_pass(0.2)
	five.honks = false
	_wish(four, "go")
	_pass(0.2)
	check(room.meets.races.size() == 2 and ear.last(five.player.line, Wire.START)[1] == 1, "a contest at the same time")
	_wish(people[1], "done", 50000)
	_wish(people[2], "quit")
	_pass(0.1)
	table = Wire.heard(ear.last(people[0].player.line, Wire.RESULTS)[0])
	check(table.end and room.meets.races.size() == 1 and float(table.rows[-1][2]) < 0.0, "the stage is over once the last one is back or gives up, and the first one sees the whole table")
	_pass(Race.WAITS + 90.0)
	_wish(four, "done", 12000)
	_wish(five, "done", 25000)
	_pass(0.1)
	table = Wire.heard(ear.last(four.player.line, Wire.RESULTS)[0])
	var order: Array = table.rows.filter(func(row: Array) -> bool: return int(row[3]) > 0).map(func(row: Array) -> int: return int(row[3]))
	check(table.end and order == [5, 4] and table.rows[0][1] == "Серёга", "more points come first: %s" % [table.rows.map(func(row: Array) -> String: return "%s %d" % [row[1], row[2]])])
	check(room.meets.races.is_empty() and not room.sim.racers.people.any(func(who: Racers.Person) -> bool: return who.busy), "and the street racers may come by again")
	# A new car, which the others see.
	var was: int = ear.last(people[1].player.line, Wire.SEAT)[1]
	room.heard(four.player, Wire.talk(Wire.SEAT, {"car": "ore9"}))
	var said := Wire.heard(ear.last(people[1].player.line, Wire.SEAT)[0])
	check(was == 0 and said.get("car") == "ore9" and int(said.id) == 4 and four.player.friend.car.model.numbers == CarKit.numbers("ore9"), "somebody sits in another car, and all hear of it")
	check(ear.last(four.player.line, Wire.SEAT)[1] == 0, "but not they themselves")


# --- Who waits and who leads ----------------------------------------------------------------

func _ids(which := 0) -> Array:
	return room.meets.all[which].people.map(func(one: Room.Player) -> int: return one.id)


func _waits() -> void:
	_open("estate")
	var one := _come(1, _beside(0))
	_pass(0.3)
	check(_ids() == [1], "whoever comes first leads")
	var two := _come(2, _beside(0, 8.0, 2.0))
	_pass(0.3)
	check(_ids() == [1], "the next one is not in yet")
	two.honks = true
	_pass(0.2)
	two.honks = false
	check(_ids() == [1, 2], "a horn, and they are")
	var three := _come(3, _beside(0, 10.0, 4.0))
	three.honks = true
	_pass(0.2)
	three.honks = false
	check(_ids() == [1, 2, 3], "and so is the third")
	var told := Wire.heard(ear.last(three.player.line, Wire.MEET)[0])
	check(told["in"].map(func(id: Variant) -> int: return int(id)) == [1, 2, 3] and int(told.laps) == 2, "everybody hears of it")
	_wish(two, "laps", 5)
	check(room.meets.all[0].laps == 2, "only the leader chooses")
	_wish(one, "laps", 3)
	_wish(one, "cars", 99)
	check(room.meets.all[0].laps == 3 and room.meets.all[0].cars == Meet.MOST, "within reason")
	one.car.place(_beside(0, 200.0), Vector2.UP)
	_pass(3.0)
	check(_ids() == [1, 2, 3], "who drives off is not out at once")
	_pass(Meets.AWAY)
	check(_ids() == [2, 3], "but after a while, and then the next one leads")
	room.leave(two.player)
	_pass(0.1)
	check(_ids() == [3], "who leaves the game is out as well")
	_wish(three, "quit")
	three.car.place(_beside(0, 200.0), Vector2.UP)
	_pass(0.1)
	check(_ids() == [] and room.meets.all[0].laps == 2, "nobody left, and all is as before")
	check(room.sim.racers.people.all(func(who: Racers.Person) -> bool: return who.chase == null), "no street racer took any of the horns for a challenge")


# --- A race of four, whose leader goes home ----------------------------------------------------

func _race() -> void:
	_open("estate")
	for i in 4:
		var one := _come(i + 1, _beside(1, 6.0 + i, i * 1.5))
		_pass(0.2)
		one.honks = true
		_pass(0.2)
		one.honks = false
	check(_ids(1) == [1, 2, 3, 4], "four wait")
	_wish(people[1], "go")
	_pass(1.0)
	check(room.meets.races.is_empty(), "the second one cannot start it")
	_wish(people[0], "go")
	check(_pass(30.0, func() -> bool: return room.meets.races.size() == 1), "the leader can")
	var race := room.meets.races[0]
	check(race.drivers.size() == 4 and race.drivers.all(func(one: Race.Entry) -> bool: return one.rival == null), "four people need no bots")
	_pass(Race.WAITS - 0.2)
	check(people.all(func(one: Person) -> bool: return one.car.held) and race.drivers.all(func(one: Race.Entry) -> bool: return one.progress.distance() < 0.0), "all stand behind the line until it starts")
	_pass(25.0)
	check(people.all(func(one: Person) -> bool: return one.car.model.speed > 2.0), "then all drive")
	var moving := room.traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.out).size()
	check(moving >= room.plan.map.busy() * 0.7, "among the usual traffic (%d cars are out)" % moving)
	var places := Wire.read_places(ear.last(people[2].player.line, Wire.PLACES)[0])
	check(places and places[1] == 4, "and hear their place: %s" % [places])
	room.leave(people[0].player)
	_pass(5.0)
	check(room.meets.races.size() == 1 and not race.over, "the leader leaves the game, and the race goes on")
	_wish(people[1], "quit")
	check(race.drivers.filter(func(one: Race.Entry) -> bool: return one.out).size() == 2, "somebody else gives up")
	check(_pass(400.0, func() -> bool: return room.meets.races.is_empty()), "the others bring it to its end")
	var table := Wire.heard(ear.last(people[2].player.line, Wire.RESULTS)[0])
	print("  ", table.rows)
	check(table.end and table.rows.size() == 4 and table.rows[0][4] and table.rows[1][4] and float(table.rows[0][2]) <= float(table.rows[1][2]) and float(table.rows[3][2]) < 0.0, "a table for all four, whoever gave up last")
	check(ear.last(people[1].player.line, Wire.RESULTS)[1] > 0, "who gave up sees it too")
	check(not room.sim.racers.people.any(func(who: Racers.Person) -> bool: return who.busy), "the street racers may come by again")


# --- Two at the same time -------------------------------------------------------------------------

func _crossing() -> void:
	_open("estate")
	_come(1, _beside(0))
	_come(2, _beside(1))
	var idler := _come(3, GameMap.spot(room.plan.map.data.start.at))
	_pass(0.3)
	_wish(people[0], "laps", 2) # once they may just miss each other
	_wish(people[0], "cars", 6)
	_wish(people[1], "cars", 6)
	_wish(people[0], "go")
	_wish(people[1], "go")
	check(_pass(40.0, func() -> bool: return room.meets.races.size() == 2), "two races at once")
	var ids := []
	for race in room.meets.races:
		ids.append_array(race.drivers.map(func(one: Race.Entry) -> int: return one.id))
	check(ids.size() == 12 and ids.all(func(id: int) -> bool: return ids.count(id) == 1), "twelve cars, each with a number of its own")
	_pass(Race.WAITS + 12.0)
	check(Wire.heard(ear.last(people[0].player.line, Wire.START)[0]).i != Wire.heard(ear.last(people[1].player.line, Wire.START)[0]).i and ear.last(idler.player.line, Wire.START)[1] == 0, "each hears of their own, and who only drives about of none")
	var met := [INF]
	var all: Array[Race] = room.meets.races.duplicate()
	var ends := _pass(700.0, func() -> bool:
		for one in all[0].drivers:
			for other in all[1].drivers:
				met[0] = minf(met[0], one.car.at().distance_to(other.car.at()))
		return room.meets.races.is_empty())
	check(met[0] < 60.0, "they meet on the way, %.0f m apart" % met[0])
	check(ends and all.all(func(race: Race) -> bool: return race.drivers.any(func(one: Race.Entry) -> bool: return one.rival == null and one.took < INF)), "and both come to an end")
	for race in all:
		print("  %s: %s" % [race.meet.about.name, ", ".join(race.table(now).map(func(row: Array) -> String: return "%s %.0f" % [row[1], row[2]]))])
	_wish(idler, "go")
	check(_pass(200.0, func() -> bool: return room.meets.bots().is_empty()), "the bots go home when nobody looks")


# --- The real game, alone ----------------------------------------------------------------------------

func _game() -> void:
	const KEPT := "user://records_meets.cfg"
	DirAccess.remove_absolute(KEPT)
	var game := await open_game("estate", KEPT)
	game.set_process(false)
	var steps := func(seconds: float, use := {}, until := Callable()) -> bool:
		for i in int(seconds * 60.0):
			game._step(FRAME, game.NOTHING.merged(use, true))
			if until.is_valid() and until.call():
				return true
		return false
	game.play("roam")
	var which := 1
	var way: Track = game.meets.way(which)
	var u := Meet.line_at(way) - 14.0
	game.player.place(way.beside(u, 2.0), way.heading(u))
	steps.call(0.5)
	check(game.meets.leads() == which and "you lead" in game.hud.meet.line and game.hud.meet.hint, "near the lads: %s, %s" % [game.hud.meet.line, game.hud.meet.hint])
	check(game.hud.map.meets.size() == 5 and game.hud.map.meets[which][2] == "1 waiting", "the map says so too")
	steps.call(0.2, {"horn": true})
	check(game.menu.page == "meet", "the horn opens the sheet")
	var at: Vector2 = game.player.at()
	steps.call(0.5, {"gas": 1.0})
	game.meets.wish("cars", 5)
	steps.call(0.2)
	check(game.menu.page == "meet" and game.meets.now[which].cars == 5, "where the leader chooses")
	game.meets.wish("go")
	check(steps.call(3.0, {}, func() -> bool: return game.meets.run != null), "and starts it, without a long wait")
	check(game.menu.page == "" and game.player.held and game.event == game.meets.run and game.meets.run.slot == 4, "you stand on the grid behind four others")
	var bots: Array = game.online.friends.values().filter(func(one: Friend) -> bool: return one.bot)
	steps.call(1.5)
	check(bots.size() == 4 and bots.all(func(one: Friend) -> bool: return one.is_here() and one.car.at().distance_to(game.player.at()) < 40.0) and game.online.people().is_empty(), "the four are there")
	check(game.navigator.route == way, "the phone shows the way")
	steps.call(Race.WAITS)
	check(not game.player.held and game.hud.rows.size() == 3, "off it goes: %s" % [game.hud.rows])
	steps.call(6.0, {"gas": 1.0})
	game.pause(true)
	check(game.menu._list.get_children().any(func(one: Node) -> bool: return one is Button and one.text == "Leave the race"), "one can leave it from the pause")
	game.pause(false)
	game._back_on_the_road()
	check(way.locate(game.player.at()).y < 9.0, "R puts you back on the course")
	game.meets.quit()
	steps.call(1.0)
	check(game.event == null and game.hud.rows.is_empty() and game.navigator.route == null and game.online.inside, "then the night goes on")
	check(game.online.own.rooms.estate.meets.races.is_empty() and game.hud.table.is_empty(), "and a race without people is over")
	game.to_main_menu()
	check(game.hud.table.is_empty() and game.online == null, "and the menu clears it all")
	await close_game(game)
