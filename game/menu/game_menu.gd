class_name GameMenu
extends CanvasLayer
## Main menu, pause and results, over the live picture. Arrow keys, mouse and
## gamepad all work, because these are ordinary buttons.

var game: Node3D
var page := ""
var results := {} # title, line, rows of [place, name, result, mine]

var _root := Control.new()
var _list := VBoxContainer.new()
var _picture := Control.new()
var _about := ""
var _share := 0.0
var _dark := 1.0


func _ready() -> void:
	layer = 5
	add_child(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE # it covers the window even when closed, and would eat the mouse look
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.draw.connect(_paint)
	_root.add_child(_picture)
	_root.add_child(_list)
	_list.add_theme_constant_override("separation", 4)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var by := view.y / 1080.0
	_root.scale = Vector2.ONE * by
	_root.size = view / by
	_picture.size = _root.size
	_list.position = Vector2(110, 730 if page == "results" else 410)


func loading(share: float) -> void:
	page = "loading"
	_share = share
	_picture.queue_redraw()


func loaded() -> void:
	page = ""


func open(which: String) -> void:
	page = which
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_about = ""
	match which:
		"main":
			var map: GameMap = game.plan.map
			_button("Free roam", func() -> void: _start("roam"), map.data.get("about", ""))
			for event in map.events:
				var best: float = game.records.best(Records.key(map.id, event.id))
				var known := "" if is_nan(best) else ("     Best: %s" % (("%d points" % best) if event.type == "drift" else Look.time(best)))
				_button(event.name, func() -> void: _start(event.id), event.get("about", "") + known)
			_button("Map: " + map.data.name, func() -> void: open("maps"), "Drive somewhere else.")
			_button("Quit", func() -> void: get_tree().quit(), "")
		"maps":
			for id in GameMap.ids():
				var other := GameMap.open(id)
				if other:
					_button(other.data.name, func() -> void: _go_to(id), other.data.get("about", ""))
			_button("Back", func() -> void: open("main"), "")
		"pause":
			_button("Carry on", func() -> void: game.pause(false), "")
			if game.event:
				_button("Start again", func() -> void: _start(game.event_name), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
			_button("Quit", func() -> void: get_tree().quit(), "")
		"results":
			_button("Again", func() -> void: _start(game.event_name), "")
			_button("Free roam from here", func() -> void: game.play("roam"), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
	_fit()
	_list.visible = true
	(_list.get_child(0) as Button).grab_focus()


func close() -> void:
	page = ""
	_list.visible = false


func _start(what: String) -> void:
	_dark = 1.6
	game.play(what)


func _go_to(id: String) -> void:
	if id == game.plan.map.id:
		open("main")
	else:
		game.change_map(id)


func _button(text: String, action: Callable, about: String) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(520, 66)
	button.add_theme_font_override("font", Look.face(true))
	button.add_theme_font_size_override("font_size", 50)
	for state: String in ["font_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Look.DIM)
	for state: String in ["font_focus_color", "font_hover_color"]:
		button.add_theme_color_override(state, Look.PALE)
	for state: String in ["normal", "pressed", "hover", "disabled"]:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = 26
		button.add_theme_stylebox_override(state, box)
	var chosen := StyleBoxFlat.new()
	chosen.draw_center = false
	chosen.border_color = Look.LAMP
	chosen.border_width_left = 6
	chosen.content_margin_left = 26
	button.add_theme_stylebox_override("focus", chosen)
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(func() -> void: _about = about)
	_list.add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if page == "pause" and event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		game.pause(false)


func _process(delta: float) -> void:
	_dark = move_toward(_dark, 0.0, delta * 1.6)
	_picture.queue_redraw()


func _paint() -> void:
	var size := _picture.size
	if page == "loading":
		_picture.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		Look.write(_picture, Vector2(110, 860), "BOKOM ONLINE", 104, Look.PALE, 0.0, true)
		Look.write(_picture, Vector2(112, 912), "Snow is falling", 28, Look.DIM)
		_picture.draw_rect(Rect2(112, 950, 520, 3), Color(1, 1, 1, 0.15))
		_picture.draw_rect(Rect2(112, 950, 520 * _share, 3), Look.LAMP)
		return
	if page:
		# Darker towards the left, so the words can be read and the night still shows.
		var dark := Color(0.01, 0.01, 0.015, 0.88)
		_picture.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.75, 0), Vector2(size.x * 0.75, size.y), Vector2(0, size.y)]),
			PackedColorArray([dark, Color(dark, 0.0), Color(dark, 0.0), dark]))
	match page:
		"main", "maps":
			Look.write(_picture, Vector2(110, 290), "BOKOM ONLINE", 150, Look.PALE, 0.0, true)
			Look.write(_picture, Vector2(114, 340), "Sideways through a Moscow night", 30, Look.DIM)
			for pass_by in 2: # dark edge first, then the words
				var where := Vector2(136, _list.position.y + _list.get_child_count() * 70.0 + 38.0)
				if pass_by == 0:
					_picture.draw_multiline_string_outline(Look.face(), where, _about, HORIZONTAL_ALIGNMENT_LEFT, 500, 26, -1, 5, Color(0, 0, 0, 0.6))
				else:
					_picture.draw_multiline_string(Look.face(), where, _about, HORIZONTAL_ALIGNMENT_LEFT, 500, 26, -1, Look.PALE)
		"pause":
			Look.write(_picture, Vector2(110, 330), "PAUSED", 120, Look.PALE, 0.0, true)
		"results":
			Look.write(_picture, Vector2(110, 230), results.title, 120, Look.PALE, 0.0, true)
			Look.write(_picture, Vector2(114, 282), results.line, 30, Look.LAMP)
			for i in results.rows.size():
				var row: Array = results.rows[i]
				var colour: Color = Look.LAMP if row[3] else Look.PALE
				Look.write(_picture, Vector2(136, 350 + i * 52), str(row[0]), 38, Look.DIM, 0.0, true)
				Look.write(_picture, Vector2(196, 350 + i * 52), row[1], 38, colour, 0.0, true)
				Look.write(_picture, Vector2(720, 350 + i * 52), row[2], 38, colour, 1.0, true)
	if _dark > 0.0:
		_picture.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(_dark, 0.0, 1.0)))
