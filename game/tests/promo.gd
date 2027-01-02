extends SceneTree
## Films one shot of a list, as docs/films/README.md explains: several cars that drive with the real physics, seen from the driver's seat
## and from cameras outside. The picture may be larger than the screen and upright, because the whole game lives in a viewport of its own.
##   tools/promo.sh docs/films/upright.json          the whole film
##   tools/promo.sh docs/films/upright.json stills   one picture from every camera
##   tools/promo.sh docs/films/upright.json try      no picture, only where everybody is every half second
const F := 1.0 / 60.0
const EASE := 0.6 # seconds in which a camera takes over a new height or distance

var game: Node3D
var view := SubViewport.new()
var _says := Label.new() # "says" of a cut: small print in the corner
var shot: Dictionary
var clock := 0.0 # seconds of the story: 0 where the shot begins, or `enters`. Slow motion makes them longer than those of the film
var shown := 0.0 # seconds of the film since this shot's first picture, below 0 before
var step := F # how much of the story goes by from one picture to the next: see `pace`
var me: Stunt
var cast: Array[Stunt] = [] # all drivers, the first is the one whose seat we share
var mine: CarLook # our own car from outside
var eye := Camera3D.new()
var ears: Ears
var outside := false
var _voices: EngineSound
var _lamp := OmniLight3D.new() # in the roof of the cabin: "lamp" in a cut from the seat
var _fill := OmniLight3D.new() # a lamp of the film people, off the picture: "fill" in a cut, [car, [right, up, ahead], strength, reach]
var _plays := [] # see "music"
var _stereo := [] # what the stereo shows all through the film: [title, artist]
var _lasts := 0.0
var _cut := {}
var _cut_at := 0.0 # when it began
var _fresh := 0 # pictures still to be drawn after a cut before one counts: reflections come from the picture before
var _yaw := {} # car -> the way it goes, smoothed, for cameras that hang on it
var _hand := FastNoiseLite.new() # a camera held in the hand
var _was := Vector3.ZERO
var _goes := Vector3.ZERO # how fast that camera moves
var _eyes := Vector2.INF # where the driver looks


## A value that changes with time: a number, or [[second, value], ...] with straight lines between.
static func at_time(what: Variant, t: float) -> float:
	if not what is Array:
		return float(what)
	var before: Array = what[0]
	for one: Array in what:
		if one[0] > t:
			return lerpf(before[1], one[1], clampf((t - before[0]) / maxf(one[0] - before[0], 0.001), 0.0, 1.0))
		before = one
	return before[1]


## A driver with a part to play. The part says where on the road, how fast or how far before us. How the car takes it is up to the physics.
class Stunt:
	extends Rival
	var film: SceneTree
	var part: Dictionary

	func _allowed(speed: float) -> float:
		var most := super(speed)
		if part.has("gap") and self != film.me:
			var now: float = u - film.me.u
			if line.line.closed:
				now = wrapf(now, -line.line.length * 0.5, line.line.length * 0.5)
			var want: float = film.at_time(part.gap, film.clock)
			var soon: float = film.at_time(part.gap, film.clock + 0.5)
			most = minf(most * 1.15, maxf(film.me.car.model.speed + (want - now) * 0.9 + (soon - want) * 2.0, 0.0))
		if part.has("speed"):
			var told: float = film.at_time(part.speed, film.clock)
			most = told if part.get("mad", false) else minf(most, told)
		return most

	func _look_out(others: Array[FreeCar]) -> Vector2:
		if not part.has("side"):
			return super(others)
		var there := line.line.at(u + maxf(car.model.speed, 4.0) * 0.6)
		return Vector2(film.at_time(part.side, film.clock) - line.track.locate(there, u * line.track.length / line.line.length).y, INF)

	func think(dt: float, others: Array[FreeCar]) -> void:
		if part.has("brisk"): # it changes lanes that much faster than a rival of the game does
			aside = move_toward(aside, _look_out(others).x, dt * 4.0 * (float(part.brisk) - 1.0))
		super(dt, others)
		for one: Array in part.get("pulls", []): # the handbrake: from, to, and which way it steers meanwhile
			if film.clock >= one[0] and film.clock < one[1]:
				car.handbrake = true
				car.gas = 0.0
				car.brakes = 0.0
				if one.size() > 2:
					car.steer = one[2]
		for one: Array in part.get("feet", []): # from, to, gas, and how it steers if that is not left to it
			if film.clock >= one[0] and film.clock < one[1]:
				car.gas = maxf(one[2], 0.0)
				car.brakes = maxf(-one[2], 0.0)
				if one.size() > 3:
					car.steer = one[3]


