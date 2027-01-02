extends Check
## Playing together: messages, guessing where others are, the server and the real game.
##   godot --headless --path game -s res://tests/net_test.gd -- wire guess hits host travel snow game web names

const FRAME := 1.0 / 60.0

var port := 0
var room: Room # the first one of the host that was opened last
var _at := Time.get_ticks_usec()


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	port = 25000 + OS.get_process_id() * 3 % 20000 # each part adds 0 to 2, so tests side by side never meet
	for part: String in ["wire", "guess", "hits", "host", "travel", "snow", "game", "web", "names"]:
		if wanted.is_empty() or part in wanted:
			await call("_" + part)
	done()


func _wire() -> void:
	var s := Wire.State.new()
	s.at = Vector2(-1234.567, 987.654)
	s.velocity = Vector2(21.5, -33.25)
	s.yaw = -2.5
	s.turning = -1.75
	s.steer = -0.5
	s.wheels = 40.0
	s.revs = 6880.0
	s.pulls = true
	s.level = 3
	s.braking = true
	s.id = 200
	s.time = 70.123
	var back := Wire.read_state(Wire.state(s), 69.9)
	check(back.at.distance_to(s.at) < 0.002 and back.velocity.distance_to(s.velocity) < 0.01 and absf(wrapf(back.yaw - s.yaw, -PI, PI)) < 0.001 and absf(back.turning - s.turning) < 0.002
		and back.level == 3 and absf(back.revs - s.revs) < 60.0 and back.pulls and back.braking and not back.handbrake and back.id == 200 and absf(back.time - s.time) < 0.0015, "a car survives the trip")
	# On the handbrake the engine of a friend is heard revving, though the wheels stand.
	var mine := OpenField.car_on("packed snow", 60.0)
	mine.gas = 1.0
	mine.handbrake = true
	var friend := Friend.new(OpenField.plan(), 7)
	for i in 120:
		mine.tick(Sim.TICK)
		if i % 6 == 0:
			friend.news(Wire.read_state(Wire.state(Friend.state_of(mine, i * Sim.TICK)), i * Sim.TICK), i * Sim.TICK)
		friend.step(Sim.TICK, i * Sim.TICK)
	check(friend.car.model.rpm > 6000.0 and friend.car.model.wheel_speed == 0.0 and EngineSound.pitch(friend.car, friend.car) > 1.7, "a friend on the handbrake revs to %.0f, and their wheels stand" % friend.car.model.rpm)
	var t := Wire.State.new()
	t.id = 300
	t.life = 3
	t.loose = true
	var world := Wire.read_world(Wire.world(70.5, [s, s], [t], true))
	check(world[1].size() == 2 and world[2].size() == 1 and world[2][0].id == 300 and world[2][0].life == 3 and world[2][0].loose and absf(world[1][1].time - 70.123) < 0.0015, "so does the world")
	check(Wire.read_world(Wire.world(70.5, [s], [], false))[2] == null, "and one without traffic")
	check(Wire.world(1.0, [s, s, s, s, s, s, s], _many(t, 14), true).size() < 1200, "a full world fits into one packet")
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var taken := 0
	for i in 20000:
		var junk := PackedByteArray()
		junk.resize(dice.randi() % 60 if i % 2 else 1 + Wire.CAR)
		for k in junk.size():
			junk[k] = dice.randi() & 255
		var it := Wire.read_state(junk, 5.0)
		if it:
			taken += int(not it.at.is_finite() or it.at.length() > 90000.0 or it.velocity.length() > Wire.FASTEST)
		Wire.read_world(junk)
		Wire.heard(junk)
		for cells: PackedByteArray in Wire.read_snow(junk).values():
			taken += int(cells.size() != Snow.ACROSS)
	check(taken == 0, "nonsense does no harm")
	var rows := {5: PackedByteArray(), 70000: PackedByteArray()}
	for c in Snow.ACROSS:
		rows[5].append(int(c > 20) * 130) # long runs
		rows[70000].append(dice.randi() & 255) # none
	var fallen := PackedByteArray([Wire.SNOW])
	for row: int in rows:
		Wire.add_snow(fallen, row, rows[row])
	check(Wire.read_snow(fallen) == rows and fallen.size() == 1 + 8 + 68, "rows of snow survive the trip, in %d bytes" % fallen.size())
	check(Wire.read_snow(fallen.slice(0, 40)).is_empty() and Wire.read_snow(PackedByteArray([Wire.SNOW, 1, 0, 0, 1, 65, 9])).is_empty(), "broken ones are left out")
	var hit := Wire.read_hit(Wire.hit(200, Vector2(-9000.5, 120.25), -4000.0))
	check(hit == [200, Vector2(-9000.5, 120.25), -4000.0] and Wire.read_hit(Wire.hit(1, Vector2(NAN, 0), 0)).is_empty() and Wire.read_hit(Wire.hit(1, Vector2(1e9, 0), 0)).is_empty(), "hits are passed on, impossible ones are not")
	check(Wire.line("  Серёга\n\u202e\u200b!  ") == "Серёга!" and Wire.line("x".repeat(99)).length() == 20 and Wire.line(5) == "", "names are cleaned")
	check(Lobby.typed(" 203.0.113.7:99 ") == ["203.0.113.7", 99] and Lobby.typed("cats.example") == ["cats.example", Wire.PORT] and Lobby.typed("http://x") == [] and Lobby.typed("a b") == [] and Lobby.typed("[::1]:5") == ["::1", 5], "typed addresses")


func _many(s: Wire.State, count: int) -> Array[Wire.State]:
	var out: Array[Wire.State] = []
	for i in count:
		out.append(s)
	return out


