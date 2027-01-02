extends Check
## City buses. Arguments: `stops` for where they stop on every map, `folk` for what their passengers do,
## `clear-cats` for what stands in its way at a stop, `serves-cats` for a bus that comes to every stop there, `route-cats` for buses among the traffic,
## `rally` for a racer who meets buses, `round-cats` for others that go round one at its stop,
## `shared` for what a guest sees of a bus that the server drives.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty() or "stops" in wanted:
		_stops()
	if wanted.is_empty() or "folk" in wanted:
		_folk()
	if wanted.is_empty() or "shared" in wanted:
		_shared()
	if wanted.is_empty() or "rally" in wanted:
		_rally()
	for id in wanted:
		if id.begins_with("serves-"):
			_serves(id.trim_prefix("serves-"))
		elif id.begins_with("clear-"):
			await _clear(id.trim_prefix("clear-"))
		elif id.begins_with("route-"):
			_route(id.trim_prefix("route-"), "plain" in wanted)
		elif id.begins_with("round-"):
			_round(id.trim_prefix("round-"))
	done()


func _stops() -> void:
	for id: String in GameMap.ids():
		var plan := TownPlan.of(id)
		var stops := BusStops.of(plan)
		var written: int = (plan.map.data.get("stops", []) + plan.map.data.get("bus_stops", [])).size()
		print("%s: %d stops of %d written down, %.1f km of bus lane from %d lines; left out %s" % [id, stops.all.size(), written, stops.metres() / 1000.0, plan.map.data.get("bus_lanes", []).size(), stops.left_out])
		check(written > 0 and stops.all.size() >= written * 0.8, "%s: buses can serve %d of %d stops" % [id, stops.all.size(), written])
		check((stops.metres() > 100.0) == (not plan.map.data.get("bus_lanes", []).is_empty()), "%s: bus lanes are found where the map has them" % id)
		for one in stops.all:
			var lane: Track = plan.edges[one.lane.x].lanes[one.lane.y][one.lane.z]
			var spot := lane.locate(one.at)
			if spot.y < 0.3 or one.u < 10.0 or one.u > lane.length - 8.0:
				check(false, "%s: the stop at %s is at the wrong place" % [id, one.at])


const DT := 1.0 / 60.0

## A bus that drives at 9 m/s, and a racer `away` metres behind it and `beside` metres to its left who drives at `speed`.
class Ride:
	var folk := BusFolk.new(3, CityBus.places())
	var racer := FreeCar.new(TownPlan.of("estate"))
	var z := 0.0
	var gone := 0.0
	var now := 0.0

	func _init(away: float, beside: float, speed: float) -> void:
		racer.place(Vector2(-beside, away), Vector2(0, -1), speed)

	func drive(seconds: float) -> void:
		for k in roundi(seconds / DT):
			now += DT
			z -= 9.0 * DT
			racer.model.z -= racer.model.speed * DT
			folk.step(DT, Transform3D(Basis.IDENTITY, Vector3(0, racer.high, z)), Vector2(0, -9), Vector2.ZERO, [racer], now)

	func children(which: Callable) -> Array:
		return folk.people.filter(func(one: BusFolk.Person) -> bool: return one.child and which.call(one))

	static func waves(one: BusFolk.Person) -> bool:
		return maxf(one.right, one.left_arm) > 1.5