## Whoever holds the camera hears the cars from there.
class Ears:
	extends Node3D
	var player: FreeCar
	var looks := {}
	var sound: Node


func _init() -> void:
	var said := OS.get_cmdline_user_args()
	if "--own" in said: # a film is passed on, so it never shows what only its owner may see: CarKit.OWN
		push_error("SCRIPT ERROR: a film takes no --own")
		quit(1)
		return
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(said[0]))
	_stereo = list.get("stereo", [])
	shot = list.shots.filter(func(one: Dictionary) -> bool: return one.name == said[1])[0]
	var stills := said[3] == "stills"
	var tries := said[3] == "try"
	seed(int(shot.get("dice", 1)))
	Volumes.put(Volumes.MUSIC, 0)
	var plan := TownPlan.of(shot.get("map", list.get("map", "estate")))
	if shot.has("traffic"):
		plan.map.data.traffic = shot.traffic
	if shot.has("packs"):
		plan.map.data.snow.packs = shot.packs
	root.disable_3d = true
	view.size = Vector2i(list.size[0], list.size[1])
	view.msaa_3d = Viewport.MSAA_4X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.positional_shadow_atlas_size = 8192
	view.positional_shadow_atlas_16_bits = false # as in project.godot
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	view.audio_listener_enable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	_says.add_theme_font_size_override("font_size", int(view.size.y / 26.0))
	_says.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_says.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_says.add_theme_constant_override("outline_size", 6)
	_says.position = Vector2(view.size) * 0.025
	var over := CanvasLayer.new()
	over.layer = 100
	over.add_child(_says)
	view.add_child(over)
	game = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	DirAccess.remove_absolute("user://film.cfg") # a film looks the same whatever somebody chose or a test left behind
	game.records = Records.new("user://film.cfg")
	game.glass_state = "clear"
	game.map_id = shot.get("map", list.get("map", "estate"))
	view.add_child(game)
	while not game.ready_to_play:
		await process_frame
	game.set_process(false)
	game.play("empty")
	game.hud.hide()
	Trinkets.ClockFace.fixed = "03:47" # what the phone says: it is night, whenever this is filmed
	if not tries:
		RenderingServer.environment_set_volumetric_fog_volume_size(160, 96) # nobody waits for these pictures, so its blocks may be smaller
	_set_out(plan)
	_nothing_private()
	if tries:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		game.env.volumetric_fog_enabled = false
		for one: SubViewport in view.find_children("*", "SubViewport", true, false):
			one.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var pipe: Dictionary
	if not stills and not tries:
		pipe = OS.execute_with_pipe("ffmpeg", ["-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % [view.size.x, view.size.y], "-r", "60", "-i", "-",
			"-c:v", "libx264", "-preset", "veryfast", "-crf", "12", "-pix_fmt", "yuv420p", said[2] + ".mp4"])
	var before: float = shot.get("before", 4.0)
	var looks_at := [] # seconds of which a still is wanted: the middle of each cut, or where it says
	for cut: Dictionary in shot.cuts:
		looks_at.append(_lasts + float(cut.get("still", cut["for"] * 0.6)))
		_lasts += cut["for"]
	# More is filmed than is shown: so many pictures before the first and after the last, for the way from one shot into the next.
	var lead := int(list.get("lead", 0)) if not stills and not tries else 0
	var picture := 0
	clock = shot.get("enters", 0.0)
	while clock > -before or picture > -lead - 1: # everybody sets out so many seconds before 0, wherever the film enters the story
		picture -= 1
		clock -= F * _pace(picture * F)
	var first := true
	while picture < roundi(_lasts * 60.0) + lead:
		shown = picture * F
		step = F * _pace(shown)
		_go_on()
		if tries:
			if fmod(clock + 100.0, 0.5) < step:
				_tell()
			await process_frame
			picture += 1
			clock += step
			continue
		await RenderingServer.frame_post_draw
		while _fresh > 0 and picture >= -lead:
			_fresh -= 1
			await process_frame
			await RenderingServer.frame_post_draw
			if not first:
				print("film waits at frame %d" % Engine.get_process_frames()) # that much sound is one too many
		if picture == -lead:
			first = false
			print("film begins at frame %d" % Engine.get_process_frames())
		if picture >= 0 and stills:
			if looks_at and shown >= looks_at[0] - F * 0.5:
				looks_at.pop_front()
				view.get_texture().get_image().save_png("%s_%d.png" % [said[2], shot.cuts.size() - looks_at.size()])
				_tell()
				if looks_at.is_empty():
					break
		elif picture >= -lead and not stills:
			var image := view.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			(pipe.stdio as FileAccess).store_buffer(image.get_data())
			if fmod(clock + 100.0, 1.0) < step and shot.get("tells", false):
				_tell()
		await process_frame
		picture += 1
		clock += step
	_tell()
	if pipe:
		(pipe.stdio as FileAccess).close()
		while OS.is_process_running(pipe.pid):
			OS.delay_msec(20)
	game.queue_free()
	await process_frame
	quit()


