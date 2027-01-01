extends SceneTree
## Pictures of the real game being played, with a computer driver at the wheel.
##   tools/pictures.sh play menu:0,keys:0,settings:0,cars:0,map:0,lads:0,ring:-2,ring:44,rally:15,drift:20
## Besides those pages it is the id of a gathering of the map (MAP=), at seconds after its start; lads/cats stands beside that one.
## Each item is what:second, and :yaw:pitch in degrees if you want to look around.
const F := 1.0 / 60.0
func _init() -> void:
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg"); root.add_child(game)
	while not game.ready_to_play: await process_frame
	game.set_process(false)
	var pictures: Array[Image] = []; var now := ""; var me: Rival = null; var i := 0
	for item in OS.get_cmdline_user_args()[0].split(","):
		var p := item.split(":")
		if p[0] != now:
			now = p[0]; me = null
			if now == "roam": game.play(now)
			elif now.begins_with("lads"): _stop_at(game, now.get_slice("/", 1) if "/" in now else str(game.plan.map.meets[0].id))
			elif game.plan.map.meet(now):
				Check.gather(game, now)
				if game.event.route: me = Rival.new(game.player, Rival.plan_line(game.plan, game.event.route), 0.86); me.u = me.line.line.locate(game.player.at()).x; me.traffic = game.traffic
			elif now == "pause": game.play("roam"); game.pause(true)
			elif now == "map": game.play("roam"); game.hud.show_map(true)
			elif now == "menu": game.to_main_menu()
			elif now == "keys": game.play("roam"); game.hud.show_controls(true)
			elif now in ["settings", "Controls", "cars"]: game.play("roam"); game.pause(true); game.menu.open(now) # a page of the menu
		var want := p[1].to_float(); var clock := func() -> float: return game.event.clock if game.event else 0.0
		var left := 45
		while left > 0:
			if me:
				me.think(F, game.sim.cars)
				game._step(F, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": false, "analog": true})
			elif now == "drift":
				var from: Vector2 = game.player.at() - Vector2(-200, 128); var goal := from.normalized() * 15.0 + Vector2(-from.y, from.x).normalized() * 13.0 - from
				var a: float = game.player.model.velocity().angle_to(goal) if game.player.model.speed > 3.0 else game.player.forward().angle_to(goal)
				game._step(F, {"steer": clampf(a * 1.4 + 0.25, -1, 1), "gas": 0.95 if game.player.model.speed < 13.0 else 0.4, "brake": 0.0, "handbrake": false, "analog": true})
			else: game._step(F, game.NOTHING)
			game.menu._process(F); game.hud._process(F)
			var w: GlassWeather = game.cabin.weather
			w.heater = 0 if w.fog > 0.3 else 2 if w.ice_wiped > 0.15 else w.heater
			if p.size() > 2: game.look_target = Vector2(deg_to_rad(p[2].to_float()), deg_to_rad(p[3].to_float())); game.look = game.look_target
			if not game.event or game.event.over or clock.call() >= want: left -= 1; await RenderingServer.frame_post_draw
			elif clock.call() > want - 1.2 or int(clock.call() * 60) % 60 == 0: await RenderingServer.frame_post_draw
		var image := root.get_viewport().get_texture().get_image(); image.convert(Image.FORMAT_RGB8)
		image.save_png("%s/play_%02d.png" % [OS.get_cmdline_user_args()[1], i]); i += 1
		image.resize(960, 540, Image.INTERPOLATE_LANCZOS); pictures.append(image)
	Capture.sheet(pictures, OS.get_cmdline_user_args()[1] + "/sheet.png")
	game.queue_free(); await process_frame; quit()


## Beside the lads of a place, with a look at them.
func _stop_at(game: Node3D, id: String) -> void:
	game.play("roam")
	var at := GameMap.spot(game.plan.map.meet(id).at)
	var out: Vector2 = game.plan.outward(at)
	var along := out.orthogonal()
	game.player.place(at - out * (game.plan.edge(at) + 2.4) - along * 7.0, (along + out * 0.25).normalized())
