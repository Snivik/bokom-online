class_name Pursuit
extends RefCounted
## One person and one street racer, in two halves. First the person has to catch the racer and pass it. Then it hunts
## them, through whatever streets they take, and they have to shake it off: open a gap and hold it. If it gets past
## them, they are the chaser again. The racer has the same car as everybody: what makes it hard is how it drives.
##
## All that one may want to tune is here; `tests/racers_test.gd -- chases` says what came of it.

enum {ON, SHAKES, PASSED, LOST, TAKEN, OFF} # it is ahead; it is behind and hunts; and how it ended

# Catching it
const PAST := 0.6 # seconds in front of it that count as having passed
const AWAY := [250.0, 120.0] # metres from which it has got away, at first and when it has been going on for long
const HIDDEN := 13.0 # seconds out of sight that do the same, unless it is near
const FOUL := 5.0 # seconds after a hard knock in which being ahead does not count
const KNOCK := 3.0 # metres per second
const WAITS := [50.0, 120.0] # metres behind: from the first on it eases off a little, and at the second most
const EASES := 0.40 # share of its pace that it gives up for that
const PATIENCE := 60.0 # seconds of waiting that it has in it, all in all
const LONG := [70.0, 140.0] # seconds: from the first on it waits for nobody, and tires if they are still there
const TIRES := 0.15 # share of its pace that it has lost by the second
const SPARES := 0.09 # share of its pace that it keeps for those who have beaten it: all of it after MOST times
const MOST := 5
const ENGINE := 0.92 # share of the chaser's engine that it has, if that is not the usual one
# Shaking it off
const GAP := 110.0 # metres that it has to be behind
const SIGHT := 70.0 # and if it cannot see them
const HOLDS := 12.0 # seconds that the gap has to last
const DRAINS := 1.5 # seconds of that lost in every second that it is nearer
const BACK := 0.8 # seconds in front of them that count as having passed
const HUNTS := 1.0 # its pace while it hunts, of all that its line and its character allow
const HUNTS_LONG := [90.0, 180.0] # seconds: from the first on it tires, and by the second it has lost
const HUNT_TIRES := 0.12 # that share of its pace
const ENGINE_HUNTING := 1.0 # share of their engine that it has now
const ENDS := 420.0 # seconds, if nothing else has ended it

var racer: Racer
var car: FreeCar # of whoever chases it
var state := ON
var gap := 0.0 # metres that the racer is ahead, along the road; below 0 it has been passed
var ahead := 0.0 # seconds that it has been behind, while it is ON; or in front again, while it SHAKES
var away := 0.0 # seconds that it has been shaken off
var time := 0.0 # seconds, all in all
var half := 0.0 # and since it was last passed, or passed them
var beaten := 0 # times that this person has beaten this racer before
var foul := 0.0
var turns := 0 # how often the two halves have changed
var _hidden := 0.0
var _waited := 0.0
var _on_way := false # is the person on the way that the racer takes?
var _along := true # and do they drive the same way along it?
var _look := 0


func _init(who: Racer, by: FreeCar, times_beaten := 0) -> void:
	racer = who
	car = by
	beaten = mini(times_beaten, MOST)
	_measure(true)
	if _on_way and _along and gap < 4.0: # it is behind already
		state = SHAKES


## How far it is settled, 0 to 1, for the display.
func progress() -> float:
	return clampf(away / HOLDS, 0.0, 1.0) if state == SHAKES else 0.0


func is_over() -> bool:
	return state > SHAKES


func tick(dt: float, cover: Cover) -> void:
	time += dt
	half += dt
	foul = maxf(foul - dt, 0.0)
	_look += 1
	if _look % 4 == 0:
		_measure(_look % 60 == 0)
	var far := car.at().distance_to(racer.car.at())
	if _look % 30 == 0:
		_hidden = _hidden + dt * 30.0 if far > SIGHT and cover.hides(racer.car.at(), car.at()) else 0.0
	if state == SHAKES:
		_shake(dt)
	else:
		_catch(dt, far)
	if time > ENDS and state <= SHAKES:
		state = OFF


func _catch(dt: float, far: float) -> void:
	if foul == 0.0 and racer.car.hit > KNOCK and far < 9.0:
		foul = FOUL
	if gap < -1.5 and foul == 0.0:
		ahead += dt
	elif gap > 1.5:
		ahead = 0.0
	if ahead > PAST:
		_change(SHAKES)
	elif far > lerpf(AWAY[0], AWAY[1], smoothstep(LONG[0], LONG[1], half)) or (_hidden > HIDDEN and far > 70.0):
		state = LOST


func _shake(dt: float) -> void:
	ahead = ahead + dt if gap > 3.0 else 0.0
	if ahead > BACK:
		_change(ON)
		return
	if -gap > (SIGHT if _hidden > 1.0 else GAP):
		away += dt
		if away > HOLDS:
			state = PASSED
	else:
		away = maxf(away - dt * DRAINS, 0.0)


func _change(to: int) -> void:
	state = to
	ahead = 0.0
	away = 0.0
	_hidden = 0.0
	half = 0.0
	turns += 1


## Where the person is on the racer's line. If they are not on it, they are behind it as long as it is ahead, and
## still in front of it once it hunts them.
func _measure(everywhere: bool) -> void:
	if racer.prey == car:
		gap = -racer.to_prey()
		if gap > 0.0 and racer.car.forward().dot(car.forward()) < 0.0: # they turned round
			gap = -2.0
		return
	var line := racer.line.line
	var spot := line.locate(car.at(), maxf(racer.u - gap, 0.0), 45.0)
	_on_way = absf(spot.y) < 16.0
	if not _on_way and everywhere:
		spot = line.locate(car.at())
		_on_way = absf(spot.y) < 16.0
	_along = line.heading(spot.x).dot(car.forward()) > 0.0
	var far := maxf(car.at().distance_to(racer.car.at()), 2.0)
	gap = racer.u - spot.x
	if not _on_way or not (_along or state == ON) or absf(gap) > far * 2.5 + 40.0: # the last: its way comes by here again later
		gap = far * (1.0 if state == ON else -1.0)


## How hard the racer drives now, as a share of what its line and its character allow.
func pace(dt: float) -> float:
	if state == SHAKES:
		return HUNTS - HUNT_TIRES * smoothstep(HUNTS_LONG[0], HUNTS_LONG[1], half)
	var most := 1.0 - SPARES * (1.0 - float(beaten) / MOST)
	var late := smoothstep(WAITS[0], WAITS[1], gap)
	var stands := car.wait > 0.0 # put back on the road
	if (late > 0.2 or stands) and _waited < PATIENCE and half < LONG[0]:
		_waited += dt
		return most - EASES * maxf(late, float(stands) * 0.8)
	return most - TIRES * clampf((half - LONG[0]) / (LONG[1] - LONG[0]), 0.0, 1.0) * (1.0 - late)


## How much the racer feels the other one, 0 to 1: that is when it makes mistakes.
func pressure() -> float:
	return clampf(1.0 - (absf(gap) - 6.0) / 30.0, 0.0, 1.0) * clampf((time - 10.0) / 50.0, 0.0, 1.4)
