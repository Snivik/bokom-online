extends SceneTree
## How the car drives, in numbers, for whoever tunes it. Checks nothing.
##   godot --headless --path game -s res://tests/feel.gd -- numbers
##   godot --headless --path game -s res://tests/feel.gd -- car=ore numbers     one of CarKit.DRIVEN instead of CarModel's own numbers, for everything here
##   godot --headless --path game -s res://tests/feel.gd -- slides
##   godot --headless --path game -s res://tests/feel.gd -- handbrake
##   godot --headless --path game -s res://tests/feel.gd -- pull
##   godot --headless --path game -s res://tests/feel.gd -- corners [stick]
##   godot --headless --path game -s res://tests/feel.gd -- laps cats ring [stick]
##   godot --headless --path game -s res://tests/feel.gd -- chases cats 3 good 10 [2]     after number 3 of Racer.CAST; or average; beaten twice before; `clear` at the end: without the snow that holds one back

const T := Sim.TICK
const CORNERS := {"right angle": ["cats", "ring", 2940.0], "hairpin": ["rublevka", "ring", 852.0], "fast bend": ["rublevka", "ring", 1558.0]} # map, gathering, and where on the good line


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0].begins_with("car="):
		OpenField.numbers = CarKit.numbers(args[0].trim_prefix("car="))
		args = args.slice(1)
	call("_" + args[0], args.slice(1))
	quit()


# --- On an empty field ------------------------------------------------------------------

func _numbers(_args: PackedStringArray) -> void:
	print("%-12s %6s %6s %6s %6s | %5s %5s | %s" % ["", "0-60", "0-100", "0-130", "top", "60-0", "100-0", "radius at 40, 60, 90 km/h, and how far sideways"])
	for surface: String in OpenField.ONES:
		var car := OpenField.car_on(surface)
		car.gas = 1.0
		var times := {60: 0.0, 100: 0.0, 130: 0.0}
		var t := 0.0
		var top := 0.0
		while t < 100.0 and car.at().x < 1900.0:
			car.tick(T)
			t += T
			top = maxf(top, car.model.vx * 3.6)
			for kmh: int in times:
				if times[kmh] == 0.0 and car.model.vx * 3.6 >= kmh:
					times[kmh] = t
		var stops := []
		for kmh: float in [60.0, 100.0]:
			car = OpenField.car_on(surface, kmh)
			car.brakes = 1.0
			while car.model.speed > 0.3:
				car.tick(T)
			stops.append(car.rolled)
		var bends := ""
		for kmh: float in [40.0, 60.0, 90.0]:
			var found := _circle(surface, kmh)
			bends += "%5.0f m %3.0f°" % found
		print("%-12s %6.1f %6.1f %6.1f %6.0f | %5.0f %5.0f | %s" % [surface, times[60], times[100], times[130], top, stops[0], stops[1], bends])


## Wheel hard over on keys, and just enough gas: the radius of its path, and its angle to it.
func _circle(surface: String, kmh: float) -> Array:
	var car := OpenField.car_on(surface, kmh)
	car.steer = 1.0
	var way := Vector2.ZERO
	var gone := 0.0
	var turned := 0.0
	var angle := 0.0
	for i in 300:
		car.gas = float(car.model.speed < kmh / 3.6)
		car.tick(T)
		if i > 120:
			turned += absf(way.angle_to(car.model.velocity()))
			gone += car.model.speed * T
			angle = maxf(angle, absf(car.model.drift_angle))
		way = car.model.velocity()
	return [gone / turned, rad_to_deg(angle)]


## Ways into a slide, then two seconds with the wheel turned in on the gas, one with the wheel straight, and off the gas.
func _slides(_args: PackedStringArray) -> void:
	var ways := {"wheel": [0.0, false, false], "lift": [0.35, false, false], "brake": [0.35, true, false], "handbrake": [0.35, false, true]} # seconds, brakes, handbrake
	for surface: String in OpenField.ONES:
		for way: String in ways:
			for kmh: float in [45.0, 80.0]:
				print("%-12s %-9s %3d km/h: %s" % [surface, way, kmh, _slide(surface, kmh, ways[way])])


