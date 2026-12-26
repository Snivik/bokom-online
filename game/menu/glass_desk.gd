class_name GlassDesk
extends CanvasLayer
## Sliders for every number behind the windows, to turn while driving. The keys
## keep steering the car, the mouse moves the sliders. What you change is kept.

const WIDE := 620.0
const TOP := 318.0

var weather: GlassWeather
var cabin: Cabin
var blades: Wipers

var keeps := false # write changes down; tests and pictures do not

var _root := Control.new()
var _panel := Control.new()
var _scroll := ScrollContainer.new()
var _rows := {} # name: [label, slider, number]
var _usual := {}
var _keep := 0.0 # seconds until the changes are written down
var _tiles: Button
var _clear: Button
var _dirt: Button


func _ready() -> void:
	layer = 4
	visible = false
	add_child(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(_paint)
	_panel.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	_scroll.add_child(list)
	var group := ""
	for row: Array in GlassSettings.LIST:
		if row[0] != group:
			group = row[0]
			list.add_child(_words(group.to_upper(), 24, Look.LAMP, 52, true))
		list.add_child(_row(row))
	var states := [["Freeze over", "frozen"], ["Slush", "slush"], ["Clean", "ready"], ["Fog up", "foggy"]]
	for i in states.size():
		_button(states[i][0], Vector2(28 + i * 142, 222), 134, func() -> void: _put_glass(states[i][1]))
	_clear = _button("Always clear", Vector2(28, 264), 134, func() -> void:
		cabin.keep_clear(not weather.settings.always_clear)
		_keep = 0.1)
	_dirt = _button("Dirty blades", Vector2(170, 264), 134, func() -> void:
		if blades.dirtiness() > 0.3:
			blades.grime.fill(0.0)
			blades.packed.fill(0.0)
		else:
			blades.soil(0.5))
	_tiles = _button("Show tiles", Vector2(312, 264), 134, func() -> void: cabin.show_tiles = 0.0 if cabin.show_tiles > 0.0 else 1.0)
	_button("Usual values", Vector2(454, 264), 134, _all_usual)
	get_viewport().size_changed.connect(_fit)
	_fit()


func use(inside: Cabin) -> void:
	cabin = inside
	weather = inside.weather
	blades = inside.blades


func toggle() -> void:
	visible = not visible
	if visible:
		_show_values()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var by := view.y / 1080.0
	_root.scale = Vector2.ONE * by
	_root.size = view / by
	_panel.position = Vector2(_root.size.x - WIDE - 24, 24)
	_panel.size = Vector2(WIDE, 1032)
	_scroll.position = Vector2(28, TOP)
	_scroll.size = Vector2(WIDE - 40, 1032 - TOP - 52)


func _put_glass(state: String) -> void:
	if weather.settings.always_clear and state != "ready":
		cabin.keep_clear(false)
	var heater := weather.heater
	if state == "ready":
		weather.get_ready()
	else:
		weather.set_state(state)
	weather.heater = heater
	weather.engine_heat = 1.0


func _words(text: String, size: int, colour: Color, high: float, heavy := false) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.y = high
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if heavy else VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Look.face(heavy))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _row(what: Array) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	var name: String = what[1]
	var label := _words(what[5], 19, Look.PALE, 32)
	label.custom_minimum_size.x = 316
	label.tooltip_text = "%s, usually %s" % [name, _number(what[2])]
	var slider := HSlider.new()
	slider.min_value = what[3]
	slider.max_value = what[4]
	slider.step = (what[4] - what[3]) / 400.0
	slider.allow_greater = true
	slider.allow_lesser = true
	slider.custom_minimum_size = Vector2(150, 32)
	slider.focus_mode = Control.FOCUS_NONE # the arrow keys steer the car
	slider.scrollable = false # the wheel moves the list
	slider.mouse_filter = Control.MOUSE_FILTER_PASS
	var number := Button.new()
	number.flat = true
	number.focus_mode = Control.FOCUS_NONE
	number.custom_minimum_size = Vector2(72, 32)
	number.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.tooltip_text = "Back to the usual %s" % _number(what[2])
	number.mouse_filter = Control.MOUSE_FILTER_PASS
	number.add_theme_font_override("font", Look.face())
	number.add_theme_font_size_override("font_size", 19)
	line.add_child(label)
	line.add_child(slider)
	line.add_child(number)
	_rows[name] = [label, slider, number]
	_usual[name] = what[2]
	slider.value_changed.connect(func(to: float) -> void: _turned(name, to))
	number.pressed.connect(func() -> void: slider.value = _usual[name])
	return line


