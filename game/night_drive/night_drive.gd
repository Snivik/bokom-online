extends Node3D
## The game: a map at night seen from behind the wheel. Starts at the menu, with
## the car parked where the map says. All there is to play is free roam; what else one can do waits at the roadside.
##
## For automatic checks (see capture.gd):
##   godot --path game -- --shots=60:0:-4:14,-200/128/90:0:-4:0 --out=/some/folder
##   godot --path game -- --bench=10
## Pick a map with --map=estate, and skip the menu with --play=roam.
## Join a server with --join=address or --join=address:port, and run one with --serve (see net/host.gd).

signal built

const CRUISE := {"cruise_slow": 10.0, "cruise": 16.0, "cruise_fast": 24.0} # m/s when the car drives itself
const CABIN_LAMPS := 5
const TELL_STUCK := 3 # times that somebody is told how to get out of the snow
const EXPOSURE := 1.15

## Packages to share open straight in free roam here. "free_roam" is a feature of
## their presets in export_presets.cfg, so the project itself still starts in the menu.
const SHARED_MAP := "cats"

static var _next := {} # what to open after the scene starts afresh: map, play, join
static var _server := 0 # process of the server on this computer, if you opened one

var map_id := "" # empty: the last one played

var town: Town
var plan: TownPlan
var sim: Sim
var snow_view: SnowView
var dents := Dents.new()
var car_id := "" # empty: the one driven last
var cabin: Cabin
var sound: CabinSound
var stereo: Stereo # plays on when the scene starts afresh; null in tests and pictures
var camera := Camera3D.new()
var snow: MultiMeshInstance3D
var cabin_lamps: Array[SpotLight3D] = []
var headlights: Array[SpotLight3D] = [] # left and right
var more_lamps := 1.0 # so many times brighter with those a rally puts on the bumper
var power: Electrics # of a car whose lamps follow the engine; null for one with steady ones
var traffic := Traffic.new()
var spray := SnowSpray.new()
var wake := Wake.new()
var player: FreeCar
var menu := GameMenu.new()
var hud := Hud.new()
var desk := GlassDesk.new()
var navigator: Navigator
var records := Records.new()
var racers: RacersView
var meets: MeetsView
var names := NameTags.new()

var ready_to_play := false
var online: Online # a game with others; null when alone
var has_place := false # online: my car has been put somewhere
var aloft := false # the eye is somewhere above, see WorldMap
var highways: Highways # that lead out
var came_from := "" # the map that one has left for this one
var event: TownEvent # begun at a gathering, see MeetsView
var looks := {} # rival FreeCar -> CarLook
var driving := true # false while the car drives itself
var in_menu := true
var look_idle := 0.0
var view_turn := 0.0
var lean := Vector2.ZERO # smoothed sideways and forward acceleration
var road_phase := 0.0 # runs with speed, but never faster than the springs can follow

var speed := 0.0
var clock := 0.0
var _music := [] # what the stereo played last
var look := Vector2.ZERO
var look_target := Vector2.ZERO
var sway := Vector2.ZERO
var sway_speed := Vector2.ZERO
var last_position := Vector3.ZERO
var roughness := FastNoiseLite.new()
var paused := false
var env := Environment.new()
var skyline: Skyline
var mist := FogVolume.new() # drifting banks of it around the car
var pace := Pace.new()
var _began := 0 # microseconds, of the last picture
var eyes := Eyes.new()
var recorder: Recorder # only once somebody has asked for it
var knocked := 0.0 # the hardest hit that what is on the roof has not felt yet
var bounce := 0.0 # body dropping into holes, in metres
var bounce_speed := 0.0
var climbed_at := 0.0 # when a wheel last climbed out of a track
var stuck_since := 0.0 # when a snowbank began to hold your car
var _told_stuck := false # this time
var _honks := 0.0 # seconds that the horn still sounds
var spray_due := 0.0 # seconds until the car ahead throws more slush at you
var glass_state := "" # a fixed state of the windows, for pictures
var capture: Capture # set when this run only takes pictures or measures


func _ready() -> void:
	if "--serve" in OS.get_cmdline_user_args(): # no game at all, only the server
		add_child(Host.from_arguments())
		return
	capture = Capture.from_arguments(self)
	roughness.frequency = 1.0
	roughness.fractal_type = FastNoiseLite.FRACTAL_NONE
	_sharpness()
	get_viewport().size_changed.connect(_sharpness)
	add_child(hud)
	add_child(menu)
	menu.game = self
	menu.loading(0.0)
	_pick_map()
	_pick_car()
	_build.call_deferred()


func _pick_map() -> void:
	if map_id.is_empty():
		map_id = _next.get("map", "")
		came_from = _next.get("from", "")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map=") and map_id.is_empty():
			map_id = arg.trim_prefix("--map=")
	if map_id.is_empty() and _straight_in():
		map_id = SHARED_MAP
	if map_id.is_empty():
		map_id = records.remembered("map", GameMap.DEFAULT)
	if not GameMap.open(map_id):
		push_warning("There is no map called %s" % map_id)
		map_id = GameMap.DEFAULT


func _pick_car() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--car=") and car_id.is_empty():
			car_id = arg.trim_prefix("--car=")
	if car_id.is_empty() and _somebody_plays():
		car_id = str(records.remembered("car", CarKit.DRIVEN.keys()[0]))
	car_id = CarKit.driven(car_id)
	cabin = Cabin.of(car_id)
	_read_mileage()


func _read_mileage() -> void:
	if _somebody_plays():
		cabin.mileage = records.remembered("mileage " + car_id, cabin.mileage)


## Tests and pictures use the usual keys and values, whatever the player has changed.
func _somebody_plays() -> bool:
	return not capture and DisplayServer.get_name() != "headless" and get_tree().get_script() == null


## Only right after the program starts: once somebody has picked a map in the menu, that counts.
func _straight_in() -> bool:
	return _next.is_empty() and OS.has_feature("free_roam")


## Load another map, and start something there if asked.
func change_map(which: String, then := "") -> void:
	records.remember("map", which)
	_next = {"map": which, "play": then}
	TownPlan.forget()
	get_tree().reload_current_scene()


## Every map one can go to from here: {map, name, players}.
func places_to_go() -> Array:
	if online and not online.own:
		return online.rooms
	var found := []
	for id in GameMap.ids():
		found.append({"map": id, "name": GameMap.about(id).get("name", id), "players": int(online != null and online.inside and id == plan.map.id)})
	return found


