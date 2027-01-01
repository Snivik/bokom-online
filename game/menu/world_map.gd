class_name WorldMap
extends CanvasLayer
## The way from one map to another. The eye leaves the car and climbs until only the lamps are left; then it goes on over a
## drawn map made of the same lamps, until all maps lie below. There you pick one, it loads, and the eye comes down to
## the car again. It also tells how many people are on each map, and whoever begins to play begins here.
##
## It lives beside the game, so it goes on while the scene starts afresh with another map. `game` is the one below it.
##
## A view is what lies in the middle of the window, as a place on the world map, and how much of that world fits into it
## from top to bottom (`span`). Every span is also a height above the car, as if seen through the lens of the camera in the
## car. Below HIGH metres one sees the real town, above that the drawing, which is just as large there.

enum {UP, CHOOSE, OVER, LOADS, DOWN, OFF}

const LENS := 54.0 # degrees, upright, like the camera in the car
const LOW := 2.5 # metres above the car where the flight begins
const HIGH := [85.0, 235.0] # metres between which the town becomes the drawing
const TALL := 900.0 # units of the world map from top to bottom when all of it is seen
const CLIMBS := 5.2 # seconds from the car to there
const FALLS := 4.4
const CROSSES := 1.6 # to the map that was picked
const WARMS := 24 # pictures of the new town that nobody sees: the graphics card gets ready for it

signal landed

var game: Node3D
var state := UP
var sections: Array[WorldSection] = []
var chosen: WorldSection
var home: WorldSection # where the car is
var flew := false # out of the car, so one can also go back there
var to_menu := false # one only changes the map in the main menu
var on_pick := Callable() # takes the id of a map
var on_back := Callable() # if somebody goes back down without having picked another one
var title := "WHERE TO"
var said := "" # in place of the words below: what one waits for, or why it does not work
var looks_at: Link # a server that one only looks at so far
var eye: Camera3D
var mine: CarLook # our own car, as others see it
var _all := Control.new()
var _ground := Control.new()
var _front := Control.new()
var _glow: GradientTexture2D
var _t := 0.0 # seconds in this state
var _hurry := 1.0
var _from := {}
var _to := {}
var _now := {} # the view
var _cover := 0.0 # how much of the drawing is there
var _dark := 0.0 # for the blink between the seat and the eye outside
var _words := 0.0 # how clearly names and numbers stand there
var _clock := 0.0
var _shown := 0.0 # how far the loading is, as the line shows it
var _asked := false # for the other map
var _warm := 0
var _asks := 0.0
var _flakes: Array[Vector3] = [] # x and y from 0 to 1, and how near
var _wind := AudioStreamPlayer.new()
var _spots := {} # WorldSection -> where the mouse finds it, in pixels


static func of(tree: SceneTree) -> WorldMap:
	return tree.root.get_node_or_null("WorldMap") as WorldMap


## Leave the game for the world map. `flies`: the eye climbs out of the car; otherwise the map simply appears.
static func open(on: Node3D, flies: bool, pick_: Callable) -> WorldMap:
	var made := WorldMap.new()
	made.name = "WorldMap"
	made.game = on
	made.flew = flies
	made.on_pick = pick_
	on.get_tree().root.add_child(made)
	made._begin()
	return made


func _init() -> void:
	layer = 60
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	for one: Control in [_all, _ground, _front]:
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_all)
	_all.add_child(_ground)
	var loose: Array[WorldSection] = []
	for id in GameMap.ids():
		var one := WorldSection.new(id)
		sections.append(one)
		_all.add_child(one)
		if one.about.get("world") is Dictionary:
			one.at = GameMap.spot(one.about.world.at)
			one.wide = float(one.about.world.wide)
		else:
			loose.append(one)
	for i in loose.size(): # maps that do not say where they are, such as a friend's: in a row along the lower edge
		loose[i].wide = 150.0 / maxf(loose[i].box.size.x, loose[i].box.size.y)
		loose[i].at = Vector2((i - (loose.size() - 1) * 0.5) * 210.0, 330.0)
	_all.add_child(_front)
	_ground.draw.connect(_paint_ground)
	_front.draw.connect(_paint_front)
	_glow = GradientTexture2D.new()
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	for i in 150:
		_flakes.append(Vector3(randf(), randf(), randf_range(0.25, 1.0)))
	_wind.stream = _noise()
	_wind.volume_db = -80.0
	add_child(_wind)


