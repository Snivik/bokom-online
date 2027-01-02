class_name Chaser
extends RefCounted
## A scripted person who wants to get past a motorcade: the hands of KeenDriver, and eyes for the gaps on a wide road
## on which everybody has pulled over. What sets them apart is how late they see things, how often they look, how
## brave they are in bends, and whether they know how to feint: go to one side, and once the guard follows, to the other.

const LEVELS := {
	"weak": {"late": 0.34, "looks": 0.9, "bold": 0.75, "top": 31.0, "feints": false, "flicks": false},
	"average": {"late": 0.22, "looks": 0.5, "bold": 0.9, "top": 36.0, "feints": false, "flicks": false},
	"good": {"late": 0.16, "looks": 0.25, "bold": 1.0, "top": 99.0, "feints": true, "flicks": true},
	"ace": {"late": 0.11, "looks": 0.12, "bold": 1.08, "top": 99.0, "feints": true, "flicks": true}}
const FRAME := 1.0 / 60.0
const ACROSS := 4.5 # metres per second that they move sideways

var car: FreeCar
var hands: KeenDriver
var how: Dictionary
var gives_up := 0.0 # seconds from now on that they only roll along
var _way: Convoy.Way
var _sim: Sim
var _next := 0.0
var _want := 0.0
var _held := 0.0 # seconds behind a guard
var _feint := 0.0
var _side := 1.0
var _still := 0.0
var _backs := 0.0


func _init(drives: FreeCar, sim: Sim, on: Convoy.Way, level: String, dice := 1) -> void:
	car = drives
	_sim = sim
	_way = on
	how = LEVELS[level]
	hands = KeenDriver.new(car, on.track, dice)
	hands.learn()
	hands.late = how.late
	hands.bold = how.bold
	hands.flicks = how.flicks
	hands.look_ahead()


func drive() -> void:
	_next -= FRAME
	_feint -= FRAME
	gives_up -= FRAME
	if _next <= 0.0:
		_next += how.looks
		_look()
	hands.aside = move_toward(hands.aside, _want, ACROSS * FRAME)
	hands.drive(FRAME)
	_still = _still + FRAME if car.model.speed < 1.5 and not car.bank.held else 0.0
	if _still > 1.2:
		_still = 0.0
		_backs = 1.3
	if _backs > 0.0: # ran into somebody: back a bit
		_backs -= FRAME
		car.gas = 0.0
		car.brakes = 1.0
		car.handbrake = false


func _look() -> void:
	var track := _way.track
	var here := track.locate(car.at(), hands.u, 40.0)
	var speed := car.model.speed
	var half := _way.half[_way.spot(here.x + speed * 0.5)]
	var blocks := [] # metres on, metres right of the middle, its speed, half length, half width, a guard?
	for other in _sim.traffic.near(car.at(), 260.0):
		_add(blocks, here, other.where, other.velocity, other.half, other.forward(), other.convoy is Motorcade)
	for other in _sim.cars:
		if other != car and other.at().distance_to(car.at()) < 260.0:
			_add(blocks, here, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward(), false)
	var best := 0.0
	var most := -INF
	var pace := INF
	var guarded := false
	var x := -half + 1.5
	while x < half - 1.4:
		var clear := 4.0
		var behind := INF
		var guard := false
		for b: Array in blocks:
			var gap: float = b[0] - b[3] - Bump.HALF_LONG
			var wide: float = b[4] + Bump.HALF_WIDE + 0.25
			if b[0] < -b[3] - Bump.HALF_LONG:
				continue
			if gap <= 0.0: # beside it
				if absf(x - b[1]) < wide or (x - b[1]) * (here.y - b[1]) < 0.0:
					clear = 0.0
				continue
			var wide_now := wide + 0.03 * maxf(-b[2], 0.0) # more air for who comes towards them
			var closing := maxf(maxf(speed, 12.0) + 2.0 - b[2], 0.5)
			var when := gap / closing
			if when > 4.0 and gap > 9.0:
				continue
			var there := move_toward(here.y, x, maxf(when - 0.35 - how.late, 0.0) * ACROSS * 0.8)
			if absf(there - b[1]) < wide_now or absf(x - b[1]) < wide_now:
				var counts := when * (0.35 if b[2] < -2.0 else 1.0) # better behind somebody than before somebody
				if counts < clear:
					clear = counts
					guard = b[5]
				var mine := gap * minf(speed / closing, 1.0) if b[2] < 0.0 else gap
				behind = minf(behind, maxf(b[2], 0.0) + sqrt(9.0 * maxf(mine - 2.0, 0.0)))
		var worth := clear - absf(x - here.y) * 0.1 - absf(x - _want) * 0.12 - absf(x - 0.5) * 0.04
		if worth > most:
			most = worth
			best = x
			pace = behind
			guarded = guard
		x += 0.5
	_held = _held + how.looks if guarded or most < 2.0 else 0.0
	if how.feints and _held > 0.8 and _feint < -0.7: # now this side, and then back
		_feint = 0.55
		_side = -signf(here.y) if absf(here.y) > 0.8 else -_side
		_held = 0.0
	if _feint > 0.0:
		best = _side * (half - 1.5)
	_want = clampf(best, -half + 1.4, half - 1.4)
	hands.most = minf(minf(pace, how.top), INF if gives_up <= 0.0 else 12.0)


func _add(blocks: Array, here: Vector2, at: Vector2, moving: Vector2, half: Vector2, facing: Vector2, guard: bool) -> void:
	var track := _way.track
	var far := (at - car.at()).dot(track.heading(here.x))
	if far < -12.0:
		return
	var spot := track.locate(at, fposmod(here.x + far, track.length), 30.0)
	if absf(spot.y) > 9.0:
		return
	var f := track.heading(spot.x)
	var askew := absf(facing.cross(f))
	blocks.append([_way.apart(spot.x, here.x), spot.y, moving.dot(f), lerpf(half.x, half.y, askew), lerpf(half.y, half.x, askew), guard])
