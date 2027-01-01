extends Check
## What snowbanks do to those who meet them: hold a nose, pull in a front wheel, push back a tail.
##   godot --headless --path game -s res://tests/snowbank_test.gd -- nose drag tail others seen [ore]     which car

const T := Sim.TICK
const F := 1.0 / 60.0
const START := 330.0

var plan := TownPlan.of(GameMap.DEFAULT)
var road := plan.roads[3].track # улица Победы
var car := FreeCar.new(plan)


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	if "ore" in wanted:
		car.becomes(CarKit.numbers("ore"))
		wanted.remove_at(wanted.find("ore"))
	for part: String in ["nose", "drag", "tail", "others", "seen"]:
		if wanted.is_empty() or part in wanted:
			call("_" + part)
	done()


## At the bank on the right, going there `degrees` off the road, with the nose `turned` away from that.
func meet(kmh: float, degrees: float, turned := 0.0, who := car) -> void:
	var way := road.heading(START).rotated(deg_to_rad(degrees))
	var facing := way.rotated(deg_to_rad(-turned))
	var d := 0.0
	who.place(road.at(START), facing)
	while in_snow(who) < 0.0:
		d += 0.02
		who.place(road.beside(START, d), facing)
	var moving := way * kmh / 3.6
	who.model.vx = moving.dot(who.forward())
	who.model.vy = moving.dot(who.right())
	who.model.speed = moving.length()
	who.model.wheel_speed = who.model.vx
	who.analog = true


## Metres that the deepest corner is in the snow.
func in_snow(who: FreeCar) -> float:
	var deepest := -INF
	for corner in Snowbank.CORNERS:
		deepest = maxf(deepest, plan.edge(who.at() + who.forward() * corner.x + who.right() * corner.y))
	return deepest


func along(who: FreeCar) -> float:
	var goal := road.at(road.locate(who.at(), START, 200.0).x + 6.0 + who.model.speed * 0.55)
	return clampf(who.forward().angle_to(goal - who.at()) * 2.5, -1.0, 1.0)


func go(seconds: float, steer: float, gas: float, brakes := 0.0) -> void:
	car.steer = steer
	car.gas = gas
	car.brakes = brakes
	for i in int(seconds / T):
		car.tick(T)


## Seconds until it is out of the snow. "rock" goes back and forth with `foot` until it is free, "reverse" only back.
func out(how: String, foot := 1.0) -> float:
	var t := 0.0
	var since := 0.0
	var back := true
	var moved := false
	while t < 20.0 and in_snow(car) > -0.1:
		since += T
		moved = moved or absf(car.model.vx) > 0.25 and (car.model.vx < 0.0) == back
		if not car.bank.held:
			back = true
		elif how == "rock" and (moved and absf(car.model.vx) < 0.12 or since > 1.6 and absf(car.model.vx) < 0.5):
			back = not back
			since = 0.0
			moved = false
		go(T, 0.0, 0.0 if back else foot, foot if back else 0.0)
		t += T
	return t


