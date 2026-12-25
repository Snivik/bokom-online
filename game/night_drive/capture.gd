class_name Capture
extends RefCounted
## Pictures and measurements for automatic checks, instead of playing.
##   --shots=60:0:-4:14,...      place:yaw:pitch:speed (degrees, metres per second), --out=folder.
##                               The place is metres along TOUR, or x/z/heading in degrees.
##                               A fifth number adds that many extra frames.
##   --glass=frozen, melting, clear, highway, foggy or refreezing
##   --bench=10                  frame rate, driving itself for so many seconds
##   --profile                   what each effect costs

## A round trip past everything there is to see.
const TOUR := [Vector2(0, -10), Vector2(400, 25), Vector2(410, -260), Vector2(440, -520), Vector2(760, -450), Vector2(860, -60), Vector2(800, 330), Vector2(430, 260), Vector2(418, 362), Vector2(157, 365), Vector2(160, 470),
	Vector2(0, 480), Vector2(-420, 480), Vector2(-450, 640), Vector2(-540, 620), Vector2(-560, 360), Vector2(-425, 350), Vector2(-430, 250), Vector2(-150, 268), Vector2(30, 230)]

var game: Node3D
var shots: Array = []
var out_dir := "user://"
var bench := 0.0
var no_glass := false
var profile := false
var show_reflection := false
var tour: Track


static func from_arguments(on: Node3D) -> Capture:
	var made := Capture.new()
	made.game = on
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			for item in arg.trim_prefix("--shots=").split(","):
				made.shots.append(item.split(":"))
		elif arg.begins_with("--out="):
			made.out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--bench="):
			made.bench = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--glass="):
			on.glass_state = arg.trim_prefix("--glass=")
		elif arg == "--profile":
			made.profile = true
		elif arg == "--no-glass":
			made.no_glass = true
		elif arg == "--show-reflection":
			made.show_reflection = true
	if made.shots.is_empty() and made.bench <= 0.0 and not made.profile:
		return null
	if made.shots:
		on.clock = 5.0 # past the moment when every warning light is on
		if on.glass_state.is_empty():
			on.glass_state = "clear"
	return made


func run() -> void:
	tour = game.plan.route(TOUR, true, ["Северная улица"])
	game.player.towed = true
	if bench > 0.0:
		await _bench()
	elif profile:
		await _profile()
	else:
		await _shots()
	game.get_tree().quit()


## One frame with the car pulled along at a steady speed.
func ride(at: Vector2, forward: Vector2, speed: float, delta := 1.0 / 60.0) -> void:
	game.player.tow(at, forward, speed, delta)
	game.player._was = Vector3(game.player.model.x, game.player.model.z, game.player.model.yaw)
	game._step(delta, game.NOTHING)


func _shots() -> void:
	var pictures: Array[Image] = []
	await game.get_tree().create_timer(1.0).timeout # let generated textures finish
	for i in shots.size():
		var shot: PackedStringArray = shots[i]
		var speed := shot[3].to_float()
		game.look_target = Vector2(deg_to_rad(shot[1].to_float()), deg_to_rad(shot[2].to_float()))
		game.look = game.look_target
		var spot := shot[0].split_floats("/")
		var steps := 40
		for k in steps + 1 + (shot[4].to_int() if shot.size() > 4 else 0):
			var back := speed * (steps - k) / 60.0
			if spot.size() > 1:
				var f := Vector2.UP.rotated(deg_to_rad(spot[2]))
				ride(Vector2(spot[0], spot[1]) - f * back, f, speed)
			else:
				var u := spot[0] - back
				ride(tour.beside(u, 2.05), tour.heading(u), speed)
			await RenderingServer.frame_post_draw
			if k >= steps:
				var image := game.get_viewport().get_texture().get_image()
				image.save_png("%s/shot_%02d%s.png" % [out_dir, i, "_%d" % (k - steps) if k > steps else ""])
				image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
				image.convert(Image.FORMAT_RGB8)
				pictures.append(image)
	sheet(pictures, out_dir + "/sheet.png")


