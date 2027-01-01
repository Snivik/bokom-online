class_name GameMenu
extends CanvasLayer
## Main menu, pause and results, over the live picture. Arrow keys, mouse and
## gamepad all work, because these are ordinary buttons.

var game: Node3D
var page := ""
var results := {} # title, line, rows of [place, name, result, mine]

var sheets := {"Controls": ControlsPage, "Sound": SoundPage} # the pages of the settings, each a SettingsPage

var note := "" # why you are back here, on the page about servers

var _lobby := Lobby.new()
var _root := Control.new()
var _list := VBoxContainer.new()
var _servers: Array[Control] = [] # their buttons in the list
var _picture := Control.new()
var _sheet: SettingsPage # open in place of the list
var _back := Callable() # one page back
var _about := ""
var _share := 0.0
var _dark := 1.0
var _keep := 0 # which button stays chosen when a page is written again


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
			_list_servers())
	_list.add_theme_constant_override("separation", 4)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var by := view.y / 1080.0
	_root.scale = Vector2.ONE * by
	_root.size = view / by
	_picture.size = _root.size
	if _sheet:
		_sheet.position = Vector2(110, 270)
		_sheet.size = _root.size - Vector2(220, 300)
	_list.position = Vector2(110, 730 if page == "results" else 300 if page in ["online", "host", "address"] else 260 if page in ["main", "cars"] else 410)


func loading(share: float) -> void:
	page = "loading"
	_share = share
	_picture.queue_redraw()


func loaded() -> void:
	page = ""


func loaded_so_far() -> float:
	return _share