func _begin() -> void:
	for one in sections:
		if one.id == game.plan.map.id:
			home = one
	chosen = home
	_hide_game(true)
	_count()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if flew:
		_step_out()
		_dark = 1.0
		_go(UP, _above(), _world())
	else:
		_go(CHOOSE, _world(), _world())
	_wind.play()
	_show()


## Somebody left by a road that leads to that map.
func point_to(map: String) -> void:
	for one in sections:
		if one.id == map and one.open:
			chosen = one


## Look at a server before joining it: how many are on which map comes from there.
func look_at_server(address: String, port: int, at_map: String) -> void:
	said = "Calling"
	for one in sections:
		one.open = false
		if one.id == at_map:
			chosen = one
	looks_at = Link.new()
	looks_at.message.connect(func(_who: int, packet: PackedByteArray) -> void:
		if packet[0] == Wire.ROOMS:
			var told := Wire.heard(packet)
			if Wire.line(told.get("name"), 40):
				title = Wire.line(told.name, 40)
			if said == "Calling" or said == SILENT:
				said = ""
			_take(Online.read_rooms(told.get("rooms"))))
	looks_at.call_up(address, port)


const SILENT := "The server does not answer"


# --- Who is where -------------------------------------------------------------------

func _count() -> void:
	if not looks_at:
		_take(game.places_to_go())


func _take(rooms: Array) -> void:
	for one in sections:
		var there := rooms.filter(func(room: Dictionary) -> bool: return room.map == one.id)
		one.open = not there.is_empty()
		one.players = int(there[0].players) if there else 0
	if chosen and not chosen.open:
		chosen = null
	if not chosen:
		for one in sections:
			if one.open and (not chosen or one.players > chosen.players):
				chosen = one


# --- The views ----------------------------------------------------------------------

## How much of the world map fits into the window from a height above the car, and the other way round.
func _span(high: float) -> float:
	return high * 2.0 * tan(deg_to_rad(LENS) * 0.5) * home.wide


func _high() -> float:
	return _now.span / (2.0 * tan(deg_to_rad(LENS) * 0.5) * home.wide)


static func _world() -> Dictionary:
	return {"middle": Vector2(12.0, 0.0), "span": TALL * 1.05}


## Right above the car.
func _above() -> Dictionary:
	return {"middle": home.on_world(game.player.at()), "span": _span(LOW)}


func _over(one: WorldSection) -> Dictionary:
	return {"middle": one.at.lerp(one.on_world(one.start), 0.3), "span": clampf(maxf(one.world_box().size.y, one.world_box().size.x / 1.5) * 1.15, TALL * 0.2, TALL * 0.7)}


func _go(into: int, from: Dictionary, to: Dictionary) -> void:
	state = into
	_t = 0.0
	_hurry = 1.0
	_from = from.duplicate()
	_to = to.duplicate()
	_now = from.duplicate()


## Between two views. What both show at the same spot of the window stays there, so the eye makes for it in a straight line.
static func between(a: Dictionary, b: Dictionary, share: float) -> Dictionary:
	var from: float = a.span
	var to: float = b.span
	var span := exp(lerpf(log(from), log(to), share))
	var part := share if absf(from / to - 1.0) < 0.01 else (span - from) / (to - from)
	return {"middle": (a.middle as Vector2).lerp(b.middle, part), "span": span}