## Up from the car, until one sees all maps. `by` is the highway on which one leaves, if it is one.
func rise(by: Highways.Way = null) -> void:
	if WorldMap.of(get_tree()):
		return
	desk.hide()
	if paused:
		pause(false)
	if driving and player.model.speed > 2.0:
		_drive_itself(clampf(player.model.speed, 9.0, 16.0))
	var world := WorldMap.open(self, true, travel)
	if by:
		world.point_to(by.to)
		world.on_back = come_in.bind(by)


## On a highway that leads out?
func _leaves() -> void:
	if not driving or aloft or in_menu or event or not online or meets.run or capture:
		return
	var by := highways.left_by(player.at(), player.model.velocity())
	if by:
		rise(by)


## Back into the map by a highway: the car drives itself until somebody takes the wheel.
func come_in(by: Highways.Way, aside := 0.0) -> void:
	_take_over()
	var place := highways.inwards(by, aside)
	player.place(place[0], place[1], 11.0)
	last_position = player.pose(1.0).origin
	_drive_itself(13.0)


## Back at the wheel.
func touch_down() -> void:
	last_position = player.pose(1.0).origin
	hud.show_controls(hud.controls_shown)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Somewhere else, alone or on the same server. The others stay where they are.
func travel(which: String) -> void:
	var from := plan.map.id
	if online and not online.own:
		go_online(online.address, online.port, which)
	elif which == from:
		play("roam")
	else:
		change_map(which, "roam")
	if _next:
		_next.from = from


## Why one cannot change the car just now. Empty if one can.
func stays_in_car() -> String:
	if event:
		return "Not in the middle of this."
	if racers.chase:
		return "Not with %s about." % Racer.CAST[racers.chase.who].name
	if player.bank.held or player.wait > 0.0:
		return "Get out of the snow first."
	return "Stop first." if player.model.speed > 1.0 else ""


## Into another car, right where this one stands. Others on a server see it change.
func change_car(which: String) -> void:
	if which == car_id or stays_in_car():
		return
	menu.cut() # nobody sees how it is done
	desk.hide()
	_take_over()
	records.remember("car", which)
	car_id = CarKit.driven(which)
	var old := cabin
	old.remove_child(camera)
	navigator.get_parent().remove_child(navigator)
	headlights.clear()
	cabin = Cabin.of(car_id)
	_read_mileage()
	_furnish()
	cabin.weather.settings = old.weather.settings
	cabin.weather.get_ready()
	desk.use(cabin)
	cabin.add_child(camera)
	remove_child(old)
	old.queue_free()
	player.becomes(CarKit.numbers(car_id))
	player.place(player.at(), player.forward(), 0.0, player.level)
	last_position = player.pose(1.0).origin
	if sound:
		sound.queue_free()
		_hear()
	if online:
		online.show_car()


## Building takes a few seconds, so the loading bar gets a frame now and then.
func _build() -> void:
	var breathe := func(share: float) -> void:
		menu.loading(share)
		await get_tree().process_frame
	await breathe.call(0.02)
	plan = await _read_plan(breathe)
	hud.map.plan = plan
	highways = Highways.new(plan)
	hud.map.highways = highways
	town = Town.new(plan)
	_environment()
	add_child(town)
	await town.build(func(share: float) -> void: await breathe.call(0.05 + share * 0.8))
	navigator = Navigator.new()
	navigator.plan = plan
	_furnish()
	_camera()
	_snowfall()
	_lights()
	await breathe.call(0.9)
	add_child(traffic)
	traffic.setup(plan, plan.map.busy(), GameMap.spot(plan.map.data.start.at), 5, 1, false, plan.map.busy_highways())
	traffic.build(town, _beam_pattern())
	await breathe.call(0.93)
	add_child(spray)
	spray.build(town)
	sim = Sim.new(plan, traffic)
	snow_view = SnowView.new(sim.snow, town.grounds)
	add_child(snow_view)
	player = FreeCar.new(plan)
	player.becomes(CarKit.numbers(car_id))
	sim.cars.append(player)
	_park()
	sim.racers = Racers.new(sim, randi())
	racers = RacersView.new(self)
	add_child(racers)
	racers.build(_beam_pattern())
	meets = MeetsView.new(self)
	add_child(meets)
	meets.build()
	await breathe.call(0.97)
	desk.use(cabin)
	add_child(desk)
	if _somebody_plays():
		Actions.load_saved()
		Actions.keeps = true
		cabin.weather.settings.load_saved()
		desk.keeps = true
		Volumes.keeps = true
		Volumes.load_saved()
		Stereo.keeps = true
		for arg in OS.get_cmdline_user_args():
			if arg == "--clear-glass":
				cabin.weather.settings.always_clear = true
	if glass_state:
		age_glass(glass_state.split("/"))
	if not capture:
		_hear()
		add_child(Sirens.new(traffic, player))
		add_child(PloughSound.new(traffic))
		add_child(EngineSound.new(self))
		add_child(Horns.new(self))
	if _somebody_plays() or "--music" in OS.get_cmdline_user_args(): # the second for benches
		stereo = Stereo.of(get_tree())
		stereo.changed.connect(_music_changed)
	_step(1.0 / 60.0, NOTHING)
	if Recorder.wanted: # since before the map was changed
		recorder = Recorder.new(self)
		add_child(recorder)
	ready_to_play = true
	menu.loaded()
	built.emit()
	if capture:
		in_menu = false
		capture.run.call_deferred()
		return
	_main_menu()
	var first: String = _next.get("play", "")
	if _straight_in() and not WorldMap.of(get_tree()):
		menu.roam.call_deferred()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--play="):
			first = arg.trim_prefix("--play=")
		elif arg.begins_with("--join=") and _next.is_empty():
			var to := Lobby.typed(arg.trim_prefix("--join="))
			if to:
				_next = {"join": to}
	if _next.has("join"):
		go_online(_next.join[0], _next.join[1], "", _next.join[2] if _next.join.size() > 2 else Online.FIRST_CALL)
	elif first:
		play(first)
	_next = {}


## The car from inside, with what belongs to whoever drives it.
func _furnish() -> void:
	add_child(cabin)
	cabin.build(town.noise, town.plates)
	cabin.things.hang(str(records.remembered("toy", "tree")))
	cabin.things.pour(str(records.remembered("cup", "change")))
	cabin.share_air(env)
	for view in cabin.views(): # for the pace; costs nothing that could be measured
		RenderingServer.viewport_set_measure_render_time(view, true)
	cabin.mount_phone(navigator)
	cabin.windscreen.set_shader_parameter("debug_reflection", float(capture != null and capture.show_reflection))
	camera.position = cabin.eye_at
	_headlights()


