extends SceneTree
## Somebody tries to get past a motorcade, seen from their seat: the real game with its own server, and Chaser at the wheel.
##   tools/film.sh name motorcade/0/3/10/30/good       motorcade 0 (five cars) or 1 (two), dice 3, 30 seconds from the 10th on, a good driver
## A seventh part is where the camera is: `seat`, or `above` for a look from behind and above. An eighth is how many ordinary
## cars there are, in tenths. Without a film it says every second how it goes:
##   godot --headless --path game -s res://tests/film_motorcade.gd -- motorcade/0/3/0/60/good --map=rublevka
const F := 1.0 / 60.0


func _init() -> void:
	Volumes.put(Volumes.MUSIC, 0)
	var said := OS.get_cmdline_user_args()[0].split("/")
	var from := said[3].to_float()
	var until := from + said[4].to_float()
	var dice := said[2].to_int()
	var above := said.size() > 6 and said[6] == "above"
	seed(dice)
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg")
	game.glass_state = "clear"
	root.add_child(game)
	while not game.ready_to_play:
		await process_frame
	game.set_process(false)
	game.play("roam")
	game.leave_menu()
	game.hud.hide()
	var room: Room = game.online.own.rooms.values()[0]
	if said.size() > 7:
		room.traffic.awake = said[7].to_int() * room.traffic.cars.size() / 10
		room.traffic.escorted = true
	var convoy: Motorcade = room.traffic.convoys.filter(func(one: Convoy) -> bool: return one is Motorcade)[said[1].to_int()]
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var way: Convoy.Way = convoy.ways[dice % 2]
	var begins := way.from + way.apart(way.to, way.from) * rng.randf_range(0.05, 0.4)
	game.player.place(way.track.beside(begins, 1.5), way.track.heading(begins))
	for i in 90: # the server needs a moment to believe that we are there, and the streets fill
		game._step(F, game.NOTHING)
	for one in room.traffic.convoys:
		one.rest(1e6)
	convoy.way = way
	convoy._start(begins + 50.0 + convoy.spacing * convoy.cars.size())
	game.player.place(way.track.beside(begins, 1.5), way.track.heading(begins), 26.0)
	var who := Chaser.new(game.player, game.sim, way, said[5] if said.size() > 5 else "good", dice)
	var camera := Camera3D.new()
	game.add_child(camera)
	var at := 0.0
	var films := false
	var steps := 0
	while at < until:
		who.drive()
		game._step(F, {"steer": game.player.steer, "gas": game.player.gas, "brake": game.player.brakes, "handbrake": game.player.handbrake, "analog": true})
		at += F
		steps += 1
		if steps % 60 == 0:
			_tell(convoy, game.player, at)
		if above and at >= from - 1.0:
			_look(camera, game.player)
		if at >= from - 1.0 or steps % 12 == 0: # a second for what settles
			await process_frame
		if not films and at >= from:
			films = true
			print("film begins at frame %d" % Engine.get_process_frames())
	print("passes %d, strikes %d, hits %d" % [convoy.passes, convoy.strikes, convoy.hits])
	game.queue_free()
	await process_frame
	quit()


func _look(camera: Camera3D, me: FreeCar) -> void:
	camera.current = true
	var place := me.pose(1.0)
	var behind := place.origin + place.basis.z * 15.0 + Vector3.UP * 7.5
	camera.global_position = behind if camera.global_position.distance_to(behind) > 40.0 else camera.global_position.lerp(behind, 0.12)
	camera.look_at(place.origin - place.basis.z * 14.0)


func _tell(convoy: Motorcade, me: FreeCar, at: float) -> void:
	var here := convoy.way.track.locate(me.at())
	var all := []
	for k in convoy.cars.size():
		var car := convoy.cars[k]
		var duty: Motorcade.Duty = convoy.duties.get(k)
		all.append("%s%4.0f/%4.1f%s" % ["*" if k == convoy.guarded else " ", convoy.way.apart(car.u - car.axle(), here.x), car.d, "L" if car.loose else "" if not duty else "BSRx|"[duty.phase]])
	print("%3.0f s %3.0f km/h d %4.1f nerves %.2f hit %.1f |%s" % [at, me.model.speed * 3.6, here.y, convoy.alarm, me.hit, " |".join(all)])
