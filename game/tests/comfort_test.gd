extends SceneTree
## Things that make driving unpleasant and cannot be seen in pictures: a view
## that shakes, and sounds that hiss.
##   godot --headless --fixed-fps 60 --path game -s res://tests/comfort_test.gd -- shake hiss

var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


## Size of everything in `v` that moves faster than about 3 times a second.
func buzz(v: PackedFloat64Array) -> float:
	var total := 0.0
	for i in range(10, v.size() - 10):
		var mean := 0.0
		for k in range(-10, 11):
			mean += v[i + k]
		total += pow(v[i] - mean / 21.0, 2.0)
	return sqrt(total / maxi(v.size() - 20, 1))


## Changes of direction per second.
func rate(v: PackedFloat64Array) -> float:
	var turns := 0
	for i in range(2, v.size()):
		turns += int((v[i] - v[i - 1]) * (v[i - 1] - v[i - 2]) < 0.0)
	return turns * 60.0 / v.size()


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty() or "shake" in wanted:
		await _shake()
	if wanted.is_empty() or "hiss" in wanted:
		_hiss()
	print("%d failed" % failed)
	quit(1 if failed else 0)


func _shake() -> void:
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.paused = true
	game.street.puddles.clear() # holes are supposed to be felt
	game.street._puddles_near.clear()
	for speed: float in [8.0, 25.0, 40.0]:
		# A straight-ahead pose, so only the road's own movement is left.
		var pitch: PackedFloat64Array = []
		var height: PackedFloat64Array = []
		game.speed = speed
		for i in 60 * 8:
			game.road_phase += minf(speed * 0.16, 2.6) / 60.0
			var pose: Transform3D = game._sway_on_springs(Transform3D.IDENTITY, Vector2.ZERO, game._shake())
			pitch.append(rad_to_deg(pose.basis.get_euler().x))
			height.append(pose.origin.y * 1000.0)
		check(buzz(pitch) < 0.07 and buzz(height) < 3.0 and rate(height) < 7.0, "calm at %.0f km/h: nods %.3f degrees, bobs %.1f mm, %.1f turns a second" % [speed * 3.6, buzz(pitch), buzz(height), rate(height)])
	game.free()


## Share of a sound's power above a pitch, from a plain Fourier sum on a few slices.
func share_above(wav: AudioStreamWAV, limit: float) -> float:
	var low := 0.0
	var high := 0.0
	var count := wav.data.size() / 2
	for slice in 4:
		var from := int((count - 1024) * slice / 4.0)
		for k in 48:
			var f := 30.0 * pow(300.0, k / 47.0) # 30 to 9000 Hz
			var re := 0.0
			var im := 0.0
			for i in 1024:
				var v := wav.data.decode_s16((from + i) * 2) / 32768.0 * (0.5 - 0.5 * cos(TAU * i / 1023.0))
				re += v * cos(TAU * f * i / wav.mix_rate)
				im += v * sin(TAU * f * i / wav.mix_rate)
			var power := (re * re + im * im) * f
			if f > limit:
				high += power
			else:
				low += power
	return high / maxf(low + high, 1e-12)


func _hiss() -> void:
	var sounds: Script = CabinSound
	for sound: String in ["_road", "_scrub", "_engine", "_fan", "_slap"]:
		var bright := share_above(sounds.call(sound), 1500.0)
		check(bright < 0.10, "%s does not hiss: %.1f%% above 1500 Hz" % [sound.trim_prefix("_"), bright * 100.0])