## The same, where one of the two is right above the car: as long as the real town is seen, the eye has to stay over it.
func _climb(car: Dictionary, wide: Dictionary, share: float) -> Dictionary:
	var span := exp(lerpf(log(car.span), log(wide.span), share))
	var leaves := log(_span(HIGH[1]))
	var gone := smoothstep(leaves, maxf(log(wide.span), leaves + 0.1), log(span)) # so much of the way to the middle of the other, as the window shows it
	return {"middle": (car.middle as Vector2).lerp(wide.middle, gone * span / wide.span), "span": span}


## From places on the world map to pixels.
func _view() -> Transform2D:
	var by: float = _all.size.y / _now.span
	return Transform2D(0.0, Vector2.ONE * by, 0.0, _all.size * 0.5 - (_now.middle as Vector2) * by)


# --- The game below -----------------------------------------------------------------

func _hide_game(hide: bool) -> void:
	game.aloft = hide
	game.hud.visible = not hide
	game.hud.process_mode = PROCESS_MODE_DISABLED if hide else PROCESS_MODE_INHERIT
	game.menu.visible = not hide


## The eye leaves the seat: the car is seen from outside now.
func _step_out() -> void:
	eye = Camera3D.new()
	game.add_child(eye)
	eye.fov = LENS
	eye.near = 0.2
	eye.far = 900.0
	mine = CarLook.new(game.town, game, game.car_id, CarKit.PAINTS[Online.paint_of(Wire.line(game.records.remembered("name", "")))], 0.4, game._beam_pattern())
	game.cabin.visible = false
	eye.make_current()


func _step_in() -> void:
	game.cabin.visible = true
	game.camera.make_current()
	if mine:
		mine.node.queue_free()
		mine = null
	eye.queue_free()


## Where the eye is while the real town is seen: behind the car at first, as if somebody had run after it, and soon above
## it, north up, as maps are.
func _look(high: float) -> void:
	if not mine or not game.ready_to_play:
		return
	var car: FreeCar = game.player
	var pose := car.pose(game.sim.between())
	mine.show_at(pose, 2.4 if car.brakes > 0.1 or car.held else 1.0, car.rolled, 0.0, car.model.steer)
	var over := smoothstep(log(LOW), log(46.0), log(high)) # how much it looks straight down
	var turned := smoothstep(log(6.0), log(HIGH[0]), log(high))
	var heading := pose.basis.get_euler().y
	var yaw := lerp_angle(heading, 0.0, turned)
	var back := Vector3(sin(heading), 0.0, cos(heading))
	eye.basis = Basis.from_euler(Vector3(-atan2(high - 0.9, 12.5 * (1.0 - over)), yaw, 0.0))
	eye.position = pose.origin + Vector3.UP * high + back * 7.5 * (1.0 - over)
	var flakes: ShaderMaterial = game.snow.material_override
	flakes.set_shader_parameter("camera_at", eye.position)
	flakes.set_shader_parameter("camera_velocity", Vector3.ZERO)
	flakes.set_shader_parameter("cabin_inverse", Transform3D(Basis(), Vector3(0, 9999, 0)))
	game.snow.position = Vector3(eye.position.x, pose.origin.y if high < 20.0 else eye.position.y - 20.0, eye.position.z)
	game.town.follow(pose.origin)


# --- What happens -------------------------------------------------------------------

func _process(delta: float) -> void:
	step(minf(delta, 1.0 / 20.0)) # a picture that took long is no reason to jump


