class_name Recorder
extends Node
## For finding out why the picture flickers or the drive stutters. It remembers the last half minute,
## picture by picture: how long each took, how bright it was, and what else happened in it. The player
## starts it with a key and presses that again after seeing something, which writes a table to
## `user://recordings`. Until then there is no recorder, and it costs nothing.

const KEPT := 30.0 # seconds
const FOLDER := "user://recordings"
const LONG := 1.5 # times the usual: a picture that took longer than this is felt
const BLINK := 1.5 # percent: more than this from one picture to the next, over most of it, is seen
const TURNS := 0.04 # share of its brightness by which a part must stand out from the pictures before and after to flicker
const DARK := 0.004 # so that nothing is divided by the black of the night
const CELLS := Vector2i(32, 18) # parts of the picture whose brightness is looked at
const LAMPS_IN := 8 # pictures in which all lamps have been counted once

## The columns of the table.
const COLUMNS := {
	"at": "seconds since the recorder was started",
	"ms": "how long this picture took, from its start to that of the next",
	"told": "ms that Godot told the game had passed",
	"script": "ms in our code",
	"sim": "ms of those for moving all cars",
	"steps": "steps of the simulation",
	"longest": "ms of the longest of them",
	"draw": "ms of the processor for drawing",
	"gpu": "ms of the graphics card, for a picture or two before",
	"lines": "drawn before upscaling",
	"exposure": "of the camera",
	"light": "how bright the picture was, 0 to 255",
	"blink": "percent that most parts of it became brighter or darker since the one before",
	"flicker": "percent of its parts that were brighter, or darker, than in both the one before and the one after",
	"omnis": "round lamps in the view",
	"spots": "lamps with a cone in the view",
	"shadows": "of those, how many throw shadows",
	"shade": "thousand triangles drawn for shadows",
	"calls": "things drawn",
	"cars": "other cars that are out",
	"tiles": "of the ground, laid anew",
	"sheets": "of snow handed to the graphics card",
	"news": "messages from the server",
	"rows": "of snow that were among them",
	"clock": "ms by which the shared clock was put right",
	"built": "ways to draw something that were made for the first time",
	"moved": "metres the eyes moved",
	"speed": "metres per second of the car",
}

static var on := false
static var wanted := false # from the first press until the game is closed, also on the next map
static var _noted := {} # what others told about this picture

var game: Node3D
var pictures: Array[Dictionary] = [] # the last ones, by COLUMNS
var _began := 0 # microseconds, of this picture
var _ours := 0 # and when the code of the game began in it
var _start := 0
var _script := 0.0
var _view := SubViewport.new()
var _light: Array[PackedFloat32Array] = [] # the cells of the two pictures before
var _before := {} # the one before
var _lamps: Array[Light3D] = []
var _part := 0
var _found := [] # [omnis, spots, shadows] of each LAMPS_IN of the lamps
var _built := 0
var _was := Vector3.ZERO


## For all who do something now and then that may take time. Does nothing while nobody records.
static func note(what: String, much := 1.0) -> void:
	if on:
		_noted[what] = _noted.get(what, 0.0) + much


## One step of the simulation, begun at that microsecond, is over.
static func stepped(from: int) -> void:
	if on:
		var ms := (Time.get_ticks_usec() - from) / 1000.0
		note("sim", ms)
		note("steps")
		_noted.longest = maxf(_noted.get("longest", 0.0), ms)


func _init(of: Node3D) -> void:
	game = of
	process_priority = -1000 # before all others: what it reads is still as the last picture had it
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	on = true
	wanted = true
	_noted.clear()
	var last := End.new()
	last.of = self
	add_child(last)
	_view.size = CELLS
	_view.disable_3d = true
	_view.use_hdr_2d = true # or it would come in steps
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var eye := ColorRect.new()
	eye.size = CELLS
	eye.material = ShaderMaterial.new()
	eye.material.shader = preload("res://shaders/recorder_eye.gdshader")
	eye.material.set_shader_parameter("picture", game.get_viewport().get_texture())
	eye.material.set_shader_parameter("cells", Vector2(CELLS))
	_view.add_child(eye)
	_start = Time.get_ticks_usec()
	_began = _start
	_built = _made()
	_was = game.camera.global_position