## Not one picture that git and the builds leave out may have been loaded, on whichever car.
func _nothing_private() -> void:
	for which in DirAccess.get_directories_at("res://car/models"):
		for file in DirAccess.get_files_at("res://car/models/" + which):
			if file.begins_with(CarKit.OWN) and ResourceLoader.has_cached("res://car/models/%s/%s" % [which, file.trim_suffix(".import")]):
				push_error("SCRIPT ERROR: a private picture is in this film")
				OS.kill(OS.get_process_id())


## The gate of a race, so many metres along: [metres, what it says].
func _set_gate(way: Track, told: Array) -> void:
	var race := TownEvent.new()
	race.game = game
	race.route = way
	game.add_child(race)
	race.add_child(race.props)
	race.gate(float(shot.at) + float(told[0]), told[1], Color(1.0, 0.35, 0.08))


## Everybody to their marks.
func _set_out(plan: TownPlan) -> void:
	var way: Track
	if shot.way is String:
		way = plan.route(Capture.TOUR, true)
	else:
		way = plan.route(shot.way.map(func(one: Array) -> Vector2: return Vector2(one[0], one[1])), false)
	var line := Rival.plan_line(plan, way)
	for i in shot.cars.size():
		var part: Dictionary = shot.cars[i]
		var car: FreeCar = game.player
		if i > 0:
			car = FreeCar.new(plan)
			car.becomes(CarKit.numbers(part.get("kind", "ore")))
		var driver := Stunt.new(car, line, part.get("skill", 0.9))
		driver.film = self
		driver.part = part
		var u := float(shot.at) + float(part.get("from", at_time(part.get("gap", 0.0), -99.0) if i > 0 else 0.0))
		var at := way.beside(u, at_time(part.get("side", 0.0), -99.0))
		driver.u = line.line.locate(at).x
		car.place(at, way.heading(u), part.get("starts", 12.0), way.level(u))
		cast.append(driver)
		if i == 0:
			me = driver
			game.last_position = car.pose(1.0).origin
			mine = CarLook.new(game.town, game, game.car_id, CarKit.PAINTS[int(part.paint)], part.get("plate", 0.37), game._beam_pattern())
			mine.node.hide()
			if game.car_id != CarKit.driven(part.get("kind", "ore")):
				push_error("the shot says which car we sit in: \"car\"")
		else:
			game.add_rival(car, driver, part.get("kind", "ore"), CarKit.PAINTS[int(part.paint)])
			driver.traffic = game.traffic if part.get("sees", false) else null
	var traffic: Traffic = game.traffic
	traffic.awake = shot.get("buses", []).size()
	traffic.escorted = true # after the line above, which turns it off when nobody else is about: then ploughs stand still
	for i in traffic.awake: # one lane further to the right for each whole number
		var spot: Array = shot.buses[i]
		var u := float(shot.at) + float(spot[0])
		var found := plan.lane_at(way.beside(u, spot[1]), way.heading(u))
		if spot.size() > 2:
			traffic.cars[i].cruise = float(spot[2]) / plan.edges[found[0]].road.kind.pace
		traffic.put(traffic.cars[i], found[0], found[1], found[2], found[3])
		traffic.cars[i].out = true
	if shot.has("gate"):
		_set_gate(way, shot.gate)
	for lies: Array in shot.get("snowed", []):
		_let_it_snow(plan, way, lies)
	var packs := traffic.convoys.filter(func(one: Convoy) -> bool: return one is Ploughs)
	for i in packs.size():
		var pack: Ploughs = packs[i]
		pack._wait = INF
		pack.gap = shot.get("apart", pack.gap)
		if i >= shot.get("ploughs", []).size():
			continue
		var there := way.at(float(shot.at) + float(shot.ploughs[i]))
		for round: Ploughs.Round in pack.ways:
			var spot := round.track.locate(there)
			if absf(spot.y) < 12.0 and round.track.heading(spot.x).dot(way.heading(float(shot.at) + float(shot.ploughs[i]))) > 0.8:
				pack.way = round
				pack._start(spot.x)
				break
	_send_motorcade(way)
	if shot.has("has"): # toy/drink in my car
		game.cabin.things.hang(str(shot.has).get_slice("/", 0))
		game.cabin.things.pour(str(shot.has).get_slice("/", 1))
	if shot.has("glass"):
		game.age_glass(str(shot.glass).split("/"))
	if shot.get("weather", false): # the glass lives, and is not kept as it is
		game.glass_state = ""
	game.cabin.weather.settings.always_clear = shot.get("clean", false)
	game.cabin.blades.mode = int(shot.get("wipers", 0))
	eye.near = 0.08
	eye.far = 3000.0
	view.add_child(eye)
	_lamp.position = Vector3(0.0, 1.27, -0.12)
	_lamp.light_color = Color(1.0, 0.74, 0.46)
	_lamp.omni_range = 2.4
	_lamp.light_cull_mask = Cabin.INSIDE
	_lamp.shadow_enabled = true
	_lamp.light_volumetric_fog_energy = 0.0
	game.cabin.add_child(_lamp)
	_fill.light_color = Color(0.72, 0.82, 1.0)
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_specular = 0.3
	game.add_child(_fill)
	_hand.frequency = 1.0
	_hand.seed = 5
	ears = Ears.new()
	ears.player = FreeCar.new(plan)
	ears.sound = game.sound
	_voices = game.find_children("*", "", true, false).filter(func(one: Node) -> bool: return one is EngineSound)[0]


