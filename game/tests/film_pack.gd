extends SceneTree
## A pack of snow ploughs at work, seen from a car that follows it.
##   MAP=cats tools/film.sh name pack/900,0/1/15/1,8/2/12/-2,16/2/12/-2
## The pack sets out 900 m along its longest round. Then second/truck/back/right, and /yaw/pitch if one looks elsewhere: by that
## second the car is so many metres behind that truck and to the right of it, and it drifts from each place to the next.
const F := 1.0 / 60.0
const SETTLES := 5.0 # seconds until the snow before the blades has gathered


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
	game.leave_menu()
	game.hud.hide()
	var said := OS.get_cmdline_user_args()[0].split(",")
	var cues := Array(said.slice(1)).map(func(one: String) -> PackedFloat64Array: return one.split_floats("/"))
	var eye := Capture.new()
	eye.game = game
	var pack := eye._pack(said[0].get_slice("/", 1).to_float())
	var many := [] # how many lanes there are to clear, every 200 m
	for u in range(0, int(pack.way.track.length), 200):
		many.append([u, pack.way.lanes[pack.way.spot(u)].size()])
	print("junctions: %s" % [pack.way.stops.map(func(one: Array) -> int: return int(one[0]))])
	print("trucks that set out: %d. Lanes along the round: %s" % [pack._many, many])
	for cue: PackedFloat64Array in cues:
		if cue[1] >= pack._many:
			print("SCRIPT ERROR: truck %d stays at home" % cue[1])
			quit(1)
			return
	var clock := -SETTLES
	var films := false
	var was: Vector2 = _place(pack, cues[0])[0]
	while clock < cues[-1][0]:
		var k := 0
		while k < cues.size() - 2 and cues[k + 1][0] <= clock:
			k += 1
		var a := _place(pack, cues[k])
		var b := _place(pack, cues[mini(k + 1, cues.size() - 1)])
		var on := smoothstep(cues[k][0], cues[mini(k + 1, cues.size() - 1)][0], clock)
		var forward := (a[1] as Vector2).slerp(b[1], on)
		game.look_target = (a[2] as Vector2).lerp(b[2], on)
		var now := (a[0] as Vector2).lerp(b[0], on)
		eye.ride(now, forward, clampf((now - was).dot(forward) / F, 0.0, 20.0), F, pack.cars[0].level)
		was = now
		await process_frame
		if floori(clock) != floori(clock + F):
			print("%3.0f s: %s" % [clock, pack.cars.slice(0, pack._many).map(func(car: Traffic.Car) -> String: return "%.1f m/s" % car.speed)])
		clock += F
		if not films and clock >= 0.0:
			films = true
			print("film begins at frame %d" % Engine.get_process_frames())
	game.queue_free()
	await process_frame
	quit()


func _place(pack: Ploughs, cue: PackedFloat64Array) -> Array:
	var car: Traffic.Car = pack.cars[int(cue[1])]
	var look := Vector2(deg_to_rad(cue[4]), deg_to_rad(cue[5])) if cue.size() > 5 else Vector2.ZERO
	return [car.where - car.forward() * cue[2] + car.right() * cue[3], car.forward(), look]