func _exit_tree() -> void:
	on = false


## Comes last in every picture, when all our code has run.
class End:
	extends Node
	var of: Recorder

	func _init() -> void:
		process_priority = 1000
		process_mode = PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		of._script = (Time.get_ticks_usec() - of._ours) / 1000.0


## The picture before is done: write down how it was.
func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var one := {}
	for what: String in COLUMNS:
		one[what] = _noted.get(what, 0.0)
	one.at = (_began - _start) / 1e6
	one.ms = (now - _began) / 1000.0
	one.script = _script
	one.steps = roundf(one.steps)
	for view: RID in game.cabin.views():
		one.draw += RenderingServer.viewport_get_measured_render_time_cpu(view)
		one.gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
	one.draw += RenderingServer.get_frame_setup_time_cpu()
	var view := game.get_viewport()
	one.lines = roundf(view.get_visible_rect().size.y * view.scaling_3d_scale)
	one.exposure = game.env.tonemap_exposure
	one.light = NAN # comes later, see _seen()
	one.blink = NAN
	one.flicker = NAN
	_count_lamps(one)
	one.shade = RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000.0
	one.calls = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	one.cars = game._others().size()
	var made := _made()
	one.built = made - _built
	_built = made
	var eyes: Vector3 = game.camera.global_position
	one.moved = eyes.distance_to(_was)
	_was = eyes
	one.speed = game.speed
	pictures.append(one)
	while pictures[0].at < one.at - KEPT:
		pictures.pop_front()
	_look()
	_noted.clear()
	_noted.told = delta * 1000.0
	_began = now
	_ours = Time.get_ticks_usec()


## So many pipelines the graphics card has been given until now.
static func _made() -> int:
	var sum := 0
	for sort in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		sum += int(Performance.get_monitor(sort))
	return sum