func _slide(surface: String, kmh: float, way: Array) -> String:
	var car := OpenField.car_on(surface, kmh)
	car.gas = 1.0
	for i in 60:
		car.tick(T)
	var words := ""
	var before := car.model.velocity()
	for i in 120 * 5:
		var t := i * T
		car.steer = float(t < 2.35)
		car.gas = float(t >= way[0] and t < 3.35)
		car.brakes = float(way[1] and t < way[0])
		car.handbrake = way[2] and t < way[0]
		car.tick(T)
		if i in [60, 120, 180, 281, 341, 401, 461, 521]:
			words += "%s%3.0f° %3.0f km/h r%4.0f" % [" || wheel straight " if i == 341 else " || off the gas " if i == 461 else " | ", -rad_to_deg(car.model.drift_angle), car.model.speed * 3.6, minf(car.model.speed / maxf(absf(before.angle_to(car.model.velocity())) / T, 0.01), 999.0)]
		before = car.model.velocity()
	return words


## The handbrake held for longer and longer with the wheel turned in and the gas down: when the rear wheels
## stand, how far sideways the car goes within three seconds, and how fast it still is when it is let go.
func _handbrake(_args: PackedStringArray) -> void:
	for surface: String in OpenField.ONES:
		for kmh: float in [45.0, 80.0]:
			var words := ""
			for hold: float in [0.1, 0.2, 0.35, 0.5, 0.75, 1.2]:
				var car := OpenField.car_on(surface, kmh)
				car.gas = 1.0
				car.steer = 1.0
				var stand := INF
				var angle := 0.0
				var left := 0.0
				for i in 120 * 3:
					car.handbrake = i * T < hold
					car.tick(T)
					if car.handbrake:
						left = car.model.speed * 3.6
						if stand == INF and car.model.wheel_speed < 0.1:
							stand = (i + 1) * T
					angle = maxf(angle, rad_to_deg(absf(car.model.drift_angle)))
				words += " | %.2f s: %s %3.0f° %3.0f km/h" % [hold, "locks %.2f" % stand if stand < INF else "    rolls ", angle, left]
			print("%-12s %3d km/h%s" % [surface, kmh, words])


## Second by second flat out: speed, gear and revs.
func _pull(_args: PackedStringArray) -> void:
	for surface: String in OpenField.ONES:
		var car := OpenField.car_on(surface)
		car.gas = 1.0
		var words := ""
		for i in 120 * 26:
			car.tick(T)
			if i % 120 == 119 and i < 1300 or i % 360 == 359:
				words += "%ds %.0f/%d/%.1f  " % [(i + 1) / 120, car.model.vx * 3.6, car.model.gear + 1, car.model.rpm / 1000.0]
		print("%-12s %s" % [surface, words])


# --- On real roads ----------------------------------------------------------------------

func _corners(args: PackedStringArray) -> void:
	for title: String in CORNERS:
		var where: Array = CORNERS[title]
		var plan := TownPlan.of(where[0])
		var line := Rival.plan_line(plan, TownEvent.route_of(plan, plan.map.meet(where[1]))).line
		for surface: String in ["as it lies"] + OpenField.ONES.keys():
			var sums := {}
			for dice in 12:
				var car := FreeCar.new(plan)
				car.becomes(OpenField.numbers)
				var sim := Sim.new(plan)
				if surface != "as it lies":
					_cover(plan, sim.snow, line.at(where[2]), OpenField.ONES[surface])
				var from: float = where[2] - 130.0
				car.place(line.at(from), line.heading(from), 18.0, line.level(from))
				_add(sums, _run(sim, car, line, dice, where[2] + 100.0, "stick" in args))
			_tell("%s, %s" % [title, surface], sums)


func _cover(plan: TownPlan, snow: Snow, near: Vector2, what: Vector3) -> void:
	var cells := PackedByteArray()
	for k in Snow.ACROSS:
		cells.append_array([int(what.x * 255), int(what.y * 255), int(what.z * 255), 255])
	for r in plan.roads.size():
		for i in snow.usual.rows[r]:
			if plan.roads[r].track.points[i].distance_to(near) < 280.0:
				snow.lines[snow.usual.first[r] + i] = cells.duplicate()
				snow._when[snow.usual.first[r] + i] = 0