func step(delta: float) -> void:
	if not is_instance_valid(game) and state != LOADS: # the game is closing
		_end()
		return
	_clock += delta
	_t += delta * _hurry
	_dark = move_toward(_dark, 0.0, delta * 3.2)
	_ask(delta)
	match state:
		UP:
			_now = _climb(_above(), _to, _eased(_t / CLIMBS))
			_cover = _drawn(_high())
			_look(_high())
			if _t >= CLIMBS:
				_go(CHOOSE, _to, _to)
		CHOOSE:
			_cover = move_toward(_cover, 1.0, delta * 2.5)
			_now.middle = (_now.middle as Vector2).lerp(chosen.at * 0.07 if chosen else Vector2.ZERO, 1.0 - exp(-delta * 2.5)) # it leans over to what is chosen
		OVER:
			_now = between(_from, _to, _eased(_t / CROSSES))
			if _t >= CROSSES:
				_go(LOADS, _to, _to)
		LOADS:
			_load(delta)
		DOWN:
			_now = _climb(_above(), _from, 1.0 - _eased(_t / FALLS))
			_cover = _drawn(_high())
			_look(_high())
			if _t > FALLS - 0.25:
				_dark = clampf((_t - FALLS + 0.25) / 0.2, 0.0, 1.0)
			if _t >= FALLS:
				_land()
				return
		OFF:
			_cover = move_toward(_cover, 0.0, delta * 3.0)
			if _cover <= 0.0:
				_end()
				return
	_words = move_toward(_words, 1.0 if state == CHOOSE and _cover >= 1.0 else 0.0, delta * 3.5)
	for one in sections:
		one.bright = lerpf(one.bright, 0.45 if one != chosen or state == UP else 1.0, 1.0 - exp(-delta * 7.0))
	_sound()
	_show()


