extends Check
## Presses real keys in the real scene, without a window.
##   godot --headless --fixed-fps 60 --path game -s res://tests/controls_test.gd

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	key(code, false)
	await wait(0.05)


func button(which: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = which
	event.pressed = down
	Input.parse_input_event(event)


func tap_button(which: JoyButton) -> void:
	button(which, true)
	button(which, false)
	await wait(0.05)


func axis(which: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = which
	event.axis_value = value
	Input.parse_input_event(event)


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _init() -> void:
	var game := await open_game()
	root.size = Vector2i(1280, 800) # without a window it is a stamp, too small to click on
	key(KEY_W, true)
	await wait(0.5)
	key(KEY_W, false)
	check(game.speed < 0.1 and game.in_menu, "keys do not move the car while the menu is open")
	game.play("roam")
	var road: Track = game.plan.roads[3].track
	game.player.place(road.beside(330.0, 2.05), road.heading(330.0))
	await wait(0.5)
	check(game.driving and game.speed < 0.1, "starts parked, waiting for the driver")
	key(KEY_W, true)
	await wait(4.0)
	var car: CarModel = game.player.model
	check(car.vx > 10.0, "W accelerates to %.0f km/h in 4 s" % (car.vx * 3.6))
	var before := car.yaw
	key(KEY_D, true)
	await wait(0.35)
	key(KEY_D, false)
	check(car.yaw > before + 0.02, "D turns right")
	before = car.yaw
	key(KEY_A, true)
	await wait(0.7)
	key(KEY_A, false)
	check(car.yaw < before - 0.02, "A turns left")
	key(KEY_W, false)
	key(KEY_S, true)
	await wait(6.0)
	check(car.vx < -1.0, "S brakes, then reverses (%.0f km/h)" % (car.vx * 3.6))
	key(KEY_S, false)
	key(KEY_R, true)
	key(KEY_R, false)
	await wait(0.1)
	check(absf(game.plan.lane_at(game.player.at(), game.player.forward())[4]) < 0.1 and game.speed < 0.5, "R puts the car back in its lane, standing still")
	var seen := []
	for code: Key in [KEY_U, KEY_U, KEY_H, KEY_H, KEY_H, KEY_U]:
		await tap(code)
		seen.append([game.cabin.weather.heater, game.cabin.gauges.fan, game.cabin.gauges.lit["fan"]])
	check(seen == [[2, 2, true], [2, 2, true], [1, 1, true], [0, 0, false], [0, 0, false], [1, 1, true]], "a drive starts with the heater on low; U makes it warmer up to high, H cooler down to off, and the dashboard shows it")
	seen = []
	for code: Key in [KEY_E, KEY_E, KEY_Q, KEY_Q, KEY_Q, KEY_Q, KEY_E]:
		key(code, true)
		key(code, false)
		await wait(0.1)
		seen.append(game.cabin.gauges.wipers)
	check(seen == [3, 3, 2, 1, 0, 0, 1], "E speeds the wipers up, Q slows them down to off, and the dashboard shows it")
	var weather: GlassWeather = game.cabin.weather
	key(KEY_F, true)
	await wait(1.0)
	key(KEY_F, false)
	var wet := weather.front.mean(weather.front.air, 2)
	var strokes: int = game.cabin.blades.strokes
	await wait(2.0)
	check(wet > 0.1 and weather.squirting == 0.0 and game.cabin.blades.strokes >= strokes + 3, "F sprays washer fluid, and the wipers take it off")
	key(KEY_TAB, true)
	key(KEY_TAB, false)
	await wait(0.1)
	var slider: HSlider = game.desk._rows["wind"][1]
	slider.value = 0.012
	await wait(0.1)
	check(game.desk.visible and is_equal_approx(weather.settings.value.wind, 0.012) and game.desk._rows.size() == GlassSettings.LIST.size(), "Tab opens %d sliders, and turning one changes the windows at once" % game.desk._rows.size())
	key(KEY_W, true)
	await wait(game.player.wait + 1.0) # R was pressed above, and the car is being dug out
	key(KEY_W, false)
	check(game.speed > 1.0 and is_equal_approx(weather.settings.value.wind, 0.012), "the car can be driven while they are open")
	game.cabin.keep_clear(true)
	weather.heater = GlassWeather.OFF
	game.cabin.throw_slush(game.clock, 1.0, 0.0)
	await wait(3.0)
	check(weather.ice_wiped + weather.ice_edge + weather.ice_side + weather.fog + game.cabin.powder.edge == 0.0 and game.cabin.slush[0].at.is_empty() and weather.heater == GlassWeather.OFF, "always clear keeps every window clear")
	game.cabin.keep_clear(false)
	game.desk._all_usual()
	weather.heater = GlassWeather.LOW
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await wait(0.1)
	check(not game.desk.visible and not game.paused, "Esc closes them")
	var shown: bool = game.hud.controls_shown
	key(KEY_T, true)
	key(KEY_T, false)
	await wait(0.1)
	check(game.hud.controls_shown != shown, "T shows or hides the list of controls")
	key(KEY_M, true)
	key(KEY_M, false)
	await wait(0.1)
	check(game.hud.map.visible, "M opens the map")
	key(KEY_M, true)
	key(KEY_M, false)
	var open_road: Track = game.plan.roads[0].track # nothing to turn into for a long way
	game.player.place(open_road.beside(700.0, 2.05), open_road.heading(700.0))
	key(KEY_2, true)
	key(KEY_2, false)
	await wait(8.0)
	check(not game.driving and game.speed > 9.0, "2 hands over: the car drives itself at %.0f km/h" % (game.speed * 3.6))
	var where: Vector3 = game.cabin.global_position
	key(KEY_W, true)
	await wait(0.05)
	check(game.driving and game.cabin.global_position.distance_to(where) < 3.0 and game.player.model.vx > 9.0, "W takes the wheel again without a jump or a stop")
	key(KEY_W, false)
	key(KEY_P, true)
	key(KEY_P, false)
	await wait(0.1)
	where = game.cabin.global_position
	await wait(0.5)
	check(game.paused and game.cabin.global_position.is_equal_approx(where), "P pauses")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	await wait(0.1)
	check(not game.paused, "Esc carries on")
	await settings(game)
	await with_a_gamepad(game)
	files(game)
	await close_game(game)
	done()


## Open the page of keys from the game, the way a player does.
func open_controls(game: Node3D) -> ControlsPage:
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN) # past the car
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	return game.menu._sheet as ControlsPage


## Walk to a cell with the arrow keys. Columns: two keys, two gamepad buttons.
func go(page: ControlsPage, id: String, column: int) -> void:
	var row := Actions.LIST.find_custom(func(one: Array) -> bool: return one[1] == id)
	for i in 60:
		if page._rows[row].any(func(cell: Button) -> bool: return cell.has_focus()):
			break
		await tap(KEY_DOWN)
	for i in 3:
		await tap(KEY_LEFT)
	for i in column:
		await tap(KEY_RIGHT)
	check(page._rows[row][column].has_focus() and page._scroll.get_global_rect().grow(1.0).encloses(page._rows[row][column].get_global_rect()), "the arrow keys reach “%s”, column %d, and it is in sight" % [Actions.words(id), column + 1])


## Nothing on two actions, and everything that has a usual key or button can still be reached.
func sound_table() -> bool:
	for on: String in [Actions.KEYS, Actions.PAD]:
		var used := []
		for row: Array in Actions.LIST:
			var now := Actions.now(on, row[1])
			if now.size() > Actions.SLOTS or (now.is_empty() and Actions.usual(on, row[1])):
				return false
			used.append_array(now)
		for input: int in used:
			if used.count(input) != 1:
				return false
	return Actions.now(Actions.KEYS, "menu")[0] == KEY_ESCAPE and Actions.now(Actions.PAD, "menu")[0] == JOY_BUTTON_START


func all_as_usual() -> bool:
	return Actions.LIST.all(func(row: Array) -> bool: return Actions.now(Actions.KEYS, row[1]) == row[3] and Actions.now(Actions.PAD, row[1]) == row[4])


func settings(game: Node3D) -> void:
	Actions.file = "user://controls_test.cfg"
	Actions.keeps = true
	DirAccess.remove_absolute(Actions.file)
	var weather: GlassWeather = game.cabin.weather
	check(all_as_usual() and sound_table(), "the %d actions start on their usual keys, none of them used twice" % Actions.LIST.size())
	var page: ControlsPage = await open_controls(game)
	check(page != null and game.paused, "Esc, Settings, Controls: the page opens from the pause menu")
	await go(page, "warmer", 0)
	await tap(KEY_ENTER)
	check(page._asked == [Actions.KEYS, "warmer", 0], "Enter waits for a key")
	await tap(KEY_ESCAPE)
	check(page._asked.is_empty() and game.menu._sheet == page and all_as_usual(), "Esc changes nothing and stays on the page")
	var heat := weather.heater
	await tap(KEY_ENTER)
	await tap(KEY_I)
	check(Actions.now(Actions.KEYS, "warmer") == [KEY_I] and page.said.contains("on I now") and weather.heater == heat, "I is taken: %s" % page.said)
	await tap(KEY_ENTER)
	key(KEY_UP, true)
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_UP
	echo.keycode = KEY_UP
	echo.pressed = true
	echo.echo = true
	Input.parse_input_event(echo)
	key(KEY_UP, false)
	await wait(0.05)
	check(Actions.now(Actions.KEYS, "warmer") == [KEY_UP] and Actions.now(Actions.KEYS, "gas") == [KEY_W, KEY_I] and page._asked.is_empty() and page._rows[9][0].has_focus() and sound_table(), "a key in use changes places, and holding it does not move the choice: %s" % page.said)
	await go(page, "wipers_faster", 1)
	await tap(KEY_ENTER)
	await tap(KEY_M)
	check(Actions.now(Actions.KEYS, "map") == [KEY_M] and Actions.now(Actions.KEYS, "wipers_faster") == [KEY_E], "the only key of another action is not taken away: %s" % page.said)
	await tap(KEY_ENTER)
	await tap(KEY_W)
	check(Actions.now(Actions.KEYS, "wipers_faster") == [KEY_E, KEY_W] and Actions.now(Actions.KEYS, "gas") == [KEY_I], "one of two may be taken: %s" % page.said)
	await tap(KEY_DELETE)
	check(Actions.now(Actions.KEYS, "wipers_faster") == [KEY_E], "Delete takes the second key away: %s" % page.said)
	await tap(KEY_LEFT)
	await tap(KEY_DELETE)
	check(Actions.now(Actions.KEYS, "wipers_faster") == [KEY_E], "but not the last one: %s" % page.said)
	await tap(KEY_ENTER)
	await tap(KEY_J)
	await go(page, "menu", 0)
	await tap(KEY_ENTER)
	await tap(KEY_K)
	await tap(KEY_DELETE)
	check(Actions.now(Actions.KEYS, "menu") == [KEY_ESCAPE, KEY_P] and sound_table(), "nothing takes Esc from the menu: %s" % page.said)
	await tap(KEY_ESCAPE)
	check(game.menu.page == "settings" and game.paused, "Esc goes one page back")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	check(not game.paused, "and back to the road")
	# Do they work?
	weather.heater = GlassWeather.OFF
	await tap(KEY_U)
	var with_old := weather.heater
	await tap(KEY_UP)
	check(with_old == GlassWeather.OFF and weather.heater == GlassWeather.LOW, "the new key turns the heater up, the old one does not")
	key(KEY_I, true)
	await wait(1.0)
	check(Input.get_action_strength("gas") == 1.0 and game.speed > 1.0, "the new key drives")
	key(KEY_I, false)
	game.hud.show_controls(true)
	check(game.hud._controls.any(func(line: Array) -> bool: return line == ["J, Q", "Wipers: faster, slower", "D-pad up, down"]), "the page of all controls shows the new keys")
	game.hud.show_controls(false)
	# Written down, and only the changes.
	var kept := ConfigFile.new()
	kept.load(Actions.file)
	check(Array(kept.get_sections()) == ["keys"] and Array(kept.get_section_keys("keys")) == ["gas", "warmer", "wipers_faster"], "only the three changed actions are kept")
	var before := Actions._now.duplicate(true)
	Actions._hand_out(ConfigFile.new())
	Actions.load_saved()
	check(Actions._now == before and Actions.now(Actions.KEYS, "gas") == [KEY_I], "and come back the next time")
	page = await open_controls(game)
	# With the mouse: Usual keys, then a cell.
	await click(page.foot.get_child(1))
	kept.clear()
	kept.load(Actions.file)
	check(all_as_usual() and kept.get_sections().is_empty(), "“Usual keys” puts everything back: %s" % page.said)
	await click(page._rows[2][1])
	check(page._asked == [Actions.KEYS, "left", 1], "a click waits for a key too")
	await click(page._rows[4][0])
	check(page._asked.is_empty() and all_as_usual(), "and another click gives up")
	await tap(KEY_P)
	check(not game.paused and game.menu._sheet == null and game.hud.visible, "P closes the settings and carries on")
	Actions.give(Actions.KEYS, "handbrake", 0, KEY_SHIFT)
	key(KEY_SHIFT, true)
	var with_shift := InputEventKey.new()
	with_shift.physical_keycode = KEY_W
	with_shift.shift_pressed = true
	with_shift.pressed = true
	Input.parse_input_event(with_shift)
	await wait(0.05)
	var both: Dictionary = game._controls()
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(both.handbrake and both.gas == 1.0, "Shift can be the handbrake, and the gas works while it is held")
	Actions.all_usual()
	game.to_main_menu()
	await wait(0.05)
	var settings_button: Button = game.menu._list.get_children().filter(func(one: Button) -> bool: return one.text == "Settings")[0]
	await click(settings_button)
	await tap(KEY_ENTER)
	check(game.menu._sheet is ControlsPage, "the main menu leads to the same page")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	check(game.menu.page == "main" and game.in_menu, "and Esc back to the main menu")
	game.play("roam")


func click(on: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = on.get_global_rect().get_center()
		event.global_position = event.position
		Input.parse_input_event(event)
	await wait(0.05)


## Nothing but a gamepad, as on a Steam Deck.
func with_a_gamepad(game: Node3D) -> void:
	var weather: GlassWeather = game.cabin.weather
	weather.heater = GlassWeather.OFF
	var seen := []
	for which: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		await tap_button(which)
		seen.append(weather.heater)
	check(seen == [1, 2, 2, 1], "D-pad right and left turn the heater up and down")
	check(Actions.hint(["map", "controls", "menu"]) == "Select: map     Start: menu", "hints name the gamepad's buttons once it is used")
	axis(JOY_AXIS_LEFT_X, 0.05)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.04)
	await wait(0.05)
	var resting: Dictionary = game._controls()
	axis(JOY_AXIS_LEFT_X, -0.56)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.53)
	await wait(0.02)
	var use: Dictionary = game._controls()
	check(resting.steer == 0.0 and resting.gas == 0.0 and not resting.analog and is_equal_approx(use.steer, -pow(0.5, 1.3)) and is_equal_approx(use.gas, 0.5) and use.analog, "half a stick and half a trigger do half, and at rest nothing")
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.05)
	await tap_button(JOY_BUTTON_START)
	await tap_button(JOY_BUTTON_DPAD_DOWN)
	await tap_button(JOY_BUTTON_DPAD_DOWN)
	await tap_button(JOY_BUTTON_A)
	await tap_button(JOY_BUTTON_A)
	var page := game.menu._sheet as ControlsPage
	check(page != null and weather.heater == 1, "Start, down, down, A, A: the settings open without a keyboard")
	for i in 5:
		await tap_button(JOY_BUTTON_DPAD_DOWN)
	for i in 2:
		await tap_button(JOY_BUTTON_DPAD_RIGHT)
	await tap_button(JOY_BUTTON_A)
	await tap_button(JOY_BUTTON_X)
	check(Actions.now(Actions.PAD, "rescue") == [JOY_BUTTON_X], "A, then X: %s" % page.said)
	await tap_button(JOY_BUTTON_A)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	await wait(0.05)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(0.05)
	check(Actions.now(Actions.PAD, "rescue") == [Actions.LEFT_TRIGGER] and Actions.now(Actions.PAD, "brake") == [JOY_BUTTON_X] and sound_table(), "a trigger works like a button and changes places: %s" % page.said)
	await tap_button(JOY_BUTTON_A)
	await tap_button(JOY_BUTTON_START)
	check(Actions.now(Actions.PAD, "menu") == [JOY_BUTTON_START] and sound_table(), "nothing takes Start from the menu: %s" % page.said)
	await tap_button(JOY_BUTTON_A)
	await wait(ControlsPage.WAITS + 0.2)
	check(page._asked.is_empty() and sound_table(), "without a press it gives up by itself")
	await tap_button(JOY_BUTTON_DPAD_LEFT)
	await tap_button(JOY_BUTTON_A)
	await tap_button(JOY_BUTTON_A)
	check(page._asked.is_empty(), "a gamepad is not stuck where a key is wanted")
	for i in 3:
		await tap_button(JOY_BUTTON_B)
	check(not game.paused, "B leads back to the road")
	key(KEY_W, true)
	await wait(1.5)
	key(KEY_W, false)
	var fast: float = game.speed
	axis(JOY_AXIS_TRIGGER_LEFT, 0.9)
	await wait(0.1)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check(fast > 2.0 and game.speed < 0.5, "the trigger puts the car back on the road once it is pulled")
	Actions.all_usual()
	await tap(KEY_T)
	await tap(KEY_T)
	check(Actions.hint(["map"]) == "M: map", "hints name keys again once one is pressed")


