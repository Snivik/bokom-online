extends Node3D
## Drive one snowy street at night, or press 1, 2 or 3 and let the car drive itself.
##
## For automatic checks (shots and bench use the self-driving car):
##   godot --path game -- --shots=60:0:-4:14,200:-40:-8:14 --out=/some/folder
## Each shot is distance:yaw:pitch:speed (degrees, metres per second). A fifth
## number adds that many extra frames, taken one after another.
## Add --glass=frozen, melting, clear, highway, foggy or refreezing for the windows.
##   godot --path game -- --bench=10
## Pictures of a scripted drive with slides and a snowbank, at these seconds:
##   godot --path game -- --drive=2,4.6,5.2 --out=/some/folder

const SPEEDS := [10.0, 19.0, 31.0]
const LANE := 2.05
const CABIN_LAMPS := 5
const EXPOSURE := 1.15

var street := Street.new()
var cabin := Cabin.new()
var sound: CabinSound
var camera := Camera3D.new()
var snow: MultiMeshInstance3D
var cabin_lamps: Array[SpotLight3D] = []
var headlights: Array[SpotLight3D] = []
var traffic := Traffic.new()
var spray := SnowSpray.new()
var player: PlayerCar
var hint := Label.new()

var driving := true # false while the car drives itself
var way := 1.0 # direction along the street while it drives itself
var ease_d := 0.0 # what is left of the driver's line after handing over
var ease_turn := 0.0
var look_idle := 0.0
var view_turn := 0.0
var lean := Vector2.ZERO # smoothed sideways and forward acceleration
var driven := 0.0
var tick_left := 0.0
var road_phase := 0.0 # runs with speed, but never faster than the springs can follow

var s := 0.0
var speed := 0.0
var target_speed: float = SPEEDS[0]
var clock := 0.0
var look := Vector2.ZERO
var look_target := Vector2.ZERO
var slide := 0.0
var sway := Vector2.ZERO
var sway_speed := Vector2.ZERO
var last_position := Vector3.ZERO
var roughness := FastNoiseLite.new()
var paused := false
var env := Environment.new()
var dazzle := 0.0 # how blinded you are by headlights, 0 to 1
var bounce := 0.0 # body dropping into holes, in metres
var bounce_speed := 0.0
var spray_due := 0.0 # seconds until the car ahead throws more slush at you
var glass_state := "" # a fixed state of the windows, for pictures

var shots: Array = []
var out_dir := "user://"
var bench := 0.0
var no_glass := false
var profile := false
var show_reflection := false
var drive_times: PackedFloat64Array = []
var frames: PackedFloat32Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			for item in arg.trim_prefix("--shots=").split(","):
				shots.append(item.split_floats(":"))
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--drive="):
			drive_times = arg.trim_prefix("--drive=").split_floats(",")
		elif arg.begins_with("--bench="):
			bench = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--glass="):
			glass_state = arg.trim_prefix("--glass=")
		elif arg == "--profile":
			profile = true
		elif arg == "--no-glass":
			no_glass = true
		elif arg == "--show-reflection":
			show_reflection = true
	roughness.frequency = 1.0
	roughness.fractal_type = FastNoiseLite.FRACTAL_NONE
	_environment()
	add_child(street)
	street.build()
	add_child(cabin)
	cabin.build(street.noise, street.plates)
	cabin.windscreen.set_shader_parameter("debug_reflection", float(show_reflection))
	_camera()
	_snowfall()
	_lights()
	add_child(traffic)
	traffic.setup(street)
	traffic.build(_beam_pattern())
	add_child(spray)
	spray.build(street)
	player = PlayerCar.new(street)
	player.place(10.0, LANE)
	driving = shots.is_empty() and bench <= 0.0 and not profile
	if shots:
		clock = 5.0 # past the moment when every warning light is on
	if glass_state.is_empty() and (shots or drive_times):
		glass_state = "clear"
	if glass_state:
		cabin.weather.set_state(glass_state)
		for i in 240: # as if the wipers had been running
			cabin.blades.tick(1.0 / 60.0, clock - 4.0 + i / 60.0)
	_hint()
	_sharpness()
	get_viewport().size_changed.connect(_sharpness)
	if driving and drive_times.is_empty():
		sound = CabinSound.new()
		add_child(sound)
	if bench > 0.0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		target_speed = SPEEDS[1]
	if profile:
		_profile.call_deferred()
	if shots:
		_capture.call_deferred()
	elif drive_times:
		_capture_drive.call_deferred()
	elif driving:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		speed = target_speed


