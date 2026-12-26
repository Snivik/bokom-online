extends Check
## What the car must be able to do on each surface, as numbers, and that its physics stay sane.
## tests/feel.gd prints more of them, for whoever tunes.
##   godot --headless --path game -s res://tests/car_model_test.gd

const T := Sim.TICK
# Per surface: seconds to 60 and to 100 km/h, top speed, metres to stop from 60 and from 100, radius of a circle at 60.
const SHOULD := {
	"asphalt": [3.5, 8.1, 147.0, 15.0, 41.0, 24.0],
	"packed snow": [3.8, 8.8, 144.0, 17.0, 47.0, 27.0],
	"loose snow": [4.4, 13.2, 129.0, 18.0, 47.0, 30.0],
	"ice": [6.6, 11.7, 146.0, 26.0, 71.0, 44.0],
}


func _init() -> void:
	_numbers()
	_slides()
	_engine()
	_hills()
	_sane()
	done()


func _numbers() -> void:
	for surface: String in SHOULD:
		var is_now := [_reach(surface, 60.0), _reach(surface, 100.0), _top(surface), _stop(surface, 60.0), _stop(surface, 100.0), _circle(surface, 60.0)]
		var off := 0.0
		for i in is_now.size():
			off = maxf(off, absf(is_now[i] / SHOULD[surface][i] - 1.0))
		check(off < 0.10, "%s: 0 to 60 in %.1f s and to 100 in %.1f s, %.0f km/h at most, stops from 60 in %.0f m and from 100 in %.0f m, a circle of %.0f m at 60" % ([surface] + is_now))
	check(_circle("packed snow", 40.0) < 12.0, "a street corner of 12 m can be taken at 40 km/h on packed snow")
	# A tap on a key is a small correction, also when it goes fast.
	var car := OpenField.car_on("packed snow", 110.0)
	for i in 120:
		car.gas = 0.6
		car.steer = float(i < 12)
		car.tick(T)
	check(rad_to_deg(absf(car.model.yaw - PI / 2.0)) < 5.0, "a tap on a key at 110 km/h turns the car by %.1f degrees" % rad_to_deg(absf(car.model.yaw - PI / 2.0)))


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
	for surface: String in SHOULD:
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
	check(car.model.wheel_speed == 0.0 and most > CarModel.LIMIT - 100.0 and most <= CarModel.LIMIT + 150.0 and cuts > 2, "on the handbrake the wheels stand and the revs follow the gas up to %.0f, where the limiter cuts in (%d times)" % [most, cuts])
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
	var held := [0.0, 0.0, 0.0, 0.0, 0.0]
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
	check(held.min() > 1.0 and gear == 4 and drops.size() == 4 and drops.min() > 600.0, "five gears, %s seconds in each, and the revs drop by %s" % [held.map(func(s: float) -> float: return snappedf(s, 0.1)), drops.map(func(r: float) -> int: return int(r))])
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
	var route := TownEvent.route_of(plan, plan.map.event("route"))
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
	var one := CarModel.new()
	var other := CarModel.new()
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
		fine = fine and is_finite(one.x + one.z + one.yaw + one.rpm) and one.speed < 48.0 and absf(one.yaw_rate) < 5.0 and one.rpm < CarModel.LIMIT + 200.0
		if i % 960 > 780 and one.speed > 2.0:
			gained = maxf(gained, _energy(one) - had)
	check(apart < 1e-6, "it drives to the left as it does to the right (%s apart after two minutes)" % String.num_scientific(apart))
	check(fine, "two minutes of wild driving stay sane")
	check(gained < 400.0, "off the gas nothing pushes it: %.0f J gained in a tick at most, of about 200000" % gained)


func _energy(car: CarModel) -> float:
	return 0.5 * CarModel.MASS * (car.vx * car.vx + car.vy * car.vy) + 0.5 * CarModel.YAW_INERTIA * car.yaw_rate * car.yaw_rate + 0.5 * CarModel.WHEEL_INERTIA * car.wheel_speed * car.wheel_speed
