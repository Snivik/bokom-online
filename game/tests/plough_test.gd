extends Check
## Packs of snow ploughs: can they drive every road they are meant to keep clean, do they clear it, and
## does everybody else get past them?
##   godot --headless --path game -s res://tests/plough_test.gd -- [map] [rounds] [gaps] [streets] [rivals]

const TICK := 1.0 / 120.0

var plan: TownPlan
var rounds: Array


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	plan = TownPlan.of(words[0] if words else "cats")
	rounds = Ploughs.rounds_of(plan)
	for part: String in ["rounds", "gaps", "streets", "rivals"]:
		if words.size() < 2 or part in words:
			call("_" + part)
	done()


func new_traffic(awake: int) -> Traffic:
	var traffic := Traffic.new()
	traffic.setup(plan, 14, Vector2(1e5, 1e5), 5)
	traffic.awake = awake
	traffic.snow = Snow.new(plan)
	traffic.escorted = true
	for one in traffic.convoys:
		one._wait = INF # and nobody comes by himself
	return traffic


func pack_of(traffic: Traffic) -> Ploughs:
	for one in traffic.convoys:
		if one is Ploughs:
			return one
	return null


## Every round from its first metre to its last, with nobody else about.
func _rounds() -> void:
	var stuck := []
	var off := []
	var touched := 0
	var left := []
	var spaced := []
	for i in rounds.size():
		var way: Ploughs.Round = rounds[i]
		var traffic := new_traffic(0)
		var pack := pack_of(traffic)
		pack.way = way
		pack._start(Ploughs.GAP * pack.cars.size() + 6.0)
		var still := 0.0
		var clock := 0.0
		var worst := -9.0
		var where := 0.0
		var loose := 0.0
		var rows := 0
		var gaps := Vector2(INF, 0.0)
		var place := Snow.Place.new()
		var last := pack.cars[pack._many - 1]
		while pack.way == way and last.u < way.track.length - 40.0 - Ploughs.GAP * pack._many and still < 12.0 and clock < 1500.0:
			clock += TICK * 2.0
			var eye := pack.cars[0].where
			traffic.tick(TICK * 2.0, [], eye)
			still = still + TICK * 2.0 if pack.cars[0].speed < 0.3 else 0.0
			if int(clock * 60.0) % 30 or not last.out:
				continue
			for k in pack._many:
				var car := pack.cars[k]
				touched += int(car.loose)
				var out := plan.edge(car.where, car.level)
				if out > worst:
					worst = out
					where = car.u
				if k and clock > 20.0:
					var gap := way.apart(pack.cars[k - 1].u, car.u)
					gaps = Vector2(minf(gaps.x, gap), maxf(gaps.y, gap))
			# What lies between the kerbs behind the last one?
			traffic.snow.find(last.where - last.forward() * 9.0, last.level, place)
			if place.road >= 0 and absf(place.ahead.dot(last.forward())) > 0.98 and clock > 25.0 and not traffic.snow.usual.sorts[traffic.snow.row_at(place.road, place.u)] & SnowUsual.JOINED:
				var wide := plan.roads[place.road].half - 1.0
				rows += 1
				var from := -wide if plan.roads[place.road].kind.one_way else 0.5
				var sum := 0.0
				for n in 20:
					sum += traffic.snow.under(place.road, traffic.snow.row_at(place.road, place.u), lerpf(from, wide, n / 19.0) * (1.0 if plan.roads[place.road].kind.one_way else signf(place.ahead.dot(last.forward())))).x / 20.0
				loose += sum
		if still >= 12.0 or clock >= 1500.0:
			stuck.append("%d at %.0f of %.0f m" % [i, pack.cars[0].u, way.track.length])
		if worst > -0.6:
			off.append("%d at %.0f m (%.1f m off, %s)" % [i, where, worst, way.track.at(where).round()])
		left.append(snappedf(loose / maxf(rows, 1), 0.01))
		spaced.append("%.0f to %.0f" % [gaps.x, gaps.y])
		traffic.free()
	check(stuck.is_empty(), "%s: ploughs come to the end of all %d rounds %s" % [plan.map.id, rounds.size(), stuck])
	check(off.is_empty(), "nowhere off the road %s" % [off])
	check(touched == 0, "without touching each other")
	check(left.all(func(much: float) -> bool: return much < 0.08), "loose snow left behind them: %s" % [left])
	print("      metres from one to the next: %s" % ", ".join(spaced))