## A rally driver seen over a bad line: late by 110 ms, uneven, with losses.
func _guess() -> void:
	for late: float in [0.05, 0.11, 0.18]:
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		var way := func(t: float) -> Array: # a winding road at 15 to 25 m/s, and a hard stop at 20 s
			var going := minf(t, 20.0) + (1.0 - exp(-maxf(t - 20.0, 0.0) * 2.0)) * 0.5
			return [Vector2(going * 20.0, sin(going * 0.9) * 22.0)]
		var guess := Guess.new()
		var post := []
		var worst := 0.0
		var sum := 0.0
		var many := 0
		var jerk := 0.0
		var before := Vector2.ZERO
		for i in 120 * 26:
			var t := i / 120.0
			if i % 4 == 0 and dice.randf() > 0.03:
				var s := Wire.State.new()
				s.time = t
				s.at = way.call(t)[0]
				s.velocity = (way.call(t + 0.005)[0] - way.call(t - 0.005)[0]) / 0.01
				s.yaw = atan2(s.velocity.x, -s.velocity.y)
				post.append([t + late + dice.randf() * 0.04, s])
			while post and post[0][0] <= t:
				guess.news(post.pop_front()[1], t)
			guess.step(1.0 / 120.0, t)
			if t > 2.0:
				var off: float = guess.at.distance_to(way.call(t)[0])
				worst = maxf(worst, off)
				sum += off
				many += 1
				jerk = maxf(jerk, guess.at.distance_to(before) - 32.0 / 120.0)
			before = guess.at
		check(sum / many < 0.10 + late * 3.0 and worst < 1.0 + late * 22.0 and jerk < 0.12, "%d ms late: %.2f m off on average, %.1f m at worst, no step more than %.2f m too long" % [late * 1000, sum / many, worst, jerk])


func _hits() -> void:
	var plan := TownPlan.of("estate")
	var start := Vector2.ZERO # on a straight road
	var way := Vector2.ZERO
	for edge in plan.edges:
		for lanes: Array in edge.lanes:
			for track: Track in lanes:
				if start or track.length < 110.0 or track.heading(20.0).dot(track.heading(90.0)) < 0.9999:
					continue
				way = track.heading(55.0)
				if range(-30, 41, 5).all(func(k: int) -> bool: return plan.edge(track.at(55.0) + way * k, 0) < -1.6):
					start = track.at(55.0)
	for late: float in [0.02, 0.06, 0.14]:
		var least := INF
		var most := 0.0
		for n in 60:
			var share := _one_hit(plan, start, way, late, n)
			least = minf(least, share)
			most = maxf(most, share)
		check(least > 0.7 and most < 1.4, "%d ms late: 60 hits are felt alike on both sides (%.2f to %.2f)" % [late * 1000, least, most])


## One hit between two computers with a line of `late` seconds between them: what the one who is hit
## gains, as a share of what the other loses.
func _one_hit(plan: TownPlan, start: Vector2, way: Vector2, late: float, n: int) -> float:
	var dice := RandomNumberGenerator.new()
	dice.seed = n * 7919 + 1
	var sims: Array[Sim] = []
	var cars: Array[FreeCar] = []
	var friends: Array[Friend] = []
	for i in 2:
		var sim := Sim.new(plan, null)
		var car := FreeCar.new(plan)
		sim.cars.append(car)
		var friend := Friend.new(plan, 1 - i)
		friend.car.becomes(car.model.numbers) # both know what the cars weigh: 1420 kg, for which this was tuned. Two of the light cars feel up to 1.6 times as much, see docs/roadmap.md
		sim.friends.append(friend)
		sim.cars.append(friend.car)
		sims.append(sim)
		cars.append(car)
		friends.append(friend)
	var fast := dice.randf_range(8.0, 16.0)
	cars[0].place(start - way * (fast * 0.6 + 4.0), way, fast)
	cars[1].place(start + way.orthogonal() * dice.randf_range(-0.5, 0.5), way.rotated([0.0, PI, PI * 0.5][n % 3]))
	var phase := [dice.randf() / 60.0, dice.randf() / 60.0]
	var wrong := [dice.randf_range(-0.004, 0.004), dice.randf_range(-0.004, 0.004)] # clocks are never quite right
	var due := [0.0, dice.randf() / 30.0]
	var server := dice.randf() / 30.0
	var up := []
	var down := []
	var t := 0.0
	var before := 0.0
	var lost := 0.0 # by the one who hits, in the first moment
	var got := 0.0 # by the one who is hit
	var hit_at := -1.0
	while t < 2.2:
		t += 1.0 / 480.0
		for m: Array in up.duplicate():
			if m[0] <= t:
				up.erase(m)
				if m[3] == null:
					down.append([maxf((floorf((t - server) * 30.0) + 1.0) / 30.0 + server, t) + late * 0.5 + dice.randf() * 0.006, m[1], m[2], null])
				else:
					down.append([t + late * 0.5 + dice.randf() * 0.006, m[1], m[2], m[3]])
		for i in 2:
			while phase[i] <= t:
				phase[i] += 1.0 / 60.0
				var now: float = t + wrong[i]
				for m: Array in down.duplicate():
					if m[0] <= t and m[1] == 1 - i:
						down.erase(m)
						if m[3] == null:
							friends[i].news(m[2], now)
						else:
							friends[i].hit_me(m[3][0], m[3][1], cars[i])
				sims[i].shared = now - (sims[i]._left + 1.0 / 60.0)
				var speed := cars[i].model.velocity()
				sims[i].advance(1.0 / 60.0)
				if i == 0 and hit_at < 0.0 and speed.length() - cars[0].model.speed > 1.5:
					hit_at = t
					lost = (speed - cars[0].model.velocity()).dot(way)
				if i == 1:
					got = maxf(got, cars[1].model.velocity().dot(way))
				due[i] -= 1.0 / 60.0
				if due[i] <= 0.0:
					due[i] += 1.0 / 30.0
					up.append([t + late * 0.5 + dice.randf() * 0.006, i, Friend.state_of(cars[i], sims[i].shared), null])
					var dealt := friends[i].dealt()
					if dealt:
						up.append([t + late * 0.5 + dice.randf() * 0.006, i, null, dealt])
	return got / lost if lost > 0.0 else 1.0