## Draw at about 1080 lines and upscale, so high-density screens stay smooth.
func _sharpness() -> void:
	var view := get_viewport()
	var tall := float(DisplayServer.window_get_size().y)
	view.scaling_3d_scale = clampf(1080.0 / tall, 0.4, 1.0)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR


func _environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.010, 0.011, 0.020)
	sky_material.sky_horizon_color = Color(0.040, 0.028, 0.026)
	sky_material.sky_curve = 0.25
	sky_material.ground_horizon_color = Color(0.030, 0.019, 0.015)
	sky_material.ground_bottom_color = Color(0.010, 0.008, 0.008)
	sky_material.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXPOSURE
	env.fog_enabled = true
	env.fog_light_color = Color(0.036, 0.027, 0.028)
	env.fog_light_energy = 0.8
	env.fog_density = 0.0062
	env.fog_sky_affect = 0.65
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0065
	env.volumetric_fog_albedo = Color(0.92, 0.94, 1.0)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.05
	env.volumetric_fog_temporal_reprojection_amount = 0.88
	env.ssr_enabled = true
	env.ssr_max_steps = 72
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.0
	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.05
	env.glow_bloom = 0.015
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.1
	env.glow_hdr_luminance_cap = 7.0
	for level in 7:
		env.set_glow_level(level, [0.0, 0.5, 0.8, 0.9, 0.7, 0.45, 0.25][level])
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)


func _camera() -> void:
	camera.fov = 54.0
	camera.near = 0.04
	camera.far = 420.0
	camera.position = Cabin.EYE
	cabin.add_child(camera)
	if no_glass:
		camera.cull_mask &= ~Cabin.GLASS
	camera.make_current()


func _snowfall() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var places := []
	places.resize(26000)
	places.fill(Transform3D.IDENTITY)
	snow = MeshKit.scatter(self, quad, street.shader("snowfall"), places, false)
	snow.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000))
	snow.layers = 1


func _spot(parent: Node3D, colour: Color, energy: float, reach: float, angle: float, mask: int) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.spot_range = reach
	light.spot_attenuation = 2.0
	light.spot_angle = angle
	light.light_cull_mask = mask
	parent.add_child(light)
	return light


