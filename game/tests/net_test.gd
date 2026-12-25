extends Check
## Playing together: messages, guessing where others are, the server and the real game.
##   godot --headless --path game -s res://tests/net_test.gd -- wire guess hits host game web

const FRAME := 1.0 / 60.0

var port := 0
var _at := Time.get_ticks_usec()


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	port = 25000 + OS.get_process_id() % 20000
	for part: String in ["wire", "guess", "hits", "host", "game", "web"]:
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
	s.level = 3
	s.braking = true
	s.id = 200
	s.time = 70.123
	var back := Wire.read_state(Wire.state(s), 69.9)
	check(back.at.distance_to(s.at) < 0.002 and back.velocity.distance_to(s.velocity) < 0.01 and absf(wrapf(back.yaw - s.yaw, -PI, PI)) < 0.001 and absf(back.turning - s.turning) < 0.002
		and back.level == 3 and back.braking and not back.handbrake and back.id == 200 and absf(back.time - s.time) < 0.0015, "a car survives the trip")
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
		junk.resize(dice.randi() % 60 if i % 2 else 23)
		for k in junk.size():
			junk[k] = dice.randi() & 255
		var it := Wire.read_state(junk, 5.0)
		if it:
			taken += int(not it.at.is_finite() or it.at.length() > 90000.0 or it.velocity.length() > Wire.FASTEST)
		Wire.read_world(junk)
		Wire.heard(junk)
	check(taken == 0, "nonsense does no harm")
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


func _open_host(map: String, most := 8) -> Host:
	var host := Host.new()
	host.map_id = map
	host.most = most
	host.port = port
	host.quiet = true
	root.add_child(host)
	await process_frame
	await process_frame
	host.set_process(false) # stepped here
	Engine.max_fps = 0
	return host


func _host() -> void:
	var host := await _open_host("cats")
	var start := GameMap.spot(host.plan.map.data.start.at)
	var bots: Array[Bot] = []
	for i in 8:
		var bot := Bot.new(host.plan, "Водитель", start + Vector2(i * 40.0, 0), i + 1) if i else Bot.new(host.plan, "Серёга", start, 1)
		bot.hello = {"key": "k%d" % i}
		bot.link.call_up("127.0.0.1", port)
		bots.append(bot)
	await _pass_time(host, bots, 6.0)
	check(bots.all(func(bot: Bot) -> bool: return bot.id > 0 and bot.others.size() == 7), "8 players are in and each knows the 7 others")
	var names := host.players.values().map(func(one: Host.Player) -> String: return one.name)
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
	var ninth := Bot.new(host.plan, "Ninth", start, 9)
	ninth.link.call_up("127.0.0.1", port)
	var old := Bot.new(host.plan, "Old", start, 9)
	old.hello = {"protocol": 0}
	old.link.call_up("127.0.0.1", port)
	var elsewhere := Bot.new(host.plan, "Elsewhere", start, 9)
	elsewhere.hello = {"map": "estate"}
	elsewhere.link.call_up("127.0.0.1", port)
	var changed := Bot.new(host.plan, "Changed", start, 9)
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
	check(bots[0].chooser == bots[0].id, "whoever is here longest picks the map")
	bots[1].link.tell(1, Wire.talk(Wire.PICK_MAP, {"map": "estate"}), true)
	await _pass_time(host, bots, 0.4)
	check(host.map_id == "cats" and bots[0].moving.is_empty(), "nobody else does")
	bots[0].link.tell(1, Wire.talk(Wire.PICK_MAP, {"map": "../estate"}), true)
	bots[0].link.tell(1, Wire.talk(Wire.PICK_MAP, {"map": "estate"}), true)
	await _pass_time(host, bots, 1.6)
	check(host.map_id == "estate" and bots.all(func(bot: Bot) -> bool: return bot.moving == "estate") and host.players.is_empty(), "the map changes for all")
	for bot in all:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await process_frame


