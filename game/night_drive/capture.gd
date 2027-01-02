class_name Capture
extends RefCounted
## Pictures and measurements for automatic checks, instead of playing.
##   --shots=60:0:-4:14,...      place:yaw:pitch:speed (degrees, metres per second), --out=folder.
##   --tour=ring                 metres count along the route of this gathering of the map, not along the tour
##                               along/150/0/9000:0:-4:0 is one picture every 150 m, from there to there.
##                               The place is metres along TOUR (or the map's own tour), or x/z/heading in degrees
##                               (and /1 for the first road that runs under others, and so on).
##                               A fifth number adds that many extra frames.
##                               behind/2/9/1 follows car number 2 of the traffic, 9 m behind and 1 m to the right of it.
##                               pack/900/1/14/2 sends snow ploughs out at 900 m of their longest round and follows truck 1.
##                               eye/x/y/z/x/y/z looks from one point to another, without the car.
##                               car/ore/60/2.5/0/7 puts a car of that kind there, 60 m along the tour and 2.5 m to the right,
##                               turned by 0 degrees and in paint 7, or in its own colour with -1. A number instead of the kind takes that one of the
##                               street racers, with all that is stuck to the car. After it near/-4/2/1.2/50 looks at it from 4 m behind its
##                               middle, 2 m to its right and 1.2 m up, with a lens of 50 degrees; dark/ switches its lamps off, blink/left, blink/right or blink/both lights its indicators, toy/dice hangs something on its mirror.
##                               glass/ready/1/25/60/2 changes the windows for the pictures after it: see age_glass().
##                               desk shows or hides the sliders for the windows.
##                               pops/300/90 tells what would appear suddenly on 90 m of road, seen from there.
##   --glass=frozen, slush, melting, clear, running, foggy, highway or refreezing, or as after glass/; --fog=0.4 puts that much breath on them
##                               has/dice/coffee hangs another toy on the mirror and puts something else in the cup holder.
##                               does/knob, does/brake, does/stalk, does/seat, does/stereo, does/heater or does/wheel says what the driver's right hand is doing; does/wheel/90 turns the wheel.
##                               lamp/0.3 holds a work lamp under the roof, so that one can judge what is inside; lamp/0 takes it away.
##                               in/x/y/z/x/y/z/40 looks from one place in the car to another, with a lens of 40 degrees: for parts that sit close.
##   --show-tiles                paints the temperature of every tile on the glass
##   --own                       with the private pictures on a car, see OWN in CarKit
##   --bench=10                  frame rate, driving itself for so many seconds
##   --profile=130               what each effect costs, so many metres along the tour

## A round trip past everything there is to see.
const TOUR := [Vector2(0, -10), Vector2(400, 25), Vector2(410, -260), Vector2(440, -520), Vector2(760, -450), Vector2(860, -60), Vector2(800, 330), Vector2(430, 260), Vector2(418, 362), Vector2(157, 365), Vector2(160, 470),
	Vector2(0, 480), Vector2(-420, 480), Vector2(-450, 640), Vector2(-540, 620), Vector2(-560, 360), Vector2(-425, 350), Vector2(-430, 250), Vector2(-150, 268), Vector2(30, 230)]

var game: Node3D
var shots: Array = []
var out_dir := "user://"
var bench := 0.0
var no_glass := false
var show_tiles := 0.0
var fog := -1.0 # so much breath on the windows
var profile := false
var profile_at := 130.0
var show_reflection := false
var tour: Track
var steers := 0.0 # the steering wheel, in radians to the left
var stands: CarLook # put there by car/
var lamp := OmniLight3D.new() # put there by lamp/
var tour_of := "" # the gathering whose route it is


