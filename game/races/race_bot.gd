class_name RaceBot
extends Racer
## Somebody the computer drives round a given way as fast as it can, through the traffic of a town in which others race as
## well. It sees what a street racer sees, but the way is not its own to choose.

const TOPS := 42.0 # metres per second
const PATIENCE := 7.0 # seconds that it stands behind somebody
const PUSHES := 5.0 # and then so long it nudges its way through, or two crossing queues would wait for each other for ever

var _stood := 0.0
var _stands_at := 0.0


func _init(drives: FreeCar, along: Rival.Line, how_good: float, number: int) -> void:
	who = 0
	car = drives
	car.races = true
	car.analog = true
	line = along
	skill = how_good
	dice.seed = number
	_wait = (number % 8) / 240.0 # not all in the same tick
	u = line.line.locate(car.at()).x
	chased = true # it is always in a hurry
	for note in TownEvent.read_notes(line.line): # where nobody can be passed any more before it gets too tight
		if note.grade <= 3:
			turns.append([note.u, float(note.way)])


func _plan_on() -> void:
	pass


## Nobody in a race says where they turn.
func _signal(_dt: float) -> void:
	pass


func _allowed(speed: float) -> float:
	var rest := maxf(line.line.length - u - 6.0, 0.0) if not line.line.closed else INF
	return minf(minf(line.speed_at(u + speed * 0.12) * skill * pace, TOPS), sqrt(7.0 * rest))


func think(dt: float, others: Array[FreeCar]) -> void:
	if car.held or car.wait > 0.0 or car.bank.held or absf(distance() - _stands_at) > 7.0:
		_stood = 0.0
		_stands_at = distance()
	_stood += dt
	if _stood > PATIENCE + PUSHES:
		_stood = 0.0
	super(dt, others)


func _look_out(others: Array[FreeCar]) -> Vector2:
	var seen_now := super(others)
	if _stood < PATIENCE:
		return seen_now
	if not _tune:
		honk([0.0, 0.35, 0.2, 0.5])
	return Vector2(0.0, 4.5)


## Where a place on its line is on the middle of the road.
func _on_road(at_u: float) -> Vector2:
	return line.track.locate(line.line.at(at_u), at_u * line.track.length / line.line.length, 90.0)


func put_back(sim: Sim) -> void:
	var to := sim.room_on(line.line, u, car)
	car.place(line.line.at(to), line.line.heading(to), 0.0, line.line.level(to))
	car.wait = 3.0
	aside = 0.0
	stuck = 0.0
	backing = 0.0
	lost_for = 0.0
	_furthest = -INF
	_tries = 0