func _pass_time(host: Host, bots: Array, seconds: float, game: Node3D = null) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		await process_frame
		OS.delay_usec(maxi(int(FRAME * 1e6) - (Time.get_ticks_usec() - _at), 0))
		var gone := minf((Time.get_ticks_usec() - _at) / 1e6, 0.1)
		_at = Time.get_ticks_usec()
		if host:
			host.tick(gone)
		for bot: Bot in bots:
			bot.tick(gone)
		if game:
			game._step(gone)


## How far a car is from where somebody else shows it, at one and the same moment.
func _apart(shown: Friend, there: Sim, real: Bot) -> float:
	return shown.car.at().distance_to(real.car.at() + real.car.model.velocity() * (there.shared - real.sim.shared))


func _open_host(maps: Array, most := 8) -> Host:
	var host := Host.new()
	host.map_id = maps[0]
	host.only = PackedStringArray(maps)
	host.most = most
	host.port = port
	host.quiet = true
	root.add_child(host)
	await process_frame
	await process_frame
	host.set_process(false) # stepped here
	room = host.rooms.values()[0]
	Engine.max_fps = 0
	return host


func _host() -> void:
	var host := await _open_host(["cats", "estate"])
	var start := GameMap.spot(room.plan.map.data.start.at)
	var bots: Array[Bot] = []
	for i in 8:
		var bot := Bot.new(room.plan, "Водитель", start + Vector2(i * 40.0, 0), i + 1) if i else Bot.new(room.plan, "Серёга", start, 1)
		bot.hello = {"key": "k%d" % i}
		bot.link.call_up("127.0.0.1", port)
		bots.append(bot)
	await _pass_time(host, bots, 6.0)
	check(bots.all(func(bot: Bot) -> bool: return bot.id > 0 and bot.others.size() == 7), "8 players are in and each knows the 7 others")
	var names := host.players.values().map(func(one: Room.Player) -> String: return one.name)
	check(names.all(func(name: String) -> bool: return names.count(name) == 1), "and nobody has the same name: %s" % ", ".join(names))
	var off := 0.0
	var worst := 0.0
	for bot in bots:
		for other in bots:
			if bot != other:
				var apart := _apart(bot.others[other.id], bot.sim, other)
				off += apart / 56.0
				worst = maxf(worst, apart)
	check(off < 0.25 and worst < 1.0, "everybody is where the others see them (%.2f m off on average, %.2f at most)" % [off, worst])
	check(bots.all(func(bot: Bot) -> bool: return bot.cars.size() >= 5), "all have traffic around them (%s cars)" % ", ".join(bots.map(func(bot: Bot) -> String: return str(bot.cars.size()))))
	var same := 0
	for n: int in bots[0].cars:
		same += int(bots[1].cars.has(n) and bots[1].cars[n].at.distance_to(bots[0].cars[n].at) < 1.0)
	check(same >= 5, "and neighbours meet the same cars (%d shared)" % same)
	var ninth := Bot.new(room.plan, "Ninth", start, 9)
	ninth.link.call_up("127.0.0.1", port)
	var old := Bot.new(room.plan, "Old", start, 9)
	old.hello = {"protocol": 0}
	old.link.call_up("127.0.0.1", port)
	var elsewhere := Bot.new(room.plan, "Elsewhere", start, 9)
	elsewhere.hello = {"map": "../estate"}
	elsewhere.link.call_up("127.0.0.1", port)
	var changed := Bot.new(room.plan, "Changed", start, 9)
	changed.hello = {"chart": "0"}
	changed.link.call_up("127.0.0.1", port)
	var all: Array[Bot] = [ninth, old, elsewhere, changed]
	all.append_array(bots)
	await _pass_time(host, all, 1.0)
	check([ninth.refused, old.refused, elsewhere.refused, changed.refused] == ["full", "old", "map", "chart"], "others hear why they cannot join")
	# Junk from somebody who is in, and from a stranger.
	var dice := RandomNumberGenerator.new()
	for i in 300:
		var junk := PackedByteArray([dice.randi() % 25])
		for k in dice.randi() % 40:
			junk.append(dice.randi() & 255)
		bots[7].link.tell(1, junk, i % 2 == 0)
	await _pass_time(host, bots, 0.5)
	check(host.players.size() == 8, "junk does not upset the server")
	bots[3].link.hang_up()
	await _pass_time(host, bots, 1.0)
	check(host.players.size() == 7 and bots[0].others.size() == 6, "somebody leaves, and all notice")
	bots[3].others.clear()
	bots[3].sim.friends.clear()
	bots[3].link.call_up("127.0.0.1", port)
	bots[4].hello = {"key": "k5"} # the same game twice: only one place
	await _pass_time(host, bots, 1.0)
	check(host.players.size() == 8 and bots[0].others.size() == 7, "and comes back")
	# One goes to the other map. The rest stay where they are, and hear of it.
	var there: Room = host.rooms.estate
	var heard := ["", ""]
	bots[0].link.message.connect(func(_who: int, packet: PackedByteArray) -> void:
		if packet[0] == Wire.ROOMS and Wire.heard(packet).has("to"):
			heard[0] = Wire.heard(packet).who
			heard[1] = Wire.heard(packet).to)
	var traveller := Bot.new(there.plan, "Traveller", GameMap.spot(there.plan.map.data.start.at), 5)
	traveller.hello = {"key": "k6"}
	bots[6].link.hang_up()
	await _pass_time(host, bots, 0.3)
	traveller.link.call_up("127.0.0.1", port)
	bots[6] = traveller
	await _pass_time(host, bots, 1.5)
	check(traveller.id > 0 and room.players.size() == 7 and there.players.size() == 1 and traveller.others.is_empty() and bots[0].others.size() == 6, "somebody goes to another map, alone")
	check(heard == ["Traveller", there.title] and bots[0].rooms.map(func(one: Dictionary) -> int: return int(one.players)) == [7, 1], "and the others hear where: %s on %s" % heard)
	check(traveller.cars.size() >= 5, "there the streets are full as well (%d cars)" % traveller.cars.size())
	var ids := host.players.values().map(func(one: Room.Player) -> int: return one.id)
	check(ids.all(func(one: int) -> bool: return ids.count(one) == 1), "nobody has the number of somebody on another map")
	# Somebody who only looks at the world map.
	var looker := Link.new()
	var seen := [{}]
	looker.message.connect(func(_who: int, packet: PackedByteArray) -> void:
		if packet[0] == Wire.ROOMS:
			seen[0] = Wire.heard(packet))
	looker.call_up("127.0.0.1", port)
	for i in 20:
		looker.poll(0.1)
		looker.tell(1, PackedByteArray([Wire.ASK_ROOMS]), true)
		await _pass_time(host, bots, 0.1)
	check(seen[0].get("rooms", []).map(func(one: Dictionary) -> int: return int(one.players)) == [7, 1] and host.players.size() == 8, "one can see how many are where without being in")
	looker.hang_up()
	for bot in all:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await process_frame