## All lamps would take a millisecond, so each picture looks at a part of them.
func _count_lamps(one: Dictionary) -> void:
	if _part % (LAMPS_IN * 60) == 0: # cars come and go
		_lamps.assign(get_tree().root.find_children("*", "Light3D", true, false).filter(func(lamp: Light3D) -> bool: return lamp.get_viewport() == get_viewport()))
		_found.resize(LAMPS_IN)
	var planes: Array[Plane] = game.camera.get_frustum()
	var eyes: Vector3 = game.camera.global_position
	var sum := [0, 0, 0]
	for i in range(_part % LAMPS_IN, _lamps.size(), LAMPS_IN):
		var lamp := _lamps[i]
		if not is_instance_valid(lamp) or not lamp.is_visible_in_tree() or lamp.light_energy <= 0.0:
			continue
		var at := lamp.global_position
		var far := at.distance_to(eyes)
		if lamp.distance_fade_enabled and far > lamp.distance_fade_begin + lamp.distance_fade_length:
			continue
		var reach := (lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range
		if planes.any(func(plane: Plane) -> bool: return plane.distance_to(at) > reach):
			continue
		sum[0 if lamp is OmniLight3D else 1] += 1
		if lamp.shadow_enabled and (not lamp.distance_fade_enabled or far < lamp.distance_fade_shadow + lamp.distance_fade_length):
			sum[2] += 1
	_found[_part % LAMPS_IN] = sum
	_part += 1
	for k in 3:
		var all := 0
		for some: Variant in _found:
			all += some[k] if some else 0
		one[["omnis", "spots", "shadows"][k]] = all


# --- How bright it was ------------------------------------------------------------------

## The graphics card hands the small picture over when it is done, so nobody has to wait for it.
## It was drawn before the large one, and so shows that of one picture earlier.
func _look() -> void:
	var card := RenderingServer.get_rendering_device()
	if not card or pictures.size() < 2:
		return
	var texture := RenderingServer.texture_get_rd_texture(_view.get_texture().get_rid())
	if texture.is_valid():
		card.texture_get_data_async(texture, 0, _seen.bind(pictures[-2]))


func _seen(data: PackedByteArray, one: Dictionary) -> void:
	if data.size() != CELLS.x * CELLS.y * 8:
		return
	var image := Image.create_from_data(CELLS.x, CELLS.y, false, Image.FORMAT_RGBAH, data)
	image.convert(Image.FORMAT_RF)
	var cells := image.get_data().to_float32_array()
	var sum := 0.0
	for cell in cells:
		sum += cell
	one.light = sum / cells.size() * 255.0
	if _light.size() == 2:
		var changes := PackedFloat32Array()
		var turned := 0
		for i in cells.size():
			var was := _light[1][i]
			changes.append((cells[i] - was) / (was + DARK))
			turned += int(minf(was - cells[i], was - _light[0][i]) > (was + DARK) * TURNS or minf(cells[i] - was, _light[0][i] - was) > (was + DARK) * TURNS)
		changes.sort()
		one.blink = changes[changes.size() / 2] * 100.0
		_before.flicker = 100.0 * turned / cells.size()
		_light.remove_at(0)
	_light.append(cells)
	_before = one


# --- What came of it --------------------------------------------------------------------

## The pictures kept, in numbers.
func summary() -> Dictionary:
	return sum_up(pictures)


static func sum_up(of: Array[Dictionary]) -> Dictionary:
	var times: Array = of.map(func(one: Dictionary) -> float: return one.ms)
	times.sort()
	var usual: float = times[times.size() / 2] if times else 0.0
	var total := 0.0
	for ms: float in times:
		total += ms
	var blinks: Array = of.map(func(one: Dictionary) -> float: return absf(one.blink)).filter(func(by: float) -> bool: return by > BLINK)
	return {
		"pictures": times.size(),
		"fps": 1000.0 * times.size() / maxf(total, 0.001),
		"usual": usual,
		"long": times.filter(func(ms: float) -> bool: return ms > usual * LONG).size(),
		"longest": times[-1] if times else 0.0,
		"blinks": blinks.size(),
		"strongest": blinks.max() if blinks else 0.0,
	}


static func in_words(sum: Dictionary) -> String:
	return "%.0f pictures a second, %d of %d took too long (longest %.0f ms), %d blinked (strongest %.0f%%)" % [sum.fps, sum.long, sum.pictures, sum.longest, sum.blinks, sum.strongest]


## Writes the table and returns where it is, or nothing if that failed.
func save(path := "") -> String:
	if path.is_empty():
		DirAccess.make_dir_recursive_absolute(FOLDER)
		path = "%s/%s %s.csv" % [FOLDER, Time.get_datetime_string_from_system().replace(":", "-").replace("T", " "), game.plan.map.id]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return ""
	file.store_line("# %s, %s, window %s, screen %.0f Hz, v-sync %d, %s" % [game.plan.map.id, "with others" if game.online else "alone", DisplayServer.window_get_size(), DisplayServer.screen_get_refresh_rate(), DisplayServer.window_get_vsync_mode(), RenderingServer.get_video_adapter_name()])
	file.store_line("# " + in_words(summary()))
	for what: String in COLUMNS:
		file.store_line("# %s: %s" % [what, COLUMNS[what]])
	file.store_line(",".join(COLUMNS.keys()))
	for one in pictures:
		file.store_line(",".join(COLUMNS.keys().map(func(what: String) -> String: return "" if is_nan(one[what]) else String.num(one[what], 3))))
	return ProjectSettings.globalize_path(path)
