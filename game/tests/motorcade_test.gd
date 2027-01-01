extends Check
## How a motorcade deals with somebody who wants to get past it. For a map with "convoys":
##   godot --headless --path game -s res://tests/motorcade_test.gd -- [nerves, two, wins, traffic]
##   godot --headless --path game -s res://tests/motorcade_test.gd -- try average 1,2,3 [0 or 1: which motorcade] [say]
##   godot --headless --path game -s res://tests/motorcade_test.gd -- alone 1,2,3
## `try` is for tools/motorcade.py. It counts for a driver (weak, average, good, ace) how often they get past in 90 seconds, how long that takes, and
## how often they are rammed.

const MAP := "rublevka"
const SECONDS := 90.0
const F := 1.0 / 60.0

var plan: TownPlan
var say := false
var empty := false # no traffic


func _init() -> void:
	plan = TownPlan.of(MAP)
	var words := OS.get_cmdline_user_args()
	if words and words[0] == "try":
		say = "say" in words
		empty = "empty" in words
		for which in [0, 1] if words.size() < 4 or not words[3].is_valid_int() else [words[3].to_int()]:
			for dice in words[2].split(","):
				_try(words[1], dice.to_int(), which)
	elif words and words[0] == "alone":
		for which in 2:
			for dice in words[1].split(","):
				_alone(which, dice.to_int())
	else:
		empty = true
		var parts := words if words else PackedStringArray(["nerves", "two", "wins", "traffic"])
		if "nerves" in parts:
			_follows_and_gives_up()
			_rolls_along()
		if "two" in parts:
			_two_at_once()
		if "wins" in parts:
			_wins()
		if "traffic" in parts:
			_keeps_going()
		done()
		return
	quit()


## Somebody towed along the motorcade's road, so that the test says where they are: metres behind its last car, and how
## far right of the middle of the road.
func _tow(convoy: Motorcade, me: FreeCar, behind: float, d: float, dt: float) -> void:
	var tail := convoy.cars[convoy.guarded]
	for k in convoy.cars.size():
		if not convoy._is_away(k) and convoy.way.apart(tail.u, convoy.cars[k].u) > 0.0:
			tail = convoy.cars[k]
	var track := convoy.way.track
	var u := track.locate(me.at()).x
	var wanted := convoy.way.apart(tail.u - behind, u)
	var pace := clampf(tail.speed + wanted * 0.5, 6.0, 41.0)
	var there := track.beside(u + pace * dt, d)
	me.towed = true
	me.tow(there, track.heading(u), pace, dt)


func _run(made: Array, seconds: float, each: Callable) -> void:
	var sim: Sim = made[0]
	for i in int(seconds / Sim.TICK):
		sim.eye = made[2].at()
		sim.traffic.facing = made[2].forward()
		each.call(i * Sim.TICK)
		sim.step()


func _moods(convoy: Motorcade) -> Array:
	return convoy.cars.map(func(car: Traffic.Car) -> int: return car.mood)


func _follows_and_gives_up() -> void:
	var made := _meet(0, 3)
	var convoy: Motorcade = made[1]
	var me: FreeCar = made[2]
	var first := {} # mood -> when
	_run(made, 25.0, func(at: float) -> void:
		_tow(convoy, me, 18.0, 1.6, Sim.TICK)
		for mood: int in _moods(convoy):
			if not first.has(mood):
				first[mood] = at)
	check(first.has(Motorcade.WARNS) and first.has(Motorcade.BLOCKS) and first.has(Motorcade.RAMS) and first[Motorcade.WARNS] + 1.5 < first[Motorcade.BLOCKS] and first[Motorcade.BLOCKS] + 1.5 < first[Motorcade.RAMS],
		"somebody on its tail: noise, then a guard in the way, then it rams (%s)" % [first])
	check(convoy.strikes > 0 and not convoy.cars[convoy.guarded].mood == Motorcade.RAMS, "it is the guards who ram, %d times so far" % convoy.strikes)
	var long := 0.0
	_run(made, 30.0, func(_at: float) -> void:
		_tow(convoy, me, 160.0, 1.6, Sim.TICK))
	long = convoy.way.apart(convoy.cars[convoy._first()].u, convoy.cars[convoy.guarded].u)
	check(convoy.duties.is_empty() and convoy.alarm == 0.0 and _moods(convoy).all(func(mood: int) -> bool: return mood == Motorcade.CALM), "they give up, and it is calm again")
	var apart := 0.0
	for car in convoy.cars:
		apart = maxf(apart, absf(convoy.way.apart(car.u, convoy.cars[convoy.guarded].u)))
	check(apart < 90.0, "and every guard is back in its place, the furthest %.0f m from the one they guard" % apart)
	made[0].traffic.free()