static func from_arguments(on: Node3D) -> Capture:
	var made := Capture.new()
	made.game = on
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			for item in arg.trim_prefix("--shots=").split(","):
				made.shots.append(item.split(":"))
		elif arg.begins_with("--tour="):
			made.tour_of = arg.trim_prefix("--tour=")
		elif arg.begins_with("--out="):
			made.out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--bench="):
			made.bench = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--glass="):
			on.glass_state = arg.trim_prefix("--glass=")
		elif arg.begins_with("--fog="):
			made.fog = arg.trim_prefix("--fog=").to_float()
		elif arg == "--show-tiles":
			made.show_tiles = 1.0
		elif arg.begins_with("--profile"):
			made.profile = true
			if "=" in arg:
				made.profile_at = arg.get_slice("=", 1).to_float()
		elif arg == "--no-glass":
			made.no_glass = true
		elif arg == "--show-reflection":
			made.show_reflection = true
	if made.shots.is_empty() and made.bench <= 0.0 and not made.profile:
		made.lamp.free()
		return null
	if made.shots:
		Trinkets.ClockFace.fixed = "03:47"
		on.clock = 5.0 # past the moment when every warning light is on
		if on.glass_state.is_empty():
			on.glass_state = "clear"
	return made


func run() -> void:
	var own: Array = game.plan.map.data.get("tour", [])
	tour = game.plan.route(own.map(GameMap.spot), true) if own else game.plan.route(TOUR, true, ["Северная улица"])
	if tour_of:
		tour = TownEvent.route_of(game.plan, game.plan.map.meet(tour_of))
	game.player.towed = true
	if fog >= 0.0:
		game.cabin.weather.fill_fog(fog)
	game.cabin.show_tiles = show_tiles
	if bench > 0.0:
		await _bench()
	elif profile:
		await _profile()
	else:
		await _shots()
	if not lamp.is_inside_tree(): # nobody asked for it
		lamp.free()
	game.get_tree().quit()


## One frame with the car pulled along at a steady speed.
func ride(at: Vector2, forward: Vector2, speed: float, delta := 1.0 / 60.0, level := 0) -> void:
	game.player.high = game.plan.height(at, level)
	game.player.tow(at, forward, speed, delta)
	game.player._was = Vector3(game.player.model.x, game.player.model.z, game.player.model.yaw)
	game.player.model.steer = -steers / 6.5
	game._step(delta, game.NOTHING)


