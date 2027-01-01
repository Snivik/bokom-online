extends Check
## What the car must be able to do on each surface, as numbers, and that its physics stay sane.
## tests/feel.gd prints more of them, for whoever tunes.
##   godot --headless --path game -s res://tests/car_model_test.gd -- ore     only one car

const T := Sim.TICK
# Per surface: seconds to 60 and to 100 km/h, top speed, metres to stop from 60 and from 100, radius of a circle at 60.
const SHOULD := {
	"2105": {
		"asphalt": [3.5, 8.1, 147.0, 15.0, 41.0, 24.0],
		"packed snow": [3.8, 8.8, 144.0, 17.0, 47.0, 27.0],
		"loose snow": [4.4, 13.2, 129.0, 18.0, 47.0, 30.0],
		"ice": [6.6, 11.7, 146.0, 26.0, 71.0, 44.0],
	},
	"ore": { # weaker, lighter, and in loose snow it never gets to 100
		"asphalt": [3.9, 9.5, 150.0, 15.0, 40.0, 23.0],
		"packed snow": [4.2, 10.7, 146.0, 17.0, 46.0, 27.0],
		"loose snow": [5.3, 60.0, 94.0, 17.0, 44.0, 27.0],
		"ice": [5.8, 12.3, 149.0, 25.0, 69.0, 50.0],
	},
	"tvaa": { # the estate: 100 kg more, and the wind stands on its doors
		"asphalt": [4.1, 10.8, 145.0, 15.0, 41.0, 24.0],
		"packed snow": [4.3, 11.8, 142.0, 17.0, 47.0, 28.0],
		"loose snow": [5.0, 60.0, 96.0, 18.0, 47.0, 30.0],
		"ice": [5.4, 12.4, 144.0, 26.0, 70.0, 49.0],
	},
	"tvaa2": { # the estate for races: a little less to carry
		"asphalt": [4.0, 10.5, 146.0, 15.0, 41.0, 24.0],
		"packed snow": [4.2, 11.4, 143.0, 17.0, 47.0, 28.0],
		"loose snow": [4.9, 60.0, 96.0, 18.0, 47.0, 30.0],
		"ice": [5.3, 12.1, 144.0, 25.0, 70.0, 49.0],
	},
	# The one with diodes has no numbers of its own, so it has to do what the estate does.
	"tvaafir": { # and the estate with fir branches on its rack
		"asphalt": [4.2, 11.1, 144.0, 15.0, 40.0, 23.0],
		"packed snow": [4.3, 12.2, 141.0, 17.0, 46.0, 28.0],
		"loose snow": [5.1, 60.0, 95.0, 18.0, 46.0, 30.0],
		"ice": [5.3, 12.6, 143.0, 25.0, 69.0, 49.0],
	},
	"ore9": { # the same with less in it
		"asphalt": [3.8, 9.2, 150.0, 15.0, 40.0, 23.0],
		"packed snow": [4.1, 10.1, 147.0, 17.0, 46.0, 27.0],
		"loose snow": [4.7, 60.0, 100.0, 17.0, 46.0, 29.0],
		"ice": [5.8, 12.1, 148.0, 25.0, 68.0, 50.0],
	},
	"ore9fir": { # that one with fir branches on its roof: a little slower, and no better for it
		"asphalt": [3.8, 9.4, 148.0, 15.0, 39.0, 23.0],
		"packed snow": [4.1, 10.4, 145.0, 17.0, 45.0, 27.0],
		"loose snow": [4.8, 60.0, 99.0, 17.0, 45.0, 29.0],
		"ice": [5.8, 12.2, 146.0, 24.0, 67.0, 49.0],
	},
}

var which := "2105"


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for car: String in CarKit.DRIVEN:
		if wanted.is_empty() or car in wanted:
			which = car
			OpenField.numbers = CarKit.numbers(car)
			print("--- ", car)
			_numbers()
			_rolling_starts()
			_slides()
			_handbrake()
			_engine()
			_hills()
			_sane()
	done()


