class_name RaceBot
extends Racer
## Somebody the computer drives round a given way as fast as it can, through the traffic of a town in which others race as
## well. It sees what a street racer sees, but the way is not its own to choose.
##
## Racing people is a fight for most of the way, so how well it drives depends on where it is (the owner, 2027-01-01):
## far behind the people it brakes later, dares more and gets nothing wrong; far ahead it takes it easy and now and then
## messes up a corner. Close to somebody it is simply itself. The grip is always everybody's own, and so is the engine,
## but for HELP. All numbers for that are here.

const TOPS := 42.0 # metres per second
const NEAR := 12.0 # metres from where it likes to be in which it is itself
const FAR := 170.0 # and from where on it does all it can, when it is behind them
const FAR_AHEAD := 75.0 # or takes it as easy as it can, when it is ahead
const BEST := 1.03 # share of what its line allows when it has to catch up; its line leaves a bit of the grip
const EASY := 0.48 # and when it is far ahead
const CRUISE := 16.5 # metres per second at most, far ahead
const WAITS := 0.34 # the same two for somebody who is out of everybody's sight and ahead by as much as GONE: then it all but waits
const STROLLS := 11.0
const GONE := 260.0 # metres
const SLOWLY := 3.0 # seconds in which most of a change of heart happens
const LAST := 500.0 # metres before the end from which on it cares less and less where the others are: nobody is given a win
const STRAIGHT := 2.5 # seconds after the start in which it keeps to its lane on the grid
const IMPATIENT := 1.2 # seconds behind somebody after which it flashes
const HURRY := 0.4 # share of its patience for those who stand
const HELP := 0.06 # share of engine power on top, far behind and with nobody looking. The one thing that is not driving
const MESSES_UP := 0.30 # of the corners, so many when it is far ahead
const BESIDE := 10.0 # metres per second at most on a road beside the way, which may turn off anywhere
const MISSES := 4.0 # seconds off the way after which it gives up finding back by itself
const SEES_ME := 130.0 # metres from people in which it gets no help

## What they are like:
##   skill: share of what the line allows     late: seconds to spare before somebody comes the other way
##   slips: how often a corner goes a bit wrong    keeps: metres off its line that it likes to drive
##   waits: seconds that it stands behind somebody before it looks for a way round    likes: metres ahead of the
##   people that it wants to be
const SORTS := [
	{"skill": 0.855, "late": 0.35, "slips": 0.30, "keeps": -0.5, "waits": 1.3, "likes": 5.0}, # bold
	{"skill": 0.825, "late": 0.80, "slips": 0.05, "keeps": 0.3, "waits": 2.2, "likes": -18.0}, # clean
	{"skill": 0.80, "late": 1.20, "slips": 0.12, "keeps": 0.9, "waits": 2.6, "likes": -40.0}, # careful
	{"skill": 0.835, "late": 0.50, "slips": 0.40, "keeps": 0.0, "waits": 1.6, "likes": -8.0}] # wild

var sort := {}
var heart := 0.0 # -1 takes it easy, 1 gives it all
var strolls := 0.0 # 0 to 1: how much it waits
var left := INF # metres to the end, set by the race
var unseen := false # nobody of the people is near enough to see what its engine does
var home := false # it has finished and drives on through the town like anybody at night
var _missed := 0.0 # seconds that the race has not counted what it drives
var _torque := 0.0
var _lane := 0.0 # metres off its line where it stood on the grid
var _astray := 0.0 # seconds
var _behind_for := 0.0
var _off := 0.0 # seconds since the start


func _init(drives: FreeCar, along: Rival.Line, how_good: float, number: int, is_like := -1) -> void:
	who = 0
	car = drives
	car.races = true
	car.analog = true
	line = along
	sort = SORTS[posmod(number if is_like < 0 else is_like, SORTS.size())]
	skill = how_good
	late = sort.late
	keeps = sort.keeps
	dice.seed = number
	stands_off = 2.5
	nimble = 3.6
	_wait = (number % 8) / 240.0 # not all in the same tick
	_torque = car.model.torque
	u = line.line.locate(car.at()).x
	chased = true # it is always in a hurry
	for note in TownEvent.read_notes(line.line): # where nobody can be passed any more before it gets too tight
		if note.grade <= 3:
			turns.append([note.u, float(note.way)])


## How the people are doing: for each of them, how many metres they are ahead of it. The nearest count most, so that
## whoever drives alone at the front or at the back does not drag everybody along.
func feel(gaps: PackedFloat32Array, dt: float) -> void:
	var sum := 0.0
	var all := 0.0
	for gap in gaps:
		var weight := 1.0 / pow(absf(gap) + 20.0, 2.0)
		var off: float = gap + sort.likes
		sum += weight * signf(off) * smoothstep(NEAR, FAR if off > 0.0 else FAR_AHEAD, absf(off))
		all += weight
	var wants := sum / all if all > 0.0 else 0.0
	wants *= lerpf(0.3, 1.0, smoothstep(0.0, LAST, left))
	heart = lerpf(heart, wants, 1.0 - exp(-dt / SLOWLY))
	var nearest := INF
	for gap in gaps:
		if absf(gap) < absf(nearest):
			nearest = gap
	strolls = lerpf(strolls, smoothstep(FAR_AHEAD, GONE, -nearest) * smoothstep(0.0, LAST, left) if unseen and gaps else 0.0, 1.0 - exp(-dt / SLOWLY))
	late = lerpf(sort.late, 0.25 if heart > 0.0 else 1.6, absf(heart))
	car.model.torque = _torque * (1.0 + (HELP * smoothstep(0.4, 1.0, heart) if unseen else 0.0))