## Low-beam pattern: flat cut-off with a hot spot just under it.
func _beam_pattern() -> ImageTexture:
	var image := Image.create(256, 256, true, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var u := (x - 127.5) / 127.5
			var v := (y - 127.5) / 127.5
			var cut := smoothstep(-0.03, 0.05, v + 0.02 + maxf(0.0, u) * 0.10)
			var hot := exp(-(u * u * 5.0 + pow(v - 0.10, 2.0) * 60.0))
			var wide := exp(-(u * u * 2.2 + pow(v - 0.22, 2.0) * 9.0))
			var value := cut * (hot * 0.85 + wide * 0.42) + 0.012 * exp(-(u * u + v * v) * 4.0)
			value *= 1.0 - smoothstep(0.75, 1.0, sqrt(u * u + v * v))
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _lights() -> void:
	var pattern := _beam_pattern()
	for x: float in [-0.62, 0.62]:
		var beam := _spot(cabin, Color(1.0, 0.88, 0.70), 52.0, 95.0, 34.0, 1)
		beam.position = Vector3(x, 0.66, -2.32)
		beam.rotation = Vector3(deg_to_rad(-1.2), deg_to_rad(-x * 1.5), 0)
		beam.light_projector = pattern
		beam.spot_attenuation = 0.95 # gentler than real light, so a close snowbank does not blind you
		beam.shadow_enabled = true
		beam.shadow_bias = 0.05
		beam.light_volumetric_fog_energy = 0.12
		headlights.append(beam)
	# Lamps light the cabin through their own narrow spots, so the whole shadow
	# map lands on the car and pillar shadows stay sharp.
	for i in CABIN_LAMPS + 1:
		var light := _spot(self, Street.SODIUM, 0.0, 120.0, 10.0, Cabin.INSIDE | Cabin.GLASS)
		light.spot_angle_attenuation = 0.01
		light.light_size = 0.10
		light.shadow_enabled = true
		light.shadow_bias = 0.012
		light.shadow_normal_bias = 0.4
		light.shadow_blur = 0.9
		light.shadow_caster_mask = Cabin.INSIDE
		light.layers = Cabin.INSIDE # the windscreen reflection only sees lights on its layer
		light.light_volumetric_fog_energy = 0.0
		cabin_lamps.append(light)


func _hint() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hint.text = "W A S D or arrows: drive     Space: handbrake     H: heater off, low, high     Q E: wipers slower, faster     Mouse: look around     R: back on the road\n1 2 3: let the car drive itself     P: pause     T: show or hide this     Esc: quit\nGamepad: triggers and left stick, A for the handbrake, X for the heater, D-pad up and down for the wipers, right stick to look"
	hint.position = Vector2(24, 18)
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(1, 1, 1, 0.75)
	layer.add_child(hint)
	hint.visible = driving and drive_times.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_target -= event.relative * 0.0022
		look_target.x = clampf(look_target.x, -2.3, 2.3)
		look_target.y = clampf(look_target.y, -0.9, 0.7)
		look_idle = 0.0
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3:
				target_speed = SPEEDS[event.physical_keycode - KEY_1]
				_let_go()
			KEY_P:
				paused = not paused
			KEY_T:
				hint.visible = not hint.visible
				hint.modulate.a = 0.75
				driven = -9999.0
			KEY_Q:
				cabin.blades.change(-1)
			KEY_E:
				cabin.blades.change(1)
			KEY_H:
				cabin.weather.next_heater()
			KEY_R:
				_back_on_the_road()
			KEY_ESCAPE:
				get_tree().quit()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_Y:
			_back_on_the_road()
		elif event.button_index == JOY_BUTTON_DPAD_UP or event.button_index == JOY_BUTTON_DPAD_DOWN:
			cabin.blades.change(1 if event.button_index == JOY_BUTTON_DPAD_UP else -1)
		elif event.button_index == JOY_BUTTON_X:
			cabin.weather.next_heater()


func _back_on_the_road() -> void:
	if not driving:
		_take_over()
	var facing := 1.0 if absf(player.turn()) < PI / 2 else -1.0
	player.place(player.s, LANE * facing, 0.0 if facing > 0.0 else PI)
	last_position = player.pose().origin


## The car drives itself from here, easing back into its lane.
func _let_go() -> void:
	if not driving:
		return
	driving = false
	var turn := player.turn()
	way = 1.0 if absf(turn) < PI / 2 else -1.0
	s = player.s
	speed = maxf(player.model.vx, 0.0)
	ease_d = player.d - LANE * way
	ease_turn = turn if way > 0.0 else wrapf(turn - PI, -PI, PI)


func _take_over() -> void:
	if driving:
		return
	driving = true
	player.place(s, LANE * way + ease_d, ease_turn + (0.0 if way > 0.0 else PI), speed)


## Keyboard and every connected gamepad: steer, gas, brake, handbrake, analog.
func _controls() -> Dictionary:
	var down := func(keys: Array) -> bool: return keys.any(func(k: Key) -> bool: return Input.is_physical_key_pressed(k))
	var use := {
		"steer": float(down.call([KEY_D, KEY_RIGHT])) - float(down.call([KEY_A, KEY_LEFT])),
		"gas": float(down.call([KEY_W, KEY_UP])), "brake": float(down.call([KEY_S, KEY_DOWN])),
		"handbrake": down.call([KEY_SPACE]), "analog": false}
	for pad in Input.get_connected_joypads():
		var stick := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.12:
			use.steer = signf(stick) * pow((absf(stick) - 0.12) / 0.88, 1.3)
			use.analog = true
		use.gas = maxf(use.gas, _past_rest(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT)))
		use.brake = maxf(use.brake, _past_rest(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)))
		use.handbrake = use.handbrake or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
		var turn := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if turn.length() > 0.2:
			look_target = Vector2(-turn.x * 1.9, -turn.y * 0.5)
			look_idle = 1.2
	return use


func _past_rest(trigger: float) -> float:
	return clampf((trigger - 0.06) / 0.94, 0.0, 1.0)