func _numbers() -> void:
	for surface: String in SHOULD.get(which, SHOULD.get(CarKit.model(which))):
		var is_now := [_reach(surface, 60.0), _reach(surface, 100.0), _top(surface), _stop(surface, 60.0), _stop(surface, 100.0), _circle(surface, 60.0)]
		var off := 0.0
		for i in is_now.size():
			off = maxf(off, absf(is_now[i] / SHOULD.get(which, SHOULD.get(CarKit.model(which)))[surface][i] - 1.0))
		check(off < 0.10, "%s: 0 to 60 in %.1f s and to 100 in %.1f s, %.0f km/h at most, stops from 60 in %.0f m and from 100 in %.0f m, a circle of %.0f m at 60" % ([surface] + is_now))
	var bend := 12.0 if which == "2105" else 14.0 # the first gear of the Öre is too long to pull it round tighter
	check(_circle("packed snow", 40.0) < bend, "a street corner of %.0f m can be taken at 40 km/h on packed snow" % bend)
	# A tap on a key is a small correction, also when it goes fast.
	var car := OpenField.car_on("packed snow", 110.0)
	for i in 120:
		car.gas = 0.6
		car.steer = float(i < 12)
		car.tick(T)
	check(rad_to_deg(absf(car.model.yaw - PI / 2.0)) < 5.0, "a tap on a key at 110 km/h turns the car by %.1f degrees" % rad_to_deg(absf(car.model.yaw - PI / 2.0)))


## On the gas while it rolls slowly in first gear: clutch and wheels once caught each other there, and it stayed at 12 km/h.
func _rolling_starts() -> void:
	var slow := 0
	var all := 0
	for grip: float in [0.6, 0.95, 1.15]:
		for v in range(0, 40, 2):
			for apart: float in [-300.0, 30.0, 200.0]: # the revs of the engine above those of the wheels
				var m := CarModel.new(CarKit.numbers(which))
				m.grip_front = grip
				m.grip_rear = grip
				m.vx = v * 0.2
				m.wheel_speed = maxf(m.vx - 0.12, 0.0)
				m.throttle = 1.0
				m.rpm = maxf(CarModel.IDLE, m.wheel_speed * m.turns * m.gears[0] * m.final_drive + apart)
				for i in 4 * 120:
					m.step(0.0, 1.0, 0.0, false, false, T)
				all += 1
				slow += int(m.vx < maxf(v * 0.2 + 2.0, 6.0))
	check(slow == 0, "on the gas it pulls away from any slow speed: %d of %d starts hang" % [slow, all])


func _reach(surface: String, kmh: float) -> float:
	var car := OpenField.car_on(surface)
	car.gas = 1.0
	var t := 0.0
	while car.model.vx < kmh / 3.6 and t < 60.0:
		car.tick(T)
		t += T
	return t


func _top(surface: String) -> float:
	var car := OpenField.car_on(surface, 90.0)
	car.gas = 1.0
	while car.at().x < 1900.0:
		car.tick(T)
	return car.model.speed * 3.6


func _stop(surface: String, kmh: float) -> float:
	var car := OpenField.car_on(surface, kmh)
	car.brakes = 1.0
	while car.model.speed > 0.3:
		car.tick(T)
	return car.rolled


## Radius of the path with the wheel hard over and just enough gas.
func _circle(surface: String, kmh: float) -> float:
	var car := OpenField.car_on(surface, kmh)
	car.steer = 1.0
	var way := Vector2.ZERO
	var gone := 0.0
	var turned := 0.0
	for i in 300:
		car.gas = float(car.model.speed < kmh / 3.6)
		car.tick(T)
		if i > 120:
			turned += absf(way.angle_to(car.model.velocity()))
			gone += car.model.speed * T
		way = car.model.velocity()
	return gone / turned


## Lift, brake or pull the handbrake and turn in on keys, hold it on the gas, then let go of the wheel.
func _slides() -> void:
	var angles := {}
	for surface: String in SHOULD.get(which, SHOULD.get(CarKit.model(which))):
		for way: String in ["lift", "brake", "handbrake"]:
			var car := OpenField.car_on(surface, 75.0)
			var least := INF
			var most := 0.0
			var back := 0.0
			var turned := 0.0
			var going := car.model.velocity()
			for i in 120 * 4:
				var t := i * T
				car.steer = float(t < 2.6)
				car.gas = float(t > 0.35)
				car.brakes = float(way == "brake" and t < 0.35)
				car.handbrake = way == "handbrake" and t < 0.35
				car.tick(T)
				var angle := -rad_to_deg(car.model.drift_angle)
				if t > 1.4 and t < 2.6:
					least = minf(least, angle)
					most = maxf(most, angle)
					turned += going.angle_to(car.model.velocity())
				going = car.model.velocity()
				if t > 2.6:
					back = minf(back, angle)
			angles[surface + way] = most
			check(least > 13.0 and most < 48.0 and rad_to_deg(turned) > (18.0 if surface == "ice" else 30.0) and absf(rad_to_deg(car.model.drift_angle)) < 4.0 and back > -6.0,
				"%s, %s: slides at %.0f to %.0f degrees, the way it goes turns %.0f more in 1.2 s, and it straightens without a snap (%.0f back)" % [surface, way, least, most, rad_to_deg(turned), -back])
	check(angles["asphalthandbrake"] < angles["packed snowhandbrake"] and angles["asphaltlift"] < angles["packed snowlift"], "wide slides belong to packed snow, short ones to asphalt")
	for surface: String in ["packed snow", "loose snow"]: # round a lamp post for as long as one likes
		var car := OpenField.car_on(surface, 50.0)
		car.steer = 1.0
		car.gas = 1.0
		var least := INF
		for i in 120 * 20:
			car.tick(T)
			if i > 360:
				least = minf(least, absf(rad_to_deg(car.model.drift_angle)))
		check(least > 20.0 and car.model.speed > 9.0, "%s: circles go on for 20 s at %.0f km/h and never less than %.0f degrees" % [surface, car.model.speed * 3.6, least])