func _folk() -> void:
	var far := Ride.new(300.0, 3.5, 9.0)
	far.drive(5.0)
	check(far.folk.people.size() > 15 and far.folk.people.size() < 34 and far.children(func(one: BusFolk.Person) -> bool: return true).size() > 11, "the bus is full of children: %d people" % far.folk.people.size())
	check(far.children(Ride.waves).is_empty(), "nobody waves at nobody")
	# Somebody overtakes on the left
	var past := Ride.new(40.0, 3.5, 17.0)
	past.drive(5.0)
	var window := past.children(func(one: BusFolk.Person) -> bool: return one.window < 0.0 and not one.rear)
	var turned := window.filter(func(one: BusFolk.Person) -> bool: return one.body > 0.8)
	check(turned.size() >= window.size() * 0.7, "%d of %d at the left windows turned to whoever overtakes" % [turned.size(), window.size()])
	var wavers := {}
	for k in 20:
		for one: BusFolk.Person in past.children(Ride.waves):
			wavers[one] = true
		past.drive(0.1)
	check(wavers.size() >= 5, "%d children waved" % wavers.size())
	past.drive(9.0)
	check(past.children(Ride.waves).is_empty(), "nobody waves any more once everybody is gone")
	# They do not notice all at once
	var again := Ride.new(30.0, 3.5, 17.0)
	var seen := {}
	for k in 60:
		again.drive(0.05)
		for one: BusFolk.Person in again.folk.people:
			if one.child and not seen.has(one) and absf(one.head) + absf(one.body) > 0.9 and one.bored == 0.0:
				seen[one] = k
	var when := seen.values()
	check(when.size() > 6 and when.max() - when.min() > 6, "they turn one after the other: %s" % [when])
	# Somebody follows
	var behind := Ride.new(14.0, 0.0, 9.0)
	behind.drive(4.0)
	var rear := behind.children(func(one: BusFolk.Person) -> bool: return one.rear)
	check(rear.size() >= 2 and rear.filter(func(one: BusFolk.Person) -> bool: return absf(one.body) > 2.4 and one.up > 0.3).size() >= rear.size() - 1, "the last row looks out of the rear window")
	# A knock
	far.folk.startle(Vector3(-1, 0, 0))
	far.drive(0.3)
	check(far.children(Ride.waves).size() > 8, "a knock frightens them")
	far.drive(8.0)
	check(far.children(Ride.waves).is_empty(), "and they calm down")
	# The same for all who play together
	var twin := Ride.new(40.0, 3.5, 17.0)
	twin.drive(5.0)
	var other := Ride.new(40.0, 3.5, 17.0)
	other.drive(5.0)
	check(twin.folk.pack(true) == other.folk.pack(true), "two who watch the same bus see the same children")
	check(twin.folk.pack(true).size() == twin.folk.many(true) * 20 and twin.folk.pack(false).size() == twin.folk.many(false) * 20, "the numbers for the pictures fit")
	var from := Time.get_ticks_usec()
	for k in 200:
		twin.folk.step(DT, Transform3D.IDENTITY, Vector2(0, -9), Vector2.ZERO, [twin.racer], k * DT)
		twin.folk.pack(true)
		twin.folk.pack(false)
	print("one bus full of people costs %.2f ms a picture" % ((Time.get_ticks_usec() - from) / 200000.0))


## A bus comes to every stop of a map, alone: it has to lie along the kerb with its doors open, and go on again.
func _serves(id: String) -> void:
	var plan := TownPlan.of(id)
	plan.map.data.traffic = ["bus"]
	var traffic := Traffic.new()
	root.add_child(traffic)
	traffic.setup(plan, 1, Vector2(1e6, 1e6), 5)
	traffic.awake = 1
	traffic.escorted = false
	traffic.facing = Vector2(0, -1)
	var car := traffic.cars[0]
	var stops := BusStops.of(plan)
	var missed := PackedStringArray()
	var worst := 0.0
	var askew := 0.0
	var usual := PackedFloat32Array()
	var off := 0
	for one in stops.all:
		traffic.put(car, one.lane.x, one.lane.y, one.lane.z, maxf(one.u - 60.0, 4.0))
		car.driver._served = -1
		car.driver._at = null
		car.driver._looked = traffic.crossings.now
		var life := BusLife.new(car, plan)
		var stood := 0.0
		var opened := 0.0
		var shut := true
		var right := false
		var left := false
		var gone := false
		for k in 120 * 50:
			traffic.tick(DT * 0.5, [], car.where + Vector2(30, 0))
			if k % 2:
				life._attend(DT)
			var front := car.where + car.forward() * car.axle()
			off += int(plan.edge(car.where, car.level) > 0.9)
			if car.speed < 0.05 and front.distance_to(one.spot) < 2.0:
				stood += DT * 0.5
				worst = maxf(worst, front.distance_to(one.spot)) if stood > 1.0 else worst
				askew = maxf(askew, absf(car.forward().angle_to(one.ahead))) if stood > 1.0 else askew
				opened = maxf(opened, life.doors)
				left = left or life.signals == CarLook.LEFT
			elif stood == 0.0:
				right = right or life.signals == CarLook.RIGHT
			elif front.distance_to(one.spot) > 12.0:
				gone = true
				break
			if absf(stood - 3.0) < 0.003:
				usual.append(front.distance_to(one.spot))
			if car.speed > 0.4 and life.doors > 0.02:
				shut = false
		if not (gone and opened > 0.99 and shut and right and left and stood > 8.0 and stood < 16.0):
			missed.append("%d at %s: stood %.1f s, doors %.2f%s, right %s, left %s, went on %s" % [one.number, one.spot, stood, opened, "" if shut else " open while it drove", right, left, gone])
	check(missed.size() <= stops.all.size() / 12, "%s: %d of %d stops served. Not: %s" % [id, stops.all.size() - missed.size(), stops.all.size(), missed])
	usual.sort()
	var middle := usual[usual.size() / 2] if usual else 9.0
	check(middle < 0.35 and worst < 1.3 and askew < 0.26, "%s: it stands %.2f m from its place as a rule, %.2f m and %.1f degrees at worst, in bends" % [id, middle, worst, rad_to_deg(askew)])
	check(off == 0, "%s: a bus left the road for %d moments" % [id, off])
	traffic.free()