## People change maps while others race: one of those who race goes, and somebody else comes.
func _travel() -> void:
	var host := await _open_host(["estate", "cats"])
	var town := host.rooms.estate as Room
	var streets := host.rooms.cats as Room
	var heard := {} # bot -> kind of message -> how many
	var open := func(called: String, on: Room, at: Vector2, key: String) -> Bot:
		var bot := Bot.new(on.plan, called, at, 3)
		bot.hello = {"key": key}
		bot.sim.autopilot = null
		bot.car.place(at, Vector2.UP)
		heard[bot] = {}
		bot.link.message.connect(func(_who: int, packet: PackedByteArray) -> void: heard[bot][packet[0]] = heard[bot].get(packet[0], 0) + 1)
		bot.link.call_up("127.0.0.1", port)
		return bot
	var fire := town.meets.all[0].at()
	var first: Bot = open.call("First", town, fire + Vector2(5, 0), "t1")
	await _pass_time(host, [first], 0.8)
	var second: Bot = open.call("Second", town, fire + Vector2(-7, 0), "t2")
	var far: Bot = open.call("Far", streets, GameMap.spot(streets.plan.map.data.start.at), "t3")
	var bots: Array[Bot] = [first, second, far]
	await _pass_time(host, bots, 0.8)
	second.car.signals = FreeCar.HORN
	await _pass_time(host, bots, 0.4)
	second.car.signals = 0
	first.link.tell(1, Wire.talk(Wire.WISH, {"do": "go", "n": 0}), true)
	for i in 40: # the lines for the computer's drivers are worked out first
		if town.meets.races.is_empty():
			await _pass_time(host, bots, 0.5)
	await _pass_time(host, bots, 0.5)
	check(town.meets.races.size() == 1 and heard[first].get(Wire.START, 0) == 1 and heard[second].get(Wire.START, 0) == 1 and not heard[far].has(Wire.START), "two race on one map, and nobody on the other hears of it")
	var race := town.meets.races[0]
	# One of the two goes over to the other map.
	second.link.hang_up()
	await _pass_time(host, bots, 0.3)
	second.traffic.free()
	var moved: Bot = open.call("Second", streets, GameMap.spot(streets.plan.map.data.start.at) + Vector2(20, 0), "t2")
	bots[1] = moved
	await _pass_time(host, bots, 1.2)
	check(not race.over and race.drivers.filter(func(one: Race.Entry) -> bool: return one.out).size() == 1 and race.drivers.size() == 4, "one goes to another map: out of the race, which goes on")
	check(moved.id > 0 and moved.others.size() == 1 and far.others.size() == 1 and streets.meets.races.is_empty() and not heard[moved].has(Wire.START), "and meets whoever is there, without any race")
	# And somebody comes from there.
	far.link.hang_up()
	await _pass_time(host, bots, 0.3)
	far.traffic.free()
	var come: Bot = open.call("Far", town, fire + Vector2(9, 0), "t3")
	bots[2] = come
	await _pass_time(host, bots, 1.5)
	check(come.id > 0 and come.others.size() == 3 and not heard[come].has(Wire.START), "somebody comes in the middle of it, and sees everybody who races (%d cars)" % come.others.size())
	check(not race.over and not race.has(host.players.values().filter(func(one: Room.Player) -> bool: return one.name == "Far")[0]), "without being in it")
	check(town.meets.all[0].people.map(func(one: Room.Player) -> String: return one.name) == ["Far"], "but leads the next one at the same fire")
	first.link.hang_up()
	await _pass_time(host, bots, Race.WAITS + 1.0)
	check(race.over and town.meets.races.is_empty(), "when the last person has gone the race is over")
	for bot in bots:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await process_frame