## Three rounds without traffic.
func _laps(args: PackedStringArray) -> void:
	var plan := TownPlan.of(args[0])
	var line := Rival.plan_line(plan, TownEvent.route_of(plan, plan.map.meet(args[1]))).line
	var sums := {}
	for lap in 3:
		var car := FreeCar.new(plan)
		car.becomes(OpenField.numbers)
		car.place(line.at(20.0), line.heading(20.0), 10.0, line.level(20.0))
		_add(sums, _run(Sim.new(plan), car, line, lap, line.length, "stick" in args))
	_tell("%s, a lap of %.1f km" % [args[0], line.length / 1000.0], sums)


func _run(sim: Sim, car: FreeCar, line: Track, dice: int, to: float, stick: bool) -> Dictionary:
	var who := KeenDriver.new(car, line, dice)
	who.learn()
	who.stick = stick
	who.bold = [0.95, 1.1, 1.25][dice % 3]
	who.flicks = dice % 2 == 0
	sim.cars.append(car)
	var found := {"time": 0.0, "slide": 0.0, "touches": 0, "hard": 0, "hardest": 0.0, "stuck": 0, "fastest": 0.0, "sideways": 0.0, "spins": 0}
	var touching := false
	var spun := false
	while who.laps < 1 and who.u < to and sim.clock < 1500.0:
		who.drive(T)
		sim.step()
		var deep := maxf(car.bank.nose, car.bank.tail)
		if deep > 0.05 and not touching:
			found.touches += 1
			var inward := 0.0
			for i in 4:
				if car.bank._depth[i] > 0.0:
					inward = maxf(inward, car.model.velocity_at(Snowbank.CORNERS[i].x, Snowbank.CORNERS[i].y).dot(car.bank._out[i]))
			found.hardest = maxf(found.hardest, inward)
			found.hard += int(inward > 3.0)
			touching = true
		elif deep == 0.0:
			touching = false
		if car.model.speed > 5.0:
			found.slide = maxf(found.slide, rad_to_deg(absf(atan2(car.model.vy, car.model.vx))))
			found.sideways += T * float(absf(car.model.drift_angle) > 0.2)
		var round_ := car.model.vx < -2.0 and not car.reversing
		found.spins += int(round_ and not spun)
		spun = round_
		found.fastest = maxf(found.fastest, car.model.speed * 3.6)
	found.time = sim.clock
	found.stuck = who.stuck + who.lost
	return found


func _add(sums: Dictionary, one: Dictionary) -> void:
	for what: String in one:
		sums.get_or_add(what, []).append(one[what])


func _tell(title: String, sums: Dictionary) -> void:
	var n := float(sums.time.size())
	var sum := func(what: String) -> float: return sums[what].reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	print("%-28s %6.1f s, %3.0f km/h at most, slides to %3.0f° and for %5.1f s, %5.2f touches, %5.2f of them hard (up to %4.1f m/s), stuck %.2f, spun %.2f" % [title, sum.call("time") / n, sums.fastest.max(),
		sum.call("slide") / n, sum.call("sideways") / n, sum.call("touches") / n, sum.call("hard") / n, sums.hardest.max(), sum.call("stuck") / n, sum.call("spins") / n])


# --- After street racers ----------------------------------------------------------------

func _chases(args: PackedStringArray) -> void:
	var plan := TownPlan.of(args[0])
	var how: Dictionary = Pursuer.GOOD if args[2] == "good" else Pursuer.AVERAGE
	var won := 0
	var ends := []
	for dice in int(args[3]):
		var chase := Pursuer.go(plan, int(args[1]), how, dice, int(args[4]) if args.size() > 4 else 0, not "clear" in args)
		won += int(chase.state == Pursuit.PASSED)
		ends.append("%s %d s" % [["comes", "goes on", "PASSED", "lost", "taken", "off"][chase.state], chase.time])
	print("%-9s %-8s %-8s %2d of %s   %s" % [args[0], Racer.CAST[int(args[1])].name, args[2], won, args[3], ", ".join(ends)])