func _nose() -> void:
	meet(8.0, 90.0)
	go(1.0, 0.0, 0.3)
	var held := car.bank.held
	var nudge := out("reverse")
	check(not held and nudge < 2.5, "a nudge at walking pace is only a nudge, out in %.1f s" % nudge)
	var loose: Array[String] = []
	var ways := {60.0: 0.0, 90.0: 0.0}
	var shallow := INF
	for kmh: float in [40.0, 60.0, 90.0, 120.0]:
		for degrees: float in [60.0, 90.0]:
			meet(kmh, degrees)
			var at := car.at()
			go(1.5, 0.0, 0.4)
			ways[degrees] = maxf(ways[degrees], car.at().distance_to(at))
			shallow = minf(shallow, car.bank.nose)
			at = car.at()
			go(1.0, 0.0, 1.0)
			if not car.bank.held or car.at().distance_to(at) > 0.4 or car.model.wheel_speed < 5.0:
				loose.append("%d km/h at %d°" % [kmh, degrees])
	check(loose.is_empty(), "from 40 km/h dead on it is stuck, and its wheels spin %s" % [loose if loose else ""])
	check(ways[90.0] < 3.0 and ways[60.0] < 6.5 and shallow > 1.2, "it stops within %.1f m, or %.1f m at 60°, its nose %.1f m deep" % [ways[90.0], ways[60.0], shallow])
	var worst := {"rock": 0.0, "reverse": 0.0}
	for kmh: float in [40.0, 60.0, 90.0, 120.0]:
		for degrees: float in [30.0, 60.0, 90.0]:
			for how: String in worst:
				meet(kmh, degrees)
				go(4.0, 0.0, 0.4)
				worst[how] = maxf(worst[how], out(how))
	check(worst.rock < 8.5 and worst.reverse < 11.0, "rocking gets it out in %.1f s at worst, only reversing in %.1f s" % [worst.rock, worst.reverse])
	var times := []
	for foot: float in [0.6, 1.0]:
		meet(60.0, 90.0)
		go(2.0, 0.0, 0.4)
		times.append(out("rock", foot))
	check(times[0] < times[1] - 0.8 and times[0] > 2.0, "a light foot is quicker: %.1f s against %.1f s" % times)
	# From everywhere, also facing the wrong way.
	var deepest := 0.0
	var knock := 0.0
	var stuck: Array[String] = []
	for speed: float in [6.0, 14.0, 24.0, 38.0]:
		for angle: float in [8.0, 25.0, 50.0, 90.0, 150.0]:
			for side: float in [-1.0, 1.0]:
				car.place(road.at(START), road.heading(START).rotated(deg_to_rad(angle) * side), speed)
				car.steer = 0.0
				car.gas = 0.0
				car.brakes = 0.0
				for i in 120 * 3:
					car.tick(T)
					deepest = maxf(deepest, car.edge)
				knock = maxf(knock, car.hit)
				if in_snow(car) > 0.0 and out("rock") > 10.0:
					stuck.append("%.0f m/s at %.0f°" % [speed, angle * side])
	check(deepest < 2.6 and knock > 3.0, "the middle of a car gets no further than %.1f m into the snow, lamp posts stand at 3.0" % deepest)
	check(stuck.is_empty(), "there is always a way out %s" % [stuck if stuck else ""])


## Whether it ends up stuck, and what share of its speed it had when it was slowest in the first two seconds.
## Follows the road again `late` seconds after the first touch, off the gas while the nose is in; -1 leans on.
func drag(kmh: float, degrees: float, late: float) -> Array:
	meet(kmh, degrees)
	var stuck := false
	var slowest := 1.0
	for i in int(4.0 / T):
		var wakes := late >= 0.0 and i * T > late
		var steer := along(car) if wakes or late < 0.0 else 0.0
		go(T, steer, 1.0 if late < 0.0 else 0.0 if wakes and car.bank.nose > 0.0 else 0.6)
		stuck = stuck or car.bank.held
		if i * T < 2.0:
			slowest = minf(slowest, car.model.speed * 3.6 / kmh)
	return [stuck, slowest]


func _drag() -> void:
	var free: Array[String] = []
	var caught: Array[String] = []
	var slow := 0.0
	for kmh: float in [40.0, 60.0, 90.0]:
		for degrees: float in [15.0, 30.0]:
			var what := "%d km/h at %d°" % [kmh, degrees]
			if not drag(kmh, degrees, -1.0)[0]:
				free.append(what)
			var saved := drag(kmh, degrees, 0.35)
			if saved[0]:
				caught.append(what)
			slow = maxf(slow, saved[1])
	check(free.is_empty() or (car.MASS < 1200.0 and free.size() == 1 and free[0] == "40 km/h at 15°"), "whoever leans on the bank with the gas down is pulled in and stuck %s" % [free if free else ""])
	check(caught.is_empty(), "whoever lifts off and steers out at once gets away %s" % [caught if caught else ""])
	check(slow < 0.9, "but loses speed (at best %.0f%% is left)" % (slow * 100.0))
	check(drag(60.0, 15.0, 0.8)[0], "too late, and the snow has the car")
	drag(60.0, 15.0, -1.0)
	var turned := rad_to_deg(road.heading(START).rotated(deg_to_rad(15.0)).angle_to(car.forward()))
	check(turned > 5.0, "the snow has turned its nose in by %.0f°, against the wheel" % turned)
	# Slowly, with the wheel turned away from the bank: the car gets out, or it is held and its driver is told so.
	var longest := 0.0
	for foot: float in [0.6, 1.0]:
		for kmh: float in [0.0, 10.0]:
			for degrees: float in [0.0, 20.0, 40.0]:
				for deep: float in [0.15, 0.3, 0.5, 0.8]:
					meet(kmh, degrees)
					while in_snow(car) < deep:
						car.shift(plan.outward(car.at()) * 0.02)
					var t := 0.0
					while t < 20.0 and not car.bank.held and in_snow(car) > 0.0:
						go(T, along(car), foot)
						t += T
					longest = maxf(longest, t)
	check(longest < 7.0, "nobody crawls along in the snow for longer than %.1f s without being held" % longest)
	# A kiss at speed costs some, and does not stop the car.
	car.place(road.beside(START, 2.0), road.heading(START).rotated(deg_to_rad(7.0)), 22.0)
	for i in 180:
		go(T, along(car) if i > 40 else 0.0, 0.7)
	check(car.model.speed > 13.0 and not car.bank.held, "brushing the bank at 79 km/h leaves %.0f km/h" % (car.model.speed * 3.6))