func open(which: String) -> void:
	page = which
	_lobby.asking = which == "online"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	_put_away()
	_about = ""
	_back = Callable()
	if sheets.has(which):
		_open_sheet(which)
		return
	match which:
		"main":
			var map: GameMap = game.plan.map
			_button("Free roam", func() -> void: pick_a_map(), map.data.get("about", "") + ("     Raced and passed: " + game.racers.respect() if game.racers.respect() else ""))
			for event in map.events:
				var best: float = game.records.best(Records.key(map.id, event.id))
				var known := "" if is_nan(best) else ("     Best: %s" % (("%d points" % best) if event.type == "drift" else Look.time(best)))
				_button(event.name, func() -> void: _start(event.id), event.get("about", "") + known)
			_button("With friends", func() -> void: open("online"), "Join a server and drive together.")
			_button("Map: " + map.data.name, func() -> void: pick_a_map(true), "Races and contests of another map.")
			_button("Car: " + CarKit.DRIVEN[game.car_id][0], func() -> void: open("cars"), CarKit.DRIVEN[game.car_id][1])
			_button("Settings", func() -> void: open("settings"), "Music, volumes, keys and gamepad buttons.")
			_button("Quit", func() -> void: game.quit(), "")
		"cars":
			for id: String in CarKit.DRIVEN:
				_button(CarKit.DRIVEN[id][0], func() -> void: _sit_in(id), CarKit.DRIVEN[id][1])
			_way_back("Back", func() -> void: open("main"))
		"online":
			_field("Your name", Wire.line(game.records.remembered("name", "")), func(text: String) -> void: game.records.remember("name", Wire.line(text)))
			_servers.clear()
			_list_servers()
			_button("Type an address", func() -> void: open("address"), "For a server that is not in the list.")
			_button("Open one here", func() -> void: open("host"), "A server on this computer, for friends in the same network.")
			_way_back("Back", func() -> void: _back_to_main())
		"address":
			_field("Address", str(game.records.remembered("address", "")), func(text: String) -> void: game.records.remember("address", text.strip_edges()))
			_button("Join", func() -> void: _join_typed(), "Like 203.0.113.7 or name.example:%d" % Wire.PORT)
			_way_back("Back", func() -> void: open("online"))
		"host":
			for id in GameMap.ids():
				var other := GameMap.open(id)
				if other:
					_button(other.data.name, func() -> void: game.host_here(id), _here())
			_way_back("Back", func() -> void: open("online"))
		"calling":
			_way_back("Stop", func() -> void: _hang_up())
		"meet":
			var i: int = game.meets.leads()
			var here: Dictionary = game.meets.now[i]
			_button("Starting" if here.goes else "Start", func() -> void: game.meets.wish("go"), "The others are still looking at the road." if here.goes else "Everybody who waits here races. Computer drivers fill up the rest.")
			if game.meets.way(i).closed:
				_button("Laps: %d" % here.laps, func() -> void: _next_choice("laps", here.laps % Meet.LAPS + 1), "%.1f km each." % (game.meets.way(i).length / 1000.0))
			_button("Cars: %d" % here.cars, func() -> void: _next_choice("cars", here.cars + 1 if here.cars < Meet.MOST else Meet.LEAST), "At least. People come first.")
			_way_back("Not yet", func() -> void: _leave_meet())
		"pause":
			_way_back("Carry on", func() -> void: game.pause(false))
			if game.meets.run:
				_button("Leave the race", func() -> void: _quit_race(), "The others drive on.")
			if game.event and not game.meets.run:
				_button("Start again", func() -> void: _start(game.event_name), "")
			_button("Settings", func() -> void: open("settings"), "")
			if game.online and game.online.inside and not game.meets.run:
				_button("Another map", func() -> void: game.rise(), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
			_button("Quit", func() -> void: game.quit(), "")
		"settings":
			for name: String in sheets:
				_button(name, func() -> void: open(name), sheets[name].ABOUT)
			_way_back("Back", func() -> void: open("main" if game.in_menu else "pause"))
		"results":
			_button("Again", func() -> void: _start(game.event_name), "")
			_button("Free roam from here", func() -> void: game.play("roam"), "")
			_button("Main menu", func() -> void: game.to_main_menu(), "")
	_fit()
	_list.visible = true
	var first := 0
	while first < _list.get_child_count() - 1 and _list.get_child(first) is LineEdit and (_list.get_child(first) as LineEdit).text:
		first += 1 # a name that is already there need not be typed
	(_list.get_child(mini(_keep, _list.get_child_count() - 1) if which == "meet" else first) as Control).grab_focus()
	_keep = 0


## The leader turns to the next choice. The server says it back, and then the page is written again.
func _next_choice(what: String, n: int) -> void:
	_keep = get_viewport().gui_get_focus_owner().get_index() if get_viewport().gui_get_focus_owner() else 0
	game.meets.wish(what, n)


func _leave_meet() -> void:
	close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _quit_race() -> void:
	game.meets.quit()
	game.pause(false)


## Everything is black at once, and comes back within a second.
func cut() -> void:
	_dark = 1.7


## The same, but shorter.
func blink() -> void:
	_dark = 1.0


## Puts the servers that the lobby knows below the name, whenever it has news. The rest of the page stays as it is,
## because somebody may be typing their name just then.
func _list_servers() -> void:
	var on := get_viewport().gui_get_focus_owner()
	var chosen := _servers.find(on)
	if _servers.is_empty() and on and on.get_parent() == _list and on.get_index() == 1:
		chosen = 0 # nothing chosen yet, only what came first without them
	for old in _servers:
		_list.remove_child(old)
		old.queue_free()
	_servers.clear()
	for one in _lobby.servers:
		var about: String = "%s. " % (one.map_name if one.map_name else one.map)
		about += "It has another version of the game." if one.protocol != Wire.PROTOCOL else "It is full." if one.players >= one.max else "Join and drive."
		_button("%s     %d / %d" % [one.name, one.players, one.max], func() -> void: _join(one.address, one.port, one.map), about)
		var button: Control = _list.get_child(-1)
		_servers.append(button)
		_list.move_child(button, _servers.size()) # the name is above them
	if chosen >= 0:
		(_list.get_child(1 + clampi(chosen, 0, maxi(_servers.size() - 1, 0))) as Control).grab_focus()


func _back_to_main() -> void:
	note = ""
	open("main")


func _join(address: String, port: int, on_map := "") -> void:
	note = ""
	var world := WorldMap.open(game, false, func(id: String) -> void: game.go_online(address, port, id))
	world.look_at_server(address, port, on_map)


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


## What friends in the same network have to type.
func _here() -> String:
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			return "Friends in your network type " + address
	return "Friends in your network can join."


func _open_sheet(which: String) -> void:
	_list.visible = false
	_back = func() -> void: open("settings")
	_sheet = sheets[which].new()
	_sheet.leave = _back
	_root.add_child(_sheet)
	game.hud.visible = false # its words would shine through
	_fit()
	_sheet.first().grab_focus()


func _put_away() -> void:
	if _sheet:
		_root.remove_child(_sheet)
		_sheet.queue_free()
		_sheet = null
		game.hud.visible = true


func close() -> void:
	page = ""
	_put_away()
	_lobby.asking = false
	_list.visible = false


func _start(what: String) -> void:
	_dark = 1.6
	game.play(what)


## The world map, where playing begins: free roam there, or the main menu with what that map has.
func pick_a_map(only_look := false) -> void:
	var world := WorldMap.open(game, false, game.change_map if only_look else game.travel)
	world.to_menu = only_look
	world.title = "MAP" if only_look else "FREE ROAM"


func _sit_in(id: String) -> void:
	if id == game.car_id:
		open("main")
	else:
		game.change_car(id)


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
	var button := Look.button(text)
	button.custom_minimum_size = Vector2(520, 66)
	button.pressed.connect(action)
	button.focus_entered.connect(func() -> void: _about = about)
	_list.add_child(button)


## The button that Esc, and B on a gamepad, also press.
func _way_back(text: String, action: Callable) -> void:
	_back = action
	_button(text, action, "")


func _unhandled_input(event: InputEvent) -> void:
	if page and _back.is_valid() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled() # before the game takes it for "pause"
		_back.call()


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
	if _sheet: # a page full of words needs more dark behind it
		_picture.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.01, 0.015, 0.6))
		Look.write(_picture, Vector2(110, 190), page.to_upper(), 120, Look.PALE, 0.0, true)
		Look.write(_picture, Vector2(114, 242), _sheet.said, 30, Look.LAMP)
	match page:
		"main", "cars":
			Look.write(_picture, Vector2(110, 180), "BOKOM ONLINE", 150, Look.PALE, 0.0, true)
			Look.write(_picture, Vector2(114, 230), "Sideways through a Moscow night", 30, Look.DIM)
			_paint_about()
		"settings":
			Look.write(_picture, Vector2(110, 330), "SETTINGS", 120, Look.PALE, 0.0, true)
			_paint_about()
		"online", "address", "host", "calling":
			var words: String = {"online": "WITH FRIENDS", "address": "AN ADDRESS", "host": "OPEN A SERVER", "calling": "CALLING"}[page]
			Look.write(_picture, Vector2(110, 190), words, 120, Look.PALE, 0.0, true)
			var line := note if note else _lobby.said if page == "online" else ("By %s" % game.online.link.way) if page == "calling" and game.online and game.online.link.way else ""
			Look.write(_picture, Vector2(114, 242), line, 30, Look.LAMP)
			Look.write(_picture, Vector2(136, _list.position.y + _list.get_child_count() * 74.0 + 38.0), _about, 26, Look.PALE)
		"meet":
			var about: Dictionary = game.plan.map.meets[maxi(game.meets.leads(), 0)]
			var waiting: Array = game.meets.now[maxi(game.meets.leads(), 0)]["in"]
			Look.write(_picture, Vector2(110, 330), about.get("name", ""), 96, Look.PALE, 0.0, true)
			Look.write(_picture, Vector2(114, 382), "You lead. " + ("Nobody else is here yet" if waiting.size() < 2 else "With you: " + ", ".join(waiting.slice(1).map(game.meets._name))), 30, Look.LAMP)
			_paint_about()
		"pause":
			var online: Online = game.online
			Look.write(_picture, Vector2(110, 330), online.title if online and online.title else "PAUSED", 120 if not online or not online.title else 84, Look.PALE, 0.0, true)
			if online and online.inside and not online.own:
				Look.write(_picture, Vector2(114, 382), "%d of %d here     %d ms by %s" % [online.people().size() + 1, online.most, roundi(online.time.delay * 1000.0), online.link.way], 30, Look.LAMP)
			elif game.racers.respect():
				Look.write(_picture, Vector2(114, 382), "Raced and passed: " + game.racers.respect(), 30, Look.LAMP)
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


## A few words on the chosen button, below the list.
func _paint_about() -> void:
	var where := Vector2(136, _list.position.y + _list.get_child_count() * 73.0 + 38.0)
	_picture.draw_multiline_string_outline(Look.face(), where, _about, HORIZONTAL_ALIGNMENT_LEFT, 500, 26, -1, 5, Color(0, 0, 0, 0.6)) # dark edge first
	_picture.draw_multiline_string(Look.face(), where, _about, HORIZONTAL_ALIGNMENT_LEFT, 500, 26, -1, Look.PALE)