## Gently off and gently to a stop.
static func _eased(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func _drawn(high: float) -> float:
	return smoothstep(log(HIGH[0]), log(HIGH[1]), log(high))


func _show() -> void:
	_ground.modulate.a = _cover
	_ground.visible = _cover > 0.0
	var view := _view()
	for one in sections:
		one.visible = _cover > 0.0
		if one.visible:
			one.put(view)
			one.modulate.a *= _cover
	_ground.queue_redraw()
	_front.queue_redraw()
	get_viewport().disable_3d = _cover >= 1.0 and state in [CHOOSE, OVER] # nobody sees it then


## Every second: who is where.
func _ask(delta: float) -> void:
	_asks -= delta
	if looks_at:
		looks_at.poll(delta)
	if _asks > 0.0:
		return
	_asks = 1.0
	if looks_at:
		if looks_at.way:
			looks_at.tell(1, PackedByteArray([Wire.ASK_ROOMS]), true)
		if said == "Calling" and _clock > 10.0:
			said = SILENT
	elif state in [UP, CHOOSE]:
		_count()


## Go to the chosen map.
func pick() -> void:
	if state != CHOOSE or not chosen or not chosen.open:
		return
	if chosen == home and (flew or to_menu) and not looks_at: # that is where one is
		back()
		return
	_hang_up()
	_asked = false
	_warm = 0
	if chosen == home: # nothing to load, so nothing to look at meanwhile
		_go(LOADS, _now, _now)
	else:
		_go(OVER, _now, _over(chosen))


## Down again to where one came from, or back to the menu.
func back() -> void:
	if state != CHOOSE:
		return
	_hang_up()
	said = ""
	if on_back.is_valid():
		on_back.call()
	if flew:
		chosen = home
		_come_down()
	else:
		_give_back()


func _hang_up() -> void:
	if looks_at:
		looks_at.hang_up()
		looks_at = null


func _load(delta: float) -> void:
	if not _asked:
		if _t > 0.1: # the last picture of the way has been drawn
			_asked = true
			_shown = 0.0
			game.aloft = false
			on_pick.call(chosen.id) # may start the scene afresh
		return
	if not is_instance_valid(game) or not game.is_inside_tree():
		game = get_tree().current_scene as Node3D
		if not game:
			return
	game.hud.visible = false
	game.menu.visible = false
	_shown = maxf(_shown, lerpf(_shown, 1.0 if game.ready_to_play else game.menu.loaded_so_far(), 1.0 - exp(-delta * 6.0)))
	if not game.ready_to_play:
		return
	if game.in_menu and not to_menu:
		if game.online: # it calls the server
			said = "Calling"
			return
		_give_back() # it came to nothing, and the menu says why
		return
	said = ""
	if _warm == 0:
		home = chosen
		_hide_game(true)
		_step_out()
	_warm += 1
	_look([LOW, 9.0, 30.0, 110.0, 220.0][_warm % 5])
	if _warm > WARMS:
		_go(DOWN, _now, _above())


func _come_down() -> void:
	_step_out()
	_go(DOWN, _now, _above())


## The drawing fades away, and what the game shows by itself is there.
func _give_back() -> void:
	_hide_game(false)
	state = OFF


func _land() -> void:
	_step_in()
	_hide_game(false)
	if not to_menu:
		game.touch_down()
	game.menu.blink()
	_end()
	landed.emit()


func _end() -> void:
	Volumes.fade(1.0)
	get_viewport().disable_3d = false
	name = "WorldMap gone" # another one may be opened at once
	queue_free()
	set_process(false)


# --- Keys and mouse ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	Actions.notice(event)
	if state == OFF:
		return
	if state != CHOOSE:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			_hurry = 2.2
	elif event is InputEventMouseMotion:
		if event.relative:
			_point_at(event.position)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _point_at(event.position):
			pick()
	elif event.is_action_pressed("ui_accept"):
		pick()
	elif event.is_action_pressed("ui_cancel"):
		back()
	else:
		for way: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if event.is_action_pressed(way[0]):
				_turn_to(way[1])
	if not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _point_at(place: Vector2) -> bool:
	for one: WorldSection in _spots:
		if one.open and (_spots[one] as Rect2).has_point(place):
			chosen = one
			return true
	return false


## The nearest map that way.
func _turn_to(way: Vector2) -> void:
	var best: WorldSection = null
	var least := INF
	for one in sections:
		if one.open and one != chosen:
			var to := one.at - (chosen.at if chosen else Vector2.ZERO)
			var ahead := to.dot(way)
			var costs := ahead + absf(to.dot(way.orthogonal())) * 1.5
			if ahead > 20.0 and costs < least:
				least = costs
				best = one
	if best:
		chosen = best


# --- The sound ------------------------------------------------------------------------

## The street is left behind, and the wind comes: as fast as one rises or falls.
func _sound() -> void:
	var goes := _cover if flew or state == DOWN else 1.0
	var high := clampf(log(maxf(_high(), 1.0)) / log(HIGH[1]), 0.0, 1.0)
	if state in [UP, DOWN]:
		Volumes.fade(1.0 - high)
		var share := clampf(_t / (CLIMBS if state == UP else FALLS), 0.0, 1.0)
		goes = sin(share * PI)
		_wind.volume_db = linear_to_db(maxf(goes * 0.5, 0.02))
		_wind.pitch_scale = 0.7 + goes * 0.7
	else:
		Volumes.fade(0.0 if _cover >= 1.0 and state != OFF else 1.0 - goes)
		_wind.volume_db = lerpf(_wind.volume_db, linear_to_db(0.05 if state != OFF else 0.001), 0.06)
		_wind.pitch_scale = lerpf(_wind.pitch_scale, 0.7, 0.06)


## Two seconds of wind that join up with themselves.
static func _noise() -> AudioStreamWAV:
	const RATE := 22050
	var n := RATE * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var slow := 0.0
	var slower := 0.0
	var made := PackedFloat32Array()
	for i in n + RATE / 4:
		slow += (dice.randf_range(-1.0, 1.0) - slow) * 0.11
		slower += (slow - slower) * 0.09
		made.append((slow - slower * 0.6) * 1.9)
	for i in n:
		var v := made[i]
		if i < RATE / 4: # its end runs into its beginning
			v = lerpf(made[n + i], v, i / (RATE / 4.0))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = data
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = n
	return wave


# --- The picture ----------------------------------------------------------------------

func _paint_ground() -> void:
	var size := _ground.size
	_ground.draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.009, 0.014))
	var view := _view()
	for one in sections: # the sky glows above a town
		var box := view * one.world_box().grow(110.0)
		_ground.draw_texture_rect(_glow, box, false, Color(0.9, 0.48, 0.18, (0.06 + 0.17 * one.bright) * (1.0 if one.open else 0.3)))
	for line: Array in _highways():
		_paint_highway(view, line[0], line[1])


