extends SceneTree
## A pack of snow ploughs at work, seen from a car that follows it.
##   MAP=cats tools/film.sh name pack/900,0/1/15/1,8/2/12/-2,16/2/12/-2
## The pack sets out 900 m along its longest round. Then second/truck/back/right, and /yaw/pitch if one looks elsewhere: by that
## second the car is so many metres behind that truck and to the right of it, and it drifts from each place to the next.
## Without a film and with --measure it says how long the pictures take, such a pack being the most one meets:
##   godot --path game --windowed --resolution 1920x1080 --disable-vsync -s res://tests/film_pack.gd -- pack/3300,0/4/24/-1,15/3/11/2 --map=cats --measure
## With --costs it drives behind the pack (the first place, and no other) and leaves out one thing after the other, in turns of half a
## second. So the busy minutes of a computer hit all of them alike, and it says what each thing costs the graphics card.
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
	var costs := {} # what is left out -> milliseconds on the graphics card, and on the processor for drawing
	var order := ["nothing", "all their lights", "two of three lights", "(lights on all)", "work lamps", "grit", "mist", "snow wave", "beacons", "trucks"] if "--costs" in OS.get_cmdline_user_args() else []
	for left_out: String in order:
		costs[left_out] = [[], []]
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
			_leave_out(game, pack, order[turn / 30 % order.size()])
		await process_frame
		if costs and films:
			if turn % 30 > 9: # the picture measured is an older one, and lights take their time
				costs[order[turn / 30 % order.size()]][0].append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
				costs[order[turn / 30 % order.size()]][1].append(RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu())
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
	for left_out: String in order:
		for times: Array in costs[left_out]:
			times.sort()
		print("without %-20s graphics card %.2f ms, processor %.2f ms" % [left_out, costs[left_out][0][costs[left_out][0].size() / 2], costs[left_out][1][costs[left_out][1].size() / 2]])
	if measures:
		print("drawn: %d objects, %d triangles" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	game.queue_free()
	await process_frame
	quit()


## Called after the game has moved everything, so what it hides stays hidden for one picture.
func _leave_out(game: Node3D, pack: Ploughs, what: String) -> void:
	PloughWork.most = {"all their lights": 0, "two of three lights": 1, "(lights on all)": 9}.get(what, 3)
	for car: Traffic.Car in pack.cars.slice(0, pack._many):
		var work := car.look.work
		work._among = work._is_among_nearest() # at once
		work._lit = 1.0 if work._among else 0.0
		if what == "work lamps":
			work._lamp.visible = false
		work._grit.visible = what != "grit"
		for beacon in work._beacons:
			beacon.visible = what != "beacons"
		if what == "trucks":
			car.node.visible = false
		var wave: GPUParticles3D = game.spray.plumes.get(car.look)
		if wave:
			wave.layers = 0 if what == "snow wave" else 1
			(wave.get_child(0) as GPUParticles3D).layers = 0 if what == "mist" else 1


func _place(pack: Ploughs, cue: PackedFloat64Array) -> Array:
	var car: Traffic.Car = pack.cars[int(cue[1])]
	var look := Vector2(deg_to_rad(cue[4]), deg_to_rad(cue[5])) if cue.size() > 5 else Vector2.ZERO
	return [car.where - car.forward() * cue[2] + car.right() * cue[3], car.forward(), look]