## A motorcade on its own road, ahead of us: {"which": 0, "ahead": metres to its last car, "apart": metres from one to the next, "nerves": how much we
## have annoyed it already, from 0 to 1.4}. From there on it does what it does in the game. No other one comes into the film.
func _send_motorcade(way: Track) -> void:
	var all: Array = game.traffic.convoys.filter(func(one: Convoy) -> bool: return not one is Ploughs)
	for one: Convoy in all:
		one._wait = INF
	if not shot.has("motorcade"):
		return
	var told: Dictionary = shot.motorcade
	var which := int(told.get("which", 0))
	if which >= all.size():
		push_error("SCRIPT ERROR: this map has %d motorcades" % all.size())
		quit(1)
		return
	var guards: Motorcade = all[which]
	guards.spacing = told.get("apart", guards.spacing)
	var u := float(shot.at) + float(told.get("ahead", 30.0))
	for one: Convoy.Way in guards.ways:
		var spot := one.track.locate(way.at(u))
		if absf(spot.y) > 12.0 or one.track.heading(spot.x).dot(way.heading(u)) < 0.8:
			continue
		guards.way = one
		guards._start(spot.x + guards.spacing * (guards.cars.size() - 1))
		if told.has("nerves"):
			var pest := Motorcade.Pest.new()
			pest.car = me.car
			pest.followed = true
			pest.nerves = told.nerves
			guards.pests[me.car] = pest
		return
	push_error("SCRIPT ERROR: no motorcade drives there in that direction")
	quit(1)