## One contact sheet, two pictures wide.
static func sheet(pictures: Array[Image], path: String) -> void:
	var all := Image.create(1920, 540 * ceili(pictures.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in pictures.size():
		all.blit_rect(pictures[i], Rect2i(0, 0, 960, 540), Vector2i(960 * (i % 2), 540 * (i / 2)))
	all.save_png(path)


## Drives through different places, and reports each on its own.
func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var places := {"avenue": 40.0, "estate": 760.0, "forest": 1500.0, "garages": tour.locate(Vector2(290, 364)).x - 60.0, "dachas": tour.locate(Vector2(-560, 480)).x - 60.0, "supermarket": tour.locate(Vector2(-150, 268)).x - 80.0}
	for place: String in places:
		var u: float = places[place]
		var frames: PackedFloat32Array = []
		var from := Time.get_ticks_usec()
		var total := 0.0
		while total < 0.8 + bench / places.size():
			var now := Time.get_ticks_usec()
			var delta := clampf((now - from) / 1e6, 0.0005, 0.05)
			from = now
			total += delta
			u += 16.0 * delta
			ride(tour.beside(u, 2.05), tour.heading(u), 16.0, delta)
			if total > 0.8:
				frames.append(delta)
			await game.get_tree().process_frame
		frames.sort()
		var sum := 0.0
		for f in frames:
			sum += f
		print("bench: %-12s average %5.1f fps, slowest 1%% %5.1f fps, %d draw calls" % [place, frames.size() / sum, 1.0 / frames[int(frames.size() * 0.99)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("bench: window %s, drawn at %.0f%%, %s" % [DisplayServer.window_get_size(), game.get_viewport().scaling_3d_scale * 100.0, RenderingServer.get_video_adapter_name()])


## Switch one effect off at a time and report what it cost.
func _profile() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lamp_nodes: Array = game.town.find_children("*", "SpotLight3D", true, false)
	var doors: Array = game.town.find_children("*", "OmniLight3D", true, false)
	var shadows := func(on: bool) -> void:
		for lamp: SpotLight3D in lamp_nodes:
			lamp.shadow_enabled = on
	var tests := {
		"everything on": func(_on: bool) -> void: pass,
		"mirror": func(on: bool) -> void: game.cabin.mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"dashboard reflection": func(on: bool) -> void: game.cabin.reflect_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"volumetric fog": func(on: bool) -> void: game.env.volumetric_fog_enabled = on,
		"screen reflections": func(on: bool) -> void: game.env.ssr_enabled = on,
		"ambient occlusion": func(on: bool) -> void: game.env.ssao_enabled = on,
		"glow": func(on: bool) -> void: game.env.glow_enabled = on,
		"street lamp shadows": shadows,
		"falling snow": func(on: bool) -> void: game.snow.visible = on,
		"glass": func(on: bool) -> void: game.camera.cull_mask = 0xFFFFF if on else 0xFFFFF & ~Cabin.GLASS,
		"door and kiosk lights": func(on: bool) -> void:
			for lamp: OmniLight3D in doors:
				lamp.visible = on,
		"cabin lamp shadows": func(on: bool) -> void:
			for lamp in game.cabin_lamps:
				lamp.shadow_enabled = on,
		"soft shadows": func(on: bool) -> void:
			for lamp: SpotLight3D in lamp_nodes + game.cabin_lamps:
				lamp.light_size = 0.1 if on else 0.0,
		"headlights": func(on: bool) -> void:
			for beam in game.headlights:
				beam.visible = on,
		"4x anti-aliasing": func(on: bool) -> void: game.get_viewport().msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
	}
	await game.get_tree().create_timer(1.5).timeout
	# Freeze the drive so every measurement sees the same picture.
	for i in 60:
		ride(tour.beside(130.0 + i * 0.3, 2.05), tour.heading(130.0 + i * 0.3), 16.0)
		await game.get_tree().process_frame
	var views := {"main": game.get_viewport().get_viewport_rid(), "mirror": game.cabin.mirror_view.get_viewport_rid(), "reflection": game.cabin.reflect_view.get_viewport_rid()}
	for view: String in views:
		RenderingServer.viewport_set_measure_render_time(views[view], true)
	var measure := func() -> float:
		for i in 12:
			await game.get_tree().process_frame
		var total := 0.0
		for i in 30:
			await game.get_tree().process_frame
			for view: String in views:
				total += RenderingServer.viewport_get_measured_render_time_gpu(views[view])
		return total / 30.0
	var plain: float = await measure.call()
	print("profile: GPU time %.2f ms per frame, %d draw calls" % [plain, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for view: String in views:
		print("profile: %-10s view  cpu %.2f ms  gpu %.2f ms" % [view, RenderingServer.viewport_get_measured_render_time_cpu(views[view]), RenderingServer.viewport_get_measured_render_time_gpu(views[view])])
	for title: String in tests:
		if title == "everything on":
			continue
		var before: float = await measure.call()
		tests[title].call(false)
		var without: float = await measure.call()
		tests[title].call(true)
		var after: float = await measure.call()
		print("profile: %-22s costs %5.2f ms  (drift %.2f)" % [title, (before + after) * 0.5 - without, absf(after - before)])