## Can somebody who knows how slip through between two of them, and can it not be done by just driving on?
func _gaps() -> void:
	var there := _straight(500.0)
	if there.is_empty():
		print("PASS  no road here is wide enough for a pack that fills it")
		return
	var way: Ploughs.Round = there[0]
	for faster: float in [4.0, 7.0, 10.0, 14.0]:
		for through: bool in [true, false]:
			var traffic := new_traffic(0)
			var pack := pack_of(traffic)
			pack.way = way
			pack._start(there[1] + 200.0)
			var lead := pack.cars[0]
			var me := FreeCar.new(plan)
			var speed := Ploughs.TOP + faster
			var u := lead.u - Ploughs.GAP * pack._many - 60.0
			me.place(way.track.beside(u, way.lane(0, u)), way.track.heading(u), speed)
			me.analog = true
			var hit := 0.0
			var clock := 0.0
			while clock < 60.0 and u < lead.u + 25.0:
				clock += TICK
				traffic.tick(TICK, [me], me.at())
				u = way.track.locate(me.at(), u + speed * TICK, 20.0).x
				# In the lane of the first one, and across behind it as soon as the nose of the second is passed.
				var second := pack.cars[1]
				var over := through and u > second.u - second.axle() + 7.2 - faster * 0.75
				var want := way.lane(1 if over else 0, u + 12.0) + (0.0 if over else 0.35)
				var goal := way.track.beside(u + 6.0 + speed * 0.4, want)
				me.steer = clampf(me.forward().angle_to(goal - me.at()) * 2.5, -1.0, 1.0)
				me.gas = clampf((speed - me.model.speed) * 0.6 + 0.2, 0.0, 1.0)
				me.brakes = clampf((me.model.speed - speed - 0.5) * 0.3, 0.0, 1.0)
				me.tick(TICK)
				hit = maxf(hit, me.hit)
				me.hit = 0.0
			var name := "%.0f km/h faster than a pack of %d" % [faster * 3.6, pack._many]
			if through and faster < 9.0:
				check(hit < 0.5 and u > lead.u + 20.0, "%s one slips through behind the first (%.1f s, hardest knock %.1f)" % [name, clock, hit])
			elif through:
				print("      %s: hardest knock %.1f" % [name, hit])
			elif faster < 5.0:
				check(hit > 1.0, "%s, straight on one runs into it (%.1f)" % [name, hit])
			traffic.free()


## The straightest stretch so long that a pack of three or more fills: [round, metres along it].
func _straight(long: float) -> Array:
	var best := []
	var least := INF
	for one: Ploughs.Round in rounds:
		var u := 0.0
		while u < one.track.length - long:
			var turns := 0.0
			for k in int(long / 10.0):
				turns = maxf(turns, absf(one.track.bend(u + k * 10.0, 20.0))) if one.lanes[one.spot(u + k * 10.0)].size() > 2 else INF
			if turns < least:
				least = turns
				best = [one, u]
			u += 50.0
	return best