func _button(text: String, at: Vector2, wide: float, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = at
	button.size = Vector2(wide, 34)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", Look.face())
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Look.PALE)
	for state: String in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, {"normal": 0.08, "hover": 0.16, "pressed": 0.28}[state])
		box.set_corner_radius_all(4)
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(action)
	_panel.add_child(button)
	return button


static func _number(value: float) -> String:
	var size := absf(value)
	return ("%.0f" if size >= 20.0 else ("%.1f" if size >= 2.0 else ("%.2f" if size >= 0.2 or size == 0.0 else "%.4f"))) % value


func _turned(name: String, to: float) -> void:
	if is_equal_approx(to, weather.settings.value[name]):
		return
	weather.settings.put(name, _usual[name] if absf(to - _usual[name]) < _rows[name][1].step * 0.6 else to)
	_keep = 0.6
	_show_value(name)


func _all_usual() -> void:
	weather.settings.reset()
	_keep = 0.1
	_show_values()


func _show_values() -> void:
	for name: String in _rows:
		_rows[name][1].set_value_no_signal(weather.settings.value[name])
		_show_value(name)


func _show_value(name: String) -> void:
	var value: float = weather.settings.value[name]
	var changed := not is_equal_approx(value, _usual[name])
	_rows[name][2].text = _number(value)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_rows[name][2].add_theme_color_override(state, Look.LAMP if changed else Look.DIM)
	_rows[name][0].add_theme_color_override("font_color", Look.LAMP if changed else Look.PALE)


func _process(delta: float) -> void:
	if _keep > 0.0:
		_keep -= delta
		if _keep <= 0.0 and keeps:
			weather.settings.save()
	if visible:
		_dirt.text = "Clean blades" if blades.dirtiness() > 0.3 else "Dirty blades"
		for button: Array in [[_clear, weather.settings.always_clear], [_tiles, cabin.show_tiles > 0.0]]:
			for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				button[0].add_theme_color_override(state, Look.LAMP if button[1] else Look.PALE)
		_tiles.text = "Hide tiles" if cabin.show_tiles > 0.0 else "Show tiles"
		_panel.queue_redraw()


## The colours of the six states, the same as the shader paints on the glass.
const STATES := [Color(0.35, 0.45, 1.0), Color(0.35, 0.80, 1.0), Color(0.45, 1.0, 0.75), Color(0.55, 1.0, 0.25), Color(1.0, 0.80, 0.15), Color(1.0, 0.25, 0.12)]


func _paint() -> void:
	_panel.draw_rect(Rect2(Vector2.ZERO, _panel.size), Color(Look.NIGHT, 0.90))
	Look.write(_panel, Vector2(28, 44), "WINDOWS", 34, Look.PALE, 0.0, true)
	Look.write(_panel, Vector2(WIDE - 28, 40), "outside %.0f°   cabin %.0f°   blades %d%% dirty" % [weather.settings.value.outside, weather.cabin, roundi(blades.dirtiness() * 100.0)], 19, Look.DIM, 1.0)
	# The three windows as small maps, with the temperature in the middle of each.
	for part: Array in [[weather.left, 28.0, 128.0], [weather.front, 172.0, 276.0], [weather.right, 464.0, 128.0]]:
		var pane: GlassPane = part[0]
		var cell := Vector2(part[2] / pane.across, 128.0 / pane.up)
		for i in pane.across * pane.up:
			var x := i % pane.across
			if pane == weather.left: # its tiles run from the mirror to the back
				x = pane.across - 1 - x
			var colour: Color = STATES[GlassPane.state_of(pane.air[i * 4], weather.settings.value)]
			_panel.draw_rect(Rect2(Vector2(part[1], 62.0) + Vector2(x, pane.up - 1 - i / pane.across) * cell, cell - Vector2.ONE), Color(colour, 0.75))
		Look.write(_panel, Vector2(part[1] + part[2] * 0.5, 136), "%.0f°" % pane.mean(pane.air, 0), 28, Look.PALE, 0.5, true)
	var names := ["ice", "slush", "soft slush", "warm", "runs off", "fogs up"]
	for i in 6:
		_panel.draw_rect(Rect2(28 + i * 95, 200, 12, 12), STATES[i])
		Look.write(_panel, Vector2(45 + i * 95, 212), names[i], 16, Look.DIM)
	Look.write(_panel, Vector2(28, 1012), "Click a number for its usual value.  %s %s %s: the car drives itself.  %s: close" % ["cruise_slow", "cruise", "cruise_fast", "windows"].map(Actions.called), 17, Look.DIM)
