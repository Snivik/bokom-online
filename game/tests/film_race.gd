extends SceneTree
## A race of a gathering as somebody sees it from the seat: the real game with its own server, and RacingPerson at the wheel.
##   tools/film.sh name race/ring/60/25            25 seconds of the race of the gathering `ring`, from its 60th second on
##   tools/film.sh name race/ring/60/25/good/6     a good driver, and six cars. Also weak, average, ace
## Without a film it says every second who is where: godot --headless --path game -s res://tests/film_race.gd -- race/ring/0/300 --map=cats
const F := 1.0 / 60.0
const HURRY := 12 # steps to a picture until the film begins


func _init() -> void:
	Volumes.put(Volumes.MUSIC, 0)
	var said := OS.get_cmdline_user_args()[0].split("/")
	var from := said[2].to_float()
	var until := from + said[3].to_float()
	seed(said[6].to_int() if said.size() > 6 else 1)
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg")
	game.glass_state = "clear"
	root.add_child(game)
	while not game.ready_to_play:
		await process_frame
	game.set_process(false)
	game.play("roam")
	game.leave_menu()
	var room: Room = game.online.own.rooms.values()[0]
	var i: int = game.plan.map.meets.find_custom(func(one: Dictionary) -> bool: return one.id == said[1])
	var meet := room.meets.all[i]
	game.player.place(meet.route.beside(Meet.line_at(meet.route) - 14.0, 3.0), meet.route.heading(Meet.line_at(meet.route) - 14.0))
	while game.meets.leads() != i:
		game._step(F, game.NOTHING)
	game.meets.wish("cars", said[5].to_int() if said.size() > 5 else 6)
	game.meets.wish("go")
	while not game.meets.run:
		game._step(F, game.NOTHING)
	var maker := LineMaker.new(game.plan, meet.route, 0.1)
	maker.ground = game.sim.snow
	while not maker.work(1000000):
		pass
	var race := room.meets.races[0]
	while room.time < race.starts - 1.0:
		game._step(F, game.NOTHING)
	var who := RacingPerson.new(game.player, game.sim, game.traffic, maker.made, said[4] if said.size() > 4 else "average")
	var steps := 0
	var films := false
	while room.time - race.starts < until and not race.over and game.meets.run:
		if room.time >= race.starts:
			who.drive()
		game._step(F, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": game.player.handbrake, "analog": true})
		steps += 1
		if steps % 60 == 0:
			_tell(race, room.time - race.starts)
		if room.time - race.starts >= from - 1.0 or steps % HURRY == 0: # a second for what settles
			await process_frame
		if not films and room.time - race.starts >= from:
			films = true
			print("film begins at frame %d" % Engine.get_process_frames())
	game.queue_free()
	await process_frame
	quit()


## How far everybody is from the person, in metres along the way, and how many ordinary cars are near.
func _tell(race: Race, clock: float) -> void:
	var mine: Race.Entry = race.drivers.filter(func(one: Race.Entry) -> bool: return one.player != null)[0]
	var gaps := race.drivers.filter(func(one: Race.Entry) -> bool: return one != mine).map(func(one: Race.Entry) -> int: return roundi(one.progress.distance() - mine.progress.distance()))
	gaps.sort()
	var near := race._room.traffic.near(mine.car.at(), 120.0).size()
	print("%4.0f s  %5.0f m  %3.0f km/h  others %s  traffic %d%s" % [clock, mine.progress.distance(), mine.car.model.speed * 3.6, gaps, near, "  highway" if race._room.traffic.is_by_highway(mine.car.at()) else ""])
	for one: Race.Entry in race.drivers:
		if one.rival and one.car.model.speed < 1.0 and clock > 3.0 and one.took == INF:
			var what := []
			for other in race._room.traffic.near(one.car.at(), 14.0):
				what.append([other.kind, snappedf((other.where - one.car.at()).dot(one.car.forward()), 0.1), snappedf((other.where - one.car.at()).dot(one.car.right()), 0.1), other.loose])
			for other in race._room.sim.cars:
				if other != one.car and other.at().distance_to(one.car.at()) < 14.0:
					what.append(["racer", snappedf((other.at() - one.car.at()).dot(one.car.forward()), 0.1), snappedf((other.at() - one.car.at()).dot(one.car.right()), 0.1)])
			print("        %s stands, wants %s, edge %.1f%s, in its way: %s" % [one.name, one.rival._seen, one.car.edge, ", in the snow" if one.car.bank.held else "", what])