## The page with the servers when the lobby answers late, which it always does.
func _server_list(game: Node3D) -> void:
	var menu: GameMenu = game.menu
	var one := {"name": "Cats", "map": "cats", "map_name": "Cats", "address": "203.0.113.7", "port": 24640, "players": 1, "max": 8, "protocol": Wire.PROTOCOL}
	var hear := func(rows: Array) -> void:
		menu._lobby.servers = Lobby.read(rows)
		menu._lobby.changed.emit()
	var row := func(i: int) -> String: return str(menu._list.get_child(i).text)
	var fresh := func(called: String) -> LineEdit: # nothing known yet, as when the game was just started
		game.records.remember("name", called)
		menu._lobby.servers.clear()
		menu.open("online")
		menu._lobby.asking = false # only what this test says
		return menu._list.get_child(0)
	var field: LineEdit = fresh.call("")
	field.text = "Se"
	hear.call([one])
	check(row.call(1).begins_with("Cats") and menu._list.get_child(0) == field and field.has_focus() and field.text == "Se", "a server shows up while somebody types their name, and does not disturb them")
	hear.call([one.merged({"players": 2}, true), one.merged({"name": "Dogs"}, true)])
	check("2 / 8" in row.call(1) and row.call(2).begins_with("Dogs") and row.call(3) == "Type an address", "the list follows the news")
	menu._list.get_child(2).grab_focus()
	hear.call([one])
	check(menu._list.get_child(1).has_focus() and row.call(2) == "Type an address", "a chosen server that closes leaves the choice on its neighbour")
	hear.call([])
	check(row.call(1) == "Type an address" and menu._list.get_child(1).has_focus(), "and the last one on what comes next")
	# A mouse that lies still while the list grows under it.
	var point := func(at: Vector2, moved: Vector2) -> void:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = moved
		root.push_input(motion, true)
	field = fresh.call("")
	await process_frame
	var spot: Vector2 = menu._list.get_child(1).get_global_transform_with_canvas() * (menu._list.get_child(1).size / 2.0)
	point.call(spot, Vector2(3, 0))
	var chose: bool = menu._list.get_child(1).has_focus()
	field.grab_focus()
	hear.call([one])
	for i in 3:
		await process_frame
	point.call(spot, Vector2.ZERO) # Godot says this by itself when things move under the mouse
	var typing := field.has_focus()
	point.call(spot, Vector2(3, 0))
	check(chose and typing and menu._list.get_child(1).has_focus(), "the mouse chooses when it moves, not when the list does")
	fresh.call("Se")
	hear.call([one])
	check(menu._list.get_child(1).has_focus() and row.call(1).begins_with("Cats"), "with a name already there the first server is chosen at once")


## Two who drive around together and one who comes later: all have the snow that the server has.
## Bots do not see the traffic press it, so here the server has to tell all of that.
func _snow() -> void:
	port += 2
	var host := await _open_host(["cats"])
	room.sim.racers.on = false # they come when they like; racers_test.gd looks at their tracks
	room.traffic.awake = 0 # nor do pretend players know what the server's traffic and ploughs do; _game() looks at that
	var start := GameMap.spot(room.plan.map.data.start.at)
	var bots: Array[Bot] = [Bot.new(room.plan, "One", start, 1), Bot.new(room.plan, "Two", start, 2)]
	for bot in bots:
		bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bots, 12.0)
	var snow := room.sim.snow
	for r in room.plan.roads.size(): # ploughs have been here before he comes
		for i in snow.usual.rows[r]:
			if room.plan.roads[r].track.points[i].distance_to(start) < 200.0:
				snow.plough(r, snow.usual.first[r] + i, 0.2, room.plan.roads[r].half - 2.0)
	await _pass_time(host, bots, 8.0)
	bots.append(Bot.new(room.plan, "Late", start, 3))
	bots[2].link.call_up("127.0.0.1", port)
	var words := []
	for part in 2:
		await _pass_time(host, bots, 4.0 if part == 0 else 12.0)
		for bot in bots:
			words.append(snow_apart(snow, bot.sim.snow, bot.car.at()))
	var usual := snow_apart(snow, Snow.new(room.plan), start)
	check(words.max() < 0.02 and usual > 0.1, "three computers have the same snow: at most %.1f%% of it lies differently, and it were %.0f%% if nobody told them" % [words.max() * 100.0, usual * 100.0])
	var told := SharedSnow.new()
	var bytes := 0
	var longest := 0
	var worst := 0
	for i in 60 * 30: # somebody races along there for a minute
		var at := bots[0].car.at() + Vector2(i * 0.7, 0)
		var from := Time.get_ticks_usec()
		var packet := told.news(snow, at, 100.0 + i / 30.0)
		worst = maxi(worst, Time.get_ticks_usec() - from)
		bytes += packet.size()
		longest = maxi(longest, packet.size())
	check(bytes / 60.0 < 3000.0 and longest < 1250, "that takes %.1f KB/s for each, in packets of at most %d bytes, and at most %.1f ms of the server" % [bytes / 60.0 / 1024.0, longest, worst / 1000.0])
	for bot in bots:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await process_frame


