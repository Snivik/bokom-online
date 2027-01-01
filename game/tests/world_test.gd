extends Check
## The world map: what it draws, the flight to another map and back, and how many people are where.
##   godot --headless --path game -s res://tests/world_test.gd -- map estate | layout | flight | server | exits estate | arrive cats rublevka

const Overview := preload("res://tests/overview.gd")


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	await process_frame
	match wanted[0] if wanted else "layout":
		"map": await _map(wanted[1])
		"layout": await _layout()
		"flight": await _flight()
		"server": await _server()
		"exits": await _exits(wanted[1])
		"arrive": await _arrive(wanted[1], wanted[2])
	done()


## Is the small picture of a map still right?
func _map(id: String) -> void:
	var told: Dictionary = GameMap.about(id).overview
	var plan := TownPlan.of(id)
	var same := func(a: Variant, b: Variant) -> bool: return JSON.stringify(a) == JSON.stringify(JSON.parse_string(JSON.stringify(b)))
	check(same.call(told.get("roads"), Overview.roads_of(plan)), "%s: the world map shows its roads (else run tests/overview.gd)" % id)
	var town := Town.new(plan)
	root.add_child(town)
	await town.build()
	check(same.call(told.get("lamps"), Overview.lamps_of(town)), "and its %d lamps" % town.lamps.size())


func _layout() -> void:
	var boxes := {}
	for id in GameMap.ids():
		var one := WorldSection.new(id)
		if not one.about.get("world") is Dictionary:
			continue
		one.at = GameMap.spot(one.about.world.at)
		one.wide = float(one.about.world.wide)
		boxes[id] = one.world_box()
		check(Rect2(-790, -370, 1580, 700).encloses(boxes[id]), "%s fits on the world map: %s" % [id, boxes[id]])
		for other: String in boxes:
			if other != id:
				check(not (boxes[id] as Rect2).grow(12.0).intersects(boxes[other]), "%s and %s lie apart" % [id, other])
		one.free()
	check(boxes.size() >= 3, "%d maps have a place of their own" % boxes.size())
	var a := {"middle": Vector2(10, 20), "span": 2.0}
	var b := {"middle": Vector2(-300, 90), "span": 900.0}
	var half := WorldMap.between(a, b, 0.5)
	check(WorldMap.between(a, b, 0.0).middle.is_equal_approx(a.middle) and WorldMap.between(a, b, 1.0).middle.is_equal_approx(b.middle) and absf(half.span - sqrt(1800.0)) < 0.1, "the flight begins and ends where it should")
	# The place that lies at the same spot of both pictures never moves between them.
	var still: Vector2 = (a.middle * b.span - b.middle * a.span) / (b.span - a.span)
	check(((still - half.middle) / half.span).distance_to((still - a.middle) / a.span) < 1e-3, "straight towards its aim")


func _until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		if what.call():
			return true
	return false


