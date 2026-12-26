class_name ControlsPage
extends SettingsPage
## Settings: which key and which gamepad button does what. Choose one, then press another.

const ABOUT := "Put anything on the key or gamepad button you like."
const WAITS := 6.0 # seconds for a gamepad button, because a gamepad has no Esc to change your mind
const COLUMNS := [560.0, 760.0, 1000.0, 1230.0] # where the two keys and the two buttons stand
const WIDE := [190.0, 190.0, 220.0, 220.0]

var _rows := [] # one line each: four buttons, two for keys and two for the gamepad
var _names := [] # the words before them
var _asked := [] # waiting for a press: keys or pad, action, slot
var _left := 0.0
var _pressed := [] # just taken: the rest of that press is not meant for the menu


func fill() -> void:
	add_to_foot("Usual keys", _all_usual)
	var group := ""
	for row: Array in Actions.LIST:
		if row[0] != group:
			group = row[0]
			heading(group.to_upper())
		list.add_child(_line(row[1], row[2]))
	weave(_rows)
	_show()


func first() -> Control:
	return _rows[0][0]


func _line(id: String, text: String) -> Control:
	var line := Control.new()
	line.custom_minimum_size.y = HIGH
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var name := words(text)
	name.position.x = 26
	line.add_child(name)
	_names.append(name)
	var cells := []
	for i in COLUMNS.size():
		var on := Actions.KEYS if i < Actions.SLOTS else Actions.PAD
		var cell := Look.button("", 28, false)
		cell.position.x = COLUMNS[i]
		cell.size = Vector2(WIDE[i], HIGH)
		cell.clip_text = true
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.05)
		box.content_margin_left = 20
		for state: String in ["normal", "hover", "pressed"]:
			cell.add_theme_stylebox_override(state, box)
		cell.pressed.connect(_ask.bind(on, id, i % Actions.SLOTS))
		line.add_child(cell)
		cells.append(cell)
	_rows.append(cells)
	return line


## What is on every line now. Amber: not the usual.
func _show() -> void:
	for y in _rows.size():
		var id: String = Actions.LIST[y][1]
		var changed := false
		for x in COLUMNS.size():
			var on := Actions.KEYS if x < Actions.SLOTS else Actions.PAD
			var slot := x % Actions.SLOTS
			var now := Actions.now(on, id)
			var asked := _asked == [on, id, slot]
			_rows[y][x].text = ("Press a key" if on == Actions.KEYS else "Press a button") if asked else KeyNames.of(on, now[slot]) if slot < now.size() else "–"
			for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
				_rows[y][x].add_theme_color_override(state, Look.LAMP if asked else Look.PALE if slot < now.size() else Look.DIM)
			changed = changed or now != Actions.usual(on, id)
		_names[y].add_theme_color_override("font_color", Look.LAMP if changed else Look.PALE)


func _ask(on: String, id: String, slot: int) -> void:
	_asked = [on, id, slot]
	_left = WAITS
	_show()


func _answer(words_for_it: String) -> void:
	_asked = []
	said = words_for_it
	_show()


func _all_usual() -> void:
	Actions.all_usual()
	_answer("Everything is back on its usual keys and buttons.")


func _input(event: InputEvent) -> void:
	var heard := Actions.heard(event)
	if _asked:
		get_viewport().set_input_as_handled() # nothing else may act on it
		if event is InputEventMouseButton and event.pressed:
			_answer("")
		elif heard and heard[2] and not event.is_echo():
			_hear(heard)
	elif heard and _pressed and _same(heard, _pressed):
		get_viewport().set_input_as_handled()
		if not heard[2]:
			_pressed = []
	elif event.is_action_pressed("take_away"):
		_take_away()


func _hear(heard: Array) -> void:
	var on: String = heard[0]
	if on != _asked[0] and on == Actions.KEYS and heard[1] != Actions.FIXED[on]:
		return # it waits for a gamepad button, not for this
	_pressed = heard
	if on != _asked[0] or (on == Actions.KEYS and heard[1] == Actions.FIXED[on]):
		_answer("") # Esc, or a gamepad button where a key is wanted: no change
	else:
		_answer(Actions.give(on, _asked[1], _asked[2], heard[1]))


func _take_away() -> void:
	for y in _rows.size():
		for x in COLUMNS.size():
			if _rows[y][x].has_focus():
				_answer(Actions.take_away(Actions.KEYS if x < Actions.SLOTS else Actions.PAD, Actions.LIST[y][1], x % Actions.SLOTS))


## A stick on its way back may say plus after minus.
func _same(a: Array, b: Array) -> bool:
	return a[0] == b[0] and (a[1] == b[1] or (a[0] == Actions.PAD and mini(a[1], b[1]) >= Actions.STICKS and a[1] / 2 == b[1] / 2))


func _process(delta: float) -> void:
	if _asked:
		var what: String = Actions.words(_asked[1])
		if _asked[0] == Actions.KEYS:
			said = "Press a key for “%s”. Esc leaves it as it is." % what
		else:
			_left -= delta
			said = "Press a gamepad button for “%s”. It stays as it is in %d." % [what, ceili(_left)]
			if _left <= 0.0:
				_answer("")
	queue_redraw()


func _draw() -> void:
	Look.write(self, Vector2(COLUMNS[0] + 4, 30), "KEYBOARD", 24, Look.DIM, 0.0, true)
	Look.write(self, Vector2(COLUMNS[2] + 4, 30), "GAMEPAD", 24, Look.DIM, 0.0, true)
	var by: Array = Actions.IN_MENUS.values().map(func(input: int) -> String: return KeyNames.of(Actions.PAD, input)) if Actions.pad_last else ["Enter", "Delete", "Esc"]
	Look.write(self, Vector2(COLUMNS[0] + 4, size.y - 24), "%s: change it     %s: take it away     %s: back" % by, 24, Look.DIM)