func _hear() -> void:
	sound = CabinSound.new()
	sound.voice = EngineVoice.of(car_id)
	add_child(sound)


## The plan of a big map takes seconds. On a thread of its own, so that the world map goes on moving meanwhile.
func _read_plan(breathe: Callable) -> TownPlan:
	if TownPlan.is_there(map_id) or not WorldMap.of(get_tree()):
		return TownPlan.of(map_id)
	var thread := Thread.new()
	thread.start(func() -> TownPlan: return TownPlan.of(map_id))
	while thread.is_alive():
		await breathe.call(0.04)
	return thread.wait_to_finish()


## A state of the windows for pictures: its name, and if wanted heater, speed in m/s, seconds
## driven like that and seconds of washer at the end, as in "ready/1/25/60/2".
func age_glass(how: PackedStringArray) -> void:
	var weather := cabin.weather
	weather.set_state(how[0])
	if how[0] == "ready":
		weather.get_ready()
	if how.size() > 1:
		weather.heater = int(how[1])
	var fast := float(how[2]) if how.size() > 2 else 0.0
	var seconds := float(how[3]) if how.size() > 3 else 4.0
	var washed := float(how[4]) if how.size() > 4 else 0.0
	for i in int(seconds * 60.0):
		var now := clock - seconds + i / 60.0
		if how.size() > 1:
			weather.squirting = float(washed > 0.0 and now > clock - washed - 1.0 and now < clock - 1.0)
			weather.tick(1.0 / 60.0, fast)
			cabin.ran += (0.04 + fast * 0.020) / 60.0
		cabin.blades.tick(1.0 / 60.0, now, weather.ice_wiped if i % 20 == 0 else cabin.drag)
		cabin.drag = weather.ice_wiped if i % 20 == 0 else cabin.drag
		if how[0] != "frozen" or how.size() > 1:
			weather.wipe(cabin.blades)
	weather.squirting = 0.0


# --- What you are doing ---------------------------------------------------------

func _park() -> void:
	var start: Dictionary = plan.map.data.start
	player.place(GameMap.spot(start.at), GameMap.spot(start.facing).normalized())
	last_position = player.pose(1.0).origin


func _main_menu() -> void:
	if glass_state.is_empty():
		cabin.weather.set_state("clear") # so the tree can be seen behind the menu
	menu.open("main")


# --- With others -----------------------------------------------------------------

## Join a server. If it is known to have another map, that is loaded first.
func go_online(address: String, port: int, on_map := "", patience := Online.FIRST_CALL) -> void:
	leave_online()
	if on_map and on_map != plan.map.id:
		records.remember("map", on_map)
		_next = {"map": on_map, "join": [address, port, patience]}
		TownPlan.forget()
		get_tree().reload_current_scene()
		return
	online = Online.new()
	online.my_name = Wire.line(records.remembered("name", ""))
	add_child(online)
	online.patience = patience
	in_menu = true
	menu.open("calling")
	online.join(self, address, port)


func leave_online() -> void:
	if online:
		online.leave()
		online.queue_free()
		online = null
	has_place = false


## Open a server on this computer, for friends in the same network, and join it.
func host_here(on_map: String) -> void:
	stop_server()
	var args := PackedStringArray(["--headless"])
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	var mine := Wire.line(records.remembered("name", ""))
	args.append_array(["--", "--serve", "--name=" + (mine if mine else "Bokom Online")])
	_server = OS.create_process(OS.get_executable_path(), args)
	go_online("127.0.0.1", Wire.PORT, on_map, Online.LOADING)


static func stop_server() -> void:
	if _server > 0:
		OS.kill(_server)
	_server = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop_server()


func quit() -> void:
	stop_server()
	get_tree().quit()


# --- What you are doing: starting and ending ----------------------------------------

## Start driving. "online" is what joining a server calls, and "roam" joins one too: one of your own, see Online. "empty" is for films: streets that only have what the film puts there.
func play(what: String) -> void:
	if what == "roam":
		leave_online()
		online = Online.new()
		online.my_name = Wire.line(records.remembered("name", ""))
		add_child(online)
		has_place = highways.way_from(came_from) == null # the car stays where it stands
		online.join_own(self)
		return
	if what != "online":
		leave_online()
	if glass_state.is_empty():
		cabin.weather.get_ready()
	leave_event()
	in_menu = false
	paused = false
	driving = true
	sim.autopilot = null
	if not online:
		sim.snow.reset() # a film finds the same snow every time
		dents = Dents.new()
	player.towed = false
	menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func leave_event() -> void:
	desk.hide()
	meets.clear()
	if event:
		event.leave()
		event.queue_free()
		event = null
	racers.put_away()
	sim.drivers.clear()
	for car: FreeCar in looks:
		looks[car].node.queue_free()
	looks.clear()
	sim.cars.assign([player])
	player.held = false
	traffic.awake = traffic.cars.size()
	navigator.route = null
	hud.clear()


func to_main_menu() -> void:
	leave_online()
	leave_event()
	in_menu = true
	paused = false
	driving = true
	sim.autopilot = null
	player.towed = false
	_park()
	_main_menu()


## Back to the road, whatever page is open.
func leave_menu() -> void:
	if paused:
		pause(false)
	elif menu.page == "meet":
		menu.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func pause(on: bool) -> void:
	if in_menu:
		return
	paused = on
	desk.hide()
	if on:
		menu.open("pause")
	else:
		menu.close()
		hud.show_controls(hud.controls_shown) # they may have been changed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Add a car with a driver to the game, for a film.
func add_rival(car: FreeCar, driver: Rival, kind: String, paint: Color) -> void:
	sim.cars.append(car)
	sim.drivers.append(driver)
	looks[car] = CarLook.new(town, self, kind, paint, randf(), _beam_pattern())


## Everything with headlamps that can dazzle you: [CarLook, FreeCar or Traffic.Car].
func _others() -> Array:
	var found := []
	for car in traffic.cars:
		if car.node.visible:
			found.append([car.look, car])
	for car: FreeCar in looks:
		found.append([looks[car], car])
	return found


## Hold an even pace, see Pace.
func _keep_up(in_front: bool) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _began) / 1000.0
	_began = now
	if not in_front or DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED:
		pace.rest()
		return
	var busy := 0.0
	for view in cabin.views():
		busy += RenderingServer.viewport_get_measured_render_time_gpu(view)
	if pace.tick(ms, busy, roundf(DisplayServer.screen_get_refresh_rate())):
		_sharpness()
	# Rounded up: a hair too fast is for v-sync to hold back, a hair too slow would miss a beat now and then.
	# With a share of 1 v-sync does it alone.
	Engine.max_fps = ceili(Pace.aim()) if Pace.share > 1 else 0


