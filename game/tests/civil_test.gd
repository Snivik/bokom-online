extends Check
## The motorcade's cars without anything of the police, in the ordinary traffic: how many there are, and that nobody takes them for a motorcade.
##   godot --headless --path game -s res://tests/civil_test.gd -- [map]


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	var plan := TownPlan.of(words[0] if words else "rublevka")
	var traffic := Traffic.new()
	traffic.setup(plan, 120, Vector2.ZERO, 1)
	var other := Traffic.new()
	other.setup(plan, 120, Vector2.ZERO, 2)
	var many := {}
	var odd := []
	for i in traffic.cars.size():
		var car := traffic.cars[i]
		if car.convoy:
			continue
		many[car.kind] = many.get(car.kind, 0) + 1
		if car.flashing or car.mood != 0 or (KitEscort.CARS.has(car.kind) and not KitEscort.is_civil(car.kind)):
			odd.append(car.kind)
		if other.cars[i].kind != car.kind:
			odd.append("%s is a %s elsewhere" % [car.kind, other.cars[i].kind])
		if KitEscort.is_civil(car.kind) and car.half.is_equal_approx(Vector2(Bump.HALF_LONG, Bump.HALF_WIDE)):
			odd.append("%s has no size" % car.kind)
	var all := 0
	for kind: String in many:
		all += many[kind]
	var ours: int = many.get("square", 0) + many.get("box", 0)
	var rare: int = many.get("black_box", 0) + many.get("long_car", 0)
	check(ours > all * 0.03 and ours < all * 0.25, "%d of %d ordinary cars are square saloons and boxes: %s" % [ours, all, many])
	check(rare <= ceili(all * 0.03), "%d black ones" % rare)
	check(odd.is_empty(), "none flashes, none belongs to a motorcade, and all players see the same %s" % [odd])
	for one: Convoy in traffic.convoys:
		check(one.cars.all(func(car: Traffic.Car) -> bool: return not KitEscort.is_civil(car.kind)), "no civil car in %s" % [one.cars.map(func(car: Traffic.Car) -> String: return car.kind)])
	for kind: String in KitEscort.CARS:
		if KitEscort.is_civil(kind):
			var about := KitEscort.about(kind)
			check(not about.get("blue", {}) and not about.get("red", {}), "%s has no beacon" % kind)
	traffic.free()
	other.free()
	done()
