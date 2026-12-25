extends SceneTree
## The stock of things a map can be built from, photographed on a short street at night in the
## game's own light, as the driver sees them. Use it to see what exists, and to judge new things.
##   tools/pictures.sh kits [props] [bench,skip]
##   tools/pictures.sh kits each [bench,skip]      every single thing, close up and well lit
## A kit is a class in town/kit/ with _init(on: Town), finish() and demo() -> [[name, eye, look_at], ...].
## Its street runs along -Z through x = 0, 8 m wide, with snow beside it and a lamp every 36 m.

const KITS := "res://town/kit/"

var _name := Label.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"kit": "", "only": "", "out": "user://"}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0).trim_prefix("--")] = word.get_slice("=", 1)
	var game: Object = load("res://night_drive/night_drive.gd").new()
	game.plan = TownPlan.of(GameMap.DEFAULT)
	game.town = Town.new(game.plan)
	game._environment()
	var world := WorldEnvironment.new()
	world.environment = game.env
	root.add_child(world)
	_floor(Vector2(700, 700), -0.02, Color(0.62, 0.64, 0.69), 0.92)
	_floor(Vector2(8, 700), 0.0, Color(0.045, 0.047, 0.052), 0.32)
	var camera := Camera3D.new()
	camera.fov = 54.0
	camera.near = 0.04
	camera.far = 1500.0
	root.add_child(camera)
	camera.make_current()
	var beams: Array[SpotLight3D] = []
	for i in 2:
		var beam := SpotLight3D.new()
		beam.light_color = Color(1.0, 0.88, 0.70)
		beam.light_energy = 52.0
		beam.spot_range = 95.0
		beam.spot_angle = 34.0
		beam.spot_attenuation = 0.95
		beam.light_projector = game._beam_pattern()
		beam.shadow_enabled = true
		root.add_child(beam)
		beams.append(beam)
	_name.position = Vector2(18, 12)
	_name.add_theme_font_size_override("font_size", 64)
	_name.add_theme_constant_override("outline_size", 16)
	_name.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_name)
	if args.kit in ["", "each"]:
		await _each(game, args, camera, beams)
	for file in DirAccess.get_files_at(KITS):
		var script: GDScript = load(KITS + file) if file.ends_with(".gd") else null
		if script and script.get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == "demo") and args.kit in ["", file.get_basename()]:
			await _show(game, file.get_basename(), script, args, camera, beams)
	game.town.free()
	game.free()
	quit()


func _floor(size: Vector2, y: float, colour: Color, rough: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = Town.paint(colour, rough)
	node.position.y = y
	root.add_child(node)


func _show(game: Object, named: String, script: GDScript, args: Dictionary, camera: Camera3D, beams: Array[SpotLight3D]) -> void:
	var town := Town.new(game.plan)
	root.add_child(town)
	var scenery := Scenery.new(town)
	for i in 14:
		for side: float in [-1.0, 1.0]:
			scenery._lamp_light(Vector3(side * 4.4, 8.7, 60.0 - i * 36.0 + (18.0 if side > 0 else 0.0)), Vector3(0, 0, -1), Town.SODIUM if i % 3 else Town.WHITE_LED, 1.0)
	var from := Time.get_ticks_msec()
	var kit: Object = script.new(town)
	var shots: Array = kit.demo()
	kit.finish()
	print("%s: built in %d ms" % [named, Time.get_ticks_msec() - from])
	var pictures: Array[Image] = []
	var names := PackedStringArray()
	for shot: Array in shots:
		if args.only and not shot[0] in args.only.split(","):
			continue
		camera.look_at_from_position(shot[1], shot[2])
		for i in 2: # the car's own low beams
			var turn := Basis.from_euler(Vector3(0, camera.rotation.y, 0))
			beams[i].transform = Transform3D(turn, Vector3(shot[1].x, 0.66, shot[1].z) + turn * Vector3(-0.62 + 1.24 * i, 0, -1.6))
			beams[i].visible = shot[1].y < 2.0
		var image := await _take("%s/%s-%s.png" % [args.out, named, shot[0]], shot[0], 24)
		print("  %-18s %5d draw calls, %8d triangles" % [shot[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		pictures.append(Capture.small(image))
		names.append(shot[0])
	Capture.sheets(pictures, names, "%s/%s" % [args.out, named])
	town.queue_free()
	await process_frame


func _take(path: String, named: String, wait: int) -> Image:
	_name.text = named
	for k in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(path)
	return image


## Each thing by itself, from in front and a little to the side, with a lamp behind the camera.
func _each(game: Object, args: Dictionary, camera: Camera3D, beams: Array[SpotLight3D]) -> void:
	var town := Town.new(game.plan)
	root.add_child(town)
	var props := KitProps.new(town)
	var kinds: Array = props._kinds.keys().filter(func(kind: String) -> bool: return not args.only or kind in args.only.split(","))
	kinds.sort()
	var spot := func(i: int) -> Vector3: return Vector3(i % 8 * 45.0 - 160.0, 0, i / 8 * 45.0 - 160.0)
	var outlines := []
	for i in kinds.size():
		outlines.append(props.outlines(kinds[i]))
		props.put(kinds[i], Transform3D(Basis.IDENTITY, spot.call(i)))
	props.finish()
	for beam in beams:
		beam.visible = false
	var lamp := OmniLight3D.new()
	lamp.omni_range = 60.0
	lamp.light_energy = 4.0
	lamp.omni_attenuation = 0.6
	root.add_child(lamp)
	var pictures: Array[Image] = []
	for i in kinds.size():
		var all := Rect2(-0.5, -0.5, 1, 1)
		var tall := 0.6
		for part: Array in outlines[i]:
			all = all.merge(part[0])
			tall = maxf(tall, part[2])
		var middle: Vector3 = spot.call(i) + Vector3(all.get_center().x, tall * 0.5, all.get_center().y)
		var away := maxf(maxf(all.size.x, tall * 1.6), 1.6) * 1.05 + all.size.y * 0.5
		camera.look_at_from_position(middle + Vector3(away * 0.42, maxf(1.5 - tall * 0.5, 0.2), away), middle)
		lamp.position = camera.position + Vector3(-2, 3, 0)
		pictures.append(Capture.small(await _take("%s/each-%s.png" % [args.out, kinds[i]], kinds[i], 8)))
	Capture.sheets(pictures, PackedStringArray(kinds), "%s/each" % args.out, 4)
	lamp.queue_free()
	town.queue_free()
	await process_frame