func _process(delta: float) -> void:
	if shots or drive_times:
		return
	if not paused:
		_step(minf(delta, 0.05))
	if bench > 0.0:
		if clock > 3.0:
			frames.append(delta)
		if clock > bench + 3.0:
			frames.sort()
			var total := 0.0
			for f in frames:
				total += f
			print("bench: %d frames, average %.1f fps, slowest 1%% %.1f fps, window %s, drawn at %.0f%%, %s" % [frames.size(), frames.size() / total,
				1.0 / frames[int(frames.size() * 0.99)], DisplayServer.window_get_size(), get_viewport().scaling_3d_scale * 100.0, RenderingServer.get_video_adapter_name()])
			get_tree().quit()


func _step(delta: float, use := {}) -> void:
	clock += delta
	road_phase += minf(speed * 0.16, 2.6) * delta
	if use.is_empty() and shots.is_empty():
		use = _controls()
	if not driving and use and (use.gas > 0.0 or use.brake > 0.0 or use.steer != 0.0 or use.handbrake) and bench <= 0.0 and not profile:
		_take_over()
	if driving:
		cabin.gauges.lit["parking"] = use.handbrake
		player.advance(delta, use.steer, use.gas, use.brake, use.handbrake, use.analog, traffic)
		s = player.s
		speed = player.model.speed
		_drive(delta)
	else:
		speed += clampf(target_speed - speed, -7.0 * delta, 4.0 * delta)
		s += way * speed * delta
		tick_left += delta
		while tick_left >= PlayerCar.TICK:
			tick_left -= PlayerCar.TICK
			traffic.tick(PlayerCar.TICK, null, s)
		_ride(delta)
	street.follow(s)
	traffic.draw()
	if glass_state.is_empty():
		cabin.weather.tick(delta, speed, cabin.blades.keeps_off())
	cabin.tick(delta, clock)
	_roadside(delta)
	_light_cabin(delta)


## Slush from other cars, coins on the dashboard, and the sounds of both.
func _roadside(delta: float) -> void:
	var here := cabin.global_transform
	var travel := -here.basis.z * speed
	var following := 0.0
	for car in traffic.cars:
		var place := here.affine_inverse() * car.node.global_position
		var ahead := -place.z
		var moving := Vector3(car.velocity.x, 0.0, car.velocity.y)
		var closing := (travel - moving).length()
		var side := signf(place.x)
		if car.splashed > 0.0:
			if place.length() < 60.0:
				spray.splash(car.node.global_position + Vector3(0, 0.15, 0), moving, car.splashed)
			if ahead > -3.0 and ahead < 11.0 and absf(place.x) < 6.0:
				_slush_hits(car.splashed * randf_range(0.7, 1.0), side)
			car.splashed = 0.0
		# A fast car coming past often throws something at you, and now and then a lot.
		elif car.ahead > 1.0 and car.ahead < 12.0 and ahead <= 1.0 and absf(place.x) < 5.5 and closing > 14.0 and randf() < 0.65:
			_slush_hits(clampf(closing / 45.0, 0.25, 1.0) * randf_range(0.3, 1.0), side)
			spray.splash(car.node.global_transform * Vector3(-0.8, 0.15, 1.0), moving, clampf(closing / 45.0, 0.2, 0.8))
		car.ahead = ahead
		if ahead > 4.0 and ahead < 30.0 and absf(place.x) < 1.7:
			following = maxf(following, clampf((car.speed - 4.0) / 10.0, 0.0, 1.0) * (1.0 - (ahead - 4.0) / 26.0))
	spray_due -= delta
	if following > 0.05 and spray_due <= 0.0:
		spray_due = randf_range(0.4, 2.6)
		cabin.throw_slush(clock, (0.10 + 0.35 * following) * randf_range(0.3, 1.0), 0.0)
	spray.follow_traffic(traffic, here.origin)

	if player.slush > 0.0 and driving:
		spray.splash(here * Vector3(0.9 * player.slush_side, 0.15, -1.2), travel, player.slush)
		cabin.throw_slush(clock, player.slush * 0.5, player.slush_side)
		if sound:
			sound.slush(player.slush * 0.7)
	if player.drop > 0.0:
		bounce_speed -= player.drop * 0.30
		if sound:
			sound.knock(1.0 + player.drop * 3.0)
	cabin.change.tick(delta, Vector2(-lean.x, lean.y), player.drop)
	player.slush = 0.0
	player.drop = 0.0
	bounce_speed += (-bounce * 95.0 - bounce_speed * 9.0) * delta
	bounce += bounce_speed * delta
	if sound:
		sound.coins(cabin.change.clink)
		sound.windows([0.0, 0.45, 1.0][cabin.weather.heater], cabin.wiper_push, cabin.blades)
	cabin.change.clink = 0.0