## The handbrake pulls the harder the longer it is held: a tap only drags, and it takes a proper pull to lock the wheels.
func _handbrake() -> void:
	for surface: String in OpenField.ONES:
		var car := OpenField.car_on(surface, 60.0)
		car.handbrake = true
		var slower := [] # km/h lost in each tenth of a second
		var stand := INF
		for i in 120:
			if i % 12 == 0:
				slower.append(car.model.speed * 3.6)
			car.tick(T)
			if stand == INF and car.model.wheel_speed == 0.0:
				stand = (i + 1) * T
		for i in slower.size() - 1:
			slower[i] -= slower[i + 1]
		check(slower[0] < 1.0 and slower[1] > slower[0] and slower[2] > slower[1] and slower[3] > slower[2] - 0.1 and stand > 0.35 and stand < CarModel.PULLING + 0.25,
			"%s: the handbrake takes %.1f, %.1f, %.1f and %.1f km/h in the first four tenths of a second, and the wheels stand after %.2f s" % [surface, slower[0], slower[1], slower[2], slower[3], stand])
	var car := OpenField.car_on("packed snow", 60.0)
	car.handbrake = true
	for i in 60:
		car.tick(T)
	var up := car.model.lever
	car.handbrake = false
	car.tick(T)
	check(up > 0.7 and up < 1.0 and car.model.lever == 0.0, "half a second lifts the lever %.0f%% of the way, and let go it drops at once" % (up * 100.0))
	car.handbrake = true
	car.tick(T)
	check(car.model.lever < 0.05, "and the next pull starts from the bottom")


## Wheels and engine part on the handbrake, while the gear changes, and where the wheels spin.
func _engine() -> void:
	var car := OpenField.car_on("packed snow", 60.0)
	car.handbrake = true
	car.gas = 1.0
	var most := 0.0
	var cuts := 0
	var was := 0.0
	for i in 150:
		car.tick(T)
		most = maxf(most, car.model.rpm)
		cuts += int(car.model.pulls() < 0.2 and was >= 0.2)
		was = car.model.pulls()
	check(car.model.wheel_speed == 0.0 and most > car.model.limit - 100.0 and most <= car.model.limit + 150.0 and cuts > 2, "on the handbrake the wheels stand and the revs follow the gas up to %.0f, where the limiter cuts in (%d times)" % [most, cuts])
	car.handbrake = false
	for i in 18:
		car.tick(T)
	check(car.model.wheel_speed > 8.0, "let go, and the clutch kicks the wheels from 0 to %.0f km/h in 0.15 s" % (car.model.wheel_speed * 3.6))
	car = OpenField.car_on("packed snow", 60.0)
	var before := car.model.rpm
	car.handbrake = true
	for i in 60:
		car.tick(T)
	check(car.model.rpm < before and car.model.rpm > 1200.0, "without gas they fall slowly, from %.0f to %.0f in half a second" % [before, car.model.rpm])
	# Every gear has its use, and one hears the change.
	car = OpenField.car_on("asphalt")
	car.gas = 1.0
	var held := car.model.gears.map(func(_ratio: float) -> float: return 0.0)
	var drops := []
	var gear := 0
	var high := 0.0
	var low := INF
	var since := 0.0
	while car.at().x < 1900.0:
		car.tick(T)
		held[car.model.gear] += T
		since += T
		if car.model.gear != gear:
			drops.append(0.0)
			gear = car.model.gear
			high = low
			since = 0.0
		if drops and since < 0.4:
			drops[-1] = maxf(drops[-1], high - car.model.rpm)
		low = car.model.rpm
	check(held.min() > 1.0 and gear == held.size() - 1 and drops.size() == gear and drops.min() > 600.0, "%d gears, %s seconds in each, and the revs drop by %s" % [held.size(), held.map(func(s: float) -> float: return snappedf(s, 0.1)), drops.map(func(r: float) -> int: return int(r))])
	car = OpenField.car_on("ice", 50.0)
	least_revs(car, "locked wheels on ice", 0.0, 1.0)
	car = OpenField.car_on("asphalt")
	car.held = true
	car.gas = 1.0
	for i in 90:
		car.tick(T)
	check(car.model.rpm > 5000.0 and car.model.speed == 0.0, "on the start line the engine revs to %.0f, and the car stands" % car.model.rpm)


