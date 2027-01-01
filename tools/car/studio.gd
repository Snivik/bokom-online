extends SceneTree
## A car of the game in the photographer's yard on a grey day: its real model, paint, dirt and plates, for judging what
## the night hides. It shows what is in the game, where blender/corners.py shows the model it was cut from.
##   godot --path game -s "$PWD/tools/car/studio.gd" -- --kind=ore --paint=7 --out=/some/folder [--only=front_left,door]
##       [--size=1920x1200] [--age=0.6] [--cover=0] [--plate=1]
## `age` and `cover` stand in for the numbers of the kind: how much the years have done, how much snow lies on it.

## From where, at what, and the lens in degrees. The car's nose points along -Z.
const VIEWS := {
	"front_left": [Vector3(-4.3, 1.45, -5.6), Vector3(0.0, 0.62, -0.10), 23.5],
	"front_right": [Vector3(4.3, 1.45, -5.6), Vector3(0.0, 0.62, -0.10), 23.5],
	"rear_left": [Vector3(-4.3, 1.55, 5.6), Vector3(0.0, 0.62, 0.10), 23.5],
	"rear_right": [Vector3(4.3, 1.55, 5.6), Vector3(0.0, 0.62, 0.10), 23.5],
	"side_left": [Vector3(-8.5, 1.1, 0.0), Vector3(0.0, 0.66, 0.0), 20.0],
	"door": [Vector3(-2.4, 1.15, -1.5), Vector3(-0.7, 0.72, -0.35), 40.0],
	"nose": [Vector3(-1.5, 1.05, -3.6), Vector3(-0.15, 0.62, -1.9), 36.0],
	"arch": [Vector3(1.9, 0.62, -2.2), Vector3(0.75, 0.48, -1.2), 34.0],
	"tail": [Vector3(1.3, 1.10, 3.8), Vector3(0.05, 0.66, 1.9), 36.0],
	"bonnet": [Vector3(-0.9, 1.75, -2.9), Vector3(0.0, 0.88, -1.2), 42.0],
}
const SKY := "shader_type sky;
// A yard between blocks of flats. Without something dark and square round it, polished metal looks like white plastic.
float dice(float n) { return fract(sin(n * 91.7) * 4375.5); }
void sky() {
	float up = EYEDIR.y;
	vec3 grey = mix(vec3(0.42, 0.44, 0.47), vec3(0.80, 0.84, 0.90), smoothstep(0.10, 0.90, up));
	float turn = (atan(EYEDIR.x, EYEDIR.z) / TAU + 0.5) * 17.0;
	float house = floor(turn);
	float high = dice(house) < 0.22 ? 0.05 : 0.16 + 0.20 * dice(house + 3.0); // now and then a gap between them
	float tall = up / max(length(EYEDIR.xz), 0.001);
	vec2 pane = abs(fract(vec2(turn * 9.0, tall * 34.0)) - 0.5);
	vec3 wall = vec3(0.070, 0.072, 0.078) * (0.7 + 0.8 * dice(house + 7.0));
	wall = mix(wall, vec3(0.030, 0.034, 0.042), step(pane.x, 0.22) * step(pane.y, 0.24) * step(0.06, tall) * step(tall, high - 0.03));
	grey = mix(wall, grey, smoothstep(high - 0.001, high + 0.001, tall));
	COLOR = up < 0.0 ? vec3(0.085, 0.085, 0.088) : grey;
}"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"kind": "ore", "paint": "7", "out": "user://", "only": "", "size": "1920x1200", "age": "", "cover": "0", "plate": "1"}
	for word in OS.get_cmdline_user_args():
		args[word.get_slice("=", 0).trim_prefix("--")] = word.get_slice("=", 1)
	var view := SubViewport.new()
	view.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	view.msaa_3d = Viewport.MSAA_8X
	view.scaling_3d_scale = 1.5
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = SKY
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_512
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 3.5
	env.ssao_light_affect = 0.35
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new() # behind thin cloud: a wide soft shadow
	sun.rotation_degrees = Vector3(-66, 40, 0)
	sun.light_energy = 0.8
	sun.light_angular_distance = 2.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	view.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	ground.material_override = Town.paint(Color(0.16, 0.162, 0.168), 0.9)
	view.add_child(ground)
	var town := Town.new(TownPlan.of(GameMap.DEFAULT))
	var kit := CarKit.of(args.kind, town.noise, load("res://car/plates.png"))
	for part: String in kit.dressed:
		for one: Material in kit.dressed[part]:
			if one is ShaderMaterial and one.shader.resource_path.ends_with("car_skin.gdshader"):
				if args.age and part in CarKit.WORN:
					one.set_shader_parameter("age", float(args.age))
				if one.get_shader_parameter("cover") > 0.0:
					one.set_shader_parameter("cover", float(args.cover))
	var car := Node3D.new()
	view.add_child(car)
	var paint: Color = CarKit.PAINTS[int(args.paint)]
	var made := kit.assemble(car, paint, float(args.plate))
	for hub: Node3D in made.wheels.slice(0, 2):
		hub.rotation.y += deg_to_rad(8.0)
	var camera := Camera3D.new()
	camera.near = 0.05
	view.add_child(camera)
	camera.make_current()
	for named: String in VIEWS:
		if args.only and not named in args.only.split(","):
			continue
		camera.fov = VIEWS[named][2]
		camera.look_at_from_position(VIEWS[named][0], VIEWS[named][1])
		for k in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/%s.png" % [args.out, named])
	town.free()
	quit()
