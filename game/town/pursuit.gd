class_name Pursuit
extends RefCounted
## One person after one street racer: who is ahead and by how much, how hard the racer drives, and how it ends.
## The racer has the same car as everybody. It is kept close by lifting off, never by more engine or more grip.

enum {COMES, ON, PASSED, LOST, TAKEN, OFF} # it still has to come past; the chase; and how it ended

const BY := 30.0 # metres ahead that settle it at once
const FOR := 3.0 # and seconds that do if it is less
const AWAY := [250.0, 90.0] # metres from which it has got away, at first and when it has been going on for long
const HIDDEN := 13.0 # seconds out of sight that do the same, unless it is near
const FOUL := 7.0 # seconds after a hard knock in which being ahead does not count
const KNOCK := 3.0 # metres per second
const GIVES := 30.0 # seconds that it takes to come past
const FAST := 14.0 # metres per second: whoever has driven like that and is still ahead then has held it off
const WAITS := [55.0, 140.0] # metres behind: from the first on it eases off a little, and at the second most
const EASES := 0.34 # share of its pace that it gives up for that
const PATIENCE := 45.0 # seconds of waiting that it has in it, all in all
const LONG := [70.0, 140.0] # seconds: from the first on it waits for nobody, and tires if they are still there
const ENDS := 240.0 # seconds, if nothing else has ended it
const SPARES := 0.09 # share of its pace that it keeps for those who have beaten it: all of it after MOST times
const MOST := 5
const TIRES := 0.15 # share of its pace that it has lost by the second

var racer: Racer
var car: FreeCar # of whoever chases it
var state := ON
var gap := 0.0 # metres that the racer is ahead, along the road; below 0 it has been passed
var ahead := 0.0 # seconds that it has been behind
var time := 0.0
var beaten := 0 # times that this person has beaten this racer before
var foul := 0.0
var _hidden := 0.0
var _waited := 0.0
var _fast := 0.0 # metres driven
var _on_way := false # is the person on the way that the racer takes?
var _look := 0


func _init(who: Racer, by: FreeCar, times_beaten := 0) -> void:
	racer = who
	car = by
	beaten = mini(times_beaten, MOST)
	_measure(true)
	state = COMES if gap < 4.0 else ON


## How far it is settled, 0 to 1, for the display.
func progress() -> float:
	return clampf(maxf(ahead / FOR, -gap / BY if ahead > 0.0 else 0.0), 0.0, 1.0)


func is_over() -> bool:
	return state > ON


func tick(dt: float, cover: Cover) -> void:
	time += dt
	_fast += car.model.speed * dt
	foul = maxf(foul - dt, 0.0)
	_look += 1
	if _look % 4 == 0:
		_measure(_look % 60 == 0)
	var far := car.at().distance_to(racer.car.at())
	if state == COMES:
		if gap > 6.0:
			state = ON
		elif time > GIVES or far > AWAY[0]:
			state = PASSED if gap < 0.0 and _fast / time > FAST else OFF
		return
	if foul == 0.0 and racer.car.hit > KNOCK and far < 9.0:
		foul = FOUL
	if gap < -1.5:
		if foul == 0.0:
			ahead += dt
		if ahead > FOR or (ahead > 0.7 and gap < -BY):
			state = PASSED
	elif gap > 1.5:
		ahead = maxf(ahead - dt * 3.0, 0.0)
	if not _on_way and ahead > 1.0 and foul == 0.0:
		state = PASSED # they were past it, and took another street
	if _look % 30 == 0:
		_hidden = _hidden + dt * 30.0 if far > 70.0 and cover.hides(racer.car.at(), car.at()) else 0.0
	if far > lerpf(AWAY[0], AWAY[1], smoothstep(LONG[0], LONG[1], time)) or _hidden > HIDDEN:
		state = LOST
	elif time > ENDS:
		state = OFF


## Where the person is on the racer's line. If they are not on it, they are behind.
func _measure(everywhere: bool) -> void:
	var line := racer.line.line
	var spot := line.locate(car.at(), maxf(racer.u - gap, 0.0), 45.0)
	_on_way = absf(spot.y) < 16.0
	if not _on_way and everywhere:
		spot = line.locate(car.at())
		_on_way = absf(spot.y) < 16.0
	gap = racer.u - spot.x if _on_way else maxf(car.at().distance_to(racer.car.at()), 2.0)


## How hard the racer drives now, as a share of what its line and its character allow.
func pace(dt: float) -> float:
	if state == COMES:
		return 1.0
	var most := 1.0 - SPARES * (1.0 - float(beaten) / MOST)
	var late := smoothstep(WAITS[0], WAITS[1], gap)
	var stands := car.wait > 0.0 # put back on the road
	if (late > 0.2 or stands) and _waited < PATIENCE and time < LONG[0]:
		_waited += dt
		return most - EASES * maxf(late, float(stands) * 0.8)
	return most - TIRES * maxf((time - LONG[0]) / (LONG[1] - LONG[0]), 0.0) * (1.0 - late)


## How much the racer feels somebody behind it, 0 to 1: that is when it makes mistakes.
func pressure() -> float:
	return clampf(1.0 - (absf(gap) - 6.0) / 30.0, 0.0, 1.0) * clampf((time - 10.0) / 50.0, 0.0, 1.4)
