extends SceneTree
## A pack of snow ploughs at work, seen from a car that follows it.
##   MAP=cats tools/film.sh name pack/900,0/1/15/1,8/2/12/-2,16/2/12/-2
## The pack sets out 900 m along its longest round. Then second/truck/back/right, and /yaw/pitch if one looks elsewhere: by that
## second the car is so many metres behind that truck and to the right of it, and it drifts from each place to the next.
## Without a film and with --measure it says how long the pictures take, such a pack being the most one meets:
##   godot --path game --windowed --resolution 1920x1080 --disable-vsync -s res://tests/film_pack.gd -- pack/3300,0/4/24/-1,15/3/11/2 --map=cats --measure
## With --costs it drives behind the pack (the first place, and no other) and leaves out one thing after the other for a fifth of a
## second, with everything there before and after. So the street and the busy minutes of a computer hit both alike, and it says what each thing costs.
const F := 1.0 / 60.0
const TURN := 12 # pictures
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
	var costs := {} # what is left out -> milliseconds it cost the graphics card, and the processor for drawing, each time
	var order := ["(nothing)", "all their lights", "work lamps", "grit", "mist", "snow wave", "beacons", "trucks", "body", "glass", "shade", "wheels", "moving parts", "headlamps"] if "--costs" in OS.get_cmdline_user_args() else []
	for left_out: String in order:
		costs[left_out] = []
	var sums := {} # turn -> what its pictures took
	var turn := 0
	var clock := -SETTLES
	var films := false
	var measures := "--measure" in OS.get_cmdline_user_args()
	var screen := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, measures or "--costs" in OS.get_cmdline_user_args())
	var took := [[], [], []] # milliseconds of each picture: in all, on the graphics card, on the processor for drawing
	var last := Time.get_ticks_usec()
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
		if costs and films:
			_leave_out(game, pack, order[turn / TURN / 2 % order.size()] if turn / TURN % 2 else "")
		await process_frame
		if costs and films:
			if turn % TURN > 4: # the picture measured is an older one
				var drew := Vector2(RenderingServer.viewport_get_measured_render_time_gpu(screen), RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu())
				(sums.get_or_add(turn / TURN, []) as Array).append(drew)
			turn += 1
		if measures and films:
			took[0].append((Time.get_ticks_usec() - last) / 1000.0)
			took[1].append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
			took[2].append(RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu())
		last = Time.get_ticks_usec()
		if not measures and floori(clock) != floori(clock + F):
			print("%3.0f s: %s" % [clock, pack.cars.slice(0, pack._many).map(func(car: Traffic.Car) -> String: return "%.1f m/s" % car.speed)])
		clock += F
		if not films and clock >= 0.0:
			films = true
			print("film begins at frame %d" % Engine.get_process_frames())
	for i in 3 if measures else 0:
		took[i].sort()
		print("%s: a tenth of the pictures within %.2f ms, half within %.2f ms, 95%% within %.2f ms" % [["in all", "graphics card", "drawing on the processor"][i], took[i][took[i].size() / 10], took[i][took[i].size() / 2], took[i][took[i].size() * 95 / 100]])
	for k in range(1, turn / TURN - 1, 2): # against what came before and after
		costs[order[k / 2 % order.size()]].append((_middle(sums[k - 1]) + _middle(sums[k + 1])) * 0.5 - _middle(sums[k]))
	for left_out: String in costs:
		var saved := _middle(costs[left_out])
		print("%-20s costs the graphics card %5.2f ms, the processor %5.2f ms (%d turns)" % [left_out, saved.x, saved.y, costs[left_out].size()])
	if measures:
		print("drawn: %d objects, %d triangles" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	eye.lamp.free()
	game.queue_free()
	await process_frame
	quit()


static func _middle(of: Array) -> Vector2:
	var x := of.map(func(one: Vector2) -> float: return one.x)
	var y := of.map(func(one: Vector2) -> float: return one.y)
	x.sort()
	y.sort()
	return Vector2(x[x.size() / 2], y[y.size() / 2])


## Called after the game has moved everything, so what it hides stays hidden for one picture.
func _leave_out(game: Node3D, pack: Ploughs, what: String) -> void:
	PloughWork.most = {"all their lights": 0, "two of three lights": 1, "(lights on all)": 9}.get(what, 3)
	for car: Traffic.Car in pack.cars.slice(0, pack._many):
		var work := car.look.work
		work._nearer = work.count_nearer()
		work._lit = 1.0 if work._nearer < PloughWork.most else 0.0 # at once
		work._works = 1.0 if work._nearer < mini(PloughWork.most, PloughWork.LAMPS) else 0.0
		if what == "work lamps":
			work._lamp.visible = false
		work._grit.visible = what != "grit"
		for beacon in work._beacons:
			beacon.visible = what != "beacons"
		if what == "trucks":
			car.node.visible = false
		var made := car.look.node.get_child(0)
		for part in made.get_children():
			var sort: String = "wheels" if part.name.begins_with("wheel") else "moving parts" if part.name in ["blade", "brush", "disc"] else String(part.name)
			if sort != "heap":
				part.visible = what != sort
		car.look._beam.visible = what != "headlamps"
		var wave: GPUParticles3D = game.spray.plumes.get(car.look)
		if wave:
			wave.layers = 0 if what == "snow wave" else 1
			(wave.get_child(0) as GPUParticles3D).layers = 0 if what == "mist" else 1


func _place(pack: Ploughs, cue: PackedFloat64Array) -> Array:
	var car: Traffic.Car = pack.cars[int(cue[1])]
	var look := Vector2(deg_to_rad(cue[4]), deg_to_rad(cue[5])) if cue.size() > 5 else Vector2.ZERO
	return [car.where - car.forward() * cue[2] + car.right() * cue[3], car.forward(), look]