func _slush_hits(size: float, side: float) -> void:
	var hit := cabin.throw_slush(clock, size, side)
	if sound:
		sound.slush(hit)


## Picture for the car you drive.
func _drive(delta: float) -> void:
	var car := player.model
	var pose := player.pose()
	lean = lean.lerp(Vector2(car.ay, car.ax), 1.0 - exp(-delta * 9.0))
	var shake := _shake() + player.bank_force * 1.5
	pose = _sway_on_springs(pose, Vector2(lean.y * 0.0045, lean.x * 0.0045), shake)
	pose.origin.y += bounce
	# Look where the car is really going, as you would in a slide.
	view_turn = lerpf(view_turn, clampf(-car.drift_angle * 0.72 - player.steering * 0.10 * clampf(speed / 8.0, 0.0, 1.0), -0.62, 0.62), 1.0 - exp(-delta * 5.5))
	var head := Vector3(-lean.x * 0.0045, -absf(lean.x) * 0.0008, clampf(lean.y, -8.0, 5.0) * 0.007)
	var sliding := clampf((car.rear_slip - 0.30) * 1.5, 0.0, 1.0) * clampf(maxf(speed, absf(car.wheel_speed)) / 5.0, 0.0, 1.0)
	_dress(delta, pose, head, view_turn, -car.steer * 6.5, absf(car.wheel_speed) * 3.6, car.rpm, shake)
	spray.update(pose, sliding * clampf(absf(car.wheel_speed) / 9.0 + speed / 16.0, 0.0, 1.0), player.bank_force * clampf(speed / 7.0, 0.0, 1.0), player.bank_side, Vector3(car.velocity().x, 0.0, car.velocity().y))
	if sound:
		sound.update(speed, cabin.gauges.rpm, car.throttle, maxf(sliding, player.bank_force * clampf(speed / 6.0, 0.0, 1.0)))
	if player.bank_force > 0.5 and speed > 6.0 and clock - cabin.splash_at > 0.7:
		cabin.throw_slush(clock, clampf(speed / 22.0, 0.35, 1.0), player.bank_side)
	if player.hit > 5.0:
		cabin.gauges.lit["engine"] = true # something under the bonnet did not like that
	if player.hit > 1.2:
		sway_speed += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * minf(player.hit, 8.0)
		if sound:
			sound.knock(player.hit)
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, 0.3, clampf(player.hit / 10.0, 0.2, 1.0), 0.25)
	elif sliding > 0.25:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, sliding * 0.22, 0.0, 0.1)
	player.hit = 0.0
	# Eyes return to the road once the mouse has been still for a while.
	look_idle += delta
	if look_idle > 1.4 and speed > 3.0:
		look_target = look_target.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))
	if speed > 3.0:
		driven += delta
	if driven > 14.0 and hint.visible:
		hint.modulate.a = move_toward(hint.modulate.a, 0.0, delta * 0.4)
		hint.visible = hint.modulate.a > 0.0


func _shake() -> float:
	return clampf(speed / 5.0, 0.0, 1.0) * (0.6 + 0.4 * clampf(speed / 30.0, 0.0, 1.0))


## Gentle movement of the body over an uneven road. `tilt` is pitch and roll from driving.
func _sway_on_springs(pose: Transform3D, tilt: Vector2, shake: float) -> Transform3D:
	pose.basis *= Basis.from_euler(Vector3(tilt.x + roughness.get_noise_1d(road_phase + 90.0) * 0.0040 * shake, 0.0, tilt.y + roughness.get_noise_1d(road_phase * 0.8 + 300.0) * 0.0055 * shake))
	pose.origin.y += roughness.get_noise_1d(road_phase * 1.1) * 0.007 * shake
	return pose