## Whatever the file says, the game starts, the menu opens and nothing is lost or doubled.
func files(_game: Node3D) -> void:
	var texts := {
		"an empty file": "",
		"a broken file": "[keys]\ngas=[1, 2\n\u0001\u0002 }}}",
		"nonsense": "[keys]\ngas=\"W\"\nbrake=[\"S\", null, -5, 999999999, 3.5]\nleft={}\nnobody=[65]\n[pad]\ngas=[4000, -1]\nmap=7",
		"one key for all": "[keys]\ngas=[65]\nbrake=[65, 65]\nleft=[65]\nmap=[65]\n[pad]\ngas=[0]\nbrake=[0]\nmap=[0]",
		"the menu's keys on others": "[keys]\nmenu=[]\nmap=[%d]\n[pad]\nmenu=[0]\nmap=[%d]" % [KEY_ESCAPE, JOY_BUTTON_START],
	}
	for what: String in texts:
		var file := FileAccess.open(Actions.file, FileAccess.WRITE)
		file.store_string(texts[what])
		file.close()
		Actions.load_saved()
		check(sound_table(), "%s leaves every action with a key of its own" % what)
	var later := ConfigFile.new() # as if R became the usual key of something only after the player had used it
	later.set_value("keys", "map", [KEY_R])
	later.save(Actions.file)
	Actions.load_saved()
	check(Actions.now(Actions.KEYS, "map") == [KEY_R] and Actions.now(Actions.KEYS, "rescue").size() == 1 and sound_table(), "a player keeps a key that a later version wants for something else, which gets %s" % KeyNames.of(Actions.KEYS, Actions.now(Actions.KEYS, "rescue")[0]))
	DirAccess.remove_absolute(Actions.file)
	Actions.keeps = false
	Actions.all_usual()