## The real game without a window joins the same server as two bots.
func _game() -> void:
	port += 1
	var host := await _open_host("estate")
	var game := await open_game("estate")
	game.set_process(false)
	var start := GameMap.spot(host.plan.map.data.start.at)
	var bots: Array[Bot] = [Bot.new(host.plan, "Серёга", start + Vector2(30, 0), 2), Bot.new(host.plan, "Лена", start - Vector2(30, 0), 3)]
	for bot in bots:
		bot.link.call_up("127.0.0.1", port)
	await _pass_time(host, bots, 1.5)
	game.records.remember("name", "Я")
	game.go_online("127.0.0.1", port)
	check(game.menu.page == "calling", "the menu says that it is calling")
	await _pass_time(host, bots, 2.0, game)
	check(game.online and game.online.inside and not game.in_menu and game.online.friends.size() == 2 and game.looks.size() == 2, "the real game joins and has two more cars")
	var off := 0.0
	for bot in bots:
		off = maxf(off, _apart(game.online.friends[bot.id], game.sim, bot))
	check(off < 0.4, "they are where they should be (%.2f m off)" % off)
	check(game.traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.out).size() >= 4, "with the server's traffic")
	check(bots[0].others[game.online.me].name == "Я" and bots[0].others[game.online.me].car.at().distance_to(game.player.at()) < 0.5, "and the others see it")
	# Drive into somebody who stands still.
	var victim := bots[0]
	victim.sim.autopilot = null
	victim.car.towed = false
	victim.car.place(start, GameMap.spot(host.plan.map.data.start.facing).normalized())
	await _pass_time(host, bots, 0.5, game)
	game.player.place(start - victim.car.forward() * 9.0, victim.car.forward(), 11.0)
	await _pass_time(host, bots, 1.2, game)
	check(game.player.model.vx < 9.5 and victim.car.model.vx > 1.5 and victim.car.at().distance_to(start) > 0.8, "a bump is felt on both sides (I go %.1f, the other %.1f m/s)" % [game.player.model.vx, victim.car.model.vx])
	check(game.online.friends[victim.id].car.at().distance_to(victim.car.at()) < 0.5, "and both agree where they are afterwards")
	# The line breaks and heals.
	host.link.show_out(host.players.keys()[-1])
	await _pass_time(host, bots, 0.05, game)
	var alone: bool = game.looks.is_empty() and not game.online.inside
	var where: Vector2 = game.player.at()
	await _pass_time(host, bots, 5.0, game)
	check(alone and game.online.inside and game.looks.size() == 2 and game.player.at().distance_to(where) < 30.0, "a broken line heals by itself (by %s)" % game.online.link.way)
	game.pause(true)
	await _pass_time(host, bots, 0.5, game)
	check(game.online.friends[victim.id].guess.silent(game.online.now()) < 0.3, "time does not stop for the others behind the menu")
	game.to_main_menu()
	await _pass_time(host, bots, 0.5, game)
	check(game.online == null and game.looks.is_empty() and game.sim.cars.size() == 1 and bots[0].others.size() == 1 and not game.traffic.shared, "and leaving clears everything away")
	game.play("roam")
	await _pass_time(host, bots, 0.5, game)
	check(game.traffic.cars.any(func(car: Traffic.Car) -> bool: return car.out), "alone again there is traffic again")
	host.link.hang_up()
	game.go_online("127.0.0.1", port)
	await _pass_time(null, [], Online.FIRST_CALL + 1.0, game)
	check(game.online == null and game.menu.page == "online" and "does not answer" in game.menu.note, "a server that is gone is given up")
	for bot in bots:
		bot.leave()
	host.queue_free()
	await close_game(game)


## Somebody whose provider cuts UDP.
func _web() -> void:
	port += 2
	var host := await _open_host("estate")
	var udp: MultiplayerPeer = host.link._ways.pop_front()[1]
	udp.close()
	var start := GameMap.spot(host.plan.map.data.start.at)
	var bots: Array[Bot] = [Bot.new(host.plan, "Серёга", start, 2), Bot.new(host.plan, "Лена", start + Vector2(50, 0), 3)]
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
