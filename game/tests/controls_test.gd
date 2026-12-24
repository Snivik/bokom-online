extends SceneTree
## Presses real keys in the real scene, without a window.
##   godot --headless --fixed-fps 60 --path game -s res://tests/controls_test.gd

var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _init() -> void:
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	root.add_child(game)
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
	check(absf(absf(game.player.d) - 2.05) < 0.05 and game.speed < 0.5, "R puts the car back in its lane, standing still")
	var seen := []
	for i in 3:
		key(KEY_H, true)
		key(KEY_H, false)
		await wait(0.1)
		seen.append([game.cabin.weather.heater, game.cabin.gauges.fan, game.cabin.gauges.lit["fan"]])
	check(seen == [[0, 0, false], [1, 1, true], [2, 2, true]], "H turns the heater off, low, high, and the dashboard shows it")
	seen = []
	for code: Key in [KEY_E, KEY_E, KEY_Q, KEY_Q, KEY_Q, KEY_Q, KEY_E]:
		key(code, true)
		key(code, false)
		await wait(0.1)
		seen.append(game.cabin.gauges.wipers)
	check(seen == [3, 3, 2, 1, 0, 0, 1], "E speeds the wipers up, Q slows them down to off, and the dashboard shows it")
	var shown: bool = game.hint.visible
	key(KEY_T, true)
	key(KEY_T, false)
	await wait(0.1)
	check(game.hint.visible != shown, "T shows or hides the help text")
	key(KEY_2, true)
	key(KEY_2, false)
	await wait(6.0)
	check(not game.driving and game.speed > 15.0, "2 hands over: the car drives itself at %.0f km/h" % (game.speed * 3.6))
	var where: Vector3 = game.cabin.global_position
	key(KEY_W, true)
	await wait(0.05)
	check(game.driving and game.cabin.global_position.distance_to(where) < 3.0 and game.player.model.vx > 15.0, "W takes the wheel again without a jump or a stop")
	key(KEY_W, false)
	game.paused = false
	key(KEY_P, true)
	key(KEY_P, false)
	await wait(0.1)
	where = game.cabin.global_position
	await wait(0.5)
	check(game.paused and game.cabin.global_position.is_equal_approx(where), "P pauses")
	print("%d failed" % failed)
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