func _shots() -> void:
	var pictures: Array[Image] = []
	var names := PackedStringArray()
	_spread()
	await game.get_tree().create_timer(1.0).timeout # let generated textures finish
	for i in shots.size():
		var shot: PackedStringArray = shots[i]
		while names.size() < pictures.size():
			names.append(":".join(shots[i - 1]))
		if shot[0].begins_with("behind/") or shot[0].begins_with("pack/"): # so many metres behind, or before, a car of the traffic
			var item := shot[0].split("/")
			var pack := _pack(item[1].to_float()) if item[0] == "pack" else null
			if pack:
				item.remove_at(0)
			var car: Traffic.Car = pack.cars[item[1].to_int()] if pack else game.traffic.cars[item[1].to_int()]
			var back := item[2].to_float()
			game.look_target = Vector2(deg_to_rad(shot[1].to_float()), deg_to_rad(shot[2].to_float())) if shot.size() > 2 else Vector2.ZERO
			game.look = game.look_target
			for k in 200 if pack else 40:
				var from := car.where - car.forward() * back + car.right() * item[3].to_float()
				ride(from, car.forward() * (1.0 if back > 0.0 else -1.0), car.speed if back > 0.0 else 4.0, 1.0 / 60.0, car.level)
				await RenderingServer.frame_post_draw
			var seen := game.get_viewport().get_texture().get_image()
			seen.save_png("%s/shot_%02d.png" % [out_dir, i])
			pictures.append(small(seen))
			continue
		if shot[0].begins_with("glass/"): # other windows from here on
			game.age_glass(shot[0].trim_prefix("glass/").split("/"))
			continue
		if shot[0].begins_with("does/"): # the right hand, with the wheel turned by so many degrees
			game.cabin.driver.asks = shot[0].get_slice("/", 1)
			steers = deg_to_rad(shot[0].get_slice("/", 2).to_float())
			if game.cabin.driver.asks == "stalk":
				game.cabin.flick()
			if game.cabin.driver.asks in ["stereo", "heater"]:
				game.cabin.press(game.cabin.driver.asks)
				game.cabin.driver.asks = "press"
			continue
		if shot[0].begins_with("has/"): # a toy, and something in the cup holder
			game.cabin.things.hang(shot[0].get_slice("/", 1))
			game.cabin.things.pour(shot[0].get_slice("/", 2))
			continue
		if shot[0].begins_with("lamp/"):
			lamp.light_energy = shot[0].get_slice("/", 1).to_float()
			if not lamp.is_inside_tree():
				lamp.position = Vector3(0.0, 1.25, -0.20)
				lamp.omni_range = 2.4
				lamp.light_cull_mask = Cabin.INSIDE
				lamp.shadow_enabled = true
				lamp.light_volumetric_fog_energy = 0.0
				game.cabin.add_child(lamp)
			continue
		if shot[0].begins_with("in/"):
			pictures.append(await _close(shot[0].trim_prefix("in/").split_floats("/"), i))
			continue
		if shot[0] == "desk": # the sliders on or off for the pictures after it
			game.desk.toggle()
			continue
		if shot[0].begins_with("pops/"):
			await _pops(shot[0].trim_prefix("pops/").split_floats("/"), pictures)
			continue
		if shot[0].begins_with("car/"):
			var one := shot[0].trim_prefix("car/").split("/")
			if one[0].is_valid_int() and one[0].to_int() < Racer.CAST.size(): # one of the street racers, with all that is stuck to the car
				var who := one[0].to_int()
				stands = CarLook.new(game.town, game, Racer.CAST[who].car, Racer.CAST[who].paint, Racer.CAST[who].get("plate", 0.5), game._beam_pattern())
				game.racers._trim(stands, RacersView.TRIMS[who])
			else:
				stands = CarLook.new(game.town, game, one[0], CarKit.PAINTS[one[4].to_int()] if one[4].to_int() >= 0 else Color.BLACK, 0.5, game._beam_pattern())
			var there := tour.frame(one[1].to_float(), one[2].to_float(), 0.0, deg_to_rad(one[3].to_float()))
			there.origin.y = game.plan.height(Vector2(there.origin.x, there.origin.z), tour.level(one[1].to_float()))
			if one.size() > 5: # tipped over to its left by so many degrees, to show what is below
				var tips := deg_to_rad(one[5].to_float())
				there = there * Transform3D(Basis(Vector3.BACK, tips), Vector3(0.0, 0.81 * sin(tips), 0.0))
			stands.show_at(there, 1.0, 0.0)
			continue
		if shot[0].begins_with("blink/"):
			stands.show_at(stands.node.transform.translated_local(Vector3.UP * stands._low), 1.0, 0.0, {"left": CarLook.LEFT, "right": CarLook.RIGHT, "both": CarLook.BOTH}.get(shot[0].get_slice("/", 1), 0.0))
			continue
		if shot[0].begins_with("toy/"):
			stands.hang(shot[0].get_slice("/", 1))
			continue
		if shot[0].begins_with("dark/"):
			for lit in stands.node.find_children("*", "", true, false):
				if lit is Light3D:
					lit.visible = false
				elif lit is MultiMeshInstance3D:
					lit.visible = false
				elif lit is MeshInstance3D and String(lit.name).begins_with("lamps"):
					lit.set_instance_shader_parameter("own_lamps", Vector3.ZERO)
			continue
		if shot[0].begins_with("near/"):
			var from := shot[0].trim_prefix("near/").split_floats("/")
			var eye := stands.node.transform * Vector3(from[1], from[2], -from[0])
			var at := stands.node.transform * Vector3(0, 0.62, 0)
			pictures.append(await _from_outside(PackedFloat64Array([eye.x, eye.y, eye.z, at.x, at.y, at.z, from[3]]), i))
			continue
		if shot[0].begins_with("eye/"):
			pictures.append(await _from_outside(shot[0].trim_prefix("eye/").split_floats("/"), i))
			continue
		var speed := shot[3].to_float()
		game.look_target = Vector2(deg_to_rad(shot[1].to_float()), deg_to_rad(shot[2].to_float()))
		game.look = game.look_target
		game.look_idle = -100.0 # it stays there
		var spot := shot[0].split_floats("/")
		var steps := 40
		for k in steps + 1 + (shot[4].to_int() if shot.size() > 4 else 0):
			var back := speed * (steps - k) / 60.0
			if spot.size() > 1:
				var f := Vector2.UP.rotated(deg_to_rad(spot[2]))
				ride(Vector2(spot[0], spot[1]) - f * back, f, speed, 1.0 / 60.0, int(spot[3]) if spot.size() > 3 else 0)
			else:
				var u := spot[0] - back
				ride(tour.beside(u, 2.05), tour.heading(u), speed, 1.0 / 60.0, tour.level(u))
			await RenderingServer.frame_post_draw
			if k >= steps:
				var image := game.get_viewport().get_texture().get_image()
				image.save_png("%s/shot_%02d%s.png" % [out_dir, i, "_%d" % (k - steps) if k > steps else ""])
				pictures.append(small(image))
	while names.size() < pictures.size():
		names.append(":".join(shots[-1]))
	sheets(pictures, names, out_dir + "/sheet")