## Picture for the car that drives itself.
func _ride(delta: float) -> void:
	var bend := street.bend(s + 3.0 * way) * way
	ease_d *= exp(-speed * delta / 14.0)
	ease_turn *= exp(-speed * delta / 7.0)
	# Tail steps out a little in bends, more when fast.
	slide = lerpf(slide, clampf(bend * speed * speed * 0.055, -0.22, 0.22), 1.0 - exp(-delta * 2.2))
	var shake := _shake()
	var pose := street.frame(s, (LANE + slide * 1.5) * way + ease_d, 0.0, slide + ease_turn + (0.0 if way > 0.0 else PI))
	pose = _sway_on_springs(pose, Vector2(0.0, -bend * speed * speed * 0.004), shake)
	lean = Vector2(-bend * speed * speed, 0.0)
	var gear_top: float = [9.0, 16.0, 24.0, 34.0, 50.0][_gear()]
	_dress(delta, pose, Vector3.ZERO, -slide * 0.45 + bend * 5.0, bend * 55.0 - slide * 7.0 + roughness.get_noise_1d(clock * 0.5) * 0.05, speed * 3.6, 900.0 + 3900.0 * speed / gear_top, shake)
	spray.update(pose, 0.0, 0.0, 0.0, Vector3.ZERO)
	if sound:
		sound.update(speed, cabin.gauges.rpm)


## Everything both ways of driving share: camera, wheel, gauges, snow.
func _dress(delta: float, pose: Transform3D, head: Vector3, turn: float, wheel_turn: float, dial_speed: float, rpm: float, shake: float) -> void:
	cabin.global_transform = pose
	var velocity := (pose.origin - last_position) / maxf(delta, 0.0001)
	if velocity.length() > 80.0:
		velocity = -pose.basis.z * speed
	last_position = pose.origin

	look = look.lerp(look_target, 1.0 - exp(-delta * 16.0))
	camera.position = Cabin.EYE + head + Vector3(roughness.get_noise_1d(road_phase * 0.7 + 500.0) * 0.003 * shake, 0, 0)
	camera.basis = Basis.from_euler(Vector3(look.y - 0.075, look.x + turn, 0))
	camera.force_update_transform()

	cabin.wheel.rotation.z = lerpf(cabin.wheel.rotation.z, wheel_turn, 1.0 - exp(-delta * 9.0))
	# The air freshener swings away from the push.
	var push := Vector2(-lean.x * 0.14, -lean.y * 0.14) + Vector2(roughness.get_noise_1d(road_phase + 40.0), roughness.get_noise_1d(road_phase * 0.9 + 70.0)) * shake * 1.2
	sway_speed += (push * 5.0 - sway * 62.0 - sway_speed * 1.3) * delta
	sway = (sway + sway_speed * delta).limit_length(1.2)
	cabin.gauges.speed = lerpf(cabin.gauges.speed, dial_speed, 1.0 - exp(-delta * 9.0))
	cabin.gauges.rpm = lerpf(cabin.gauges.rpm, rpm, 1.0 - exp(-delta * 14.0))
	cabin.update(camera, clock, sway)

	var flakes: ShaderMaterial = snow.material_override
	flakes.set_shader_parameter("camera_at", camera.global_position)
	flakes.set_shader_parameter("camera_velocity", velocity)
	flakes.set_shader_parameter("cabin_inverse", cabin.global_transform.affine_inverse())
	flakes.set_shader_parameter("clock", clock)
	snow.position = Vector3(pose.origin.x, 0.0, pose.origin.z)


func _gear() -> int:
	return 0 if speed < 6 else 1 if speed < 12 else 2 if speed < 18.5 else 3 if speed < 27 else 4