## The big roads between the maps, and those that only lead away: [points on the world map, does somewhere lie at the end].
func _highways() -> Array:
	if not _ways.is_empty():
		return _ways
	for one in sections:
		for exit: Dictionary in one.about.get("exits", []):
			var from := one.on_world(GameMap.spot(exit.at))
			var out := GameMap.spot(exit.facing).normalized()
			var to: WorldSection = null
			var into := {}
			for other in sections:
				for theirs: Dictionary in other.about.get("exits", []):
					if exit.get("to") == other.id and theirs.get("to") == one.id:
						to = other
						into = theirs
			if to and sections.find(to) < sections.find(one):
				continue # drawn from the other end
			var curve := Curve2D.new()
			if to:
				var end := to.on_world(GameMap.spot(into.at))
				var far := from.distance_to(end) * 0.4
				curve.add_point(from, Vector2.ZERO, out * far)
				curve.add_point(end, GameMap.spot(into.facing).normalized() * far)
			else:
				curve.add_point(from, Vector2.ZERO, out * 90.0)
				curve.add_point(from + out * 230.0 + out.orthogonal() * 26.0, -out * 70.0)
			_ways.append([curve.tessellate_even_length(5, 9.0), to != null])
	return _ways


var _ways := []


func _paint_highway(view: Transform2D, points: PackedVector2Array, leads: bool) -> void:
	var by := view.get_scale().x
	var n := points.size()
	for i in n - 1:
		var left := 1.0 if leads else 1.0 - float(i) / n
		_ground.draw_line(view * points[i], view * points[i + 1], Color(WorldSection.ROAD, 0.55 * left), maxf(1.6, 2.2 * by))
		_ground.draw_texture_rect(_glow, Rect2(view * points[i] - Vector2.ONE * 4.5 * by, Vector2.ONE * 9.0 * by), false, Color(WorldSection.WARM, 0.55 * left))
	# Somebody is always on the way: white lamps come, red ones go.
	for k in 4:
		var u := fposmod(_clock * 0.022 * (1.0 if k % 2 else -1.0) + k * 0.27, 1.0) * (n - 1)
		var i := mini(int(u), n - 2)
		var there := view * points[i].lerp(points[i + 1], u - i) + (points[i + 1] - points[i]).normalized().orthogonal() * (1.6 if k % 2 else -1.6) * by
		_ground.draw_circle(there, maxf(1.1, 1.0 * by), Color(1.0, 0.25, 0.15) if k % 2 else Color(1.0, 0.95, 0.85))


func _paint_front() -> void:
	var size := _front.size
	var by := size.y / TALL
	var view := _view()
	_spots.clear()
	var near := clampf(_cover * 1.5 - 0.5, 0.0, 1.0)
	for one in sections:
		if not one.open or near <= 0.0:
			continue
		for fire in one.fires:
			var at := view * one.on_world(fire)
			var flicker := 0.75 + 0.25 * sin(_clock * 9.0 + fire.x) * sin(_clock * 5.3 + fire.y)
			_front.draw_texture_rect(_glow, Rect2(at - Vector2.ONE * 9.0 * by, Vector2.ONE * 18.0 * by), false, Color(1.0, 0.30, 0.06, 0.85 * near * flicker))
			_front.draw_circle(at, 1.7 * by, Color(1.0, 0.80, 0.45, near))
	if home and flew and near > 0.0 and is_instance_valid(game) and state != LOADS:
		_paint_car(view * home.on_world(game.player.at()), game.player.forward(), 7.5 * by, Color(Look.PALE, near))
	for flake in _flakes: # it snows up here as well
		var fall := fposmod(flake.y + _clock * 0.03 * (0.4 + flake.z), 1.0)
		var drift := fposmod(flake.x + _clock * 0.008 * flake.z + sin(_clock * 0.4 + flake.y * 20.0) * 0.004, 1.0)
		_front.draw_circle(Vector2(drift * size.x, fall * size.y), (0.6 + 1.1 * flake.z) * by, Color(1, 1, 1, 0.42 * flake.z * _cover))
	if _words > 0.0:
		_paint_words(view, by)
	if state == LOADS and _asked and not game_is_there():
		_paint_loading(size, by)
	elif said and _cover > 0.0:
		Look.write(_front, Vector2(size.x * 0.5, size.y - 60.0 * by), said, int(26 * by), Color(Look.LAMP, _cover), 0.5)
	if _dark > 0.0:
		_front.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _dark))


