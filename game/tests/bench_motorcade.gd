extends SceneTree
## What a whole motorcade right ahead costs, lights and sirens on: pictures a second without it, close behind it, and while it blocks the road.
##   godot --path game --windowed --resolution 1920x1080 --disable-vsync -s res://tests/bench_motorcade.gd -- --map=rublevka --car=ore [--save=folder]
## The cars are put in the same places for every picture, so that two versions of the game draw the same scene. It asks for nothing that older
## versions lack (no motorcade.gd), so it can be pointed at a copy of one: --path /that/copy/game -s /full/path/to/this.gd
## Name the car: without --car= an older version takes another one, and the cabin weighs more than the motorcade.
## Compare the milliseconds: something outside the game can hold the pictures at 60 a second here, even without v-sync (decision 0011).
## The ordinary traffic stays at home. --save keeps a picture of each scene, outside what is measured.
const F := 1.0 / 60.0
const SETTLES := 150 # pictures before it counts
const COUNTS := 600
const BLOCKS := 2 # Motorcade.BLOCKS and RAMS
const RAMS := 3

## Scene -> [metres a second, where each car is: metres ahead of the middle of ours, metres right of the middle of the road, its mood].
## The cars in the order of the map's first group: patrol car, guard, limousine, guard or limousine, guard. We are 0.6 m right of the middle.
const SCENES := {
	"without": [14.0, []],
	"close": [14.0, [[52.0, 1.0, 0], [8.0, 0.8, 0], [41.0, 1.2, 0], [29.0, 1.0, 0], [18.0, 1.4, 0]]],
	"blocks": [12.0, [[14.5, -2.2, BLOCKS], [6.6, 0.4, RAMS], [26.0, 0.6, BLOCKS], [15.0, 2.4, BLOCKS], [1.5, 3.3, BLOCKS]]],
}


func _init() -> void:
	seed(1)
	Volumes.put(Volumes.MUSIC, 0)
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg")
	game.glass_state = "clear"
	root.add_child(game)
	while not game.ready_to_play:
		await process_frame
	game.set_process(false)
	game.play("alone")
	game.hud.hide()
	game.player.towed = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var eye := Capture.new()
	eye.game = game
	var traffic: Traffic = game.traffic
	traffic.awake = 0
	for one in traffic.convoys:
		one.rest(1e9)
	var convoy: Convoy = traffic.convoys.filter(func(one: Convoy) -> bool: return one.cars.size() == 5 and not one is Ploughs)[0]
	var way: Convoy.Way = convoy.ways[0]
	var screen := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	for scene: String in SCENES:
		var speed: float = SCENES[scene][0]
		var places: Array = SCENES[scene][1]
		var u := way.from + way.apart(way.to, way.from) * 0.5
		var took := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()] # milliseconds: in all, graphics card, drawing on the processor
		var drew := Vector2i.ZERO
		for car in convoy.cars:
			car.out = false
		var last := Time.get_ticks_usec()
		for i in SETTLES + COUNTS:
			u = fposmod(u + speed * F, way.track.length)
			for k in places.size():
				_put(traffic, way, convoy.cars[k], u + places[k][0], places[k][1], speed, scene == "blocks" and k == 1, places[k][2])
			eye.ride(way.track.beside(u, 0.6), way.track.heading(u), speed, F, way.track.level(u))
			await process_frame
			var now := Time.get_ticks_usec()
			if i >= SETTLES:
				took[0].append((now - last) / 1000.0)
				took[1].append(RenderingServer.viewport_get_measured_render_time_gpu(screen))
				took[2].append(RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu())
				drew = Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			last = now
		var sum := 0.0
		for one in took[0]:
			sum += one
		var all := _sorted(took[0])
		print("bench:   sync %d, cap %d, a tenth of the pictures within %.1f ms, half %.1f, nine tenths %.1f" % [DisplayServer.window_get_vsync_mode(), Engine.max_fps, all[COUNTS / 10], all[COUNTS / 2], all[COUNTS * 9 / 10]])
		print("bench: %-8s average %5.1f fps, slowest 1%% %5.1f fps, card %5.2f ms, drawing %5.2f ms, %d draw calls, %d triangles" % [scene, 1000.0 * COUNTS / sum, 1000.0 / all[int(COUNTS * 0.99)], _sorted(took[1])[COUNTS / 2], _sorted(took[2])[COUNTS / 2], drew.x, drew.y])
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--save="):
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/motorcade_%s.png" % [arg.trim_prefix("--save="), scene])
	print("bench: window %s, drawn at %.0f%%, cars: %s" % [DisplayServer.window_get_size(), root.scaling_3d_scale * 100.0, convoy.cars.map(func(car: Traffic.Car) -> String: return car.kind)])
	eye.lamp.free()
	game.queue_free()
	await process_frame
	quit()


static func _sorted(of: PackedFloat32Array) -> PackedFloat32Array:
	var out := of.duplicate()
	out.sort()
	return out


static func _put(traffic: Traffic, way: Convoy.Way, car: Traffic.Car, u: float, d: float, speed: float, brakes: bool, mood: int) -> void:
	u = fposmod(u, way.track.length)
	var f := way.track.heading(u)
	car.out = true
	car.loose = false
	car.u = u
	car.d = d
	car.speed = speed
	car.velocity = f * speed
	car.yaw = atan2(f.x, -f.y)
	car.where = way.track.beside(u, d)
	car.level = way.track.level(u)
	car.high = traffic.plan.height(car.where, car.level)
	car.rolled += speed * F
	car.press(brakes, F)
	if "mood" in car:
		car.set("mood", mood)
	traffic.splash(car)
