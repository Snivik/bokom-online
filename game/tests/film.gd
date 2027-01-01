extends SceneTree
## A short film of the game being driven, with its sound, for what a picture cannot show: what trembles, swings and rattles.
##   tools/film.sh name 0/0/0/0,2/1/0/-30,9/-0.6/0/0
## Each item is second/gas/yaw/pitch: from then on so much gas at most (below 0 the brakes, r backwards), looking so many
## degrees to the left and up. A fifth part is `handbrake`, `crunch` for a gear that grinds, or a key by the name of what it
## does, such as warmer or music_next, pressed once. A computer driver steers along the tour. The last item says when it ends. The radio is off.
const F := 1.0 / 60.0


func _init() -> void:
	Volumes.put(Volumes.MUSIC, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hear="): # this kind of sound alone
			for row: Array in Volumes.LIST:
				if not row[0] in [Volumes.EVERYTHING, arg.trim_prefix("--hear=")]:
					Volumes.put(row[0], 0)
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg")
	game.glass_state = "clear"
	root.add_child(game)
	while not game.ready_to_play:
		await process_frame
	game.set_process(false)
	game.play("roam")
	game.hud.hide()
	var plan: TownPlan = game.plan
	var own: Array = plan.map.data.get("tour", [])
	var tour := plan.route(own.map(GameMap.spot), true) if own else plan.route(Capture.TOUR, true)
	var me := Rival.new(game.player, Rival.plan_line(plan, tour), 0.7)
	var cues: Array = Array(OS.get_cmdline_user_args()[0].split(",")).map(func(one: String) -> PackedStringArray: return one.split("/"))
	var at := 0.0
	var now := 0
	print("film begins at frame %d" % Engine.get_process_frames())
	while now < cues.size() - 1:
		var cue: PackedStringArray = cues[now]
		me.think(F, game.sim.cars)
		var foot: float = game.player.gas
		var brake: float = game.player.brakes
		var steer: float = game.player.steer
		if cue[1] == "r":
			foot = 0.0
			brake = 0.45
			steer = 0.0
		else:
			var most := cue[1].to_float()
			foot = minf(foot, maxf(most, 0.0))
			brake = maxf(brake if most > 0.0 else 0.0, -most)
		game._step(F, {"steer": steer, "gas": foot, "brake": brake, "handbrake": cue.size() > 4 and cue[4] == "handbrake", "analog": true})
		game.look_target = Vector2(deg_to_rad(cue[2].to_float()), deg_to_rad(cue[3].to_float()))
		at += F
		while now < cues.size() - 1 and at >= (cues[now + 1] as PackedStringArray)[0].to_float():
			now += 1
			if cues[now].size() > 4 and cues[now][4] == "crunch": # the next gear up grinds
				game.cabin.lever.misses = true
			elif cues[now].size() > 4 and cues[now][4] != "handbrake":
				game._do(cues[now][4])
		await process_frame
	game.queue_free()
	await process_frame
	quit()
