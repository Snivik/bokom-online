class_name SnowView
extends Node
## Hands the living snow to the ground shader: two pictures of all roads from above, a sharp one of
## what is near and a coarse one as far as one sees. They are drawn from strips along the roads,
## so that the snow keeps its tracks in every bend, and only again when something has changed.

const NEAR := Vector2(2048, 256) # pixels, metres
const FAR := Vector2(1024, 896)
const OFTEN := 0.1 # seconds between two drawings when only the snow has changed
const MOST := 3 # sheets handed over in one frame
const BEYOND := 11.0 # metres that a strip reaches out into a junction, fading away

var snow: Snow
var materials: Array[ShaderMaterial] = []
var _rows: Texture2DArray
var _near: SubViewport
var _far: SubViewport
var _at := {} # SubViewport -> the middle of its picture
var _due := 0.0
var _stale := true


func _init(of: Snow, for_materials: Array[ShaderMaterial]) -> void:
	snow = of
	materials = for_materials
	var sheets: Array[Image] = []
	for i in ceili(snow.usual.sorts.size() / float(Snow.SHEET)):
		sheets.append(_sheet(i))
	snow.changed.clear()
	_rows = Texture2DArray.new()
	_rows.create_from_images(sheets)
	_near = _viewport(NEAR)
	_far = _viewport(FAR)
	_far.world_2d = _near.world_2d
	var strips := MeshInstance2D.new()
	strips.mesh = _strips()
	strips.material = ShaderMaterial.new()
	strips.material.shader = preload("res://shaders/snow_rows.gdshader")
	strips.material.set_shader_parameter("rows", _rows)
	_near.add_child(strips)


func _viewport(wide: Vector2) -> SubViewport:
	var made := SubViewport.new()
	made.size = Vector2i.ONE * int(wide.x)
	made.disable_3d = true
	made.transparent_bg = true
	made.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(made)
	_at[made] = Vector2.INF
	return made


func _ready() -> void:
	for material in materials:
		material.set_shader_parameter("snow_near", _near.get_texture())
		material.set_shader_parameter("snow_far", _far.get_texture())


## The rows of one sheet, and the first of the next so that nothing breaks between them.
func _sheet(i: int) -> Image:
	var data := PackedByteArray()
	var last := snow.usual.sorts.size() - 1
	for row in range(i * Snow.SHEET, (i + 1) * Snow.SHEET + 1):
		data.append_array(snow.line(mini(row, last)))
	return Image.create_from_data(Snow.ACROSS, Snow.SHEET + 1, false, Image.FORMAT_RGBA8, data)


## All roads as flat strips, the narrow ones first, since the wider one has the ground where two cross.
func _strips() -> ArrayMesh:
	var points := PackedVector3Array()
	var places := PackedVector2Array() # across the strip, and sheet * 1024 + row on it
	var shown := PackedColorArray()
	var order := PackedInt32Array()
	var roads := range(snow.plan.roads.size())
	roads.sort_custom(func(a: int, b: int) -> bool: return snow.goes_over(b, a))
	for r: int in roads:
		var road := snow.plan.roads[r]
		var track := road.track
		var many := snow.usual.rows[r]
		var line: Array[Array] = [] # [middle, to its right edge, row, how much of it shows]
		for i in many + int(track.closed):
			line.append([track.points[i], Track.right_of(track.heading(i * track.step)) * snow.usual.wide[r] * 0.5, snow.usual.first[r] + mini(i, many - 1), 1.0])
		for end in 2:
			var tip := 0.0 if end == 0 else track.length
			if not track.closed and road.stops.any(func(stop: Array) -> bool: return absf(stop[0] - tip) < 1.0):
				var last: Array = line[0] if end == 0 else line[-1]
				var out := track.heading(tip) * (-1.0 if end == 0 else 1.0)
				line.insert(0 if end == 0 else line.size(), [last[0] + out * BEYOND, last[1], last[2], 0.0])
		for i in line.size() - 1:
			var u: float = (line[i][2] - snow.usual.first[r]) * track.step
			if road.is_low(u) or road.is_low(u + track.step):
				continue
			var sheet: int = line[i][2] / Snow.SHEET
			for part: Array in [line[i], line[i + 1]]:
				for side: float in [-1.0, 0.0, 1.0]:
					var p: Vector2 = part[0] + part[1] * side
					points.append(Vector3(p.x, p.y, 0.0))
					places.append(Vector2(side * 0.5 + 0.5, sheet * 1024.0 + part[2] - sheet * Snow.SHEET + 0.5))
					shown.append(Color(1, 1, 1, part[3]))
			var n := points.size() - 6
			order.append_array([n, n + 1, n + 3, n + 1, n + 4, n + 3, n + 1, n + 2, n + 4, n + 2, n + 5, n + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_COLOR] = shown
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## Every frame, with the place of the driver.
func follow(eye: Vector2, delta: float) -> void:
	_due -= delta
	var given := 0
	for i: int in snow.changed.keys():
		if given == MOST:
			break
		_rows.update_layer(_sheet(i), i)
		Recorder.note("sheets")
		snow.changed.erase(i)
		_stale = true
		given += 1
	var again := _stale and _due <= 0.0
	if again:
		_due = OFTEN
		_stale = false
	_draw(_near, NEAR, eye, 16.0, again, "snow_near_at")
	_draw(_far, FAR, eye, 56.0, again, "snow_far_at")


## The pictures keep to whole steps, so that no pixel ever lies differently on the ground.
func _draw(view: SubViewport, wide: Vector2, eye: Vector2, steps: float, again: bool, called: String) -> void:
	var at := (eye / steps).round() * steps
	if at != _at[view]:
		_at[view] = at
		view.canvas_transform = Transform2D(0.0, Vector2.ONE * wide.x / wide.y, 0.0, Vector2.ONE * wide.x * 0.5 - at * wide.x / wide.y)
		for material in materials:
			material.set_shader_parameter(called, Vector3(at.x, at.y, wide.y))
	elif not again:
		return
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
