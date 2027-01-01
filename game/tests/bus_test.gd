extends Check
## City buses. Arguments: `stops` for where they stop on every map, `folk` for what their passengers do.


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty() or "stops" in wanted:
		_stops()
	if wanted.is_empty() or "folk" in wanted:
		_folk()
	done()


func _stops() -> void:
	for id: String in GameMap.ids():
		var plan := TownPlan.of(id)
		var stops := BusStops.of(plan)
		var written: int = (plan.map.data.get("stops", []) + plan.map.data.get("bus_stops", [])).size()
		print("%s: %d stops of %d written down, %.1f km of bus lane from %d lines; left out %s" % [id, stops.all.size(), written, stops.metres() / 1000.0, plan.map.data.get("bus_lanes", []).size(), stops.left_out])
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