## Draw at about 1080 lines and upscale, so high-density screens stay smooth.
func _sharpness() -> void:
	var view := get_viewport()
	var tall := float(DisplayServer.window_get_size().y)
	view.scaling_3d_scale = clampf(Pace.lines / tall, 0.4, 1.0)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR


func _environment() -> void:
	skyline = Skyline.new(plan.map.data.get("skyline", {}), town.noise)
	env.background_mode = Environment.BG_SKY
	env.sky = skyline.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXPOSURE
	env.fog_enabled = true
	env.fog_light_color = Color(0.036, 0.027, 0.028)
	env.fog_light_energy = 0.8
	# The view distance: there the haze has closed. Nothing is ever seen to start or
	# end, because all things that stand in the town are drawn from beyond it.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 0.0
	env.fog_depth_end = plan.map.view()
	env.fog_depth_curve = plan.map.data.get("mist", 0.6) # lower: thicker close by
	RenderingServer.global_shader_parameter_set("haze_end", plan.map.view())
	env.fog_sky_affect = 0.0 # the skyline has its own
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
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.size = Vector3(200.0, 24.0, 200.0)
	mist.material = town.shader("mist", {"noise": town.noise, "thick": plan.map.data.get("banks", 0.11)})
	add_child(mist)


func _camera() -> void:
	camera.fov = 54.0
	camera.near = 0.04
	camera.far = plan.map.view() * 1.3
	camera.doppler_tracking = Camera3D.DOPPLER_TRACKING_IDLE_STEP
	cabin.add_child(camera)
	if capture and capture.no_glass:
		camera.cull_mask &= ~Cabin.GLASS
	camera.make_current()


func _snowfall() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var places := []
	places.resize(26000)
	places.fill(Transform3D.IDENTITY)
	snow = MeshKit.scatter(self, quad, town.shader("snowfall"), places, false)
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


var _pattern: ImageTexture


## Low-beam pattern: flat cut-off with a hot spot just under it.
func _beam_pattern() -> ImageTexture:
	if _pattern:
		return _pattern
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
	_pattern = ImageTexture.create_from_image(image)
	return _pattern


const HEADLIGHT := 52.0


func _headlights() -> void:
	var pattern := _beam_pattern()
	var bulbs: Dictionary = CarKit.facts(car_id).get("lamps", {"strength": 1.0, "colour": Color(1.0, 0.88, 0.70)})
	power = Electrics.new() if CarKit.facts(car_id).has("lamps") else null
	if power:
		power.settle(900.0)
	for x: float in [-0.62, 0.62]:
		var beam := _spot(cabin, bulbs.colour, HEADLIGHT * bulbs.strength, 95.0, 34.0, 1)
		beam.position = Vector3(x, 0.66, -2.32)
		beam.rotation = Vector3(deg_to_rad(-1.2), deg_to_rad(-x * 1.5), 0)
		beam.light_projector = pattern
		beam.spot_attenuation = 0.95 # gentler than real light, so a close snowbank does not blind you
		beam.shadow_enabled = true
		beam.shadow_bias = 0.05
		beam.light_volumetric_fog_energy = 0.12
		headlights.append(beam)


func _lights() -> void:
	# Lamps light the cabin through their own narrow spots, so the whole shadow
	# map lands on the car and pillar shadows stay sharp.
	for i in CABIN_LAMPS + 1:
		var light := _spot(self, Town.SODIUM, 0.0, 120.0, 10.0, Cabin.INSIDE | Cabin.GLASS)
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


# --- Controls ---------------------------------------------------------------------

const HONKS := 0.15 # seconds at least, or a short one would get lost on its way to the others
const STOPS := {"steer": 0.0, "gas": 0.0, "brake": 0.0, "handbrake": true, "washer": false, "analog": false} # while you talk to the lads
const NOTHING := {"steer": 0.0, "gas": 0.0, "brake": 0.0, "handbrake": false, "washer": false, "analog": false}


func _input(event_in: InputEvent) -> void:
	Actions.notice(event_in)


func _unhandled_input(event_in: InputEvent) -> void:
	if not ready_to_play or in_menu or aloft or capture:
		return
	if event_in is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look_target -= event_in.relative * 0.0022
			look_target.x = clampf(look_target.x, -2.3, 2.3)
			look_target.y = clampf(look_target.y, -0.9, 0.7)
			look_idle = 0.0
	elif event_in is InputEventMouseButton:
		if event_in.pressed and not paused and not desk.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_do(Actions.pressed_by(event_in))


## Everything that happens once when its key goes down. What is held is in `_controls`.
func _do(action: String) -> void:
	if action == Actions.MENU:
		if desk.visible:
			desk.toggle()
		else:
			pause(not paused)
	if paused:
		return
	match action:
		"cruise_slow", "cruise", "cruise_fast":
			_let_go(CRUISE[action])
		"windows":
			desk.toggle()
		"controls":
			hud.show_controls(not hud.controls_shown)
		"map":
			hud.show_map(not hud.map_shown)
		"wipers_slower":
			cabin.blades.change(-1)
			cabin.flick()
		"wipers_faster":
			cabin.blades.change(1)
			cabin.flick()
		"cooler":
			cabin.weather.turn_heater(-1)
			cabin.press("heater")
		"warmer":
			cabin.weather.turn_heater(1)
			cabin.press("heater")
		"cup":
			cabin.things.pour(Trinkets.after(cabin.things.drink, Trinkets.DRINKS))
			records.remember("cup", cabin.things.drink)
		"toy":
			cabin.things.hang(Trinkets.after(cabin.things.toy, Trinkets.TOYS))
			records.remember("toy", cabin.things.toy)
			if online:
				online.show_toy()
		"rescue":
			_back_on_the_road()
		"recorder":
			_record()
		"music_next", "music_back", "music_source", "music_on", "music_louder", "music_quieter":
			_use_stereo(action)


## The first press starts the recorder. Every later one writes down what it saw in the last half minute.
func _record() -> void:
	if not recorder:
		recorder = Recorder.new(self)
		add_child(recorder)
		hud.say("Recorder on", "Press %s again right after you saw something" % Actions.called("recorder"), 5.0)
		return
	var sum := Recorder.in_words(recorder.summary())
	hud.say("Written down" if recorder.save() else "Could not write it down", sum, 6.0)


