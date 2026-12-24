extends SceneTree
## Replays Bokom's recorded drives through the Godot port and compares every value.
##   godot --headless --path game -s res://tests/car_model_test.gd

const NAMES := {"yawRate": "yaw_rate", "wheelSpeed": "wheel_speed", "driftAngle": "drift_angle", "rearSlip": "rear_slip"}


func _init() -> void:
	var file := ProjectSettings.globalize_path("res://").path_join("../reference/bokom/traces.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var failed := 0
	for title: String in data.drives:
		var car := CarModel.new()
		var inputs: Array = data.drives[title].inputs
		var states: Array = data.drives[title].states
		var now: Array = []
		var worst := 0.0
		var worst_at := ""
		for i in 840:
			if inputs and int(inputs[0][0]) == i:
				now = inputs.pop_front()[1]
			car.step(now[0], now[1], now[2], now[3] > 0.5, now[4] > 0.5, now[5], 1.0 / 60.0)
			if states and int(states[0][0]) == i:
				var expected: Array = states.pop_front()[1]
				for k in expected.size():
					var field: String = data.fields[k]
					var gap := absf(float(car.get(NAMES.get(field, field))) - float(expected[k]))
					if not gap <= worst:
						worst = gap
						worst_at = "%s at frame %d" % [field, i]
		var ok := worst < 1e-6 and states.is_empty()
		failed += int(not ok)
		print("%s  %s: largest difference %s (%s)" % ["PASS" if ok else "FAIL", title, String.num_scientific(worst), worst_at])
	quit(1 if failed else 0)
