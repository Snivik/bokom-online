class_name PropPrint
extends StillPicture
## One shared picture with every road sign, board and advert on it. Its cells are
## asked for while the town is built, and all of them are drawn together at the end.

const WIDE := 2048
const GAP := 8

var heavy: Font
var plain: Font
var origin := Vector2.ZERO # corner of the cell being drawn, for pens that squash or turn
var drawers: Array[RefCounted] = [] # a Callable alone would not keep them alive until the picture is drawn

var _cells := {} # key -> Rect2
var _jobs: Array[Callable] = []
var _next := Vector2i(GAP, GAP)
var _row := 0
var _shown_on: ShaderMaterial


func _init(town: Town) -> void:
	for glow: bool in [true, false]:
		var label := town.sign_text("", Transform3D.IDENTITY, Color.WHITE, 1.0, glow)
		if glow:
			heavy = label.font
		else:
			plain = label.font
		label.free()


## A place in the picture for `key`. `draw` is called with this picture and the size of the cell.
func cell(key: String, pixels: Vector2, draw: Callable) -> Rect2:
	if not _cells.has(key):
		var size_i := Vector2i(pixels)
		if _next.x + size_i.x + GAP > WIDE:
			_next = Vector2i(GAP, _next.y + _row + GAP)
			_row = 0
		_cells[key] = Rect2(_next, size_i)
		_next.x += size_i.x + GAP
		_row = maxi(_row, size_i.y)
		_jobs.append(func() -> void:
			origin = _cells[key].position
			draw_set_transform(origin)
			draw.call(self, _cells[key].size))
	return _cells[key]


func show_on(material: ShaderMaterial, town: Town) -> void:
	_shown_on = material
	var view := texture(town, Vector2i(WIDE, ceili((_next.y + _row + GAP) / 256.0) * 256))
	(get_parent() as SubViewport).transparent_bg = true
	(get_parent() as SubViewport).msaa_2d = Viewport.MSAA_4X
	material.set_shader_parameter("face", view)


func _draw() -> void:
	for job in _jobs:
		job.call()


## Once the letters are there, a copy with smaller sizes takes over, or far signs would flicker.
func _process(delta: float) -> void:
	super(delta)
	if is_processing():
		return
	if DisplayServer.get_name() == "headless": # tests draw nothing
		return
	var image := get_viewport().get_texture().get_image()
	image.generate_mipmaps()
	_shown_on.set_shader_parameter("face", ImageTexture.create_from_image(image))
	get_viewport().queue_free()


# --- Pens -----------------------------------------------------------------------

## `align` is 0 for text that starts at `where`, 0.5 for its middle, 1 for its end. It shrinks to fit `room`.
func write(text: String, where: Vector2, size_px: float, ink: Color, align := 0.0, room := 0.0, thick := false) -> void:
	var font := heavy if thick else plain
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_px)).x
	if room > 0.0 and wide > room:
		size_px *= room / wide
		wide = room
	draw_string(font, where - Vector2(wide * align, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size_px), ink)


## An arrow whose tip points along `angle`; 0 is to the right, a quarter turn is down.
func arrow(centre: Vector2, angle: float, length: float, ink: Color, thick := 0.22) -> void:
	var f := Vector2.from_angle(angle) * length
	var r := f.orthogonal()
	draw_line(centre - f * 0.5, centre + f * 0.2, ink, length * thick, true)
	draw_colored_polygon([centre + f * 0.5, centre + f * 0.02 + r * 0.32, centre + f * 0.02 - r * 0.32], ink)


func shape(points: Array, ink: Color, centre := Vector2.ZERO, scale_by := 1.0) -> void:
	var path := PackedVector2Array()
	for i in range(0, points.size(), 2):
		path.append(centre + Vector2(points[i], points[i + 1]) * scale_by)
	draw_colored_polygon(path, ink)


func plate(area: Rect2, colour: Color, corner := 0.0, rim := Color.TRANSPARENT, rim_wide := 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(int(corner))
	style.border_color = rim
	style.set_border_width_all(rim_wide)
	draw_style_box(style, area)