## Ten minutes on a road that is kept clean, among the usual traffic: they come and go unseen, the others queue
## or pass, and nobody ends up stuck.
func _streets() -> void:
	var way: Ploughs.Round = rounds[0]
	for one: Ploughs.Round in rounds:
		if one.to - one.from > way.to - way.from:
			way = one
	var u := lerpf(way.from, way.to, 0.4)
	var at := way.track.beside(u, way.half[way.spot(u)] + 2.0) # in the snow beside it, in nobody's way
	var traffic := Traffic.new()
	traffic.setup(plan, 14, at, 5)
	traffic.awake = traffic.cars.size()
	var me := FreeCar.new(plan)
	me.place(at, way.track.heading(u))
	me.held = true
	var sim := Sim.new(plan, traffic)
	sim.cars.append(me)
	var trucks := traffic.cars.filter(func(car: Traffic.Car) -> bool: return car.blade > 0.0)
	var came := 0
	var near := 0
	var popped := []
	var knocks := []
	var longest := 0.0
	var who := ""
	var slow := {}
	var running := {}
	var was := {}
	var loose := {}
	for step in 600 * 120:
		sim.eye = me.at()
		traffic.facing = me.forward()
		sim.step()
		for car in traffic.cars:
			if car.out and was.get(car, -1) != car.life and car.convoy and traffic.is_seen(car.where, me.at()) and step > 1:
				popped.append("%s %.0f m away" % [car.kind, car.where.distance_to(me.at())])
			was[car] = car.life if car.out else -1
			if car.out and car.speed < 0.3 and not car.convoy and trucks.any(func(truck: Traffic.Car) -> bool: return truck.out and truck.where.distance_to(car.where) < 30.0):
				slow[car] = slow.get(car, 0.0) + TICK
				if slow[car] > longest:
					longest = slow[car]
					who = "%s at %s, %.0f m along %s, held by %s" % [car.kind, car.where.round(), car.u, plan.edges[car.lane[0]].road.name, _held_by(traffic, car)]
			else:
				slow[car] = 0.0
			if car.loose and not loose.get(car, false) and trucks.any(func(truck: Traffic.Car) -> bool: return truck.out and truck.where.distance_to(car.where) < 9.0):
				knocks.append("%s at %.0f s, %.0f m away" % [car.kind, step * TICK, car.where.distance_to(me.at())])
			loose[car] = car.loose
		for one in traffic.convoys:
			if one is Ploughs:
				came += int(one.running and not running.get(one, false))
				near += int(one.running and one.cars[0].where.distance_to(me.at()) < 25.0 and step % 120 == 0)
				running[one] = one.running
	check(came >= 4 and came <= 30, "%d packs came in ten minutes, and passed within 25 m for %d s" % [came, near])
	check(popped.is_empty(), "nobody saw one appear %s" % [popped])
	check(longest < 45.0, "no other car stood by them longer than %.0f s (%s)" % [longest, who])
	check(knocks.size() < 6, "%d knocks at their side: %s" % [knocks.size(), ", ".join(knocks)])
	traffic.free()


## Three rivals of different skill come up behind a pack.
func _rivals() -> void:
	var way: Ploughs.Round = rounds[0]
	for one: Ploughs.Round in rounds:
		if one.most(400.0, 500.0) > way.most(400.0, 500.0):
			way = one
	var traffic := new_traffic(0)
	var pack := pack_of(traffic)
	pack.way = way
	pack._start(520.0)
	var line := Rival.plan_line(plan, way.track)
	var sim := Sim.new(plan, traffic)
	var racers: Array[Rival] = []
	for i in 3:
		var car := FreeCar.new(plan)
		var u := 420.0 - i * 14.0
		car.place(way.track.beside(u, way.lane(i, u)), way.track.heading(u), 14.0)
		sim.cars.append(car)
		var racer := Rival.new(car, line, 0.86 + i * 0.07)
		racer.traffic = traffic
		sim.drivers.append(racer)
		racers.append(racer)
	var past := {}
	var hardest := 0.0
	var clock := 0.0
	while clock < 90.0 and past.size() < 3:
		clock += TICK
		sim.eye = pack.cars[0].where
		sim.step()
		for racer in racers:
			hardest = maxf(hardest, racer.car.hit)
			racer.car.hit = 0.0
			if not past.has(racer) and way.track.locate(racer.car.at(), pack.cars[0].u, 150.0).x > pack.cars[0].u + 15.0:
				past[racer] = snappedf(clock, 0.1)
	check(past.size() == 3 and clock < 60.0, "all rivals get past a pack of %d: after %s s, hardest knock %.1f" % [pack._many, past.values(), hardest])
	check(hardest < 4.0, "without ramming it")
	traffic.free()


func _held_by(traffic: Traffic, car: Traffic.Car) -> String:
	var found := ""
	for other in traffic.cars:
		if other.out and other != car and traffic._room(car, other.where, other.velocity, other.half.x, other.forward()) < 1.0:
			found += "%s %.0f m ahead (%s, %.1f m/s) " % [other.kind, car.where.distance_to(other.where), "loose" if other.loose else "plough" if other.blade > 0.0 else "", other.speed]
	var edge := plan.edges[car.lane[0]]
	var j: int = edge.b if car.lane[1] == 0 else edge.a
	if traffic._held.has(j) and traffic._held[j] != car:
		found += "junction of " + traffic._held[j].kind + " %.0f m from it" % traffic._held[j].where.distance_to(plan.junctions[j].at)
	return found