func _tail() -> void:
	var stuck: Array[String] = []
	var crooked: Array[String] = []
	var kept := INF
	var deep := 0.0
	var knock := 0.0
	for kmh: float in [40.0, 60.0, 90.0]:
		for degrees: float in [5.0, 15.0, 30.0]:
			meet(kmh, degrees, 35.0)
			car.hit = 0.0
			var held := false
			for i in int(2.0 / T):
				go(T, along(car) if i * T > 0.2 else 0.0, 0.7)
				held = held or car.bank.held
				deep = maxf(deep, car.bank.tail)
			knock = maxf(knock, car.hit)
			var what := "%d km/h at %d°" % [kmh, degrees]
			if held:
				stuck.append(what)
			if car.forward().angle_to(road.heading(road.locate(car.at(), START, 200.0).x)) > 0.35:
				crooked.append(what)
			kept = minf(kept, car.model.speed * 3.6 / kmh)
	check(stuck.is_empty() and deep > 0.4, "a tail in the snow is never held, up to %.1f m deep %s" % [deep, stuck if stuck else ""])
	check(crooked.is_empty(), "and the bank helps to straighten the car %s" % [crooked if crooked else ""])
	check(kept > (0.2 if car.MASS < 1200.0 else 0.5), "at least %.0f%% of the speed is left after two seconds" % (kept * 100.0))
	check(knock < 2.5, "nor is it a knock that would end a slide (%.1f m/s)" % knock)


func _others() -> void:
	# Somebody else can knock you free.
	meet(60.0, 90.0)
	go(1.0, 0.0, 0.0)
	var held := car.bank.held
	car.struck(1.0)
	var touched := car.bank.held
	car.struck(5.0)
	var free := out("reverse")
	check(held and touched and not car.bank.held and free < 3.0, "a good knock from another car sets it free (out in %.1f s)" % free)
	# The computer's drivers get themselves out.
	var line := Rival.plan_line(plan, TownEvent.route_of(plan, plan.map.event("race")))
	var sim := Sim.new(plan)
	var rival := FreeCar.new(plan)
	sim.cars.append(rival)
	sim.drivers.append(Rival.new(rival, line, 0.9))
	var worst := 0.0
	for degrees: float in [40.0, 90.0]:
		var u := 300.0
		rival.place(line.line.at(u), line.line.heading(u).rotated(deg_to_rad(degrees)), 14.0)
		rival.gas = 0.5
		var i := 0
		while not rival.bank.held and i < 360:
			rival.tick(T)
			i += 1
		var was := rival.bank.held
		var t := 0.0
		while t < 20.0 and (rival.bank.held or rival.edge > -1.0 or rival.model.vx < 3.0):
			sim.step()
			t += T
		worst = maxf(worst, t if was else INF)
	check(worst < 9.0, "a rival rocks itself out and is on its way after %.1f s" % worst)
	# Where no snow is piled up nothing holds a car.
	var wrong: Array[String] = []
	var tried := 0
	for id in GameMap.ids():
		var there := TownPlan.of(id)
		for r in there.roads.size():
			var track: Track = there.roads[r].track
			for k in 3: # near both ends, and in the middle
				var u := track.length * (0.2 + 0.3 * k)
				var level := track.level(u)
				var roof := there.sheltered(track.at(u), level)
				if not roof and there.kind_at(track.at(u), level).bank > 0.4:
					continue
				tried += 1
				var visitor := FreeCar.new(there)
				visitor.place(track.at(u), Track.right_of(track.heading(u)), 14.0, level)
				visitor.analog = true
				for i in 240:
					visitor.tick(T)
				visitor.brakes = 1.0
				var t := 0.0
				while t < 12.0 and visitor.edge > -1.0:
					visitor.tick(T)
					t += T
				if t > (3.0 if roof else 6.0):
					wrong.append("%s road %d at %d m: %.1f s" % [id, r, u, t])
	check(wrong.is_empty() and tried > 0, "under roofs and at low banks reversing is enough, at %d places %s" % [tried, wrong if wrong else ""])
	# Put back on the road it has to be dug out first.
	car.place(road.at(START), road.heading(START))
	car.wait = FreeCar.DUG_OUT
	go(FreeCar.DUG_OUT - 0.1, 0.0, 1.0)
	car.shove(Vector2(4000, 0), Vector2.ZERO)
	var stood := car.at().distance_to(road.at(START))
	go(1.0, 0.0, 1.0)
	check(stood < 0.01 and car.model.speed > 0.5, "after a rescue the car stands for %.0f seconds" % FreeCar.DUG_OUT)