## Aim the pool of cabin lights from the nearest street lamps, and tell the
## glass where to flare.
func _light_cabin(delta: float) -> void:
	var heart := cabin.global_transform * Vector3(0, 1.0, -0.25)
	var near: Array = []
	for index in street.lamps.size():
		var lamp := street.nearest_copy(street.lamps[index], heart.z)
		var flat := Vector2(lamp.x - heart.x, lamp.z - heart.z).length()
		if flat < 130.0:
			near.append([flat, lamp, street.lamp_colours[index]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in CABIN_LAMPS:
		var light := cabin_lamps[i]
		if i >= near.size() or near[i][0] > 46.0:
			light.visible = false
			continue
		var lamp: Vector3 = near[i][1]
		var from := heart - lamp
		var tilt := rad_to_deg(from.angle_to(Vector3.DOWN))
		light.visible = true
		light.light_color = near[i][2]
		light.light_energy = Street.LAMP_ENERGY * (1.0 - smoothstep(48.0, 68.0, tilt))
		light.look_at_from_position(lamp, heart, Vector3.FORWARD)
		light.spot_angle = rad_to_deg(atan(1.75 / from.length()))

	var at := PackedVector3Array()
	var colours := PackedVector3Array()
	var ahead := -cabin.global_basis.z
	for item: Array in near:
		var lamp: Vector3 = item[1]
		if (lamp - camera.global_position).dot(ahead) > 0.5 and at.size() < 11:
			var strength := 0.75 * exp(-float(item[0]) * 0.012) * (1.0 - smoothstep(110.0, 130.0, item[0]))
			at.append(lamp)
			var tone: Color = item[2]
			colours.append(Vector3(tone.r, tone.g, tone.b) * strength)
	var brightest := 0.0
	var blinded := 0.0
	var oncoming := cabin_lamps[CABIN_LAMPS]
	oncoming.visible = false
	for car in traffic.cars:
		var node: Node3D = car.node
		var origin: Vector3 = node.global_transform * Vector3(0, car.lamp.y, car.lamp.z - 0.3)
		var away := (camera.global_position - origin)
		var facing := maxf(0.0, away.normalized().dot(-node.global_basis.z))
		var power := pow(facing, 14.0) * 900.0 / (away.length_squared() + 60.0)
		if away.length() > 160.0:
			continue
		for x: float in [-0.6, 0.6]:
			if at.size() < 16:
				at.append(node.global_transform * Vector3(signf(x) * car.lamp.x, car.lamp.y, car.lamp.z - 0.1))
				colours.append(Vector3(1.0, 0.90, 0.74) * minf(power, 9.0) * 0.75)
		var looking := maxf(0.0, camera.global_basis.z.dot(away.normalized()))
		blinded = maxf(blinded, clampf(power / 5.0, 0.0, 1.0) * looking * looking)
		if power > brightest:
			brightest = power
			oncoming.visible = true
			oncoming.light_color = Color(1.0, 0.90, 0.74)
			oncoming.look_at_from_position(origin, heart)
			oncoming.spot_angle = rad_to_deg(atan(1.75 / maxf(away.length(), 2.0)))
			oncoming.light_energy = 60.0 * pow(facing, 14.0)
	# Eyes shut down quickly and take their time to open up again.
	dazzle = lerpf(dazzle, blinded, 1.0 - exp(-delta * (7.0 if blinded > dazzle else 0.75)))
	env.tonemap_exposure = EXPOSURE * (1.0 - 0.55 * dazzle)
	var used := at.size()
	at.resize(16)
	colours.resize(16)
	for glass: ShaderMaterial in [cabin.windscreen, cabin.side_glass]:
		glass.set_shader_parameter("lamp_at", at)
		glass.set_shader_parameter("lamp_colour", colours)
		glass.set_shader_parameter("lamp_count", used)


## Switch one effect off at a time and report what it cost.
func _profile() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	target_speed = SPEEDS[1]
	hint.visible = false
	var lamp_nodes := street.find_children("*", "SpotLight3D", true, false)
	var doors := street.find_children("*", "OmniLight3D", true, false)
	var shadows := func(on: bool) -> void:
		for lamp: SpotLight3D in lamp_nodes:
			lamp.shadow_enabled = on
	var tests := {
		"everything on": func(_on: bool) -> void: pass,
		"mirror": func(on: bool) -> void: cabin.mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"dashboard reflection": func(on: bool) -> void: cabin.reflect_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED,
		"volumetric fog": func(on: bool) -> void: env.volumetric_fog_enabled = on,
		"screen reflections": func(on: bool) -> void: env.ssr_enabled = on,
		"ambient occlusion": func(on: bool) -> void: env.ssao_enabled = on,
		"glow": func(on: bool) -> void: env.glow_enabled = on,
		"street lamp shadows": shadows,
		"falling snow": func(on: bool) -> void: snow.visible = on,
		"glass": func(on: bool) -> void: camera.cull_mask = 0xFFFFF if on else 0xFFFFF & ~Cabin.GLASS,
		"door and kiosk lights": func(on: bool) -> void:
			for lamp: OmniLight3D in doors:
				lamp.visible = on,
		"cabin lamp shadows": func(on: bool) -> void:
			for lamp in cabin_lamps:
				lamp.shadow_enabled = on,
		"soft shadows": func(on: bool) -> void:
			for lamp: SpotLight3D in lamp_nodes + cabin_lamps:
				lamp.light_size = 0.1 if on else 0.0,
		"headlights": func(on: bool) -> void:
			for beam in headlights:
				beam.visible = on,
		"4x anti-aliasing": func(on: bool) -> void: get_viewport().msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED,
	}
	await get_tree().create_timer(1.5).timeout
	# Freeze the drive so every measurement sees the same picture.
	s = 150.0
	speed = SPEEDS[1]
	for i in 60:
		_step(1.0 / 60.0)
		await get_tree().process_frame
	paused = true
	var views := {"main": get_viewport().get_viewport_rid(), "mirror": cabin.mirror_view.get_viewport_rid(), "reflection": cabin.reflect_view.get_viewport_rid()}
	for view: String in views:
		RenderingServer.viewport_set_measure_render_time(views[view], true)
	var measure := func() -> float:
		for i in 12:
			await get_tree().process_frame
		var total := 0.0
		for i in 30:
			await get_tree().process_frame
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
	get_tree().quit()


func _capture() -> void:
	var pictures: Array[Image] = []
	await get_tree().create_timer(1.0).timeout # let generated textures finish
	for i in shots.size():
		var shot: PackedFloat64Array = shots[i]
		speed = shot[3]
		target_speed = speed
		look_target = Vector2(deg_to_rad(shot[1]), deg_to_rad(shot[2]))
		look = look_target
		var steps := 40
		s = shot[0] - speed * steps / 60.0
		slide = 0.0
		for k in steps:
			_step(1.0 / 60.0)
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for k in 1 + (int(shot[4]) if shot.size() > 4 else 0):
			if k > 0:
				_step(1.0 / 60.0)
				await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			image.save_png("%s/shot_%02d%s.png" % [out_dir, i, "_%d" % k if k else ""])
			image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			image.convert(Image.FORMAT_RGB8)
			pictures.append(image)
		if show_reflection:
			var seen := cabin.reflect_view.get_texture().get_image()
			seen.convert(Image.FORMAT_RGBF)
			for y in seen.get_height():
				for x in seen.get_width():
					var c := seen.get_pixel(x, y)
					seen.set_pixel(x, y, Color(pow(c.r * 4.0, 0.45), pow(c.g * 4.0, 0.45), pow(c.b * 4.0, 0.45)))
			seen.convert(Image.FORMAT_RGB8)
			seen.save_png("%s/reflection_%02d.png" % [out_dir, i])
	_sheet(pictures)
	get_tree().quit()


## One contact sheet, two pictures wide.
func _sheet(pictures: Array[Image]) -> void:
	var sheet := Image.create(1920, 540 * ceili(pictures.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in pictures.size():
		sheet.blit_rect(pictures[i], Rect2i(0, 0, 960, 540), Vector2i(960 * (i % 2), 540 * (i / 2)))
	sheet.save_png(out_dir + "/sheet.png")


## A short scripted drive: pull away, flick into a slide, catch it, clip a snowbank.
func _capture_drive() -> void:
	var pictures: Array[Image] = []
	await get_tree().create_timer(1.0).timeout
	var t := 0.0
	while pictures.size() < drive_times.size() and t < 60.0:
		var aim := street.at(player.s + 8.0 + speed * 0.8, LANE)
		var steer := clampf(player.model.forward().angle_to(Vector2(aim.x - player.model.x, aim.z - player.model.z)) * 2.4, -1.0, 1.0)
		if t > 5.0 and t < 5.9:
			steer = -1.0
		elif t > 5.9 and t < 6.8:
			steer = 0.2
		elif t > 11.0 and t < 12.2:
			steer = 0.35
		_step(1.0 / 60.0, {"steer": steer, "gas": 1.0 if speed < 24.0 or t < 8.0 else 0.0, "brake": 0.0, "handbrake": t > 5.2 and t < 5.55, "analog": true})
		await RenderingServer.frame_post_draw
		if t >= drive_times[pictures.size()]:
			print("drive: %.1f s, %.0f km/h, sliding %.0f degrees, %.1f m from the middle, bank %.2f" % [t, speed * 3.6, rad_to_deg(player.model.drift_angle), player.d, player.bank_force])
			var image := get_viewport().get_texture().get_image()
			image.save_png("%s/drive_%02d.png" % [out_dir, pictures.size()])
			image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			image.convert(Image.FORMAT_RGB8)
			pictures.append(image)
		t += 1.0 / 60.0
	_sheet(pictures)
	get_tree().quit()