## Fresh snow on the road, from so many metres along to so many, `lies[2]` of it from 0 to 1. Two more numbers say from where to where across it.
func _let_it_snow(plan: TownPlan, way: Track, lies: Array) -> void:
	var snow: Snow = game.sim.snow
	var drifts := FastNoiseLite.new()
	drifts.frequency = 0.12
	var place := Snow.Place.new()
	var done := {}
	for i in range(0, int(lies[1] - lies[0]) * 2):
		var u := float(shot.at) + float(lies[0]) + i * 0.5
		snow.find(way.beside(u, 3.0), way.level(u), place)
		if place.road < 0:
			continue
		var row := snow.row_at(place.road, place.u)
		if done.has(row):
			continue
		done[row] = true
		var cells := snow._touch(row)
		var turned := place.ahead.dot(way.heading(u)) < 0.0
		for c in Snow.ACROSS:
			var right := (float(c) + 0.5) / Snow.ACROSS * snow.usual.wide[place.road] - snow.usual.wide[place.road] * 0.5
			right = -right if turned else right
			if lies.size() > 3 and (right < lies[3] or right > lies[4]):
				continue
			var much := clampf(float(lies[2]) + drifts.get_noise_2d(u, c * 1.6) * 0.35, 0.0, 1.0)
			cells[c * 4] = maxi(cells[c * 4], int(much * 235.0))
			cells[c * 4 + 1] = maxi(cells[c * 4 + 1], int(much * 70.0))


## Cars of the traffic that were given a speed keep it, whoever cuts in before them, and go straight on.
func _direct_traffic() -> void:
	for i in shot.get("buses", []).size():
		var car: Traffic.Car = game.traffic.cars[i]
		if shot.buses[i].size() < 3 or car.loose:
			continue
		car.target = float(shot.buses[i][2])
		for k in 12:
			if car.next.is_empty() or car.joining or absf(car.track.heading(car.next[4]).angle_to(car.track_after.heading(car.next[5]))) < 0.3:
				break
			game.traffic._choose(car)


## How fast the story runs in this second of the film: 1 as it is, 0.4 in slow motion.
func _pace(when: float) -> float:
	return at_time(shot.get("pace", 1.0), when)


