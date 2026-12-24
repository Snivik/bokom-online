extends SceneTree
## Drives the real street with a scripted driver and no window, and checks that
## nothing breaks, gets stuck or leaves the road.
##   godot --headless --path game -s res://tests/drive_test.gd -- road banks traffic long
## Name only some parts to run just those. tools/test.sh runs them side by side.

const FRAME := 1.0 / 60.0

var failed := 0
var street := Street.new()


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


## Steer along the lane like a simple driver.
func hold_lane(car: PlayerCar, lane := PlayerCar.LANE) -> float:
	var target := street.at(car.s + 8.0 + car.model.speed * 0.8, lane)
	var to := Vector2(target.x - car.model.x, target.z - car.model.z)
	return clampf(car.model.forward().angle_to(to) * 2.4, -1.0, 1.0)


func _init() -> void:
	var parts := {"road": _road, "banks": _banks, "traffic": _traffic, "long": _long}
	var wanted := OS.get_cmdline_user_args()
	for part: String in parts:
		if wanted.is_empty() or part in wanted:
			parts[part].call()
	street.free()
	print("%d failed" % failed)
	quit(1 if failed else 0)


func _road() -> void:
	# The loop must join up.
	var gap := 0.0
	for x: float in [0.0, 3.0, 250.0, 999.0]:
		gap = maxf(gap, (street.centre(x + Street.LENGTH) - street.centre(x) + Vector3(0, 0, Street.LENGTH)).length())
	check(gap < 0.001, "the street joins up with itself (gap %.4f m)" % gap)
	var worst := 0.0
	for i in 400:
		var spot := street.locate(street.at(i * 7.3 - 900.0, sin(i) * 6.0))
		worst = maxf(worst, maxf(absf(spot.x - (i * 7.3 - 900.0)), absf(spot.y - sin(i) * 6.0)))
	check(worst < 0.05, "finding a position on the street works (off by %.4f m)" % worst)

	# A clean lap.
	var car := PlayerCar.new(street)
	car.place(0.0, PlayerCar.LANE)
	var time := 0.0
	var widest := 0.0
	var top := 0.0
	while car.s < Street.LENGTH * 1.05 and time < 120.0:
		car.advance(FRAME, hold_lane(car), 0.9 if car.model.speed < 22.0 else 0.0, 0.0, false, true)
		widest = maxf(widest, absf(car.d))
		top = maxf(top, car.model.speed)
		time += FRAME
	check(time < 80.0 and widest < 4.0, "one lap past the loop point in %.0f s, top %.0f km/h, never more than %.1f m from the middle" % [time, top * 3.6, widest])

	# Slides on purpose.
	car.place(0.0, 0.0, 0.0, 14.0)
	var drift := 0.0
	var held := 0.0
	for i in 60 * 6:
		var t := i * FRAME
		car.advance(FRAME, 1.0 if t < 1.0 else -0.2, 1.0, 0.0, t > 0.3 and t < 0.7, false)
		drift = maxf(drift, absf(car.model.drift_angle))
		held += FRAME * float(absf(car.model.drift_angle) > 0.2)
	check(rad_to_deg(drift) > 20.0 and held > 0.6, "a handbrake flick slides to %.0f degrees and lasts %.1f s" % [rad_to_deg(drift), held])


func _banks() -> void:
	var car := PlayerCar.new(street)
	# Into the snowbank at many angles and speeds: must stay on the road, and be able to get out.
	var deepest := 0.0
	var stuck: Array[String] = []
	var knocked := 0.0
	for speed: float in [6.0, 14.0, 24.0, 38.0]:
		for angle: float in [8.0, 25.0, 50.0, 90.0, 150.0]:
			for side: float in [-1.0, 1.0]:
				car.place(300.0, 0.0, deg_to_rad(angle) * -side, speed)
				car.hit = 0.0
				for i in 60 * 3:
					car.advance(FRAME, 0.0, 0.0, 0.0, false, false)
					deepest = maxf(deepest, absf(car.d))
				knocked = maxf(knocked, car.hit)
				var parked := Vector2(car.model.x, car.model.z)
				var free := false
				for back: bool in [true, false, true, false]:
					for i in 60 * 3:
						# Aim for the middle of the road while rocking backwards and forwards.
						var facing := 1.0 if absf(car.turn()) < PI / 2 else -1.0
						var middle := street.centre(car.s + 9.0 * facing)
						var want := clampf(car.model.forward().angle_to(Vector2(middle.x - car.model.x, middle.z - car.model.z)) * 2.0, -1.0, 1.0)
						car.advance(FRAME, (-want if back else want), 0.0 if back else 0.8, 1.0 if back else 0.0, false, false)
						deepest = maxf(deepest, absf(car.d))
						if parked.distance_to(Vector2(car.model.x, car.model.z)) > 3.0 and absf(car.d) < 3.0:
							free = true
				if not free:
					stuck.append("%.0f m/s at %.0f degrees" % [speed, angle * side])
	check(deepest < 7.4, "snowbanks hold the car (furthest %.1f m out, lamp posts stand at 7.9)" % deepest)
	check(stuck.is_empty(), "the car can always get out of a snowbank %s" % [stuck if stuck else ""])

	# Glancing the bank at speed should cost some speed, not stop the car.
	car.place(300.0, 2.0, deg_to_rad(-7.0), 22.0)
	for i in 90:
		car.advance(FRAME, hold_lane(car) if i > 20 else 0.0, 0.7, 0.0, false, true)
	check(car.model.speed > 13.0, "brushing the bank at 79 km/h leaves %.0f km/h" % (car.model.speed * 3.6))