## The real game without a window joins the same server as two bots.
func _game() -> void:
	port += 1
	var host := await _open_host(["estate"])
	room.sim.racers.on = false # the cars are counted here; racers_test.gd has the racers
	var game := await open_game("estate")
	game.set_process(false)
	var start := GameMap.spot(room.plan.map.data.start.at)
	var bots: Array[Bot] = [Bot.new(room.plan, "Серёга", start + Vector2(30, 0), 2), Bot.new(room.plan, "Лена", start - Vector2(30, 0), 3)]
	bots[1].hello = {"car": "ore9", "load": "fir", "toy": "dice"} # the other says nothing, like a game from before there was a choice
	for bot in bots:
		bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bots, 1.5)
	game.records.remember("name", "Я")
	game.car_id = "ore"
	game.go_online("127.0.0.1", port)
	check(game.menu.page == "calling", "the menu says that it is calling")
	await _pass_time(host, bots, 2.0, game)
	check(game.online and game.online.inside and not game.in_menu and game.online.friends.size() == 2 and game.looks.size() == 2, "the real game joins and has two more cars")
	check([game.online.friends[bots[0].id].kind, game.online.friends[bots[1].id].kind, bots[0].others[game.online.me].kind] == ["ore", "ore9fir", "ore"], "everybody sees which car the others drive")
	check(CarKit.driven(CarKit.told("ore9fir").car) == "ore9" and CarKit.heard({"car": "ore9"}) == "ore9" and CarKit.DRIVEN.keys().all(func(one: String) -> bool: return CarKit.heard(CarKit.told(one)) == one), "who does not know the load sees the car under it")
	check(CarKit.told("tvaa") == {"car": "tvaa"} and CarKit.heard({"car": "tvaa"}) == "tvaa", "the estate goes by its own name")
	check(CarKit.told("tvaafir") == {"car": "tvaa", "load": "fir_estate"} and CarKit.heard({"car": "tvaa", "load": "fir"}) == "tvaa" and CarKit.heard({"car": "tvaa2", "load": "fir_estate"}) == "tvaa2", "and its branches are not those of number 9")
	check([{"car": "ore9", "load": "piano"}, {"car": "ore", "load": "fir"}, {"car": "ore9", "load": 7}, {"load": "fir"}, {"car": "ore9", "load": {}}].map(CarKit.heard) == ["ore9", "ore", "ore9", "ore", "ore9"], "and a load that does not exist is none")
	var mine: String = game.cabin.things.toy
	var hers: Friend = game.online.friends[bots[1].id]
	check([hers.toy, game.looks[hers.car]._charm.toy, game.online.friends[bots[0].id].toy, bots[0].others[game.online.me].toy] == ["dice", "dice", "", mine] and mine, "and what hangs on their mirrors")
	game._do("toy")
	bots[1].link.tell(1, Wire.talk(Wire.TOY, {"toy": "disc"}), true)
	await _pass_time(host, bots, 0.4, game)
	check(bots[1].others[game.online.me].toy == game.cabin.things.toy and game.cabin.things.toy != mine and game.looks[hers.car]._charm.toy == "disc", "another toy is seen by the others at once")
	for made_up: Variant in ["bomb", 7, {"a": 1}, null]:
		bots[1].link.tell(1, Wire.talk(Wire.TOY, {"toy": made_up}), true)
	await _pass_time(host, bots, 0.4, game)
	check(hers.toy == "" and host.players.size() == 3, "and one that does not exist is none")
	var heard := [0]
	bots[0].link.message.connect(func(_who: int, packet: PackedByteArray) -> void: heard[0] += int(packet[0] == Wire.TOY))
	for k in 40:
		bots[1].link.tell(1, Wire.talk(Wire.TOY, {"toy": Trinkets.TOYS.keys()[k % 6]}), true)
	await _pass_time(host, bots, 0.4, game)
	check(hers.toy == game.looks[hers.car]._charm.toy and heard[0] > 0 and heard[0] <= 16, "nobody can keep the others busy with it")
	# Both sit in another car for a while.
	await _pass_time(host, bots, 1.1, game) # that counted for cars too
	game.player.place(game.player.at(), game.player.forward())
	var old: Node3D = game.looks[hers.car].node
	game.change_car("tvaa")
	bots[1].link.tell(1, Wire.talk(Wire.SEAT, {"car": "ore"}), true)
	await _pass_time(host, bots, 0.6, game)
	check(game.car_id == "tvaa" and bots[0].others[game.online.me].kind == "tvaa" and bots[1].others[game.online.me].kind == "tvaa", "another car is seen by the others at once")
	check(hers.kind == "ore" and not is_instance_valid(old) and game.looks[hers.car].node.visible and game.looks[hers.car]._charm.toy == hers.toy and hers.car.MASS == 1030.0, "and I see theirs, with what hung in the old one")
	check(room.players.values().all(func(one: Room.Player) -> bool: return one.friend.car.MASS == {"ore": 1030.0, "ore9": 985.0, "tvaa": 1130.0}[one.friend.kind]), "and the server knows what they weigh")
	bots[1].link.tell(1, Wire.talk(Wire.SEAT, CarKit.told("ore9fir")), true)
	game.player.place(game.player.at(), game.player.forward())
	game.change_car("ore9fir")
	await _pass_time(host, bots, 0.6, game)
	check(hers.kind == "ore9fir" and game.looks[hers.car].load != null and game.cabin.load != null and bots[0].others[game.online.me].kind == "ore9fir", "also with fir branches on the roof, both ways")
	for made_up: Variant in ["tank", 7, null]: # one that is not there is the first one, as when somebody joins with it
		bots[1].link.tell(1, Wire.talk(Wire.SEAT, {"car": made_up}), true)
	await _pass_time(host, bots, 1.2, game)
	check(CarKit.DRIVEN.has(hers.kind) and host.players.size() == 3, "and one that does not exist does no harm")
	game.change_car("ore")
	bots[1].link.tell(1, Wire.talk(Wire.SEAT, CarKit.told("ore9fir")), true)
	await _pass_time(host, bots, 0.6, game)
	var weights := [game.online.friends[bots[0].id].car.MASS, game.online.friends[bots[1].id].car.MASS]
	for player: Room.Player in host.players.values():
		weights.append(player.friend.car.MASS - {"ore": 1030.0, "ore9": 985.0, "ore9fir": 1009.0, "tvaa": 1130.0, "tvaa2": 1095.0, "tvaafir": 1156.0, "tvaaled": 1130.0}[player.friend.kind])
	check(weights == [1030.0, 1009.0, 0.0, 0.0, 0.0], "and each weighs what it should, here and on the server: %s" % [weights])
	var off := 0.0
	for bot in bots:
		off = maxf(off, _apart(game.online.friends[bot.id], game.sim, bot))
	check(off < 0.4, "they are where they should be (%.2f m off)" % off)
	check(game.traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.out).size() >= 4, "with the server's traffic")
	await _ploughs(host, bots, game)
	check(bots[0].others[game.online.me].name == "Я" and bots[0].others[game.online.me].car.at().distance_to(game.player.at()) < 0.5, "and the others see it")
	var unlike := snow_apart(room.sim.snow, game.sim.snow, game.player.at())
	check(unlike < 0.03, "after traffic and ploughs the snow lies as on the server (%.1f%% differs)" % (unlike * 100.0))
	# Drive into somebody who stands still.
	var victim := bots[0]
	victim.sim.autopilot = null
	victim.car.towed = false
	var towards := GameMap.spot(room.plan.map.data.start.facing).normalized()
	game.player.place(start - towards * 30.0, towards) # or the two would stand in one another and still be pushed apart later
	await _pass_time(host, bots, 0.3, game)
	victim.car.place(start, towards)
	await _pass_time(host, bots, 0.5, game)
	game.player.place(start - victim.car.forward() * 9.0, victim.car.forward(), 11.0)
	await _pass_time(host, bots, 1.2, game)
	check(game.player.model.vx < 9.5 and victim.car.model.vx > 1.5 and victim.car.at().distance_to(start) > 0.8, "a bump is felt on both sides (I go %.1f, the other %.1f m/s)" % [game.player.model.vx, victim.car.model.vx])
	check(game.online.friends[victim.id].car.at().distance_to(victim.car.at()) < 0.5, "and both agree where they are afterwards")
	# The line breaks and heals.
	host.link.show_out(host.players.keys()[-1])
	var alone := false
	for k in 100: # it calls again at once, so look after every frame: on a busy computer the line is back before one blinks
		await _pass_time(host, bots, 0.001, game)
		alone = game.looks.is_empty() and not game.online.inside
		if alone:
			break
	var where: Vector2 = game.player.at()
	await _pass_time(host, bots, 5.0, game)
	check(alone and game.online.inside and game.looks.size() == 2 and game.player.at().distance_to(where) < 30.0, "a broken line heals by itself (by %s, alone %s, inside %s, %d cars, moved %.1f m)" % [game.online.link.way, alone, game.online.inside, game.looks.size(), game.player.at().distance_to(where)])
	game.pause(true)
	await _pass_time(host, bots, 0.5, game)
	check(game.online.friends[victim.id].guess.silent(game.online.now()) < 0.3, "time does not stop for the others behind the menu")
	game.to_main_menu()
	await _pass_time(host, bots, 0.5, game)
	check(game.online == null and game.looks.is_empty() and game.sim.cars.size() == 1 and bots[0].others.size() == 1 and not game.traffic.shared, "and leaving clears everything away")
	game.play("roam")
	await _pass_time(host, bots, 0.5, game)
	check(game.online.own != null and game.traffic.cars.any(func(car: Traffic.Car) -> bool: return car.out), "alone again there is traffic again, from a server of one's own")
	var at: Vector2 = game.player.at()
	var mine_at := NetClock.mine()
	game.pause(true)
	await _pass_time(null, [], 0.3)
	check(NetClock.mine() == mine_at and game.player.at() == at and not game.online.own.rooms.estate.players.is_empty(), "where the time can stop")
	game.pause(false)
	host.link.hang_up()
	game.go_online("127.0.0.1", port)
	await _pass_time(null, [], Online.FIRST_CALL + 1.0, game)
	check(game.online == null and game.menu.page == "online" and "does not answer" in game.menu.note, "a server that is gone is given up")
	await _server_list(game)
	for bot in bots:
		bot.leave()
	host.queue_free()
	await close_game(game)