func _pack(u: float) -> Ploughs:
	var pack: Ploughs = game.traffic.convoys.filter(func(one: Convoy) -> bool: return one is Ploughs)[0]
	for way: Ploughs.Round in pack.ways:
		if pack.way == null or way.to - way.from > pack.way.to - pack.way.from:
			pack.way = way
	game.traffic.escorted = true
	pack._start(u)
	return pack


## Writes out along/<every>/<from>/<to> as one shot for each place.
func _spread() -> void:
	var all := []
	for shot: PackedStringArray in shots:
		if not shot[0].begins_with("along/"):
			all.append(shot)
			continue
		var steps := shot[0].trim_prefix("along/").split_floats("/")
		var u := steps[1] if steps.size() > 1 else 0.0
		while u < minf(steps[2] if steps.size() > 2 else INF, tour.length - 5.0):
			var one := shot.duplicate()
			one[0] = "%d" % u
			all.append(one)
			u += steps[0]
	shots = all


## Does anything pop up? The camera stands still and all drawing distances shrink metre
## by metre, as if one drove away: whatever changes in the picture has just vanished.
func _pops(where: PackedFloat64Array, pictures: Array[Image]) -> void:
	const STEP := 2.0
	var eye := Camera3D.new()
	eye.fov = 54.0
	eye.far = game.camera.far
	game.add_child(eye)
	var u := where[0]
	game.traffic.awake = 0
	for again in 60:
		ride(tour.beside(u, 2.05), tour.heading(u), 0.0, 1.0 / 60.0, tour.level(u))
		await RenderingServer.frame_post_draw
	game.cabin.hide()
	game.snow.hide()
	game.set_process(false)
	var at: Vector3 = game.camera.global_position
	var ahead := tour.heading(u)
	eye.look_at_from_position(at, at + Vector3(ahead.x, 0.05, ahead.y))
	eye.make_current()
	var ends := {}
	for node: GeometryInstance3D in game.town.find_children("*", "GeometryInstance3D", true, false):
		var own: Variant = node.get_instance_shader_parameter("own_range")
		if own and own.x == 0.0: # parked cars swap for simpler ones by themselves
			continue
		if node.visibility_range_end > 0.0 and node.visibility_range_begin == 0.0:
			ends[node] = node.visibility_range_end
	var last: Image
	var worst := []
	var all := 0
	for k in int(where[1] / STEP) + 1:
		for node: GeometryInstance3D in ends:
			node.visibility_range_end = maxf(ends[node] - k * STEP, 1.0)
		for again in (90 if k == 0 else 10): # the light in the air follows slowly
			await RenderingServer.frame_post_draw
		var image := game.get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		if last:
			var one := last.get_data()
			var two := image.get_data()
			var changed := 0
			var most := 0
			for i in range(1, one.size(), 3):
				var jump := absi(one[i] - two[i])
				changed += int(jump > 8)
				most = maxi(most, jump)
			all += changed
			worst.append([changed, most, last, image])
		last = image
	worst.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("pops at %d m: %d dots changed over %d m; the worst steps (dots, brightness of 255): %s" % [where[0], all, where[1], worst.slice(0, 6).map(func(one: Array) -> Array: return one.slice(0, 2))])
	pictures.append(worst[0][2])
	pictures.append(worst[0][3])