func _flight() -> void:
	var game := await open_game("estate")
	current_scene = game
	game.play("roam")
	await _until(func() -> bool: return false, 0.5)
	var stood: Vector2 = game.player.at()
	game.rise()
	var world := WorldMap.of(self)
	check(world.state == WorldMap.UP and not game.cabin.visible and not game.hud.visible and game.aloft, "the eye leaves the car")
	# Half way up the real town and the drawing have to be one picture.
	var worst := [0.0]
	var was := [0.0]
	var climbs := [true]
	await _until(func() -> bool:
		var high := world._high()
		climbs[0] = climbs[0] and high >= was[0]
		was[0] = high
		if high > WorldMap.HIGH[0] and high < WorldMap.HIGH[1]:
			for off: Vector2 in [Vector2.ZERO, Vector2(40, -25), Vector2(-60, 30)]:
				var at: Vector2 = game.player.at() + off
				var real := world.eye.unproject_position(Vector3(at.x, game.player.high, at.y))
				var drawn := world._view() * world.home.on_world(at)
				worst[0] = maxf(worst[0], real.distance_to(drawn) / world._all.size.y)
		return world.state != WorldMap.UP, 8.0)
	check(climbs[0] and world.state == WorldMap.CHOOSE, "it climbs until all maps are seen")
	check(worst[0] > 0.0 and worst[0] < 0.01, "and the drawing lies right over the town (%.1f%% of the picture off)" % (worst[0] * 100.0))
	check(world.chosen == world.home and world.home.id == "estate" and root.disable_3d, "one is where one was")
	await _until(func() -> bool: return world._words >= 1.0, 2.0)
	_press("ui_left")
	check(world.chosen.id == "cats", "to the left of the town lie the real streets")
	_press("ui_left")
	check(world.chosen.id == "rublevka", "and further on Rublyovka")
	_press("ui_cancel")
	check(world.state == WorldMap.DOWN, "no, back down")
	check(await _until(func() -> bool: return WorldMap.of(self) == null, 8.0), "the eye comes down")
	check(game.cabin.visible and game.hud.visible and game.menu.visible and not game.aloft and not root.disable_3d and root.get_camera_3d() == game.camera, "and sits behind the wheel again")
	check(game.player.at().distance_to(stood) < 3.0 and game.online and game.online.inside and not game.in_menu, "where the car stood all the time")
	# And now really to another map.
	game.rise()
	world = WorldMap.of(self)
	_press("ui_accept") # hurries
	await _until(func() -> bool: return world._words >= 1.0, 8.0)
	for one in world.sections:
		if one.id == "cats":
			world._point_at(world._spots[one].get_center())
	check(world.chosen.id == "cats", "the mouse finds a map as well")
	_press("ui_accept")
	check(world.state == WorldMap.OVER, "and off it goes")
	check(await _until(func() -> bool: return WorldMap.of(self) == null, 60.0), "until it has landed")
	game = current_scene
	check(game.plan.map.id == "cats" and game.event_name == "roam" and game.online.own != null and not game.in_menu and game.cabin.visible, "on the other map, in the car")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Volumes.bus("engine"))) > -20.0, "which one hears again")
	await close_game(game)


func _press(what: String) -> void:
	var key := InputEventAction.new()
	key.action = what
	key.pressed = true
	root.push_input(key)


## A server that one looks at before joining it.
func _server() -> void:
	var host := Host.new()
	host.map_id = "estate"
	host.only = PackedStringArray(["estate", "cats"])
	host.most = 8
	host.port = 25000 + OS.get_process_id() * 3 % 20000
	host.title = "Three cats"
	host.quiet = true
	root.add_child(host)
	await process_frame
	var bots: Array[Bot] = []
	for i in 3:
		var plan: TownPlan = (host.rooms.cats as Room).plan
		var bot := Bot.new(plan, "Bot %d" % i, GameMap.spot(plan.map.data.start.at), i + 3)
		bot.link.call_up("127.0.0.1", host.port)
		bots.append(bot)
	var drive := func() -> void:
		for bot in bots:
			bot.tick(1.0 / 60.0)
	process_frame.connect(drive)
	var game := await open_game("estate")
	current_scene = game
	game.menu._join("127.0.0.1", host.port, "estate")
	var world := WorldMap.of(self)
	check(world.said == "Calling", "it calls the server")
	check(await _until(func() -> bool: return world.said == "", 10.0), "which answers")
	var there := {}
	for one in world.sections:
		there[one.id] = one.players if one.open else -1
	check(there.cats == 3 and there.estate == 0 and there.rublevka == -1, "three people on one map, nobody on the other, and a third one that it does not have: %s" % there)
	check(world.title == "Three cats" and host.players.size() == 3, "and nobody has joined yet")
	await _until(func() -> bool: return world._words >= 1.0, 3.0)
	for one in world.sections:
		if one.id == "cats":
			world.chosen = one
	_press("ui_accept")
	check(await _until(func() -> bool: return WorldMap.of(self) == null, 60.0), "off to the others")
	game = current_scene
	check(game.plan.map.id == "cats" and game.online and game.online.inside and game.online.own == null and game.online.people().size() == 3, "who are there")
	process_frame.disconnect(drive)
	game.leave_online()
	for bot in bots:
		bot.leave()
	host.link.hang_up()
	host.queue_free()
	await close_game(game)