func _seen() -> void:
	# Snow on the windscreen, and the wipers at their usual pace.
	var covered := 0.0
	var blind := 0.0 # seconds, when it comes at the worst moment
	var left := 0.0
	for k in 8:
		var blades := Wipers.new()
		blades.mode = Wipers.SLOW
		var powder := GlassPowder.new()
		var since := -1.0 - k * 0.25
		while since < 3.0:
			if since < 0.0 and since + F >= 0.0:
				powder.bury(0.92)
				covered = powder.in_view()
			since += F
			blades.tick(F, 10.0 + since)
			powder.tick(F, 10.0 + since, blades, 0.0, 0.0, 0.0, 0.8)
			if since > 0.0 and powder.in_view() > 0.4:
				blind = maxf(blind, since)
		left = maxf(left, powder.in_view())
	check(covered > 0.6 and blind < 2.5 and left < 0.15, "a nose hit covers the glass (%.2f), the wipers clear it in %.1f s at worst" % [covered, blind])
	# Each blow is told once.
	meet(60.0, 90.0)
	var blows := 0
	var hardest := 0.0
	for i in 240:
		go(T, 0.0, 0.0)
		blows += int(car.bank.buried > 0.0)
		hardest = maxf(hardest, car.bank.buried)
		car.bank.buried = 0.0
	check(blows == 1 and hardest > 0.8, "one blow makes one burst of snow (%.2f)" % hardest)
	# A friend's car shows the same from nothing but where it is.
	var mine := FreeCar.new(plan)
	meet(60.0, 90.0)
	var seen := 0.0
	var nose := 0.0
	mine.place(car.at(), car.forward())
	for i in 120:
		go(T, 0.0, 0.0)
		mine.mirror(car.at(), car.model.yaw, car.model.velocity(), car.model.yaw_rate, Wire.State.new(), T)
		seen = maxf(seen, mine.bank.buried)
		nose = maxf(nose, mine.bank.nose)
	check(seen > 0.8 and nose > 1.2 and mine.bank.pitch > 0.005, "a car driven on another computer is seen to dig in as well (%.2f, %.1f m)" % [seen, nose])
	# Hollows in the bank, there once the car has left.
	var dents := Dents.new()
	var none: Array[ShaderMaterial] = []
	dents.follow([car], car.at(), none)
	var filled := dents.all.size() == 1 and dents.all[0].open < -0.8
	out("rock")
	dents.follow([car], car.at(), none)
	check(filled and dents.all.size() == 1 and dents.all[0].open == 1.0, "the snow is heaped up around a nose in it, and a hollow stays")
	for i in Dents.KEPT + 20:
		dents.follow([car], car.at(), none)
		meet(60.0, 90.0)
		go(0.3, 0.0, 0.0)
		car.shift(road.heading(START) * i)
		dents.follow([car], car.at(), none)
	check(dents.all.size() <= Dents.KEPT, "no more than %d of them are kept" % Dents.KEPT)
	# Loose snow on the road in front of it.
	var snow := Snow.new(plan)
	var spot := road.beside(START, plan.roads[3].half - 0.7)
	var before := snow.look(spot).x
	for i in 6:
		snow.spill(spot, Vector2.ZERO, 0, 1.0)
	check(snow.look(spot).x > before + 0.15, "snow from the bank lies on the road (%.2f, before %.2f)" % [snow.look(spot).x, before])
