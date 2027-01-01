class_name Pursuer
extends RefCounted
## A scripted person who chases a street racer: a KeenDriver who goes wherever the racer goes, looks out for
## the traffic, and passes when there is room. Once past they take streets of their own, and turn off now and then.

const GOOD := {"bold": 1.0, "late": 0.16, "flicks": true, "nerves": 0.0}
const AVERAGE := {"bold": 0.82, "late": 0.26, "flicks": false, "nerves": 0.22} # brakes much too early or too late for so many bends

static var watch := Callable() # is told how it goes, four times a second

var car: FreeCar
var racer: Racer
var hands: KeenDriver
var _eyes: PersonEyes # only to see the traffic with
var _line: Rival.Line
var _how: Dictionary
var _dice := RandomNumberGenerator.new()
var _mood := 0.0
var _seen := Vector2(0.0, INF)
var _slow := 0.0 # seconds that somebody has been in the way
var _ticks := 0
var flees := false # the racer is behind them
var _turns_in := 0.0 # seconds until they turn off somewhere
var turned := 0


func _init(drives: FreeCar, after: Racer, how: Dictionary, dice := 1) -> void:
	car = drives
	racer = after
	_how = how
	_dice.seed = dice
	_eyes = PersonEyes.new(car, null, racer.traffic, racer.who, racer.roads)
	hands = KeenDriver.new(car, racer.line.line, dice)
	hands.learn()
	hands.late = how.late
	hands.flicks = how.flicks
	hands.bold = how.bold


## Takes their own way from here, and now and then another than the racer may expect.
func _flee(dt: float) -> void:
	for i in 6: # they know the town
		_eyes._plan_on()
	_turns_in -= dt
	if _turns_in < 0.0 and not _eyes._is_planning():
		_turns_in = _dice.randf_range(6.0, 14.0)
		var here := _eyes._on_road(_eyes.u).x
		var on := 0
		while on < _eyes.way.size() - 1 and _eyes.starts[on + 1] < here + 75.0:
			on += 1
		if on + 1 < _eyes.way.size():
			var others := Array(_eyes.roads.next[_eyes.way[on]]).filter(func(leg: int) -> bool: return leg != _eyes.way[on + 1] and _eyes.roads.worth[leg] >= 0.7)
			if others:
				_eyes._keep = clampf(_eyes.starts[on + 1] - here - 45.0, 30.0, 200.0)
				_eyes._go_on_along(here, on + 1, PackedInt32Array([others[_dice.randi() % others.size()]]))
				turned += 1
	if _eyes.line != _line:
		_line = _eyes.line
		hands.take(_line.line)


func drive(dt: float, others: Array[FreeCar]) -> void:
	if flees and _line:
		_flee(dt)
	elif racer.line and racer.line != _line:
		_line = racer.line
		hands.take(_line.line)
		_eyes.see_with(racer)
	_mood -= dt
	if _mood < 0.0:
		_mood = 4.0
		var off: bool = _dice.randf() < _how.nerves
		hands.bold = _how.bold * (1.0 if not off else 0.75 if _dice.randf() < 0.6 else 1.3)
		hands.look_ahead()
	_ticks += 1
	if _ticks % 4 == 0:
		_eyes.u = hands.u
		_seen = _eyes._look_out(others)
		hands.aside = move_toward(hands.aside, _seen.x, 4.0 * dt * 4.0)
		_slow = _slow + dt * 4.0 if car.model.speed < 4.0 and _seen.y < 5.0 else 0.0
		hands.most = _seen.y if _slow < 1.5 else 5.0 # squeezes past
	hands.drive(dt)


## A racer on its own streets, `metres` along one of them, as if it had come by itself.
static func put(racers: Racers, who: int, leg: int, metres: float) -> Racer:
	while not racers.roads.look():
		pass
	var racer := racers.cast[who]
	racer.set_off_along(PackedInt32Array([leg]))
	while not racer.ready_after(1000000):
		pass
	racers.enter(racer, racers.roads.at(leg, metres))
	return racer


## Any street that is long and wide enough to begin on.
static func any_leg(roads: RacingRoads, dice: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice * 31 + 7
	var leg := 0
	while roads.worth[leg] < 0.5 or roads.length(leg) < 90.0:
		leg = rng.randi() % roads.worth.size()
	return leg


## One whole chase in the traffic of a town: a horn from 25 m behind a racer, and then as fast as they can.
static func go(plan: TownPlan, who: int, how: Dictionary, dice: int, beaten := 0, in_snow := true) -> Pursuit:
	var traffic := Traffic.new()
	traffic.setup(plan, plan.map.busy(), Vector2.ZERO, dice + 5, 1, false, plan.map.busy_highways())
	var sim := Sim.new(plan, traffic)
	sim.racers = Racers.new(sim, dice)
	sim.racers.on = true
	var me := FreeCar.new(plan)
	me.becomes(OpenField.numbers)
	sim.cars.append(me)
	var person := sim.racers.add(me)
	person.due = INF
	person.beaten[who] = beaten
	while not sim.racers.roads.look():
		pass
	var leg := any_leg(sim.racers.roads, dice)
	sim.racers.cast[who].dice.seed = dice * 7 + who
	var racer := put(sim.racers, who, leg, 55.0)
	me.place(sim.racers.roads.at(leg, 30.0), racer.line.line.heading(maxf(racer.u - 25.0, 0.0)), 10.0)
	racer.car.place(racer.car.at(), racer.car.forward(), 10.0, racer.car.level)
	var driver := Pursuer.new(me, racer, how, dice)
	var goes: Pursuit
	var wake := Wake.new() # the snow behind the racers, which holds a chaser back
	for i in 120 * int(Pursuit.ENDS + 5.0):
		sim.eye = me.at()
		traffic.facing = me.forward()
		me.signals = FreeCar.HORN if i > 60 and i < 100 else 0
		if in_snow and i % 2 == 0:
			wake.tick(Sim.TICK * 2.0, sim.cars.filter(func(car: FreeCar) -> bool: return car.races).map(func(car: FreeCar) -> Array: return [null, car]), me.pose(1.0), me.model.speed)
			me.through = wake.holds
		driver.flees = person.chase != null and person.chase.state == Pursuit.SHAKES
		driver.drive(Sim.TICK, sim.cars)
		sim.step()
		if watch.is_valid() and person.chase and i % 30 == 0:
			watch.call(i * Sim.TICK, racer, me, person.chase)
		goes = person.chase if person.chase else goes
		if goes and goes.is_over():
			break
	traffic.free()
	return goes