## Ten minutes among the ordinary traffic.
func _route(id: String, plain := false) -> void:
	var plan := TownPlan.of(id)
	plan.map.data.traffic = ["saloon", "van" if plain else "bus", "crossover", "van"]
	var traffic := Traffic.new()
	root.add_child(traffic)
	var eye := GameMap.spot(plan.map.data.start.at)
	traffic.setup(plan, plan.map.busy(), eye, 5)
	var stops := BusStops.of(plan)
	var served := {}
	var kerb := 0
	var driven := 0
	var longest := 0.0
	var still := {}
	var knocks := {}
	for k in 120 * 300:
		if k % 7200 == 0 and stops.all: # where the stops are, and somewhere else each minute
			eye = stops.all[(k / 7200 * 7) % stops.all.size()].spot + Vector2(0, 60)
		traffic.tick(1.0 / 120.0, [], eye)
		if k % 12:
			continue
		for car in traffic.cars:
			if not car.out or car.convoy:
				continue
			if car.loose and not knocks.has([car, k / 1200]):
				knocks[[car, k / 1200]] = "%s at %s, %d s" % [car.kind, car.where.round(), k / 120]
			still[car] = still.get(car, 0.0) + 0.1 if car.speed < 0.3 else 0.0
			longest = maxf(longest, still[car])
			if car.driver:
				if car.speed > 3.0 and not car.joining:
					driven += 1
					kerb += int(car.lane[2] == plan.edges[car.lane[0]].lanes[car.lane[1]].size() - 1)
				if car.driver.stands > 5.0:
					served[[car.number, car.driver._served, car.driver._at]] = true
	check(served.size() > 8 or stops.all.is_empty(), "%s: buses stood at %d stops in 5 minutes" % [id, served.size()])
	check(kerb > driven * 0.8, "%s: buses drove %d%% of the time along the kerb" % [id, kerb * 100 / maxi(driven, 1)])
	check(longest < 75.0, "%s: nobody waited longer than %.0f s" % [id, longest])
	print("%s: knocked about: %s" % [id, knocks.values()])
	traffic.free()


## Nothing stands where a bus stops, and on the estate, whose shelters the game itself puts up, its data knows all of them.
func _clear(id: String) -> void:
	var plan := TownPlan.of(id)
	var town := Town.new(plan)
	root.add_child(town)
	var scenery := Scenery.new(town)
	for step in scenery.steps():
		await step.call()
	var stops := BusStops.of(plan)
	if not plan.map.data.has("stops"):
		var written: Array = plan.map.data.get("bus_stops", []).map(func(one: Array) -> Vector2: return GameMap.spot(one))
		var strangers := Array(scenery.shelters).filter(func(at: Vector2) -> bool: return not written.any(func(one: Vector2) -> bool: return one.distance_to(at) < 1.0))
		check(strangers.is_empty() and written.size() == scenery.shelters.size(), "%s: its data knows its %d shelters: [%s]" % [id, scenery.shelters.size(), ", ".join(Array(scenery.shelters).map(func(at: Vector2) -> String: return "[%.1f, %.1f]" % [at.x, at.y]))])
	var full := PackedStringArray()
	for one in stops.all:
		var back := one.ahead * 9.6
		var ring := Taken.strip(one.spot + one.ahead * 2.4, one.spot - back, 1.25)
		var thing: Taken.Thing = town.taken.in_the_way("bus", ring, 0.3, 3.0)
		if thing:
			full.append("%d at %s: %s %s" % [one.number, one.spot.round(), thing.what, thing.name])
	check(full.is_empty(), "%s: nothing stands where buses stop: %s" % [id, full])
	town.free()


