class_name RacingPerson
extends RefCounted
## A scripted person in a race: the hands of KeenDriver, eyes for the traffic, nerves, and what people do when somebody
## stands in their way. For field_test.gd and film_race.gd.

const DRIVERS := {"weak": {"bold": 0.68, "late": 0.34, "flicks": false, "nerves": 0.35, "top": 27.0},
	"average": Pursuer.AVERAGE, "good": Pursuer.GOOD,
	"ace": {"bold": 1.08, "late": 0.11, "flicks": true, "nerves": 0.0}}
const FRAME := 1.0 / 60.0

var car: FreeCar
var hands: KeenDriver
var eyes: PersonEyes
var how: Dictionary
var ticks := 0
var lost := {} # what they were busy with -> seconds
var _sim: Sim
var _wake := Wake.new()
var _slow := 0.0
var _still := 0.0 # seconds that they have not got anywhere
var _backs := 0.0 # and so many they still reverse
var _seen := Vector2(0.0, INF)


func _init(drives: FreeCar, sim: Sim, traffic: Traffic, line: Rival.Line, named: String, dice := 1) -> void:
	car = drives
	_sim = sim
	how = DRIVERS[named]
	eyes = PersonEyes.new(car, line, traffic)
	eyes.chased = true # in a hurry: they brake late behind others
	hands = KeenDriver.new(car, line.line, dice)
	hands.learn()
	hands.late = how.late
	hands.flicks = how.flicks
	hands.bold = how.bold
	hands.look_ahead()


## Every 60th of a second.
func drive() -> void:
	ticks += 1
	_wake.tick(FRAME, _sim.cars.filter(func(one: FreeCar) -> bool: return one.races).map(func(one: FreeCar) -> Array: return [null, one]), car.pose(1.0), car.model.speed)
	car.through = _wake.holds
	if ticks % 240 == 0:
		var off := hands._dice.randf() < float(how.nerves)
		hands.bold = how.bold * (1.0 if not off else 0.75 if hands._dice.randf() < 0.6 else 1.3)
		hands.look_ahead()
	if ticks % 2 == 0:
		eyes.u = hands.u
		_seen = eyes._look_out(_sim.cars)
		hands.aside = move_toward(hands.aside, _seen.x, 4.0 * FRAME * 2.0)
		_slow = _slow + FRAME * 2.0 if car.model.speed < 4.0 and _seen.y < 5.0 else 0.0
		hands.most = minf(_seen.y if _slow < 1.5 else 5.0, how.get("top", INF))
	hands.drive(FRAME)
	_get_out()
	if ticks % 30 == 0:
		var b: float = hands._at(hands._bends, hands.u)
		var k := "fast" if car.model.speed > 0.8 * minf(b, 30.0) else "held by others" if hands.most < car.model.speed + 1.0 else "wake" if car.through > 0.3 else "aside" if absf(hands.aside) > 1.0 else "gaining" if car.gas > 0.0 else "bend"
		lost[k] = lost.get(k, 0.0) + 0.5


## After two seconds back a bit, with the wheel turned, and round them. And R when that did not help.
func _get_out() -> void:
	_still = 0.0 if car.model.vx > 3.0 or car.wait > 0.0 else _still + FRAME
	if _still > 11.0:
		_still = 0.0
		_backs = 0.0
		var u := _sim.room_on(hands.track, hands.u, car)
		car.place(hands.track.at(u), hands.track.heading(u), 0.0, hands.track.level(u))
		car.wait = FreeCar.DUG_OUT
		hands.lost += 1
	elif _backs > 0.0:
		_backs -= FRAME
		car.gas = 0.0
		car.brakes = 1.0
		car.handbrake = false
		car.steer = -clampf(car.forward().angle_to(hands.track.beside(hands.u + 10.0, _seen.x) - car.at()) * 3.0, -1.0, 1.0)
	elif not car.bank.held and fmod(_still, 4.0) > 2.0 and fmod(_still, 4.0) < 2.0 + FRAME * 1.5 and _sim.plan.edge(car.at() - car.forward() * 4.0, car.level) < 0.0:
		_backs = 1.4