func _use_stereo(action: String) -> void:
	cabin.press("stereo")
	if action in ["music_louder", "music_quieter"]:
		Volumes.put(Volumes.MUSIC, Volumes.now(Volumes.MUSIC) + Volumes.STEP * (1 if action == "music_louder" else -1))
		Volumes.save()
		cabin.stereo.turn_to(Volumes.now(Volumes.MUSIC))
	if not stereo:
		return
	match action:
		"music_next":
			stereo.skip()
		"music_back":
			stereo.skip(-1)
		"music_source":
			stereo.choose(stereo.source + 1 if stereo.on else stereo.source)
		"music_on":
			stereo.switch(not stereo.on)


## Something else plays: tell the player for a moment, if there is something to tell.
func _music_changed() -> void:
	var now := [stereo.place(), stereo.title()]
	if now != _music and stereo.on and not in_menu and not stereo.is_searching():
		hud.hear(now[0], now[1])
	_music = now


func _show_music() -> void:
	if not stereo:
		return
	var face := cabin.stereo
	face.on = stereo.on
	face.place = stereo.place()
	face.number = stereo.number()
	face.title = stereo.title()
	face.bars = stereo.level.bars()
	face.volume = Volumes.now(Volumes.MUSIC)


func _back_on_the_road() -> void:
	if paused or player.wait > 0.0:
		return
	_take_over()
	if event:
		event.rescue()
	else:
		var lane := plan.lane_at(player.at(), player.forward(), player.level)
		var track: Track = plan.edges[lane[0]].lanes[lane[1]][lane[2]]
		var u := sim.room_on(track, lane[3], player)
		player.place(track.at(u), track.heading(u), 0.0, player.level)
	if not player.held: # somebody has to dig it out first, or this would be the quickest way on
		player.wait = FreeCar.DUG_OUT
	last_position = player.pose(1.0).origin


## The car drives itself from here, easing back into its lane.
func _let_go(cruise: float) -> void:
	if event or paused:
		return
	if player.wait > 0.0 or player.bank.held:
		hud.say("", "The car has to get out of the snow first", 2.5)
		return
	if driving:
		if not _drive_itself(cruise):
			hud.say("", "Too far from a road for that", 2.5)
			return
	sim.autopilot.cruise = cruise


## The car goes on along its lane by itself. False if it is too far from any.
func _drive_itself(cruise: float) -> bool:
	var lane := plan.lane_at(player.at(), player.forward(), player.level)
	if absf(lane[4]) > 9.0 or player.wait > 0.0 or player.bank.held:
		return false
	var pilot := Traffic.Car.new()
	pilot.where = player.at()
	pilot.yaw = player.model.yaw
	traffic.join(pilot, lane)
	pilot.speed = maxf(player.model.vx, 0.0)
	pilot.cruise = cruise
	sim.autopilot = pilot
	player.towed = true
	driving = false
	return true


func _take_over() -> void:
	if driving:
		return
	driving = true
	sim.autopilot = null
	player.towed = false
	player.place(player.at(), player.forward(), player.model.vx, player.level)
	last_position = player.pose(1.0).origin