## The next picture for all.
func _go_on() -> void:
	Engine.time_scale = step / F # smoke and falling snow, which count for themselves
	AudioServer.playback_speed_scale = step / F # and everything sounds as slow as it looks
	var t := clampf(shown + F * 0.5, 0.0, _lasts - F * 0.5) # half a picture on, or a cut comes one too late when 110 sixtieths are a hair less than they should be
	var from := 0.0
	for cut: Dictionary in shot.cuts:
		if t < from + float(cut["for"]):
			if cut != _cut:
				_cut = cut
				_cut_at = from
				_was = Vector3.INF
				_begin()
				_fresh = 2
			break
		from += cut["for"]
	t = shown
	_direct_traffic()
	me.think(step, game.sim.cars)
	var car: FreeCar = game.player
	game.look_idle = 0.0
	for cue: Array in shot.get("does", []):
		if clock >= cue[0] and clock < cue[0] + step:
			if cue[1] == "slush":
				game._slush_hits(cue[2], cue[3])
			elif cue[1] == "drop": # a wheel falls into a hole, this hard
				game.player.drop = maxf(game.player.drop, cue[2])
			elif cue[1] == "blades":
				game.cabin.blades.mode = int(cue[2])
			elif cue[1] == "music": # what the stereo shows once the finger has been there: [when, "music", title, artist]
				game.cabin.press("stereo")
				_plays = cue
			elif cue[1] == "powder": # a cloud of snow into the lens: [when, "powder", [right, up, ahead of the camera], how much, how many]
				var lens: Camera3D = eye if outside else game.camera
				for k in int(cue[4]) if cue.size() > 4 else 3:
					var there := lens.global_transform * (_spot(cue[2], 0.0) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.5), randf_range(-0.6, 0.6)))
					game.spray.splash(there, (_goes if outside else Vector3(me.car.model.velocity().x, 0.0, me.car.model.velocity().y)) / 0.45, cue[3])
			else:
				game._do(cue[1])
	if _plays or _stereo:
		var face: StereoFace = game.cabin.stereo
		face.on = clock > float(_plays[0]) + 0.3 if _plays else not shot.get("silent", false)
		face.place = (_plays if _plays.size() > 3 else ["", ""] + _stereo)[3]
		face.title = (_plays if _plays.size() > 3 else ["", ""] + _stereo)[2]
	game._step(step, {"steer": car.steer, "gas": car.gas, "brake": car.brakes, "handbrake": car.handbrake, "analog": true,
		"washer": shot.get("washer", []).any(func(one: Array) -> bool: return clock >= one[0] and clock < one[1])})
	for driver in cast:
		var goes := driver.car.model.velocity()
		var yaw := atan2(-goes.x, -goes.y) if goes.length() > 2.0 else atan2(-driver.car.forward().x, -driver.car.forward().y)
		_yaw[driver] = lerp_angle(_yaw.get(driver, yaw), yaw, 1.0 - exp(-step * 5.0))
	for driver in cast:
		_dress_up(driver)
	_says.visible = _cut.has("says")
	if _says.visible: # what goes on, with the true speed and revs: a text, or [[second, text], ...]
		var text: String = ""
		for one: Array in _cut.says if _cut.says is Array else [[0.0, _cut.says]]:
			text = one[1] if t >= one[0] else text
		_says.text = "%s\n%.0f km/h, %.0f rpm" % [text, car.model.speed * 3.6, car.model.rpm]
	_fill.visible = _cut.has("fill")
	if _fill.visible:
		_fill.position = _place_of(cast[int(_cut.fill[0])]) * _spot(_cut.fill[1], t - _cut_at)
		_fill.light_energy = at_time(_cut.fill[2], t - _cut_at)
		_fill.omni_range = _cut.fill[3]
	if outside:
		_look_on(t - _cut_at)
	else:
		var swings := _swings(t - _cut_at)
		game.camera.fov = clampf(_now("lens", t - _cut_at, 84.0) * swings.z, 4.0, 130.0)
		game.camera.rotate_y(swings.x)
		game.camera.rotate_object_local(Vector3.RIGHT, swings.y)
		game.look_target = _looks(t - _cut_at)


## A camera that is torn away into the next picture, or comes to rest after it was: how far it is turned to the left and up, and how many
## times as wide the lens is. `leaves` and `comes` are {"yaw", "pitch", "lens", "for"}; tools/film/joins.mjs blurs by the same curve.
func _swings(t: float) -> Vector3:
	var by := Vector3(0.0, 0.0, 1.0)
	if _cut.has("leaves"):
		var much := pow(clampf((t - float(_cut["for"])) / float(_cut.leaves["for"]) + 1.0, 0.0, 1.25), 3.0)
		by += Vector3(deg_to_rad(_cut.leaves.yaw), deg_to_rad(_cut.leaves.pitch), float(_cut.leaves.lens) - 1.0) * much
	if _cut.has("comes"):
		var much := pow(clampf(1.0 - t / float(_cut.comes["for"]), 0.0, 1.25), 3.0)
		by += Vector3(-deg_to_rad(_cut.comes.yaw), -deg_to_rad(_cut.comes.pitch), float(_cut.comes.lens) - 1.0) * much
	return by