## The server's ploughs clear the same road in the game of whoever has them around.
func _ploughs(host: Host, bots: Array, game: Node3D) -> void:
	var pack: Ploughs = room.traffic.convoys.filter(func(one: Convoy) -> bool: return one is Ploughs)[0]
	var u := -1.0
	for way: Ploughs.Round in pack.ways:
		if u < 0.0:
			pack.way = way
			u = Convoy.nearest_on(way, game.player.at())
	for snow: Snow in [room.sim.snow, game.sim.snow]: # deep everywhere
		var place := Snow.Place.new()
		for gone in range(0, 160, 2):
			snow.find(pack.way.track.at(u + gone), 0, place)
			var cells := snow._touch(snow.row_at(place.road, place.u))
			for c in Snow.ACROSS:
				cells[c * 4] = 150
	pack._start(u + 60.0)
	await _pass_time(host, bots, 5.0, game)
	var here: Array = game.traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.blade > 0.0 and car.out)
	var apart := 0.0
	for k in here.size():
		apart = maxf(apart, here[k].where.distance_to(pack.cars[k].where))
	var truck := pack.cars[0]
	var behind := truck.where - truck.forward() * 14.0
	var there: Vector3 = room.sim.snow.look(behind)
	var mine: Vector3 = game.sim.snow.look(behind)
	check(here.size() == pack._many and apart < 1.5 and there.x < 0.05 and mine.x < 0.05 and game.sim.snow.look(truck.where + truck.forward() * 14.0).x > 0.3, "%d snow ploughs of the server drive here too (%.1f m off) and leave the road clean in both (loose %.2f and %.2f)" % [here.size(), apart, there.x, mine.x])


## Somebody whose provider cuts UDP.
func _web() -> void:
	port += 2
	var host := await _open_host(["estate"])
	var udp: MultiplayerPeer = host.link._ways.pop_front()[1]
	udp.close()
	var start := GameMap.spot(room.plan.map.data.start.at)
	var bots: Array[Bot] = [Bot.new(room.plan, "Серёга", start, 2), Bot.new(room.plan, "Лена", start + Vector2(50, 0), 3)]
	for bot in bots:
		bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bots, Link.PATIENCE + 3.0)
	check(bots.all(func(bot: Bot) -> bool: return bot.link.way == "web" and bot.id > 0 and bot.others.size() == 1), "without UDP they come in by web socket")
	var apart := _apart(bots[0].others.values()[0], bots[0].sim, bots[1])
	check(apart < 0.8, "and see each other just as well (%.2f m off)" % apart)
	for bot in bots:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await process_frame