## What the keys and every connected gamepad hold down: steer, gas, brake, handbrake, analog.
func _controls() -> Dictionary:
	var side := Input.get_axis("left", "right")
	var turn := Vector2(Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"),
		Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up"))
	if turn.length() > 0.2:
		look_target = Vector2(-turn.x * 1.9, -turn.y * 0.5)
		look_idle = 1.2
	return {
		"steer": signf(side) * pow(absf(side), 1.3),
		"gas": Input.get_action_strength("gas"), "brake": Input.get_action_strength("brake"),
		"handbrake": Input.is_action_pressed("handbrake"), "horn": Input.is_action_pressed("horn"), "washer": Input.is_action_pressed("washer"),
		"analog": Actions.is_pulled("left") or Actions.is_pulled("right")}


# --- Every frame ------------------------------------------------------------------

func _process(delta: float) -> void:
	if ready_to_play:
		_show_music()
	if not ready_to_play or capture:
		return
	_keep_up(DisplayServer.window_is_focused())
	if not paused or online and not online.own: # nobody can stop the time for all
		_step(minf(delta, 0.05))


func _step(delta: float, use := {}) -> void:
	clock += delta
	road_phase += minf(speed * 0.16, 2.6) * delta
	if use.is_empty():
		use = NOTHING if in_menu or paused or aloft and not driving else STOPS if aloft or menu.page == "meet" else _controls()
	if not driving and (use.gas > 0.0 or use.brake > 0.0 or use.steer != 0.0 or use.handbrake) and not capture:
		_take_over()
	if event:
		event.tick(delta)
	player.steer = use.steer
	player.gas = use.gas
	player.brakes = use.brake
	player.handbrake = use.handbrake
	player.analog = use.analog
	_honks = HONKS if use.get("horn", false) else _honks - delta
	player.signals = FreeCar.HORN if _honks > 0.0 else 0
	cabin.gauges.lit["parking"] = use.handbrake or in_menu
	if online:
		online.tick(delta)
		if not is_inside_tree(): # off to another map
			return
	sim.eye = player.at()
	var ahead := -camera.global_basis.z
	traffic.facing = Vector2(ahead.x, ahead.z).normalized()
	sim.advance(delta)
	_leaves()
	speed = player.model.speed
	if online:
		online.tell(delta)
	_drive(delta)
	town.follow(cabin.global_position)
	snow_view.follow(player.at(), delta)
	dents.follow(looks.keys() + [player], player.at(), town.grounds)
	skyline.follow(player.at(), player.forward(), clock, delta)
	RenderingServer.global_shader_parameter_set("now", clock)
	mist.position = cabin.global_position
	mist.material.set_shader_parameter("ground", cabin.global_position.y)
	KitEscort.clock = sim.shared # all who play together see the same blue flash
	traffic.draw()
	racers.tick(delta)
	meets.tick(delta)
	for car: FreeCar in looks:
		var body: CarLook = looks[car]
		body.flashes = car.signals & FreeCar.FLASH != 0
		if body.power: # nobody tells us about their stereo
			body.power.tick(delta, car.model.rpm, {"horn": float(car.signals & FreeCar.HORN != 0), "brakes": float(car.brakes > 0.1 or car.held), "blinkers": float(_blinkers(car) != 0.0)}, clampf(car.model.speed / 40.0, 0.0, 0.5))
		body.show_at(car.pose(sim.between()), 2.4 if car.brakes > 0.1 or car.held or body.flashes else 1.0, car.rolled, _blinkers(car), car.model.steer)
		if body.load:
			spray.shed(body.node.global_transform, -body.node.global_basis.z * car.model.speed, body.load)
		body.watch(_worth_a_look(car), delta)
	cabin.wash(use.get("washer", false), delta)
	cabin.work(use, -1 if player.reversing else player.model.gear, player.model.shift_timer > 0.0, delta)
	_count_kilometres(delta)
	if glass_state.is_empty() and menu.page != "main":
		cabin.weather.tick(delta, speed, plan.sheltered(player.at(), player.level))
	cabin.tick(delta, clock)
	cabin.ran += (0.04 + speed * 0.020) * delta
	_roadside(delta)
	_light_cabin(delta)
	_guide(delta)
	names.show(racers.names() + (online.names() if online else []), hud, plan.cover, camera, delta)


## What somebody else at the wheel turns their head to: a car stuck in the snow that they go past, or whoever stands beside
## them, now and then. INF: the road.
func _worth_a_look(car: FreeCar) -> Vector3:
	var best := Vector3.INF
	var most := 24.0
	for other: FreeCar in looks.keys() + [player]:
		var far := other.at().distance_to(car.at())
		if other == car or far > most:
			continue
		var stuck := other.bank.held and car.model.speed > 2.0
		var beside := far < 6.0 and maxf(other.model.speed, car.model.speed) < 1.0 and fposmod(clock + car.get_instance_id() % 97, 7.0) < 2.2
		if stuck or beside:
			most = far
			best = other.pose(1.0).origin + Vector3.UP
	return best


func _count_kilometres(delta: float) -> void:
	var before := floorf(cabin.mileage)
	cabin.mileage += speed * delta / 1000.0
	if floorf(cabin.mileage) != before and _somebody_plays():
		records.remember("mileage " + car_id, cabin.mileage)


func _blinkers(car: FreeCar) -> float:
	if car.signals & FreeCar.FLASH:
		return CarLook.BOTH
	if fmod(clock, 0.7) > 0.36:
		return 0.0
	if car.signals & FreeCar.LEFT and car.signals & FreeCar.RIGHT: # hazard lights
		return CarLook.BOTH
	return CarLook.LEFT if car.signals & FreeCar.LEFT else CarLook.RIGHT if car.signals & FreeCar.RIGHT else 0.0


## Tell the navigator and the map where everybody is.
func _guide(_delta: float) -> void:
	navigator.at = player.at()
	navigator.facing = player.forward()
	navigator.speed = speed
	navigator.outside = cabin.weather.settings.value.outside
	navigator.level = player.level
	navigator.others.clear()
	for car: FreeCar in looks:
		navigator.others.append(car.at())
	hud.map.at = navigator.at
	hud.map.facing = navigator.facing
	hud.map.others = navigator.others
	hud.map.route = navigator.route


## Slush from other cars, coins on the dashboard, and the sounds of both.
func _roadside(delta: float) -> void:
	var here := cabin.global_transform
	var travel := -here.basis.z * speed
	var following := 0.0
	for car in traffic.cars:
		if not car.node.visible:
			continue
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
	var others := _others()
	spray.follow_traffic(others, here.origin)
	wake.tick(delta, others, here, speed)
	player.through = wake.holds
	cabin.dust(delta, clock, wake, speed)

	if player.slush > 0.0 and driving:
		spray.splash(here * Vector3(0.9 * player.slush_side, 0.15, -1.2), travel, player.slush)
		cabin.throw_slush(clock, player.slush * 0.5, player.slush_side)
		if sound:
			sound.slush(player.slush * 0.7)
	if player.drop > 0.0:
		bounce_speed -= player.drop * 0.13
		if sound:
			sound.knock(1.0 + player.drop * 3.0)
	_tracks(here, travel)
	var push := Vector2(-lean.x, lean.y)
	cabin.things.tick(delta, push, player.drop)
	cabin.blow(delta, push, player.model.speed, player.drop, knocked)
	knocked = 0.0
	if cabin.load:
		spray.shed(here, travel, cabin.load)
	if cabin.lever:
		cabin.lever.tick(delta, player.model.rpm, player.model.pulls(), push, clampf(_shake() * Surfaces.RUMBLE.dot(player.tread.mix) * 0.6 + player.bank.force, 0.0, 1.0), player.drop, cabin.stirs and cabin.driver.holds("knob"))
	if cabin.needle:
		cabin.needle.tick(delta, speed * 3.6, player.model.rpm, _shake() * Surfaces.RUMBLE.dot(player.tread.mix) + player.bank.force, player.drop)
	player.slush = 0.0
	player.drop = 0.0
	bounce_speed += (-bounce * 95.0 - bounce_speed * 9.0) * delta
	bounce += bounce_speed * delta
	if sound:
		sound.coins(cabin.things.change.clink)
		sound.rattle(cabin.things.rattle)
		if cabin.lever:
			sound.lever(cabin.lever.rattle, cabin.lever.pitch, cabin.lever.clack, cabin.lever.crunch, player.model.rpm, here * Vector3(0.0, 0.30, -0.80))
		sound.windows([0.0, 0.45, 1.0][cabin.weather.heater], cabin.wiper_push, cabin.blades, cabin.weather.squirting)
	cabin.things.change.clink = 0.0
	cabin.things.rattle = 0.0
	if cabin.lever:
		cabin.lever.clack = 0.0
		cabin.lever.crunch = 0.0


## A wheel climbed out of a track in the snow: a small jolt, and a splash of snow from it.
func _tracks(here: Transform3D, travel: Vector3) -> void:
	var tread := player.tread
	if sound and sound.scrub_level > 0.2: # sideways it climbs out of one after another, and that belongs to the slide: blow after blow sounds like shots
		sound.ploughs = maxf(sound.ploughs, minf(maxf(tread.kick, tread.splash), 1.0))
	if clock - climbed_at < 0.25:
		return
	if tread.kick > 0.15:
		climbed_at = clock
		bounce_speed += tread.kick * 0.07
		if sound and sound.scrub_level < 0.2:
			sound.knock(0.5 + tread.kick * 1.2)
	if tread.splash > 0.12:
		climbed_at = clock
		spray.splash(here * Vector3(0.85 * tread.splash_side, 0.1, -1.0), travel * 0.8, 0.25 + 0.6 * tread.splash)
		if tread.splash > 0.5:
			cabin.throw_slush(clock, tread.splash * 0.3, tread.splash_side)
		if sound and sound.scrub_level < 0.2:
			sound.slush(tread.splash * 0.45)
	tread.kick = 0.0
	tread.splash = 0.0


func _slush_hits(size: float, side: float) -> void:
	var hit := cabin.throw_slush(clock, size, side)
	if sound:
		sound.slush(hit)


## Picture for the car you drive.
func _drive(delta: float) -> void:
	var car := player.model
	var pose := player.pose(sim.between())
	lean = lean.lerp(Vector2(car.ay, car.ax), 1.0 - exp(-delta * 9.0))
	var shake := _shake() + player.bank.force * 1.5
	pose = _sway_on_springs(pose, Vector2(lean.y * 0.0045, lean.x * 0.0045), shake)
	pose.origin.y += bounce
	# Look where the car is really going, as you would in a slide.
	view_turn = lerpf(view_turn, clampf(-car.drift_angle * 0.72 - player.steering * 0.10 * clampf(speed / 8.0, 0.0, 1.0), -0.62, 0.62), 1.0 - exp(-delta * 5.5))
	var head := Vector3(-lean.x * 0.0045, -absf(lean.x) * 0.0008, clampf(lean.y, -8.0, 5.0) * 0.007)
	var sliding := clampf((car.rear_slip - 0.30) * 1.5, 0.0, 1.0) * clampf(maxf(speed, absf(car.wheel_speed)) / 5.0, 0.0, 1.0)
	_dress(delta, pose, head, view_turn, -car.steer * 6.5, speed * 3.6, car.rpm, shake)
	var powder := (0.12 + sliding) * clampf(absf(car.wheel_speed) / 9.0 + speed / 16.0, 0.0, 1.0) * Surfaces.SPRAY.dot(player.tread.mix)
	spray.update(pose, powder, player.bank.force * clampf(speed / 7.0, 0.0, 1.0), player.bank, Vector3(car.velocity().x, 0.0, car.velocity().y))
	if sound:
		sound.update(speed, car.rpm, car.pulls(), maxf(sliding, player.bank.force * clampf(speed / 6.0, 0.0, 1.0)), player.tread.mix)
	if player.bank.ploughs > 0.4 and clock - cabin.splash_at > 0.7:
		cabin.throw_slush(clock, clampf(speed / 22.0, 0.35, 1.0), player.bank.side)
	_snowbanks()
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
	if event and player.hit > 1.2:
		event.knocked(player.hit)
	knocked = maxf(knocked, player.hit)
	player.hit = 0.0
	# Eyes return to the road once the mouse has been still for a while.
	look_idle += delta
	if look_idle > 1.4 and speed > 3.0:
		look_target = look_target.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))