func least_revs(car: FreeCar, what: String, gas: float, brakes: float) -> void:
	var least := INF
	for i in 240:
		car.gas = gas
		car.brakes = brakes
		car.tick(T)
		least = minf(least, car.model.rpm)
	check(least >= CarModel.IDLE - 1.0, "%s do not stall it (%.0f rpm)" % [what, least])


## The steepest places of the longest map, from standing, up the hill.
func _hills() -> void:
	var plan := TownPlan.of("rublevka")
	var route := TownEvent.route_of(plan, plan.map.meet("ring"))
	var places := []
	for i in int(route.length / 50.0):
		var u := i * 50.0
		places.append([plan.climb(route.at(u), route.level(u)).dot(route.heading(u)), u])
	places.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0]) > absf(b[0]))
	for surface: String in ["packed snow", "loose snow"]:
		var slowest := INF
		for place: Array in places.slice(0, 12):
			var u: float = place[1]
			var way := signf(place[0])
			var car := FreeCar.new(plan)
			car.becomes(OpenField.numbers)
			car.analog = true
			car.place(route.at(u), route.heading(u) * way, 0.0, route.level(u))
			car.tread.under.fill(OpenField.ONES[surface])
			car.tread._weigh()
			car.gas = 1.0
			for k in 120 * 5:
				u = route.locate(car.at(), u).x
				car.steer = clampf(car.forward().angle_to(route.at(u + way * (8.0 + car.model.speed * 0.5)) - car.at()) * 2.5, -1.0, 1.0)
				car.tick(T)
			slowest = minf(slowest, car.model.vx * 3.6)
		check(slowest > 25.0, "%s: from standing it gets up the steepest hills of rublevka (%.0f %%), and does %.0f km/h or more after 5 s" % [surface, absf(places[0][0]) * 100.0, slowest])


func _sane() -> void:
	# Left and right are alike.
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var one := CarModel.new(OpenField.numbers)
	var other := CarModel.new(OpenField.numbers)
	var apart := 0.0
	var fine := true
	var gained := 0.0
	var inputs := [0.0, 0.0, 0.0, false]
	for i in 120 * 120:
		if i % 60 == 0:
			inputs = [dice.randi_range(-1, 1), float(dice.randf() < 0.65), float(dice.randf() < 0.15), dice.randf() < 0.1]
			if i % 960 >= 720: # nothing but the way it still has in it
				inputs = [inputs[0], 0.0, 0.0, false]
		var had := _energy(one)
		one.step(inputs[0], inputs[1], inputs[2], inputs[3], false, T)
		other.step(-inputs[0], inputs[1], inputs[2], inputs[3], false, T)
		apart = maxf(apart, maxf(maxf(absf(one.vx - other.vx), absf(one.vy + other.vy)), absf(one.yaw_rate + other.yaw_rate)))
		fine = fine and is_finite(one.x + one.z + one.yaw + one.rpm) and one.speed < 48.0 and absf(one.yaw_rate) < 5.0 and one.rpm < one.limit + 200.0
		if i % 960 > 780 and one.speed > 2.0:
			gained = maxf(gained, _energy(one) - had)
	check(apart < 1e-6, "it drives to the left as it does to the right (%s apart after two minutes)" % String.num_scientific(apart))
	check(fine, "two minutes of wild driving stay sane")
	check(gained < 0.003 * 200000.0 * one.mass / 1100.0, "off the gas nothing pushes it: %.0f J gained in a tick at most, of about 200000" % gained)
	# The wheel turned while it stands: nothing may push it round or aside.
	var stands := CarModel.new(OpenField.numbers)
	for i in 120 * 4:
		stands.step(1.0, 0.0, 0.0, false, false, T)
	check(Vector2(stands.x, stands.z).length() < 0.02 and absf(stands.yaw) < 0.005, "turning the wheel on the spot does not move it (%.3f m, %.3f rad)" % [Vector2(stands.x, stands.z).length(), absf(stands.yaw)])


func _energy(car: CarModel) -> float:
	return 0.5 * car.mass * (car.vx * car.vx + car.vy * car.vy) + 0.5 * car.yaw_inertia * car.yaw_rate * car.yaw_rate + 0.5 * car.wheel_inertia * car.wheel_speed * car.wheel_speed
