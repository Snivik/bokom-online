class_name SoundPage
extends SettingsPage
## Settings: how loud each kind of sound is, and what the car's stereo plays. Everything acts at once.

const ABOUT := "Music and how loud everything is."
const COLUMNS := [380.0, 850.0, 950.0] # sliders, their numbers, words about them
const WIDE := 440.0

var _sliders := {} # by kind of sound
var _numbers := {}
var _names := {}
var _stereo: Stereo # none in tests and pictures
var _picks := [] # [button, what it says now]
var _taste := AudioStreamPlayer.new() # a short sample of what a slider is about
var _tastes := {}


func fill() -> void:
	add_child(_taste)
	add_to_foot("Usual levels", _all_usual)
	add_to_foot("Folder for my own music", _open_folder)
	var rows := []
	heading("HOW LOUD")
	for row: Array in Volumes.LIST:
		rows.append([_slider(row[0], row[1], row[2])])
	heading("THE STEREO")
	_stereo = get_tree().root.get_node_or_null("Stereo")
	rows.append([_pick("It plays", func() -> String: return Stereo.WORDS[_stereo.source] if _stereo.on else "Nothing", func(by: int) -> void:
		var next := posmod((_stereo.source if _stereo.on else 3) + by, 4)
		if next == 3:
			_stereo.switch(false)
		else:
			_stereo.choose(next))])
	rows.append([_pick("Station", func() -> String: return "%s   %s" % [_stereo.stations[_stereo.station].name, _stereo.number()] if _stereo.stations else "None", func(by: int) -> void: _stereo.tune_in(_stereo.station + by))])
	weave(rows)
	_show()


func first() -> Control:
	return _sliders[Volumes.MUSIC]


func _line(name: String, about: String) -> Control:
	var line := Control.new()
	line.custom_minimum_size.y = HIGH
	line.mouse_filter = MOUSE_FILTER_IGNORE
	list.add_child(line)
	for pair: Array in [[words(name), 26.0], [words(about, 23, Look.DIM), COLUMNS[2]]]:
		pair[0].position.x = pair[1]
		line.add_child(pair[0])
	return line


func _slider(id: String, name: String, about: String) -> HSlider:
	var line := _line(name, about)
	var slider := HSlider.new()
	slider.max_value = Volumes.MOST
	slider.step = Volumes.STEP
	slider.position = Vector2(COLUMNS[0], 0)
	slider.size = Vector2(WIDE, HIGH)
	slider.value = Volumes.now(id)
	for state: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(1, 1, 1, 0.10) if state == "slider" else Look.LAMP if state == "grabber_area_highlight" else Look.DIM
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		slider.add_theme_stylebox_override(state, box)
	slider.focus_entered.connect(_light_up.bind(slider, true))
	slider.focus_exited.connect(_light_up.bind(slider, false))
	slider.mouse_entered.connect(slider.grab_focus)
	slider.value_changed.connect(_set_level.bind(id))
	line.add_child(slider)
	var number := words("")
	number.position.x = COLUMNS[1]
	line.add_child(number)
	_sliders[id] = slider
	_numbers[id] = number
	_names[id] = line.get_child(0)
	return slider


## The chosen slider is amber, like the bar beside a chosen button.
func _light_up(slider: HSlider, on: bool) -> void:
	slider.add_theme_stylebox_override("grabber_area", slider.get_theme_stylebox("grabber_area_highlight" if on else "grabber_area").duplicate())
	(slider.get_theme_stylebox("grabber_area") as StyleBoxFlat).bg_color = Look.LAMP if on else Look.DIM


## A line whose value changes with left, right, Enter or a click.
func _pick(name: String, now: Callable, change: Callable) -> Button:
	var line := _line(name, "")
	var button := Look.button("", 28, false)
	button.position.x = COLUMNS[0]
	button.size = Vector2(WIDE + 300.0, HIGH)
	button.clip_text = true
	button.disabled = not _stereo
	button.pressed.connect(func() -> void: change.call(1))
	button.gui_input.connect(func(event: InputEvent) -> void:
		for way: Array in [["ui_left", -1], ["ui_right", 1]]:
			if _stereo and event.is_action_pressed(way[0]):
				change.call(way[1])
				button.accept_event())
	line.add_child(button)
	_picks.append([button, now])
	return button


func _set_level(value: float, id: String) -> void:
	Volumes.put(id, int(value))
	_show()
	_let_taste(id)


## Play a little of it, unless it can be heard anyway.
func _let_taste(id: String) -> void:
	if id == Volumes.MUSIC and _stereo and _stereo.on or _taste.playing and _taste.bus == Volumes.bus(id):
		return
	if not _tastes.has(id):
		var sound: AudioStream
		match id:
			"engine":
				sound = CabinSound._engine(56.0)
			"road":
				sound = CabinSound._scrub()
			"inside":
				sound = CabinSound._wiper()
			"others":
				sound = CabinSound._wav(Sirens._quack(0.34), Sirens.RATE, false)
			_:
				sound = CabinSound._thud()
		_tastes[id] = sound
	_taste.stream = _tastes[id]
	_taste.bus = Volumes.bus(id)
	_taste.volume_db = -7.0
	_taste.play()
	get_tree().create_timer(0.6).timeout.connect(_taste.stop, CONNECT_REFERENCE_COUNTED)


func _all_usual() -> void:
	Volumes.all_usual()
	for id: String in _sliders:
		_sliders[id].set_value_no_signal(Volumes.now(id))
	_show()


func _open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(Stereo.mine)
	OS.shell_open(ProjectSettings.globalize_path(Stereo.mine))


## Amber: not the usual, as on the page of controls.
func _show() -> void:
	for id: String in _sliders:
		_numbers[id].text = str(Volumes.now(id)) if Volumes.now(id) else "Off"
		_names[id].add_theme_color_override("font_color", Look.PALE if Volumes.now(id) == Volumes.USUAL else Look.LAMP)


func _process(_delta: float) -> void:
	if not _stereo:
		return
	for pick: Array in _picks:
		pick[0].text = "‹   %s   ›" % pick[1].call()
	if not _stereo.on:
		said = "The stereo is off."
	elif _stereo.has_no_signal():
		said = "No station answers. %s: %s" % [_stereo.place(), _stereo.title()]
	else:
		said = "%s: %s" % [_stereo.place(), _stereo.title()]


func _exit_tree() -> void:
	Volumes.save()