## Lamps that are still off, and heads that turn to somebody: `lit` and `eyes`, [[from, to, car], ...], in a car's part.
func _dress_up(driver: Stunt) -> void:
	var look: CarLook = mine if driver == me else game.looks[driver.car]
	look.lit = at_time(driver.part.get("lit", 1.0), clock)
	look.hang(driver.part.get("toy", ""))
	if driver == me and driver.part.has("lit"):
		game.more_lamps = look.lit
	var there := Vector3.INF
	for one: Array in driver.part.get("eyes", []):
		if clock >= one[0] and clock < one[1]:
			there = eye.global_position if int(one[2]) < 0 else cast[int(one[2])].car.pose(1.0).origin + Vector3.UP
	if there.is_finite() or driver == me:
		look.watch(there, step * 2.0 if driver != me else step) # the game turns it back meanwhile
	driver.car.held = clock < float(driver.part.get("held", -INF))


func _now(what: String, t: float, otherwise: float) -> float:
	return at_time(_cut.get(what, otherwise), t)


## Where the driver looks: as told, or `watch`: [[from, to, car], ...] at a car that goes past, for as long as a neck can.
func _looks(t: float) -> Vector2:
	var told := Vector2(deg_to_rad(_now("yaw", t, 0.0)), deg_to_rad(_now("pitch", t, 0.0)))
	for one: Array in _cut.get("watch", []):
		if t >= one[0] and t < one[1]:
			var there: Vector3 = game.cabin.global_transform.affine_inverse() * (cast[int(one[2])].car.pose(1.0).origin + Vector3.UP * 0.9) - game.cabin.eye_at
			told = Vector2(clampf(atan2(-there.x, -there.z), -1.2, 1.12), told.y)
	_eyes = _eyes.lerp(told, 1.0 - exp(-F * 7.0)) if _eyes.is_finite() else told
	return _eyes


func _begin() -> void:
	_eyes = Vector2.INF
	outside = _cut.from != "seat"
	_lamp.light_energy = float(_cut.get("lamp", 0.0))
	_lamp.visible = not outside and _lamp.light_energy > 0.0
	game.cabin.visible = not outside
	mine.node.visible = outside
	for bus: String in ["engine", "inside", "road"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(Volumes.bus(bus)), outside)
	_microphone()
	if outside:
		eye.make_current()
		_voices.game = ears
	else:
		game.camera.make_current()
		game.look = _looks(0.0)
		_voices.game = game
		if game.spray.plumes.has(mine):
			game.spray.plumes[mine].amount_ratio = 0.0


## An eye outside has no glass before it, and its microphone stands nearer to the cars than the lens: `near` times as near.
func _microphone() -> void:
	for player: AudioStreamPlayer3D in _voices.get_children():
		player.unit_size = 5.0 * float(_cut.get("near", 3.0)) if outside else 5.0
		player.attenuation_filter_db = -4.0 if outside else -18.0
		player.attenuation_filter_cutoff_hz = 7000.0 if outside else 2200.0


func _place_of(driver: Stunt) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _yaw[driver]), driver.car.pose(game.sim.between()).origin)


static func _spot(told: Array, t: float) -> Vector3: # each of right, up and ahead may change with time
	return Vector3(at_time(told[0], t), at_time(told[1], t), -at_time(told[2], t))


