extends SceneTree
# prints how the glass develops. args: heater wipers speed seconds state
func _init() -> void:
	for line in [[0,2,12.0,"ready"],[1,2,0.0,"ready"],[1,2,12.0,"ready"],[1,2,25.0,"ready"],[2,2,0.0,"ready"],[2,2,12.0,"ready"],[2,2,25.0,"ready"],[2,2,0.0,"frozen"],[2,2,12.0,"frozen"],[1,2,12.0,"slush"],[1,2,0.0,"slush"]]:
		var w := GlassWeather.new(); w.set_state(line[3])
		if line[3] == "ready": w.get_ready()
		w.heater = line[0]
		var b := Wipers.new(); b.mode = line[1]
		print("--- heater %d wipers %d speed %d from %s" % line)
		var clock := 0.0; var spent := 0; var n := 0
		for sec in 121:
			if sec in [0, 5, 10, 20, 30, 45, 60, 90, 120]:
				var f := w.front
				var at := func(x: float, y: float) -> String:
					var a := f.tile_at(Vector2(x, y)) * 4
					return "%5.0f°" % f.air[a]
				print("%4d s cabin %5.1f | eye %s mid-low %s top-left %s top-mid %s | under: ice %.2f snow %.2f water %.2f | around: ice %.2f snow %.2f | fog %.2f | side %.0f° front corner %.0f° ice %.2f snow %.2f fog %.2f | dirt %.2f" % [sec, w.cabin, at.call(-0.33, 0.25), at.call(0.0, 0.1), at.call(-0.6, 0.45), at.call(0.0, 0.45), f.mean(f.swept, 0, true), f.mean(f.swept, 1, true), f.mean(f.swept, 2, true), f.mean(f.still, 0), f.mean(f.still, 1), w.fog, w.left.mean(w.left.air, 0), w.left.air[0], w.left.mean(w.left.still, 0), w.left.mean(w.left.still, 1), w.left.mean(w.left.air, 1), b.dirtiness()])
			for i in 60:
				clock += 1.0 / 60.0
				var t := Time.get_ticks_usec()
				w.tick(1.0 / 60.0, line[2]); b.tick(1.0 / 60.0, clock, w.ice_wiped if i % 30 == 0 else 0.0); w.wipe(b)
				spent += Time.get_ticks_usec() - t; n += 1
		print("us per frame %d" % (spent / n))
	quit()