## Three cars come up behind a bus that stands at its stop, and sometimes three more the other way. They go round it while it stands there.
func _round(id: String) -> void:
	var plan := TownPlan.of(id)
	var stops := BusStops.of(plan)
	var kinds := {} # one or two stops of every kind of street
	for one in stops.all:
		var edge := plan.edges[one.lane.x]
		if one.u > 104.0 and edge.lanes[one.lane.y][one.lane.z].length > one.u + 20.0:
			var key := [edge.road.half, edge.road.kind.one_way]
			if kinds.get_or_add(key, []).size() < 3:
				kinds[key].append(one)
	var stuck := PackedStringArray()
	var knocks := PackedStringArray()
	var rides := 0
	for key: Array in kinds:
		for one: BusStops.Stop in kinds[key]:
			for full: bool in [false, true]:
				var traffic := Traffic.new()
				var eye := one.spot + one.ahead * 40.0 # or they would be sent home
				var two_way: bool = plan.edges[one.lane.x].lanes[1 - one.lane.y].size() > 0
				var others := full and (two_way or one.lane.z > 0)
				traffic.setup(plan, 7 if others else 4, eye, 5)
				traffic.escorted = false
				var edge := plan.edges[one.lane.x]
				for car in traffic.cars:
					traffic._send_away(car)
				traffic.dress_car(traffic.cars[0], CityBus.KIND)
				for k in range(1, traffic.cars.size()):
					traffic.cars[k].driver = null
					traffic.cars[k].half = Vector2(2.1, 0.85)
					traffic.cars[k].cruise = 12.0
				var bus := traffic.cars[0]
				traffic.put(bus, one.lane.x, one.lane.y, one.lane.z, one.u - bus.axle() - 46.0)
				for k in range(1, 4):
					traffic.put(traffic.cars[k], one.lane.x, one.lane.y, one.lane.z, one.u - 62.0 - 12.0 * k)
				if others and two_way:
					var lane: Track = edge.lanes[1 - one.lane.y][0]
					var there := lane.locate(one.spot).x
					for k in range(4, 7):
						if there - 10.0 - 14.0 * (k - 3) > 4.0:
							traffic.put(traffic.cars[k], one.lane.x, 1 - one.lane.y, 0, there - 10.0 - 14.0 * (k - 3))
				elif others: # or beside them, in the next lane
					for k in range(4, 7):
						traffic.put(traffic.cars[k], one.lane.x, one.lane.y, one.lane.z - 1, one.u - 18.0 - 14.0 * (k - 3))
				var where := "%s, %.1f m wide%s" % [one.spot.round(), edge.road.half * 2.0, ", not alone" if full else ""]
				var past := {}
				for i in 120 * 20: # it stands there for 9 seconds at least
					traffic.tick(1.0 / 120.0, [], eye)
					if bus.driver._served == one.number:
						break
					for k in traffic.cars.size():
						var car := traffic.cars[k]
						if car.out and car.loose:
							knocks.append("%s: car %d after %.1f s" % [where, k, i / 120.0])
							car.out = false
						if k > 0 and k < 4 and ((car.where - bus.where).dot(bus.forward()) > 6.0 or car.lane[0] != one.lane.x):
							past[k] = true
				rides += 1
				if past.size() < (2 if full else 3):
					stuck.append("%s: %d of 3" % [where, past.size()])
				traffic.free()
	check(knocks.is_empty(), "%s: nobody touches anybody beside a bus that stands at its stop (%d times): %s" % [id, rides, knocks])
	check(stuck.is_empty(), "%s: and who comes up behind it goes round it: %s" % [id, stuck])


