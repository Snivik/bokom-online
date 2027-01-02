extends Check
## Do motorcades get past somebody on their road? For a map with "convoys":
##   godot --headless --path game -s res://tests/convoy_test.gd -- [map] [halfway, lowest or narrowest] [0, 1 or 2: only that of WAYS] [other dice]
## Everybody meets a few of them in four minutes: standing at the edge of the lane, driving along
## it and standing in the middle of the road, at three places of their stretch.

const SECONDS := 240
const PLACES := ["halfway", "lowest", "narrowest"]
const WAYS := ["stands at the edge", "drives along", "stands in the middle"]


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	var plan := TownPlan.of(words[0] if words else "rublevka")
	if not plan.map.data.has("convoys"):
		print("PASS  no motorcades here")
		quit()
		return
	for place in PLACES if words.size() < 2 else [words[1]]:
		for kind in WAYS.size() if words.size() < 3 else [words[2].to_int()]:
			_meet(plan, place, kind, words[3].to_int() if words.size() > 3 else 5)
	done()


func _meet(plan: TownPlan, place: String, kind: int, dice: int) -> void:
	var way: Convoy.Way = Convoy.ways_of(plan)[kind % 2]
	var long := way.apart(way.to, way.from)
	var u := way.from + long * 0.5
	if place != "halfway":
		var least := INF
		for k in range(10, int(long / 25.0) - 10):
			var v := way.from + k * 25.0
			var much := way.half[way.spot(v)] if place == "narrowest" else plan.height(way.track.at(v))
			if much < least:
				least = much
				u = v
	var edge := way.half[way.spot(u)]
	var traffic := Traffic.new()
	var me := FreeCar.new(plan)
	var at := way.track.beside(u, 0.3 if kind == 2 else edge - 1.0)
	traffic.setup(plan, 10, at, dice + kind)
	traffic.awake = traffic.cars.size() # as the game says it when a drive begins
	me.place(at, way.track.heading(u))
	var sim := Sim.new(plan, traffic)
	sim.cars.append(me)
	if kind == 1:
		var pilot := Traffic.Car.new()
		pilot.where = at
		pilot.yaw = atan2(me.forward().x, -me.forward().y)
		pilot.cruise = 14.0
		traffic.join(pilot, plan.lane_at(at, me.forward()))
		sim.autopilot = pilot
	else:
		me.held = true
	var came := 0
	var passed := 0
	var deepest := 0.0
	var where := ""
	var hits := 0
	var loose := {}
	var running := {}
	for step in SECONDS * 120:
		sim.eye = me.at()
		traffic.facing = me.forward()
		sim.step()
		for one in traffic.convoys:
			if one is Ploughs:
				continue
			came += int(one.running and not running.get(one, false))
			running[one] = one.running
			for car in one.cars:
				if not car.out:
					continue
				hits += int(car.loose and not loose.get(car, false))
				if OS.has_environment("SAY") and car.loose and not loose.get(car, false): # what did it hit?
					var near := traffic.cars.filter(func(other: Traffic.Car) -> bool: return other != car and other.out and other.where.distance_to(car.where) < 8.0)
					print("%.1f s: %s at %.0f km/h, %.1f m from me (%.1f before it, %.1f to its right; it was %.1f right of the middle and wanted %.1f), beside %s" % [step / 120.0, car.kind, car.velocity.length() * 3.6, car.where.distance_to(me.at()), (me.at() - car.where).dot(car.forward()), (me.at() - car.where).dot(car.right()), car.d, car.aside, near.map(func(other: Traffic.Car) -> String: return "%s %.1f m at %.0f km/h%s" % [other.kind, other.where.distance_to(car.where), other.velocity.length() * 3.6, " loose" if other.loose else ""])])
				loose[car] = car.loose
				if car.where.distance_to(me.at()) < 9.0:
					var deep := _inside(car, me)
					if deep > deepest:
						deepest = deep
						where = "%s at %.0f m, %.1f m right of the middle, %.0f km/h" % [car.kind, car.u, car.d, car.speed * 3.6]
	var name := "%s, %s, %.1f m of road each way" % [WAYS[kind], place, edge]
	check(came > 0, "%s: %d motorcades came" % [name, came])
	check(hits <= came and deepest < 0.35, "%s: none drove through (%d knocks, %.2f m deep%s)" % [name, hits, deepest, ": " + where if where else ""])
	traffic.free()


## How deep two cars are in each other, metres.
func _inside(a: Traffic.Car, b: FreeCar) -> float:
	var depth := INF
	var half := Vector2(Bump.HALF_LONG, Bump.HALF_WIDE)
	for axis: Vector2 in [a.forward(), a.right(), b.forward(), b.right()]:
		var reach := absf(a.forward().dot(axis)) * a.half.x + absf(a.right().dot(axis)) * a.half.y + absf(b.forward().dot(axis)) * half.x + absf(b.right().dot(axis)) * half.y
		depth = minf(depth, reach - absf((a.where - b.at()).dot(axis)))
	return maxf(depth, 0.0)