## For looking at the town itself.
func _from_outside(spot: PackedFloat64Array, number: int) -> Image:
	var eye := Camera3D.new()
	eye.fov = spot[6] if spot.size() > 6 else 60.0
	eye.far = 3000.0
	game.add_child(eye)
	eye.look_at_from_position(Vector3(spot[0], spot[1], spot[2]), Vector3(spot[3], spot[4], spot[5]))
	eye.make_current()
	game.cabin.hide()
	var flat := Vector2(spot[0], spot[2])
	for k in 20:
		ride(flat, Vector2(spot[3], spot[5]).direction_to(flat) * -1.0, 0.0)
		eye.make_current()
		await RenderingServer.frame_post_draw
	var image := game.get_viewport().get_texture().get_image()
	image.save_png("%s/shot_%02d.png" % [out_dir, number])
	eye.queue_free()
	game.cabin.show()
	return small(image)


func _close(spot: PackedFloat64Array, number: int) -> Image:
	var eye := Camera3D.new()
	eye.fov = spot[6] if spot.size() > 6 else 40.0
	eye.near = 0.01
	eye.cull_mask = game.camera.cull_mask
	game.cabin.add_child(eye)
	eye.transform = Transform3D(Basis.IDENTITY, Vector3(spot[0], spot[1], spot[2])).looking_at(Vector3(spot[3], spot[4], spot[5]))
	for k in 20:
		ride(tour.beside(60.0, 2.05), tour.heading(60.0), 0.0, 1.0 / 60.0, tour.level(60.0))
		eye.make_current()
		await RenderingServer.frame_post_draw
	var image := game.get_viewport().get_texture().get_image()
	image.save_png("%s/shot_%02d.png" % [out_dir, number])
	eye.queue_free()
	game.camera.make_current()
	return small(image)


static func small(image: Image) -> Image:
	image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	return image


## Sheets of four rows, so that one can still make things out, and what is on each of them.
static func sheets(pictures: Array[Image], names: PackedStringArray, path: String, across := 2) -> void:
	var many := across * 4
	for i in range(0, pictures.size(), many):
		var file := "%s%s.png" % [path, "_%d" % (i / many + 1) if i else ""]
		sheet(pictures.slice(i, i + many), file, across)
		print("%s  %s" % [file.get_file(), "  ".join(names.slice(i, i + many))])