## Who was there first and only rolls along is no enemy, though they get overtaken.
func _rolls_along() -> void:
	var made := _meet(0, 4)
	var convoy: Motorcade = made[1]
	var me: FreeCar = made[2]
	var track := convoy.way.track
	var u := convoy.cars[0].u + 150.0
	me.place(track.beside(u, 3.4), track.heading(u), 12.0)
	me.towed = true
	var worst := [0.0]
	_run(made, 25.0, func(_at: float) -> void:
		var here := track.locate(me.at()).x
		me.tow(track.beside(here + 12.0 * Sim.TICK, 3.4), track.heading(here), 12.0, Sim.TICK)
		worst[0] = maxf(worst[0], convoy.alarm))
	var passed := convoy.way.apart(convoy.cars[-1].u, track.locate(me.at()).x) > 0.0
	check(passed and worst[0] < Motorcade.NOTICED and convoy.strikes == 0, "it overtakes somebody who rolls along at the kerb, and nobody minds (%.2f)" % worst[0])
	made[0].traffic.free()


func _two_at_once() -> void:
	var made := _meet(0, 5)
	var convoy: Motorcade = made[1]
	var me: FreeCar = made[2]
	var other := FreeCar.new(plan)
	var track := convoy.way.track
	var u := track.locate(me.at()).x
	other.place(track.beside(u, -2.2), track.heading(u), 26.0)
	made[0].cars.append(other)
	var busy := [0, 0]
	_run(made, 20.0, func(_at: float) -> void:
		_tow(convoy, me, 20.0, 2.0, Sim.TICK)
		_tow(convoy, other, 26.0, -2.2, Sim.TICK)
		var whose := convoy.duties.values().map(func(duty: Motorcade.Duty) -> FreeCar: return duty.pest.car)
		busy[0] += int(me in whose and other in whose)
		busy[1] += 1)
	check(busy[0] > busy[1] * 0.3, "two at once: each has a guard of their own for %d%% of the time" % (100 * busy[0] / busy[1]))
	made[0].cars.erase(other) # one leaves the game in the middle of it
	_run(made, 2.0, func(_at: float) -> void: _tow(convoy, me, 20.0, 2.0, Sim.TICK))
	check(convoy.pests.size() == 1 and convoy.duties.values().all(func(duty: Motorcade.Duty) -> bool: return duty.pest.car == me), "one of them leaves, and nobody guards against a ghost")
	made[0].traffic.free()


## Whoever gets past the guarded car is saluted, and has peace.
func _wins() -> void:
	var made := _meet(1, 2)
	var convoy: Motorcade = made[1]
	var me: FreeCar = made[2]
	_run(made, 8.0, func(_at: float) -> void: _tow(convoy, me, 20.0, 1.6, Sim.TICK))
	var saluted := [false]
	var track := convoy.way.track
	var ahead := convoy.cars[convoy.guarded].u + 16.0
	me.place(track.beside(ahead, -2.6), track.heading(ahead), 36.0)
	_run(made, 12.0, func(_at: float) -> void:
		var here := track.locate(me.at()).x
		me.tow(track.beside(here + 36.0 * Sim.TICK, -2.6), track.heading(here), 36.0, Sim.TICK)
		saluted[0] = saluted[0] or Motorcade.SALUTES in _moods(convoy))
	check(convoy.passes == 1 and saluted[0], "past the one they guard: they salute")
	check(convoy.duties.is_empty() and convoy.alarm == 0.0, "and leave them alone")
	made[0].traffic.free()


## On a full road, with nobody bothering it: fast, and hardly ever into anybody.
func _keeps_going() -> void:
	empty = false
	var far := 0.0
	var knocks := 0
	for dice in [1, 3, 5]:
		var said := _alone(dice % 2, dice)
		far += said[0]
		knocks += said[1]
	empty = true
	var pace := far / 360.0 * 3.6
	check(pace > 95.0 and knocks <= 3, "through the traffic it does %.0f km/h, with %d knocks in %.1f km" % [pace, knocks, far / 1000.0])


## Nobody bothers it: how fast is it, and how often does it run into the traffic?
func _alone(which: int, dice: int) -> Array: # [metres, knocks]
	var made := _meet(which, dice)
	var sim: Sim = made[0]
	var convoy: Convoy = made[1]
	sim.cars.clear()
	var knocks := 0
	var loose := {}
	var far := 0.0
	var at := 0.0
	while at < 120.0 and convoy.running:
		var car := convoy.cars[0]
		sim.eye = car.where + car.forward() * 60.0
		sim.traffic.facing = car.forward()
		sim.step()
		at += Sim.TICK
		far += car.speed * Sim.TICK
		for one in convoy.cars:
			knocks += int(one.loose and not loose.get(one, false))
			loose[one] = one.loose
	print("ALONE %d %d %.0f km/h, %d knocks in %.1f km" % [which, dice, far / at * 3.6, knocks, far / 1000.0])
	sim.traffic.free()
	return [far, knocks]