## The race says whether it is on the way, and where it was the last time. Whoever leaves out a part, on the road beside it
## for example, has to go back there: what comes after it does not count, however well it drives.
func misses(off: bool, last: Vector2, dt: float) -> void:
	_missed = _missed + dt if off else 0.0
	if _missed > MISSES:
		u = line.line.locate(last, u, 400.0).x
		lost_for = Sim.PATIENCE + 1.0


## It is over for it. From here on it drives home through the streets that are there, and out of everybody's way.
func go_home(through: RacingRoads) -> void:
	home = true
	roads = through
	chased = false
	heart = 0.0
	pace = 0.8
	late = 0.9
	keeps = 0.0
	car.model.torque = _torque
	turns = []
	start_over()


func _plan_on() -> void:
	if home:
		super()


## Nobody in a race says where they turn.
func _signal(dt: float) -> void:
	super(dt)
	if not home:
		car.signals &= ~(FreeCar.LEFT | FreeCar.RIGHT)


func _allowed(speed: float) -> float:
	if home:
		return super(speed)
	if _apart:
		return BESIDE
	var share := lerpf(lerpf(skill, BEST if heart > 0.0 else EASY, absf(heart)), WAITS, strolls)
	var rest := maxf(line.line.length - u - 6.0, 0.0) if not line.line.closed else INF
	return minf(minf(line.speed_at(u + speed * 0.12) * share * pace * _nerves(), lerpf(lerpf(TOPS, CRUISE, maxf(-heart, 0.0)), STROLLS, strolls)), sqrt(7.0 * rest))


## A corner goes wrong for everybody now and then, and for somebody far ahead, who does not look so closely, more often.
## Then it comes in too fast and slides wide, or is on the brakes much too early.
func _takes_it() -> float:
	var often: float = lerpf(sort.slips * 0.35, MESSES_UP if heart < 0.0 else 0.0, absf(heart))
	if dice.randf() > often:
		return 1.0
	return (1.14 if heart > -0.5 else 1.26) if dice.randf() < 0.6 else 0.78


func think(dt: float, others: Array[FreeCar]) -> void:
	if car.held:
		_lane = line.line.locate(car.at(), u, 30.0).y
		aside = _lane
	super(dt, others)
	_astray = _astray + dt if (absf(_across) > 15.0 or absf(_across) > 6.0 and exit.tries > 1 or _apart) and not home else 0.0 # in another street, beyond a strip of snow, or down on the road beside it
	if _astray > 6.0:
		_astray = 3.0
		lost_for = Sim.PATIENCE + 1.0
	for turn: Array in turns if not home else []: # in the next lap it is another corner
		if turn.size() > 2 and _on(turn[0]) < -40.0:
			turn.resize(2)


## Off the grid everybody drives straight on for a moment, or they would all want the same bit of road at once.
func _look_out(others: Array[FreeCar]) -> Vector2:
	var found := super(others)
	if _off > STRAIGHT or home or _somebody_comes():
		_off = INF
		_behind_for = _behind_for + 1.0 / 30.0 if found.y < _allowed(car.model.speed) * 0.7 and not home else 0.0
		if _behind_for > IMPATIENT and not _tune: # whoever is in the way may move over
			_behind_for = -4.0 - dice.randf() * 6.0
			honk([0.0, 0.12, 0.12, 0.12], true, dice.randf() < 0.75)
		return found
	_off += 1.0 / 30.0
	return Vector2(_lane, found.y if _shy_now < INF else INF)


## Behind somebody who moves one may wait a little. Whoever stands is gone round at once.
func _patience() -> float:
	for other in traffic.near(car.at(), 16.0):
		if other.velocity.length_squared() > 1.0 and _is_before(other.where, other.high):
			return sort.waits
	return sort.waits * HURRY


func _is_before(there: Vector2, high: float) -> bool:
	var to := there - car.at()
	return to.dot(car.forward()) > 0.0 and absf(to.dot(car.right())) < 3.0 and _is_level(there, high)


## Half of the grid stands in the lane of those who come the other way.
func _somebody_comes() -> bool:
	for other in traffic.near(car.at(), 110.0):
		var to := other.where - car.at()
		if other.forward().dot(car.forward()) < -0.3 and to.dot(car.forward()) > 0.0 and absf(to.dot(car.right())) < 2.6 and _is_level(other.where, other.high):
			return true
	return false


## Where a place on its line is on the middle of the road.
func _on_road(at_u: float) -> Vector2:
	if home:
		return super(at_u)
	return line.track.locate(line.line.at(at_u), at_u * line.track.length / line.line.length, 90.0)


## Nobody may see that. As long as somebody looks it has to help itself.
func put_back(sim: Sim) -> void:
	lost_for = Sim.PATIENCE - 2.0 # look again in a moment
	if sim.traffic and sim.traffic._is_seen_by_any(car.at(), sim.eye):
		return
	if home:
		gone = true
		return
	var to := u
	for i in 8:
		to = sim.room_on(line.line, maxf(u - i * 20.0, 0.0) if not line.line.closed else fposmod(u - i * 20.0, line.line.length), car)
		if not sim.traffic or not sim.traffic._is_seen_by_any(line.line.at(to), sim.eye):
			car.place(line.line.at(to), line.line.heading(to), 0.0, line.line.level(to))
			car.wait = 3.0
			aside = 0.0
			lost_for = 0.0
			_furthest = -INF
			_missed = 0.0
			exit.reset()
			return
