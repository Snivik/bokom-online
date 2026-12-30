class_name Look
## Lettering and colours shared by the menu, the display and the map.

const LAMP := Color(1.0, 0.62, 0.24) # sodium
const PALE := Color(0.93, 0.91, 0.87)
const DIM := Color(0.93, 0.91, 0.87, 0.55)
const NIGHT := Color(0.025, 0.027, 0.035)
const ICE := Color(0.55, 0.80, 1.0)
const RED := Color(1.0, 0.25, 0.16)
const GREEN := Color(0.40, 0.95, 0.50)

static var _faces := {}


static func face(heavy := false) -> Font:
	if not _faces.has(heavy):
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["DIN Condensed", "Avenir Next Condensed", "Bahnschrift", "Oswald", "Roboto Condensed", "DejaVu Sans Condensed", "Arial Narrow"] if heavy else ["DIN Alternate", "Avenir Next", "Bahnschrift", "Noto Sans", "DejaVu Sans", "Arial"])
		font.font_weight = 700 if heavy else 500
		font.font_stretch = 75 if heavy else 100
		_faces[heavy] = font
	return _faces[heavy]


static func time(seconds: float) -> String:
	if not is_finite(seconds):
		return "no time"
	return "%d:%05.2f" % [int(seconds / 60.0), fmod(seconds, 60.0)]


## Text with its middle, left (0) or right (1) edge at a place.
static func write(on: CanvasItem, at: Vector2, text: String, size: int, colour: Color, align := 0.0, heavy := false) -> float:
	var font := face(heavy)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := at - Vector2(wide * align, 0)
	on.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(2, size / 9), Color(0, 0, 0, colour.a * 0.55))
	on.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	return wide


## A line of the menu: grey words that light up, with an amber bar when chosen.
static func button(text: String, size := 50, heavy := true) -> Button:
	var made := Button.new()
	made.text = text
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.add_theme_font_override("font", face(heavy))
	made.add_theme_font_size_override("font_size", size)
	for state: String in ["font_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, DIM)
	for state: String in ["font_focus_color", "font_hover_color"]:
		made.add_theme_color_override(state, PALE)
	for state: String in ["normal", "pressed", "hover", "disabled"]:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = 26
		made.add_theme_stylebox_override(state, box)
	var chosen := StyleBoxFlat.new()
	chosen.draw_center = false
	chosen.border_color = LAMP
	chosen.border_width_left = 6
	chosen.content_margin_left = 26
	made.add_theme_stylebox_override("focus", chosen)
	follow_mouse(made)
	return made


## The mouse chooses what it moves over, but not what a page puts under it while it lies still.
static func follow_mouse(one: Control) -> void:
	one.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative and not one.has_focus():
			one.grab_focus())