## The rally stage with a computer at the wheel, among buses. They used to stand nose to nose with one for minutes.
func _rally() -> void:
	var plan := TownPlan.of("estate")
	var data: Dictionary = plan.map.meet("rally")
	var route := TownEvent.route_of(plan, data)
	for dice: int in [2, 4]:
		var traffic := Traffic.new()
		traffic.setup(plan, plan.map.busy(), route.at(data.start), dice, 1, false, plan.map.busy_highways())
		var sim := Sim.new(plan, traffic)
		var car := FreeCar.new(plan)
		car.place(route.at(data.start), route.heading(data.start))
		var driver := Rival.new(car, Rival.plan_line(plan, route), 0.92)
		driver.traffic = traffic
		sim.cars.append(car)
		sim.drivers.append(driver)
		var held := 0.0
		while sim.clock < 400.0 and driver.u < driver.line.line.length - data.end:
			sim.eye = car.at()
			traffic.facing = car.forward()
			sim.step()
			if car.model.speed < 3.0 and traffic.cars.any(func(other: Traffic.Car) -> bool: return other.out and other.driver and other.where.distance_to(car.at()) < 16.0):
				held += 1.0 / 120.0
		check(sim.clock < 340.0 and held < 25.0, "the rally stage among buses takes %.0f s (dice %d), %.0f s of it at a bus" % [sim.clock, dice, held])
		traffic.free()


## A bus driven by the server comes to ten stops. The guest hears of it only what every car of the traffic tells, late and not always.
func _shared() -> void:
	const LATE := 14 # steps that a message takes: 0.12 s
	var plan := TownPlan.of("estate")
	plan.map.data.traffic = ["bus"]
	var host := Traffic.new()
	root.add_child(host)
	host.setup(plan, 1, Vector2(1e6, 1e6), 5, 1, true)
	host.awake = 1
	host.escorted = false
	var traffic := Traffic.new()
	root.add_child(traffic)
	traffic.setup(plan, 1, Vector2(1e6, 1e6), 5)
	var sim := Sim.new(plan, traffic)
	var guest := SharedTraffic.new(traffic, sim)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var theirs := host.cars[0]
	var ours := traffic.cars[0]
	var opened := 0
	var wrong := 0.0 # seconds
	var seconds := 0.0
	var driving := 0
	var time := 0.0
	var yaw := 0.0
	for one: BusStops.Stop in BusStops.of(plan).all.slice(0, 10):
		host.put(theirs, one.lane.x, one.lane.y, one.lane.z, maxf(one.u - 60.0, 4.0))
		theirs.driver = BusDriver.new(plan)
		var there := BusLife.new(theirs, plan)
		var here := BusLife.new(ours, plan)
		var mail := [] # [step at which it comes, packet]
		var open := 0.0
		for k in 120 * 32:
			time += DT * 0.5
			sim.shared = time
			host.tick(DT * 0.5, [], theirs.where + Vector2(30, 0))
			if k % 12 == 0:
				var s := Wire.State.new()
				s.time = time
				s.at = theirs.where
				s.velocity = theirs.velocity
				s.yaw = theirs.yaw
				s.turning = clampf(wrapf(theirs.yaw - yaw, -PI, PI) * 10.0, -2.5, 2.5)
				s.braking = theirs.braking
				s.life = theirs.life
				yaw = theirs.yaw
				if dice.randf() > 0.05: # one of twenty gets lost
					mail.append([k + LATE, Wire.world(time, [], [s], true)])
			while mail and mail[0][0] <= k:
				guest.news(Wire.read_world(mail.pop_front()[1])[2], time)
			guest.step(DT * 0.5, [])
			if k % 2 == 0 or k < 60:
				continue
			there._attend(DT)
			here._attend(DT)
			open = maxf(open, here.doors)
			seconds += DT
			wrong += DT * float(absf(there.doors - here.doors) > 0.5 or there.signals != here.signals)
			driving += int(here.doors > 0.05 and ours.speed > 1.0)
		opened += int(open > 0.99)
	check(opened == 10 and driving == 0, "a guest sees the server's bus open its doors at %d of 10 stops, and never while it drives (%d looks)" % [opened, driving])
	check(wrong < seconds * 0.05, "its doors and indicators are as on the server but for %.1f of %.0f s" % [wrong, seconds])
	guest.leave()
	host.free()
	traffic.free()
