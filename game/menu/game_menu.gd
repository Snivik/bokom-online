class_name GameMenu
extends CanvasLayer
## Main menu, pause and results, over the live picture. Arrow keys, mouse and
## gamepad all work, because these are ordinary buttons.

var game: Node3D
var page := ""
var results := {} # title, line, rows of [place, name, result, mine]

var note := "" # why you are back here, on the page about servers

var _lobby := Lobby.new()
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
	add_child(_lobby)
	_lobby.changed.connect(func() -> void:
		if page == "online":
			open("online", true))
	_list.add_theme_constant_override("separation", 4)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var by := view.y / 1080.0
	_root.scale = Vector2.ONE * by
	_root.size = view / by
	_picture.size = _root.size
	_list.position = Vector2(110, 730 if page == "results" else 300 if page in ["online", "host", "address"] else 410)


func loading(share: float) -> void:
	page = "loading"
	_share = share
	_picture.queue_redraw()


func loaded() -> void:
	page = ""


func open(which: String, again := false) -> void:
	var chosen := _chosen() if again else 0
	var typing := again and get_viewport().gui_get_focus_owner() is LineEdit
	if typing: # do not take the words out of somebody's mouth
		return
	page = which
	_lobby.asking = which == "online"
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
			_button("With friends", func() -> void: open("online"), "Join a server and drive together.")
			_button("Map: " + map.data.name, func() -> void: open("maps"), "Drive somewhere else.")
			_button("Quit", func() -> void: game.quit(), "")
		"maps":
			for id in GameMap.ids():
				var other := GameMap.open(id)
				if other:
					_button(other.data.name, func() -> void: _go_to(id), other.data.get("about", ""))
			_button("Back", func() -> void: open("main"), "")
		"online":
			_field("Your name", Wire.line(game.records.remembered("name", "")), func(text: String) -> void: game.records.remember("name", Wire.line(text)))
			for one in _lobby.servers:
				var about: String = "%s. " % (one.map_name if one.map_name else one.map)
				about += "It has another version of the game." if one.protocol != Wire.PROTOCOL else "It is full." if one.players >= one.max else "Join and drive."
				_button("%s     %d / %d" % [one.name, one.players, one.max], func() -> void: _join(one.address, one.port, one.map), about)
			_button("Type an address", func() -> void: open("address"), "For a server that is not in the list.")
			_button("Open one here", func() -> void: open("host"), "A server on this computer, for friends in the same network.")
			_button("Back", func() -> void: _back_to_main(), "")
		"address":
			_field("Address", str(game.records.remembered("address", "")), func(text: String) -> void: game.records.remember("address", text.strip_edges()))
			_button("Join", func() -> void: _join_typed(), "Like 203.0.113.7 or name.example:%d" % Wire.PORT)
			_button("Back", func() -> void: open("online"), "")
		"host":
			for id in GameMap.ids():
				var other := GameMap.open(id)
				if other:
					_button(other.data.name, func() -> void: game.host_here(id), _here())
			_button("Back", func() -> void: open("online"), "")
		"calling":
			_button("Stop", func() -> void: _hang_up(), "")
		"pick":
			for id in GameMap.ids():
				var other := GameMap.open(id)
				if other and id != game.plan.map.id:
					_button(other.data.name, func() -> void: _pick(id), "Everybody goes there with you.")
			_button("Back", func() -> void: open("pause"), "")
		"pause":
			_button("Carry on", func() -> void: game.pause(false), "")
			if game.online and game.online.inside and game.online.chooser == game.online.me:
				_button("Another map", func() -> void: open("pick"), "")
			if game.event:
				_button("Start again", func() -> void: _start(game.event_name), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
			_button("Quit", func() -> void: game.quit(), "")
		"results":
			_button("Again", func() -> void: _start(game.event_name), "")
			_button("Free roam from here", func() -> void: game.play("roam"), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
	_fit()
	_list.visible = true
	var first := chosen
	if not again: # a name that is already there need not be typed
		while first < _list.get_child_count() - 1 and _list.get_child(first) is LineEdit and (_list.get_child(first) as LineEdit).text:
			first += 1
	(_list.get_child(mini(first, _list.get_child_count() - 1)) as Control).grab_focus()


func _chosen() -> int:
	var on := get_viewport().gui_get_focus_owner()
	return on.get_index() if on and on.get_parent() == _list else 0


func _back_to_main() -> void:
	note = ""
	open("main")


func _join(address: String, port: int, on_map := "") -> void:
	note = ""
	game.go_online(address, port, on_map if GameMap.open(on_map) else "")


func _join_typed() -> void:
	var to := Lobby.typed(str(game.records.remembered("address", "")))
	if to:
		_join(to[0], to[1])
	else:
		note = "That is not an address"


func _hang_up() -> void:
	game.leave_online()
	game.stop_server()
	open("online")


func _pick(which: String) -> void:
	game.online.pick_map(which)
	game.pause(false)


## What friends in the same network have to type.
func _here() -> String:
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			return "Friends in your network type " + address
	return "Friends in your network can join."


func close() -> void:
	page = ""
	_lobby.asking = false
	_list.visible = false


func _start(what: String) -> void:
	_dark = 1.6
	game.play(what)


func _go_to(id: String) -> void:
	if id == game.plan.map.id:
		open("main")
	else:
		game.change_map(id)


func _field(what: String, text: String, changed: Callable) -> void:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = what
	field.max_length = 60
	field.custom_minimum_size = Vector2(620, 70)
	field.add_theme_font_override("font", Look.face(true))
	field.add_theme_font_size_override("font_size", 44)
	field.add_theme_color_override("font_color", Look.PALE)
	field.add_theme_color_override("font_placeholder_color", Look.DIM)
	for state: String in ["normal", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.05)
		box.border_color = Look.LAMP if state == "focus" else Look.DIM
		box.border_width_bottom = 3 if state == "focus" else 1
		box.content_margin_left = 26
		field.add_theme_stylebox_override(state, box)
	field.text_changed.connect(changed)
	field.text_submitted.connect(func(_text: String) -> void: (_list.get_child(field.get_index() + 1) as Control).grab_focus())
	field.focus_entered.connect(func() -> void: _about = what + ". Enter when done.")
	_list.add_child(field)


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
		"online", "address", "host", "pick", "calling":
			var words: String = {"online": "WITH FRIENDS", "address": "AN ADDRESS", "host": "OPEN A SERVER", "pick": "ANOTHER MAP", "calling": "CALLING"}[page]
			Look.write(_picture, Vector2(110, 190), words, 120, Look.PALE, 0.0, true)
			var line := note if note else _lobby.said if page == "online" else ("By %s" % game.online.link.way) if page == "calling" and game.online and game.online.link.way else ""
			Look.write(_picture, Vector2(114, 242), line, 30, Look.LAMP)
			Look.write(_picture, Vector2(136, _list.position.y + _list.get_child_count() * 74.0 + 38.0), _about, 26, Look.PALE)
		"pause":
			var online: Online = game.online
			Look.write(_picture, Vector2(110, 330), online.title if online and online.inside else "PAUSED", 120 if not online else 84, Look.PALE, 0.0, true)
			if online and online.inside:
				Look.write(_picture, Vector2(114, 382), "%d of %d here     %d ms by %s" % [online.friends.size() + 1, online.most, roundi(online.time.delay * 1000.0), online.link.way], 30, Look.LAMP)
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