## Everybody who has just gone into a snowbank: what flies up there, and for you also what it does to you.
func _snowbanks() -> void:
	for car: FreeCar in looks.keys() + [player]:
		var bank := car.bank
		var nose := bank.buried
		var tail := bank.thump
		bank.buried = 0.0
		bank.thump = 0.0
		if nose + tail == 0.0 or car.at().distance_to(player.at()) > Wake.NEAR:
			continue
		var pose := car.pose(1.0)
		var going := Vector3(car.model.velocity().x, 0.0, car.model.velocity().y)
		if nose > 0.0:
			spray.bury(pose, going, nose)
		if tail > 0.0:
			spray.thump(pose, going, bank.side, tail)
		if car != player:
			if sound:
				sound.bank_of(pose.origin, maxf(nose, tail), tail > nose)
			continue
		if nose > 0.15:
			cabin.bury(clock, nose)
		lean += Vector2(bank.side * 4.0 * tail, -9.0 * nose) # thrown forward, or to the side
		bounce_speed += 0.16 * nose - 0.06 * tail
		if sound:
			sound.bank(maxf(nose, tail), tail > nose)
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, 0.7 * tail, clampf(0.3 + nose, 0.0, 1.0) if nose > 0.0 else 0.2, 0.18 + 0.3 * nose)
	_when_stuck()


## The first times somebody sits in the snow they are told how to get out.
func _when_stuck() -> void:
	if player.wait > 0.0:
		hud.say("", "Digging the car out … %d" % ceili(player.wait), 0.3)
	if not player.bank.held:
		_told_stuck = false
		stuck_since = clock
	if clock - stuck_since < 0.8 or _told_stuck:
		return
	_told_stuck = true
	var times: int = records.remembered("stuck", 0)
	if times < TELL_STUCK:
		records.remember("stuck", times + 1)
		hud.say("Stuck in the snow", "Rock it: %s, %s, %s … gently. Or %s: back on the road in %d seconds" % [Actions.called("brake"), Actions.called("gas"), Actions.called("brake"), Actions.called("rescue"), FreeCar.DUG_OUT], 6.0)


func _shake() -> float:
	return clampf(speed / 5.0, 0.0, 1.0) * (0.6 + 0.4 * clampf(speed / 24.0, 0.0, 1.0))


## Gentle movement of the body over an uneven road. `tilt` is pitch and roll from driving.
func _sway_on_springs(pose: Transform3D, tilt: Vector2, shake: float) -> Transform3D:
	pose.basis *= Basis.from_euler(Vector3(tilt.x + roughness.get_noise_1d(road_phase + 90.0) * 0.0014 * shake, 0.0, tilt.y + roughness.get_noise_1d(road_phase * 0.8 + 300.0) * 0.0018 * shake))
	pose.origin.y += roughness.get_noise_1d(road_phase * 1.1) * 0.0022 * shake
	return pose