## The list of servers and the servers themselves have names, and a name that leads nowhere cuts nobody off.
func _names() -> void:
	port += 1
	check(Lobby.addresses() == ["http://discovery.bokom.online:24650", "http://45.151.74.128:24650"], "the list is asked for by name first, then by number")
	check(Lobby.typed("kotany.bokom.online") == ["kotany.bokom.online", Wire.PORT] and Lobby.spares.has("kotany.bokom.online"), "a server may be typed by its name, and the number of ours is known")
	var host := await _open_host(["estate"])
	# A lobby of our own, which writes down by what name it was asked.
	var desk := TCPServer.new()
	check(desk.listen(port + 1, "127.0.0.1") == OK, "a lobby to ask")
	var asked: Array[String] = []
	var open: Array[StreamPeerTCP] = []
	var rows := []
	var answer := func() -> void:
		if desk.is_connection_available():
			open.append(desk.take_connection())
		for one: StreamPeerTCP in open.duplicate():
			one.poll()
			if one.get_available_bytes() > 0:
				asked.append(one.get_utf8_string(one.get_available_bytes()).get_slice("Host: ", 1).get_slice("\r\n", 0).get_slice(":", 0))
				var body := JSON.stringify({"servers": rows}).to_utf8_buffer()
				one.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_utf8_buffer() + body)
				open.erase(one)
	var start := GameMap.spot(room.plan.map.data.start.at)
	# "localhost" is a name that leads here, "….invalid" never leads anywhere.
	for case: Array in [["localhost", "localhost", "both names are fine"], ["list.invalid", "localhost", "the name of the list is dead"],
			["localhost", "server.invalid", "the name of the server is dead"], ["list.invalid", "server.invalid", "both are dead"]]:
		Lobby._answers = ""
		Lobby.spares.erase("server.invalid")
		rows.assign([{"name": "Котаны", "map": "estate", "map_name": "Estate", "address": case[1], "ip": "127.0.0.1", "port": port, "players": 1, "max": 16, "protocol": Wire.PROTOCOL}])
		asked.clear()
		var lobby := Lobby.new()
		lobby.homes = ["http://%s:%d" % [case[0], port + 1], "http://127.0.0.1:%d" % (port + 1)] as Array[String]
		root.add_child(lobby)
		lobby.asking = true
		var began := Time.get_ticks_msec()
		while (asked.size() < 2 or lobby.servers.is_empty()) and Time.get_ticks_msec() - began < 25000:
			answer.call()
			await process_frame
		var by: String = "localhost" if case[0] == "localhost" else "127.0.0.1"
		check(asked == [by, by] and lobby.servers.size() == 1 and Lobby._answers.contains(by), "%s: the list comes by %s, twice after %.1f s" % [case[2], by, (Time.get_ticks_msec() - began) / 1000.0])
		lobby.asking = false
		while lobby._call.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: # nothing of this may be left for the next one
			answer.call()
			await process_frame
		for way: String in ["UDP", "web"]:
			var bot := Bot.new(room.plan, "Серёга", start, 2)
			bot.link.call_up(lobby.servers[0].address, lobby.servers[0].port, way)
			await _pass_time(host, [bot] as Array[Bot], Link.PATIENCE - 0.5)
			check(bot.id > 0 and bot.link.way == way, "and somebody gets in by %s" % way)
			bot.leave()
		lobby.queue_free()
	# The one that answered is kept until it is silent, and then all are asked again.
	var lobby := Lobby.new()
	lobby.homes = ["http://localhost:%d" % (port + 1), "http://127.0.0.1:%d" % (port + 1)] as Array[String]
	Lobby._answers = lobby.homes[1]
	root.add_child(lobby)
	for turn: String in ["127.0.0.1", "localhost"]:
		asked.clear()
		lobby.asking = true
		while asked.is_empty():
			answer.call()
			await process_frame
		lobby.asking = false
		while lobby._call.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
			answer.call()
			await process_frame
		check(asked == [turn], "asked %s %s" % [turn, "again, which answered last" if turn == "127.0.0.1" else "once that is silent"])
		if turn == "127.0.0.1":
			lobby.homes[1] = "http://silent.invalid:%d" % (port + 1)
			Lobby._answers = lobby.homes[1]
	lobby.queue_free()
	desk.stop()
	Lobby._answers = ""
	# A name that leads to a computer where nobody answers any more.
	Lobby.spares["localhost"] = "127.0.0.2"
	var link := Link.new()
	link.call_up("localhost", port + 2)
	link._look_up()
	for i in 200:
		link.poll(0.1)
		if link._dials >= 3:
			break
		await process_frame
	check(Array(link._numbers) == ["127.0.0.1", "127.0.0.2"] and link._dials == 3, "if nobody answers at the name, both ways, the spare number is next")
	link.hang_up()
	Lobby.spares.erase("localhost")
	Lobby.spares.erase("server.invalid")
	var nobody := Link.new()
	nobody.call_up("nobody.invalid", port)
	var longest := 0
	for i in 60:
		var at := Time.get_ticks_usec()
		nobody.poll(0.1)
		longest = maxi(longest, Time.get_ticks_usec() - at)
		await process_frame
	check(nobody.way.is_empty() and longest < 50000, "a name that is nowhere holds nothing up (%.1f ms at most)" % (longest / 1000.0))
	nobody.hang_up()
	host.link.hang_up()
	host.queue_free()
	await process_frame
