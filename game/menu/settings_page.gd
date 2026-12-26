class_name SettingsPage
extends Control
## One page of the settings: a list that scrolls and a line of buttons under it. To add a page,
## extend this, fill `list` in `fill()`, and name it in `sheets` in game_menu.gd.

const HIGH := 46.0 # one line of the list

var said := "" # the amber line under the heading
var list := VBoxContainer.new()
var foot := HBoxContainer.new()
var leave: Callable # what Back does

var _scroll := ScrollContainer.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_scroll)
	add_child(foot)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.add_child(list)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	foot.add_theme_constant_override("separation", 30)
	add_to_foot("Back", func() -> void: leave.call())
	fill()
	resized.connect(_fit)
	_fit()


func fill() -> void:
	pass


## Where the choice starts when the page opens.
func first() -> Control:
	return foot.get_child(0)


func _fit() -> void:
	_scroll.position = Vector2(0, 44)
	_scroll.size = Vector2(size.x, size.y - 44 - 100)
	foot.position = Vector2(0, size.y - 66)


func heading(text: String) -> void:
	var label := words(text, 24, Look.LAMP, true)
	label.custom_minimum_size.y = 50
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.add_child(label)


func words(text: String, letters := 28, colour := Look.PALE, heavy := false) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(26, HIGH)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Look.face(heavy))
	label.add_theme_font_size_override("font_size", letters)
	label.add_theme_color_override("font_color", colour)
	return label


func add_to_foot(text: String, action: Callable) -> void:
	var button := Look.button(text, 44)
	button.pressed.connect(action)
	foot.add_child(button)


## Tell the arrow keys and the gamepad where to go: `rows` of controls from top to bottom, then the
## foot, then round again. Without this they would jump over lines that are scrolled away.
func weave(rows: Array) -> void:
	var all := rows + [foot.get_children()]
	for y in all.size():
		for x in all[y].size():
			for way: Array in [[SIDE_TOP, y - 1, x], [SIDE_BOTTOM, y + 1, x], [SIDE_LEFT, y, x - 1], [SIDE_RIGHT, y, x + 1]]:
				var row: Array = all[posmod(way[1], all.size())]
				all[y][x].set_focus_neighbor(way[0], all[y][x].get_path_to(row[clampi(way[2], 0, row.size() - 1)]))