## A camera on or beside a car, or on the roadside.
func _look_on(t: float) -> void:
	var car: FreeCar = game.player
	mine.power.tick(step, car.model.rpm, {"brakes": float(car.brakes > 0.1)}, 0.1)
	mine.show_at(car.pose(game.sim.between()), 2.4 if car.brakes > 0.1 else 1.0, car.rolled, 0.0, car.model.steer)
	game.spray.follow_traffic(game._others() + [[mine, car]], car.pose(1.0).origin)
	if mine.load and outside:
		game.spray.shed(mine.node.global_transform, -mine.node.global_basis.z * car.model.speed, mine.load)
	var seen := cast[int(_cut.get("sees", 0))]
	var from: Vector3
	if _cut.from == "road": # it stands so many metres along the way, to the right and up
		var way := me.line.track
		var u := float(shot.at) + at_time(_cut.at[2], t)
		var flat := way.beside(u, at_time(_cut.at[0], t))
		from = Vector3(flat.x, game.plan.height(flat, way.level(u)) + at_time(_cut.at[1], t), flat.y)
	elif _cut.from == "round": # it goes round a car: degrees from its nose to the right, how far away and how high
		var turn := deg_to_rad(at_time(_cut.at[0], t))
		var far := at_time(_cut.at[1], t)
		from = _place_of(cast[int(_cut.get("on", 0))]) * Vector3(sin(turn) * far, at_time(_cut.at[2], t), -cos(turn) * far)
	else:
		from = _place_of(cast[int(_cut.get("on", 0))]) * _spot(_cut.at, t)
	var to := _place_of(seen) * _spot(_cut.get("to", [0, 0.6, 0]), t)
	if _cut.has("look"): # not at a car but at a place on the road, told like the camera's own
		var way := me.line.track
		var u := float(shot.at) + at_time(_cut.look[2], t)
		var flat := way.beside(u, at_time(_cut.look[0], t))
		to = Vector3(flat.x, game.plan.height(flat, way.level(u)) + at_time(_cut.look[1], t), flat.y)
	var shake: float = _cut.get("shake", 0.012)
	from += Vector3(_hand.get_noise_2d(clock * 1.7, 0.0), _hand.get_noise_2d(clock * 2.1, 40.0), 0.0) * shake
	to += Vector3(_hand.get_noise_2d(clock * 1.3, 80.0), _hand.get_noise_2d(clock * 1.9, 120.0), _hand.get_noise_2d(clock * 1.1, 160.0)) * shake * from.distance_to(to) * 0.5
	var ground: float = game.plan.height(Vector2(from.x, from.z), car.level)
	from.y = maxf(from.y, ground + 0.12)
	eye.look_at_from_position(from, to)
	eye.rotate_object_local(Vector3.BACK, deg_to_rad(_now("tilt", t, 0.0)))
	var swings := _swings(t)
	eye.rotate_y(swings.x)
	eye.rotate_object_local(Vector3.RIGHT, swings.y)
	eye.fov = clampf(_now("lens", t, 40.0) * swings.z, 2.0, 130.0)
	eye.make_current()
	_goes = (from - _was) / step if _was.is_finite() else Vector3.ZERO
	_was = from
	var flakes: ShaderMaterial = game.snow.material_override
	flakes.set_shader_parameter("camera_at", from)
	flakes.set_shader_parameter("camera_velocity", _goes)
	game.snow.position = Vector3(from.x, car.high, from.z)
	ears.player.model.x = from.x
	ears.player.model.z = from.z
	ears.looks = game.looks.duplicate()
	ears.looks[car] = mine


## Where everybody is, for whoever writes the parts.
func _tell() -> void:
	var said := PackedStringArray()
	for driver in cast:
		said.append("%.0f/%.1f m %.0f km/h %.0f°%s" % [driver.u - me.u, driver.line.track.locate(driver.car.at()).y, driver.car.model.speed * 3.6, rad_to_deg(driver.car.model.drift_angle), " HELD" if driver.car.bank.held else ""])
	for other: Traffic.Car in game.traffic.cars:
		if other.out and other.node.visible:
			var there := me.line.track.locate(other.where)
			said.append("(%s %.0f/%.1f %.0f km/h)" % [other.kind, there.x - me.line.track.locate(me.car.at()).x, there.y, other.speed * 3.6])
	print("at %.1f s%s, %.0f m along: %s" % [clock, "" if is_equal_approx(shown, clock) else " (%.2f of the film)" % shown, me.line.track.locate(me.car.at()).x - float(shot.at), "  ".join(said)])
