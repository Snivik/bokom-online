extends Check
## How a motorcade deals with somebody who wants to get past it. For a map with "convoys":
##   godot --headless --path game -s res://tests/motorcade_test.gd -- rules
##   godot --headless --path game -s res://tests/motorcade_test.gd -- try average 1,2,3 [0 or 1: which motorcade] [say]
## `try` counts for a driver (weak, average, good, ace) how often they get past in 90 seconds, how long that takes, and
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
	quit()


## Nobody bothers it: how fast is it, and how often does it run into the traffic?
func _alone(which: int, dice: int) -> void:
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
		all.append("%s%4.0f/%4.1f %3.0f%s" % ["*" if k == convoy.guarded else " ", convoy.way.apart(car.u - car.axle(), u.x), car.d, car.speed * 3.6, "L" if car.loose else "" if not duty else "%d%s" % [duty.wave, "BSRx"[duty.phase]]])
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