## Everything both ways of driving share: camera, wheel, gauges, snow.
func _dress(delta: float, pose: Transform3D, head: Vector3, turn: float, wheel_turn: float, dial_speed: float, rpm: float, shake: float) -> void:
	cabin.global_transform = pose.translated_local(Vector3.DOWN * CarKit.facts(car_id).get("low", 0.0))
	_shine(delta, rpm, shake)
	var velocity := (pose.origin - last_position) / maxf(delta, 0.0001)
	if velocity.length() > 80.0: # it was put somewhere else
		velocity = -pose.basis.z * speed
	last_position = pose.origin

	look = look.lerp(look_target, 1.0 - exp(-delta * 16.0))
	camera.position = cabin.eye_at + cabin.driver.eye() + head + Vector3(roughness.get_noise_1d(road_phase * 0.7 + 500.0) * 0.001 * shake, 0, 0)
	camera.basis = Basis.from_euler(Vector3(look.y - 0.075, look.x + turn, 0))
	camera.force_update_transform()

	cabin.wheel.rotation.z = lerpf(cabin.wheel.rotation.z, wheel_turn, 1.0 - exp(-delta * 9.0))
	cabin.driver.tick(delta, cabin.wheel.rotation.z, look.x + turn, Vector2(-lean.x, lean.y))
	# The air freshener swings away from the push.
	var push := Vector2(-lean.x * 0.14, -lean.y * 0.14) + Vector2(roughness.get_noise_1d(road_phase + 40.0), roughness.get_noise_1d(road_phase * 0.9 + 70.0)) * shake * 0.5
	sway_speed += (push * 5.0 - sway * 62.0 - sway_speed * 1.3) * delta
	sway = (sway + sway_speed * delta).limit_length(1.2)
	cabin.gauges.speed = lerpf(cabin.gauges.speed, dial_speed, 1.0 - exp(-delta * 9.0))
	cabin.gauges.rpm = lerpf(cabin.gauges.rpm, rpm, 1.0 - exp(-delta * 20.0))
	cabin.update(camera, clock, sway)

	var flakes: ShaderMaterial = snow.material_override
	flakes.set_shader_parameter("camera_at", camera.global_position)
	flakes.set_shader_parameter("camera_velocity", velocity)
	flakes.set_shader_parameter("cabin_inverse", cabin.global_transform.affine_inverse())
	flakes.set_shader_parameter("clock", clock)
	flakes.set_shader_parameter("brightness", move_toward(flakes.get_shader_parameter("brightness") if flakes.get_shader_parameter("brightness") != null else 1.0, 0.0 if plan.sheltered(player.at(), player.level) else 1.0, delta * 3.0))
	snow.position = Vector3(pose.origin.x, player.high, pose.origin.z)


## What the headlamps and the dials have to do with the engine and with whatever else uses power.
func _shine(delta: float, rpm: float, shake: float) -> void:
	var strength: float = CarKit.facts(car_id).get("lamps", {"strength": 1.0}).strength * more_lamps * HEADLIGHT
	if power:
		var face := cabin.stereo
		var blades := cabin.blades
		power.tick(delta, rpm, {"fan": cabin.weather.heater, "wipers": 1.0 + blades.moving if blades.mode > 0 or blades.moving > 0.0 else 0.0,
			"stereo": pow(float(face.volume) / Volumes.MOST, 2.0) * (0.15 + 0.85 * face.bars[0]) if face.on and not face.bars.is_empty() else 0.0,
			"horn": float(player.signals & FreeCar.HORN != 0), "brakes": float(player.brakes > 0.1 or player.held), "blinkers": float(_blinkers(player) != 0.0)},
			clampf(shake * 0.35 * Surfaces.RUMBLE.dot(player.tread.mix) + absf(bounce_speed) * 2.5, 0.0, 1.0))
		cabin.dim(power)
	var dark: int = {-1.0: 0, 1.0: 1}.get(CarKit.facts(car_id).get("dead", {}).get("head", 0.0), -1)
	for i in headlights.size():
		headlights[i].visible = i != dark
		headlights[i].light_energy = 0.0 if i == dark else strength * (1.0 if not power else power.left if i == 0 else power.beam)


## Aim the pool of cabin lights from the nearest street lamps, and tell the
## glass where to flare.
func _light_cabin(delta: float) -> void:
	var heart := cabin.global_transform * Vector3(0, 1.0, -0.25)
	var near: Array = []
	var roof := heart.y + 5.5 if plan.sheltered(player.at(), player.level) else INF
	for index: int in town.lamps_near(heart):
		var lamp := town.lamps[index]
		if lamp.y > roof or lamp.y < heart.y: # on the other side of a bridge
			continue
		var flat := Vector2(lamp.x - heart.x, lamp.z - heart.z).length()
		if flat < 130.0:
			near.append([flat, lamp, town.lamp_colours[index]])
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
		light.light_energy = Town.LAMP_ENERGY * (1.0 - smoothstep(48.0, 68.0, tilt))
		light.look_at_from_position(lamp, heart, Vector3.FORWARD)
		light.spot_angle = rad_to_deg(atan(1.75 / from.length()))

	var at := PackedVector3Array()
	var colours := PackedVector3Array()
	var ahead := -cabin.global_basis.z
	var shining := []
	for item: Array in near:
		var lamp: Vector3 = item[1]
		var steep := rad_to_deg((lamp - heart).angle_to(Vector3.UP)) # the roof keeps out what is right above
		var reaches := smoothstep(40.0, 60.0, steep) * exp(-float(item[0]) * 0.03)
		if reaches > 0.02:
			shining.append([lamp, Vector3(item[2].r, item[2].g, item[2].b) * reaches])
		if (lamp - camera.global_position).dot(ahead) > 0.5 and at.size() < 11:
			var strength := 0.75 * exp(-float(item[0]) * 0.012) * (1.0 - smoothstep(110.0, 130.0, item[0]))
			at.append(lamp)
			var tone: Color = item[2]
			colours.append(Vector3(tone.r, tone.g, tone.b) * strength)
	var brightest := 0.0
	var blinded := 0.0
	var oncoming := cabin_lamps[CABIN_LAMPS]
	oncoming.visible = false
	for pair: Array in _others():
		var car: CarLook = pair[0]
		var node := car.node
		var origin: Vector3 = node.global_transform * Vector3(-car.dead * car.lamp.x, car.lamp.y, car.lamp.z - 0.3)
		var away := (camera.global_position - origin)
		var facing := maxf(0.0, away.normalized().dot(-node.global_basis.z))
		var power := pow(facing, 14.0) * 900.0 / (away.length_squared() + 60.0) * (0.5 if car.dead else 1.0)
		if away.length() > 160.0:
			continue
		if power > 0.05:
			shining.append([origin, Vector3(1.0, 0.90, 0.74) * minf(power * 0.45, 1.6)])
		for x: float in [-0.6, 0.6]:
			if at.size() < 16 and signf(x) != car.dead:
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
			oncoming.light_energy = 60.0 * pow(facing, 14.0) * (0.5 if car.dead else 1.0)
	cabin.things.shine(shining)
	eyes.look(blinded, delta)
	env.tonemap_exposure = EXPOSURE * eyes.open()
	cabin.mirror_camera.environment.tonemap_exposure = env.tonemap_exposure
	var used := at.size()
	at.resize(16)
	colours.resize(16)
	for glass: ShaderMaterial in [cabin.windscreen, cabin.side_glass]:
		glass.set_shader_parameter("lamp_at", at)
		glass.set_shader_parameter("lamp_colour", colours)
		glass.set_shader_parameter("lamp_count", used)