func game_is_there() -> bool:
	return is_instance_valid(game) and game.is_inside_tree() and game.ready_to_play


func _paint_car(at: Vector2, forward: Vector2, size: float, colour: Color) -> void:
	var r := Track.right_of(forward)
	_front.draw_circle(at, size * 1.7, Color(Look.NIGHT, 0.6 * colour.a))
	_front.draw_colored_polygon(PackedVector2Array([at + forward * size, at + r * size * 0.65 - forward * size * 0.7, at - forward * size * 0.35, at - r * size * 0.65 - forward * size * 0.7]), colour)


func _paint_loading(size: Vector2, by: float) -> void:
	var left := size.x * 0.5 - 220.0 * by
	Look.write(_front, Vector2(size.x * 0.5, size.y - 78.0 * by), chosen.about.get("name", chosen.id), int(40 * by), Look.PALE, 0.5, true)
	_front.draw_rect(Rect2(left, size.y - 52.0 * by, 440.0 * by, 3.0 * by), Color(1, 1, 1, 0.15))
	_front.draw_rect(Rect2(left, size.y - 52.0 * by, 440.0 * by * _shown, 3.0 * by), Look.LAMP)


func _paint_words(view: Transform2D, by: float) -> void:
	var size := _front.size
	Look.write(_front, Vector2(60, 92) * by, title, int(64 * by), Color(Look.PALE, _words), 0.0, true)
	for one in sections:
		var box := view * one.world_box()
		var on := one == chosen
		var at := Vector2(box.get_center().x, box.end.y + 40.0 * by)
		var fades := _words * (1.0 if one.open else 0.35)
		var wide := Look.write(_front, at, one.about.get("name", one.id), int((34 if on else 27) * by), Color(Look.LAMP if on else Look.PALE, fades), 0.5, true)
		Look.write(_front, at + Vector2(0, 26.0 * by), _who(one), int(19 * by), Color(Look.PALE, fades * (0.95 if one.players else 0.55)), 0.5)
		_spots[one] = box.grow(10.0 * by).merge(Rect2(at - Vector2(wide * 0.5, 34.0 * by), Vector2(wide, 66.0 * by)))
	if chosen and not said:
		Look.write(_front, Vector2(size.x * 0.5, size.y - 58.0 * by), chosen.about.get("about", ""), int(21 * by), Color(Look.PALE, _words * 0.9), 0.5)
	Look.write(_front, Vector2(size.x * 0.5, size.y - 26.0 * by), "%s: drive here     %s: back" % (["A", "B"] if Actions.pad_last else ["Enter", "Esc"]), int(18 * by), Color(Look.DIM, Look.DIM.a * _words), 0.5)


func _who(one: WorldSection) -> String:
	if not one.open:
		return "not on this server"
	var others := one.players
	if one == home and flew:
		others -= 1
		return "you are here" if others < 1 else "you and %d more" % others
	if looks_at or others > 0:
		return "nobody there" if others == 0 else "1 on the road" if others == 1 else "%d on the road" % others
	return ""