func _traffic() -> void:
	var car := PlayerCar.new(street)
	# Traffic.
	var traffic := Traffic.new()
	traffic.setup(street)
	car.place(0.0, PlayerCar.LANE)
	var touched := 0.0
	car.hit = 0.0
	for i in 60 * 60:
		car.advance(FRAME, hold_lane(car), 0.6 if car.model.speed < 8.0 else 0.0, 0.0, false, true, traffic)
	touched = car.hit
	check(touched == 0.0 and traffic.cars.all(func(c: Traffic.Car) -> bool: return not c.loose), "a minute of calm driving at 29 km/h without any contact (hardest knock %.1f)" % touched)

	# Stop in the lane: the car behind has to stop too.
	for i in 60 * 40:
		car.advance(FRAME, 0.0, 0.0, 0.0 if car.model.speed < 0.3 else 1.0, false, true, traffic)
	var behind := traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.way > 0 and c.s < car.s and c.s > car.s - 60.0)
	check(car.hit == 0.0 and behind.size() > 0, "cars queue behind a parked player (%d waiting, no contact)" % behind.size())

	# Head-on, side-on, from behind.
	for title: String in ["head-on", "from behind", "from the side"]:
		traffic.free()
		traffic = Traffic.new()
		traffic.setup(street, 1 if title != "from behind" else 0, 0 if title != "from behind" else 1)
		var other := traffic.cars[0]
		other.s = 330.0
		match title:
			"head-on": car.place(280.0, -PlayerCar.LANE, 0.0, 20.0)
			"from behind": car.place(300.0, PlayerCar.LANE, 0.0, 26.0)
			"from the side": car.place(317.0, 3.4, PI / 2, 9.0)
		car.hit = 0.0
		var before := 0.0
		var wild := 0.0
		for i in 60 * 25:
			car.advance(FRAME, 0.0, 0.0, 0.0, false, false, traffic)
			before = maxf(before, car.hit)
			wild = maxf(wild, maxf(car.model.speed, other.speed))
		check(before > 2.0 and wild < 40.0 and is_finite(car.model.x) and is_finite(other.at.x) and absf(car.d) < 7.4,
			"%s crash: knock %.1f m/s, fastest %.0f km/h afterwards, both still on the road, other car drives on: %s" % [title, before, wild * 3.6, not other.loose])
	traffic.free()


func _long() -> void:
	var car := PlayerCar.new(street)
	# A long random drive must never produce nonsense.
	var traffic := Traffic.new()
	traffic.setup(street)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	car.place(0.0, PlayerCar.LANE)
	var fine := true
	var steer := 0.0
	var gas := 1.0
	var brake := 0.0
	var from := Time.get_ticks_msec()
	var minutes := 10
	for i in 60 * 60 * minutes:
		if i % 40 == 0:
			steer = [-1.0, 0.0, 0.0, 1.0, hold_lane(car), hold_lane(car)][rng.randi() % 6]
			gas = 1.0 if rng.randf() < 0.75 else 0.0
			brake = 1.0 if rng.randf() < 0.15 else 0.0
		car.advance(FRAME, steer, gas, brake, rng.randf() < 0.02, false, traffic)
		fine = fine and is_finite(car.model.x) and is_finite(car.model.yaw_rate) and absf(car.d) < 7.6 and car.model.speed < 60.0 and absf(car.model.yaw_rate) < 12.0
	var cost := (Time.get_ticks_msec() - from) / float(60 * 60 * minutes)
	check(fine, "%d minutes of wild random driving stay sane (%.1f km up the street)" % [minutes, car.s / 1000.0])
	check(cost < 1.5, "simulation costs %.2f ms per frame" % cost)
	traffic.free()
