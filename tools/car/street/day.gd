extends SceneTree
## Cars of the street on a grey day, one picture for each and view: what the night hides. In the game itself it is always night.
##   godot --path game -s "$PWD/tools/car/street/day.gd" -- --out=/some/folder --cars=saiga_van:firm=utkovoz,saiga_tow:carries=minivan:seed=3
##       [--views=front,back,side] [--snow=0] [--lamps=0]
## What follows a car's name goes to its kit as options, as Town.fleet(kind).moving takes them.

const STUDIO := "/../studio.gd" # its yard is used here too


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"cars": "saloon", "out": "user://", "views": "front,back", "snow": "0", "lamps": "0", "size": "1280x800"}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0).trim_prefix("--")] = word.substr(word.find("=") + 1)
	var view := SubViewport.new()
	view.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = (load((get_script() as Script).resource_path.get_base_dir() + STUDIO) as Script).get_script_constant_map().SKY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = 0.9
	sun.light_angular_distance = 2.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	view.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	ground.material_override = Town.paint(Color(0.16, 0.162, 0.168), 0.9)
	view.add_child(ground)
	var town := Town.new(TownPlan.of(GameMap.DEFAULT))
	var camera := Camera3D.new()
	camera.near = 0.05
	camera.fov = 26.0
	view.add_child(camera)
	camera.make_current()
	var number := 0
	for told: String in args.cars.split(","):
		var kind := told.get_slice(":", 0)
		var how := {"seed": number * 7 + 3, "snow": float(args.snow)}
		for one in told.split(":").slice(1):
			var value := one.get_slice("=", 1)
			how[one.get_slice("=", 0)] = value.to_float() if value.is_valid_float() else (value == "true" if value in ["true", "false"] else value)
		how.seed = int(how.seed)
		var car := town.fleet(kind).moving(kind, how)
		view.add_child(car)
		KitVehicles.show_lamps(car, float(args.lamps), float(args.lamps) * 0.4)
		var about := Town.about_car(kind)
		var far: float = maxf(about.length, about.height * 2.2) * 2.05
		var middle := Vector3(0, about.height * 0.5, 0)
		var from := {"front": Vector3(0.62, 0.16, -0.78), "back": Vector3(0.58, 0.17, 0.80), "left": Vector3(-0.58, 0.17, 0.80), "side": Vector3(1, 0.05, 0), "tail": Vector3(0.05, 0.08, 0.85), "nose": Vector3(0.12, 0.10, -0.75), "top": Vector3(0.50, 0.60, 0.60)}
		for named: String in args.views.split(","):
			camera.look_at_from_position(middle + from[named] * far, middle)
			for k in 8:
				await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [args.out, number, kind, named])
		car.queue_free()
		number += 1
	town.free()
	quit()