func _try(how: String, dice: int, which: int) -> void:
	var made := _meet(which, dice)
	var sim: Sim = made[0]
	var convoy: Motorcade = made[1]
	var me: FreeCar = made[2]
	var who := Chaser.new(me, sim, convoy.way, how, dice)
	var began := -1.0
	var took := -1.0
	var hardest := 0.0
	var at := 0.0
	var knocks := 0
	var was := false
	while at < SECONDS and convoy.running:
		sim.eye = me.at()
		sim.traffic.facing = me.forward()
		who.drive()
		for i in 2:
			sim.step()
		at += F
		hardest = maxf(hardest, me.hit)
		if say and me.hit > 1.5 and not was:
			for other in sim.traffic.near(me.at(), 7.0):
				var to := other.where - me.at()
				print("  knock %.1f by %s %.1f ahead %.1f right, %.0f km/h, askew %.1f, loose %s; me %.0f km/h d %.1f wants %.1f most %.0f" % [me.hit, other.kind, to.dot(me.forward()), to.dot(me.right()), other.velocity.dot(me.forward()) * 3.6, other.forward().angle_to(me.forward()), other.loose, me.model.speed * 3.6, convoy.way.track.locate(me.at()).y, who._want, who.hands.most])
			if sim.traffic.near(me.at(), 7.0).is_empty():
				print("  knock %.1f by the snow" % me.hit)
		knocks += int(me.hit > 1.5 and not was)
		was = me.hit > 1.5
		me.hit = 0.0
		if began < 0.0 and convoy.alarm > Motorcade.NOTICED:
			began = at
		if convoy.passes and took < 0.0:
			took = at - began
			break
		if say and int(at * 60.0 + 0.5) % 60 == 0:
			_tell(convoy, me, at)
	print("TRY %s %d %d passed=%d took=%.0f strikes=%d hits=%d knocks=%d hardest=%.1f out=%d began=%.0f" % [how, dice, which, int(took >= 0.0), took, convoy.strikes, convoy.hits, knocks, hardest, convoy.cars.filter(func(c: Traffic.Car) -> bool: return c.loose).size(), began])
	sim.traffic.free()


func _tell(convoy: Motorcade, me: FreeCar, at: float) -> void:
	var u := convoy.way.track.locate(me.at())
	var all := []
	for k in convoy.cars.size():
		var car := convoy.cars[k]
		var duty: Motorcade.Duty = convoy.duties.get(k)
		all.append("%s%4.0f/%4.1f %3.0f%s" % ["*" if k == convoy.guarded else " ", convoy.way.apart(car.u - car.axle(), u.x), car.d, car.speed * 3.6, "L" if car.loose else "" if not duty else "%d%s" % [duty.wave, "BSRx|"[duty.phase]]])
	print("%3.0f s %3.0f km/h d %4.1f nerves %.2f |%s" % [at, me.model.speed * 3.6, u.y, convoy.alarm, " |".join(all)])


## A motorcade on its way, and somebody 70 m behind it. [sim, motorcade, car]
func _meet(which: int, dice: int, back := 70.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var traffic := Traffic.new()
	var me := FreeCar.new(plan)
	traffic.setup(plan, plan.map.busy(), Vector2(1e6, 1e6), dice, 1, false, plan.map.busy_highways())
	if empty:
		traffic.awake = 0
		traffic.escorted = true
	var all := traffic.convoys.filter(func(one: Convoy) -> bool: return one is Motorcade)
	for one in traffic.convoys: # no others, and no ploughs: they come later
		one._wait = 1e6
	var convoy: Motorcade = all[which]
	convoy.way = convoy.ways[dice % 2]
	var long := convoy.way.apart(convoy.way.to, convoy.way.from)
	var from := convoy.way.from + long * rng.randf_range(0.05, 0.4)
	var u := from + back + convoy.spacing * convoy.cars.size()
	convoy._start(u)
	var track := convoy.way.track
	me.place(track.beside(from, 1.5), track.heading(from), 26.0)
	var sim := Sim.new(plan, traffic)
	sim.cars.append(me)
	sim.eye = me.at()
	traffic._fill(me.at())
	traffic._was = me.at()
	return [sim, convoy, me]