## Every highway that leads out: driven on, left by, and come back on.
func _exits(id: String) -> void:
	var game := await open_game(id)
	current_scene = game
	game.play("roam")
	await _until(func() -> bool: return game.online.inside, 5.0)
	check(game.highways.all.size() >= 4, "%s: %d highways lead out" % [id, game.highways.all.size()])
	check(game.town.taken.left_out.filter(func(what: String) -> bool: return "highway" in what).is_empty(), "each has its board at the roadside")
	var plan: TownPlan = game.plan
	for way: Highways.Way in game.highways.all:
		var lane: Array = game.highways._lane(way, 1.0)
		var place: Array[Vector2] = game.highways.inwards(way)
		var where := "%s, %s:" % [way.at, " ".join(way.board)]
		check(lane.size() > 0 and absf(lane[4]) < 4.0 and place[1].dot(way.out) < -0.7 and plan.edge(place[0]) < -1.0 and way.at.distance_to(place[0]) < 75.0, "%s one lane out and one in" % where)
		if lane.is_empty():
			continue
		var track: Track = plan.edges[lane[0]].lanes[lane[1]][lane[2]]
		var u := maxf(lane[3] - 40.0, 0.0)
		game.driving = true
		game.sim.autopilot = null
		game.player.towed = false
		game.player.place(track.at(u), track.heading(u), 14.0)
		game._drive_itself(14.0)
		game.driving = true # somebody is at the wheel, who drives as well as that
		var left := false
		for i in 400:
			game._step(1.0 / 60.0)
			if WorldMap.of(self):
				left = true
				break
		check(left, "%s whoever drives on leaves the map" % where)
		if not left:
			continue
		var world := WorldMap.of(self)
		check(world.chosen.id == (way.to if way.to else id), "%s and the map it leads to is chosen" % where)
		for i in 600: # up, while the car drives on by itself
			if world.state != WorldMap.CHOOSE:
				world.step(1.0 / 60.0)
				game._step(1.0 / 60.0)
		check(world.state == WorldMap.CHOOSE and plan.edge(game.player.at()) < 1.0, "%s the car stays on the road meanwhile (%.1f m)" % [where, plan.edge(game.player.at())])
		world.back()
		for i in 600:
			if WorldMap.of(self):
				world.step(1.0 / 60.0)
				game._step(1.0 / 60.0)
		check(WorldMap.of(self) == null and not game.aloft and game.player.forward().dot(-way.out) > 0.0 and plan.edge(game.player.at()) < 0.0 and (game.player.at() - way.at).dot(way.out) < -25.0, "%s and back in (%.0f m from there)" % [where, game.player.at().distance_to(way.at)])
	await close_game(game)
	# A lamp that was made and never put anywhere outlives the game, and then Godot can crash while it closes.
	for i in 10:
		await process_frame
	var lost := Node.get_orphan_node_ids().map(func(one: int) -> String: return instance_from_id(one).get_class())
	check(lost.is_empty(), "%s leaves nothing behind when it closes %s" % [id, lost if lost else ""])


## By road from one map to another: one comes in where the road from there ends.
func _arrive(from: String, to: String) -> void:
	var game := await open_game(from)
	current_scene = game
	game.play("roam")
	await _until(func() -> bool: return game.online.inside, 5.0)
	# A race begun and left, back beside the lads: all that could hold on to the old map.
	var way_in: Track = game.meets.way(0)
	var u := Meet.line_at(way_in) - 14.0
	game.player.place(way_in.beside(u, 2.0), way_in.heading(u))
	await _until(func() -> bool: return game.meets.leads() == 0, 5.0)
	game.meets.wish("go")
	var raced := await _until(func() -> bool: return game.meets.run != null, 30.0)
	game.meets.quit()
	game.player.place(way_in.beside(u, 2.0), way_in.heading(u))
	raced = await _until(func() -> bool: return game.meets.leads() == 0, 5.0) and raced
	var old: WeakRef = weakref(game.plan)
	game.rise(game.highways.way_from(to))
	var world := WorldMap.of(self)
	check(world.chosen.id == to, "the highway to %s" % to)
	world.pick()
	await _until(func() -> bool: return world.state == WorldMap.CHOOSE, 8.0)
	world.pick()
	check(await _until(func() -> bool: return WorldMap.of(self) == null, 70.0), "brings one there")
	game = current_scene
	var way: Highways.Way = game.highways.way_from(from)
	var inside: float = (game.player.at() - way.at).dot(-way.out)
	check(game.plan.map.id == to and inside > 20.0 and inside < 260.0 and game.player.forward().dot(-way.out) > 0.0 and game.player.model.speed > 6.0 and game.plan.edge(game.player.at()) < 0.0, "by the road from %s, rolling (%.0f m inside, %.0f km/h)" % [from, inside, game.player.model.speed * 3.6])
	check(raced and old.get_ref() == null, "and nothing of %s stays in memory, not even after a race" % from)
	await close_game(game)