## One contact sheet, 1920 wide.
static func sheet(pictures: Array[Image], path: String, across := 2) -> void:
	var one := Vector2i(1920, 1080) / across
	var all := Image.create(1920, one.y * ceili(float(pictures.size()) / across), false, Image.FORMAT_RGB8)
	for i in pictures.size():
		if pictures[i].get_size() != one:
			pictures[i].resize(one.x, one.y, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(pictures[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % across, i / across) * one)
	all.save_png(path)


## Drives through different places, and reports each on its own.
func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var places: Dictionary = game.plan.map.data.get("bench", {}) if game.plan.map.data.has("tour") else {"avenue": 40.0, "estate": 760.0, "forest": 1500.0, "garages": tour.locate(Vector2(290, 364)).x - 60.0, "dachas": tour.locate(Vector2(-560, 480)).x - 60.0, "supermarket": tour.locate(Vector2(-150, 268)).x - 80.0}
	var view: RID = game.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for place: String in places:
		var u: float = places[place]
		var frames: PackedFloat32Array = []
		var slow := [] # [seconds, what went on in it]
		var built := _pipelines()
		var from := Time.get_ticks_usec()
		var total := 0.0
		while total < 0.8 + bench / places.size():
			var now := Time.get_ticks_usec()
			var delta := clampf((now - from) / 1e6, 0.0005, 0.05)
			from = now
			total += delta
			u += 16.0 * delta
			ride(tour.beside(u, 2.05), tour.heading(u), 16.0, delta, tour.level(u))
			if total > 0.8:
				frames.append(delta)
				slow.append([delta, "%.1f ms at %.2f s: preparing the drawing %.1f, card %.1f, %d pipelines built" % [delta * 1000.0, total - 0.8,
					RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(view), _pipelines() - built]])
			built = _pipelines()
			await game.get_tree().process_frame
		frames.sort()
		var sum := 0.0
		for f in frames:
			sum += f
		print("bench: %-12s average %5.1f fps, slowest 1%% %5.1f fps, %d draw calls" % [place, frames.size() / sum, 1.0 / frames[int(frames.size() * 0.99)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for one: Array in slow.slice(0, 2):
			if one[0] > 1.2 * sum / frames.size():
				print("bench:   slow: ", one[1])
	print("bench: window %s, drawn at %.0f%%, %s" % [DisplayServer.window_get_size(), game.get_viewport().scaling_3d_scale * 100.0, RenderingServer.get_video_adapter_name()])


## How many pipelines the engine has built so far: one that is built while driving can cost a picture.
static func _pipelines() -> int:
	var all := 0
	for kind: int in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		all += RenderingServer.get_rendering_info(kind)
	return all


## Switch one effect off at a time and report what it cost.
func _profile() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var lamp_nodes: Array = game.town.find_children("*", "SpotLight3D", true, false)
	var doors: Array = game.town.find_children("*", "OmniLight3D", true, false)
	var shadows := func(on: bool) -> void:
		for lamp: SpotLight3D in lamp_nodes:
			lamp.shadow_enabled = on
	var plain_sky := Sky.new()
	plain_sky.sky_material = ProceduralSkyMaterial.new()
	var fading: Array = game.town.find_children("*", "GeometryInstance3D", true, false).filter(func(node: GeometryInstance3D) -> bool: return node.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
	var tests := {
		"everything on": func(_on: bool) -> void: pass,
		"mirror": func(on: bool) -> void: game.cabin.mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"dashboard reflection": func(on: bool) -> void: game.cabin.reflect_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"volumetric fog": func(on: bool) -> void: game.env.volumetric_fog_enabled = on,
		"mist banks": func(on: bool) -> void: game.mist.visible = on,
		"things that fade in": func(on: bool) -> void:
			for node: GeometryInstance3D in fading:
				node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if on else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED,
		"screen reflections": func(on: bool) -> void: game.env.ssr_enabled = on,
		"ambient occlusion": func(on: bool) -> void: game.env.ssao_enabled = on,
		"glow": func(on: bool) -> void: game.env.glow_enabled = on,
		"street lamp shadows": shadows,
		"far skyline": func(on: bool) -> void: game.env.sky = game.skyline.sky if on else plain_sky,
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
		var u := profile_at + i * 0.3
		ride(tour.beside(u, 2.05), tour.heading(u), 16.0, 1.0 / 60.0, tour.level(u))
		await game.get_tree().process_frame
	var views := {"main": game.get_viewport().get_viewport_rid(), "mirror": game.cabin.mirror_view.get_viewport_rid(), "reflection": game.cabin.reflect_view.get_viewport_rid()}
	for view: String in views:
		RenderingServer.viewport_set_measure_render_time(views[view], true)
	var measure := func() -> float:
		for i in 8:
			await game.get_tree().process_frame
		var total := 0.0
		for i in 16:
			await game.get_tree().process_frame
			for view: String in views:
				total += RenderingServer.viewport_get_measured_render_time_gpu(views[view])
		return total / 16.0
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
