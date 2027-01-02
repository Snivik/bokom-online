class_name Motorcade
extends Convoy
## A convoy that guards one of its cars. Whoever comes up behind it or tries to get past gets on its nerves, and
## the more so the nearer they are and the longer they keep at it. First there is noise. Then guards fall back to
## them, get in front, close the gap and squeeze, while the guarded car pulls ahead with the rest. Whoever goes on
## is rammed: the guard swings out, leans on its horn, and comes. That can be seen coming, and dodged, and a guard
## that misses or is knocked out is out of it for a while. Who falls back is left alone, and so is whoever has got
## past the guarded car: they have earned it.
##
## Everything happens on the server. Others only hear of `mood`, see Room.

## THE DIFFICULTY, in one number from 0 to 1: how slowly the guarded car gets away while its guards hold somebody up. Of 24 tries each on an
## empty road a good driver got past in 5 with 0, in 12 with 0.5 and in 19 with 1. Only the server needs it.
const MERCY := 0.0

enum { CALM, WARNS, BLOCKS, RAMS, SALUTES } # Traffic.Car.mood

const GUARDED := ["long_saloon", "big_saloon"] # the first of these in a motorcade is the one they guard
const GUARD := "box_offroader" # and what others of them are in truth
const TOUGH := 7.5 # metres per second of a knock that a guard drives on after
const SEES := 190.0 # metres from which they know of somebody
const HEAVY := 14.0 # and the one they guard, which weighs five tonnes
const FAR := 75.0 # metres behind the last one from which nobody minds
const NEAR_BY := 32.0 # and from which it gets serious
const NOTICED := 0.15 # nerves, from 0 on: the noise begins
const ENOUGH := 0.5 # they close the gap
const FURIOUS := 1.0 # and ram
const PEACE := 40.0 # seconds that they leave somebody alone who has won
const FLEES := 0.97 * (1.0 - 0.15 * MERCY) # of its usual pace, while the others fight: it is heavy, and gets away only because they hold people up
const DRAGS := 0.84 # of the usual pace: how slow a guard goes in front of somebody
const TEASES := 62.0 * (1.0 - 0.5 * MERCY) # metres that it keeps ahead of them then: further away it would be no contest
const WAKE := 130.0 # metres behind it that the road stays free
const EASES := 0.88 # of its pace, while somebody is catching up: a fight is better than an empty road
const SWERVES := 2.5 # metres per second that a guard moves sideways: less than a nimble car does, so one can wrong-foot it
const BESIDE := 0.65 # how often a guard in front of somebody comes at them from the side rather than brake
const GLANCES := [0.6, 1.3] # seconds between two looks in the mirror, at least and at most
const LATE := 0.3 # seconds until a guard has seen what somebody does
const SWINGS_OUT := 0.75 # seconds before it rams, in which one can see it coming
const STRIKES := 0.95 # seconds that it tries to hit
const RESTS := 6.0 # seconds between two attempts to ram the same person
const SHAKEN := 5.0 # and then needs to get over it
const BEATEN := 16.0 # metres that they are ahead of a guard when it gives up: it has to get past them again first
const FASTEST := 40.0 # metres per second, for any of them
const WAVES := 1 # guards that one person has to deal with at a time; the next takes over when one is beaten


## Somebody who bothers them.
class Pest:
	var car: FreeCar
	var nerves := 0.0
	var followed := false # has been behind them, so what they do now is overtaking
	var wins := 0.0 # seconds that they are still left alone
	var u := 0.0
	var d := 0.0
	var pace := 0.0 # along the road
	var side := 0.0 # metres per second to the right
	var rests := 0.0 # seconds until they may be rammed again
	var seen := [] # where across the road they were: [time, d]
	var near := false
	var behind := 0.0 # metres behind the last of them that is in line

	## Where a guard believes that they are, `late` seconds after the fact.
	func seen_at(time: float) -> float:
		for i in range(seen.size() - 1, -1, -1):
			if seen[i][0] <= time:
				return seen[i][1]
		return seen[0][1] if seen else d


## What a guard is up to.
class Duty:
	var pest: Pest
	var wave := 0 # 0 is right in front of them, 1 further ahead and on the other side
	var phase := 0 # 0 blocks, 1 swings out, 2 rams, 3 gets over it, 4 comes beside them first
	var left := 0.0 # seconds of that
	var aim := 0.0 # where across the road it strikes
	var how := 0 # -1 from behind, 0 from the side, 1 by braking in front of them
	var hit := false
	var glance := 0.0 # seconds until it looks in its mirror again
	var saw := 0.0 # and where across the road they were when it last did


var guarded := 0
var pests := {} # FreeCar -> Pest
var duties := {} # place in `cars` -> Duty
var alarm := 0.0 # the most annoying one's nerves
var _clock := 0.0
var _left := [] # [where, velocity] of each car as it was left after driving
var _happy := 0.0 # seconds that they still salute

# For those who count: how often and whom.
var strikes := 0
var hits := 0
var passes := 0


func _init(on: Traffic, both_ways: Array, kinds: Array, told: Dictionary, dice: int) -> void:
	var known := []
	guarded = kinds.find_custom(func(kind: String) -> bool: return kind in GUARDED)
	for k in kinds.size():
		known.append(GUARD if k > guarded and kinds[k] in GUARDED and guarded >= 0 else kinds[k])
	super(on, both_ways, known, told, dice)
	top *= HASTE
	wits = 1.6
	gathers = 4.2
	brushes = 0.9
	for car in cars:
		_left.append([Vector2.INF, Vector2.ZERO])


func rest(seconds := -1.0) -> void:
	super(seconds)
	pests.clear()
	duties.clear()
	alarm = 0.0
	_happy = 0.0
	for car in cars:
		car.mood = CALM


func tick(dt: float, others: Array, eye: Vector2) -> void:
	_clock += dt
	if running:
		for k in cars.size():
			_feel(k)
			cars[k].tough = (HEAVY if k == guarded else TOUGH) if cars[k].speed > 8.0 else 2.5 # who leans on somebody at a walk would end up inside them
		if _turn % 12 == 0:
			_watch(others, dt * 12.0)
			_send_guards()
		for k: int in duties:
			_fight(k, dt)
	super(dt, others, eye)
	for k in cars.size():
		_left[k] = [cars[k].where, cars[k].velocity]


func _start(u: float) -> void:
	pests.clear()
	duties.clear()
	super(u)
	for k in cars.size():
		_left[k] = [cars[k].where, cars[k].velocity]


func _back_in_line(k: int, askew := 1.2) -> void:
	super(k, askew)
	_left[k] = [cars[k].where, cars[k].velocity]


## It drives along a line, but is not glued to it: what somebody gave it since it was last moved pushes it about.
func _feel(k: int) -> void:
	var car := cars[k]
	if not car.out or car.loose or car.speed < 5.0 or _left[k][0] == Vector2.INF: # at a walk it works its way round whoever it touches, or it would never get free
		return
	var moved: Vector2 = car.where - _left[k][0]
	var given: Vector2 = car.velocity - _left[k][1]
	if moved == Vector2.ZERO and given == Vector2.ZERO:
		return
	var f := way.track.heading(car.u)
	var r := Track.right_of(f)
	car.u = fposmod(car.u + moved.dot(f), way.track.length)
	car.d += moved.dot(r)
	car.speed = maxf(car.speed + given.dot(f), 0.0)
	car.sway += given.dot(r)
	car.yaw_rate = 0.0


# --- Who gets on their nerves ---------------------------------------------------------

func _watch(others: Array, dt: float) -> void:
	var tail := -1 # the last one that is in line
	for k in cars.size():
		if not _is_away(k) and (tail < 0 or way.apart(cars[tail].u, cars[k].u) > 0.0):
			tail = k
	_happy = maxf(_happy - dt, 0.0)
	alarm = 0.0
	for who: FreeCar in pests.keys():
		if not who in others:
			pests.erase(who)
	var flees := cars[guarded] if guarded >= 0 else null
	for other: FreeCar in others:
		var known: Pest = pests.get(other)
		if known:
			known.near = false
			known.wins = maxf(known.wins - dt, 0.0)
			known.rests = maxf(known.rests - dt, 0.0)
		if tail >= 0 and _looks_at(other, tail):
			known = pests.get(other)
			_judge(known, flees, tail, dt)
		elif known:
			known.nerves = maxf(known.nerves - 0.3 * dt, 0.0)
			known.followed = known.followed and known.nerves > 0.0
			if known.nerves == 0.0 and known.wins == 0.0:
				pests.erase(other)
		if pests.has(other):
			alarm = maxf(alarm, pests[other].nerves)
	for k in cars.size():
		var duty: Duty = duties.get(k)
		cars[k].mood = SALUTES if _happy > 0.0 else RAMS if duty and duty.phase in [1, 2] else BLOCKS if alarm > ENOUGH else WARNS if alarm > NOTICED else CALM


## Find out where on their road somebody is. False if they are not on it, or far away.
func _looks_at(other: FreeCar, tail: int) -> bool:
	var at := other.at()
	var nearest := tail
	for k in cars.size():
		if cars[k].out and cars[k].where.distance_squared_to(at) < cars[nearest].where.distance_squared_to(at):
			nearest = k
	var beside := cars[nearest]
	var to := at - beside.where
	if to.length_squared() > SEES * SEES or absf(other.high - beside.high) > 5.0:
		return false
	var spot := way.track.locate(at, fposmod(beside.u - beside.axle() + to.dot(way.track.heading(beside.u)), way.track.length), 35.0 + sqrt(to.length()) * 2.0)
	if absf(spot.y) > way.half[way.spot(spot.x)] + 2.0:
		return false
	var f := way.track.heading(spot.x)
	var moving := other.model.velocity()
	if other.forward().dot(f) < 0.2 or moving.dot(f) < 5.0: # comes towards them, or stands
		return false
	var one: Pest = pests.get_or_add(other, Pest.new())
	one.car = other
	one.near = true
	one.u = spot.x
	one.d = spot.y
	one.pace = moving.dot(f)
	one.side = moving.dot(Track.right_of(f))
	one.behind = way.apart(cars[tail].u - cars[tail].axle(), one.u)
	one.seen.append([_clock, one.d])
	while one.seen.size() > 12:
		one.seen.pop_front()
	return true


func _judge(one: Pest, flees: Traffic.Car, tail: int, dt: float) -> void:
	var away := INF # metres that they are ahead of the guarded car
	if flees and flees.out:
		away = way.apart(one.u, flees.u - flees.axle())
	if not one.followed: # they were here first, and have just been overtaken
		one.followed = one.behind > 6.0
		return
	if away > 7.0 and flees and not flees.loose:
		if one.wins == 0.0 and one.nerves > NOTICED:
			passes += 1
			_happy = 2.6
			one.wins = PEACE
		one.followed = false
		one.nerves = 0.0
		return
	if one.wins > 0.0:
		one.nerves = 0.0
		return
	if one.behind > FAR and one.nerves == 0.0:
		return
	var hurries := one.pace - cars[tail].speed
	var change := 0.0
	if one.behind < 4.0: # beside them
		change = 0.30
	elif one.behind > FAR or hurries < -5.0:
		change = -0.22
	elif one.behind < NEAR_BY:
		change = 0.16 if hurries > -2.5 else -0.06
	elif hurries > 0.5:
		change = 0.10 if one.nerves < ENOUGH else 0.0
	else:
		change = -0.10
	for k: int in duties: # a guard stays back to keep them busy; it is not for that one to say how near they are
		if absf(way.apart(one.u, cars[k].u)) < (25.0 if duties[k].pest == one else 32.0):
			change = maxf(change, 0.14) if hurries > -7.0 else change
			if way.apart(one.u, cars[k].u) > -2.0: # level with it, or past
				change = maxf(change, 0.26)
			elif one.pace > way.pace[way.spot(one.u)] * 0.55: # they have not given up, they only had to brake
				change = maxf(change, 0.0)
	one.nerves = clampf(one.nerves + change * dt, 0.0, 1.4)


# --- Who deals with them ----------------------------------------------------------------

func _send_guards() -> void:
	for k: int in duties.keys():
		var duty: Duty = duties[k]
		var lost := way.apart(duty.pest.u, cars[k].u)
		if cars[k].loose or _gone.has(k) or not pests.has(duty.pest.car) or not duty.pest.near or duty.pest.wins > 0.0 or (duty.phase in [0, 3] and (duty.pest.nerves < ENOUGH * 0.6 or lost > BEATEN)):
			duties.erase(k)
	var by_nerves := pests.values().filter(func(one: Pest) -> bool: return one.near and one.nerves > ENOUGH and one.wins == 0.0)
	by_nerves.sort_custom(func(a: Pest, b: Pest) -> bool: return a.nerves > b.nerves)
	for wave in WAVES:
		for one: Pest in by_nerves:
			var mine := duties.keys().filter(func(k: int) -> bool: return duties[k].pest == one)
			if mine.size() > wave:
				continue
			var best := -1
			var least := INF
			for k in cars.size():
				if k == guarded or duties.has(k) or _is_away(k):
					continue
				var ahead := way.apart(cars[k].u, one.u)
				if ahead < -12.0: # it would have to catch up with them first
					continue
				if absf(ahead - 10.0) < least:
					least = absf(ahead - 10.0)
					best = k
			if best < 0:
				continue
			var duty := Duty.new()
			duty.pest = one
			duties[best] = duty
	# The nearer one goes right before them.
	for one: Pest in by_nerves:
		var mine := duties.keys().filter(func(k: int) -> bool: return duties[k].pest == one)
		mine.sort_custom(func(a: int, b: int) -> bool: return absf(way.apart(cars[a].u, one.u) - 9.0) < absf(way.apart(cars[b].u, one.u) - 9.0))
		for i in mine.size():
			duties[mine[i]].wave = i


func _is_away(k: int) -> bool:
	return super(k) or duties.has(k)


func _minds(car: Traffic.Car, other: Traffic.Car) -> bool:
	return super(car, other) or duties.has(cars.find(car)) or duties.has(cars.find(other))


## The phases of ramming somebody.
func _fight(k: int, dt: float) -> void:
	var duty: Duty = duties[k]
	var car := cars[k]
	var one := duty.pest
	duty.left -= dt
	if duty.phase == 0:
		if one.nerves >= FURIOUS and one.rests <= 0.0 and duty.left <= 0.0 and not duties.values().any(func(other: Duty) -> bool: return other.pest == one and other.phase in [1, 2]):
			var on := way.apart(one.u, car.u - car.axle())
			var how := 2
			if absf(on) < 4.5 and absf(one.d - car.d) < 5.0:
				how = 0
			elif on < 0.0 and on > -15.0:
				how = 1
			elif on > 0.0 and on < 18.0:
				how = -1
			if how == 1 and rng.randf() < BESIDE: # which leaves the way before them open for a moment
				duty.phase = 4
				duty.left = 2.6
				duty.aim = -1.0 if one.d > 0.0 else 1.0
			elif how < 2:
				duty.how = how
				duty.phase = 1
				duty.left = SWINGS_OUT
				duty.hit = false
				strikes += 1
	elif duty.phase == 4:
		var on := way.apart(one.u, car.u - car.axle())
		if absf(on) < 2.5 and absf(one.d - car.d) < 5.5:
			duty.how = 0
			duty.phase = 1
			duty.left = SWINGS_OUT
			duty.hit = false
			strikes += 1
		elif duty.left <= 0.0 or on > 8.0: # they got away
			duty.phase = 0
			one.rests = 2.0
	elif duty.phase == 1:
		if duty.left <= 0.0:
			duty.phase = 2
			duty.left = STRIKES
			duty.aim = one.seen_at(_clock - 0.12) + one.side * 0.25 # there, and nowhere else: so one can dodge
	elif duty.phase == 2:
		if Bump.reaches(car, one.car, 0.12):
			duty.hit = true
		if duty.left <= 0.0 or duty.hit:
			hits += int(duty.hit)
			duty.phase = 3
			duty.left = SHAKEN * (0.6 if duty.hit else 1.0)
			one.rests = RESTS
			one.nerves = minf(one.nerves, FURIOUS) - 0.15
	elif duty.left <= 0.0:
		duty.phase = 0


# --- Driving ------------------------------------------------------------------------------

func _hands(car: Traffic.Car) -> Vector3:
	var duty: Duty = duties.get(cars.find(car))
	if not duty or duty.phase == 3:
		return super(car)
	return Vector3(20.0, 6.5, 5.2) if duty.phase == 2 and duty.how == 0 else Vector3(4.5, 4.2, SWERVES)


## Whoever fights somebody swerves no better than before: one has to be able to wrong-foot them.
func _sideways(car: Traffic.Car) -> float:
	if not duties.has(cars.find(car)):
		return super(car)
	var most := _hands(car).z
	return minf(car.speed * (0.45 if car.waited > CREEP else 0.13 * most / 3.2), most)


func _think(k: int, others: Array) -> void:
	var duty: Duty = duties.get(k)
	if not duty:
		super(k, others)
		cars[k].target = minf(cars[k].target, FASTEST)
		if alarm > ENOUGH:
			_hurry(k)
		elif _before(k) < 0 and pests.values().any(func(one: Pest) -> bool: return one.near and one.wins == 0.0 and one.followed and one.behind > 30.0):
			cars[k].target = minf(cars[k].target, way.pace[way.spot(cars[k].u)] * EASES)
		return
	var car := cars[k]
	var one := duty.pest
	var pace := way.pace[way.spot(car.u)]
	var wide := way.half[way.spot(car.u + car.speed * 0.4)] - car.half.y - 0.2
	var on := way.apart(one.u, car.u - car.axle()) # metres that they are ahead of it
	var long := car.half.x + Bump.HALF_LONG
	duty.glance -= 0.1
	if duty.glance <= 0.0:
		duty.glance = rng.randf_range(GLANCES[0], GLANCES[1])
		duty.saw = one.seen_at(_clock - LATE)
	var theirs := duty.saw if on < -long else one.seen_at(_clock - LATE)
	var liked := theirs
	var target := pace
	if on < -long: # it is before them
		var want := long + (3.5 if duty.wave == 0 else 14.0)
		target = one.pace + clampf((want + on) * 0.7, -9.0, 7.0)
		if -on < want + 5.0: # got them: and now slower
			target = minf(target, maxf(pace * DRAGS, one.pace - 2.5))
		target = clampf(target, pace * 0.66, pace * 1.08)
		if duty.wave == 0:
			liked = theirs
		else: # where they would go round the first one: on the side with more room
			liked = theirs + (-2.9 if theirs > 0.0 else 2.9)
	elif on < long + 1.0: # beside them: towards the kerb
		target = one.pace + clampf((on + 1.0) * 0.8, -3.0, 4.0)
		target = minf(target, pace * 0.96)
		liked = theirs - signf(theirs - car.d) * (car.half.y + Bump.HALF_WIDE - 0.1)
	else: # they have slipped through
		target = minf(one.pace + clampf((on - long - 3.0) * 0.5, -4.0, 8.0), pace)
		liked = theirs
	match duty.phase:
		1:
			if duty.how == 0:
				liked = car.d + signf(car.d - one.d) * 1.3
				target = minf(one.pace + on * 0.8, pace)
		2:
			if duty.how == 0:
				liked = duty.aim
				target = minf(one.pace + on * 0.8, pace * 1.05)
			elif duty.how == 1:
				target = maxf(one.pace - 12.0, 4.0)
				liked = duty.aim
			else:
				target = one.pace + 7.0
				liked = duty.aim
		4:
			liked = one.d + duty.aim * (car.half.y + Bump.HALF_WIDE + 0.9)
			target = clampf(one.pace + on * 1.1, one.pace - 7.0, one.pace + 3.0)
		3:
			target = pace * 0.72
			liked = way.liked[way.spot(car.u)]
	liked = clampf(liked, -wide, wide)
	_steer(car, liked, target, others.filter(func(other: FreeCar) -> bool: return other != one.car))


## People stay at the kerb for a moment once it is past: in its wake there is a way through the traffic.
func presses(car: Traffic.Car) -> bool:
	if super(car):
		return true
	if not running:
		return false
	for one in cars:
		if one.out and not one.loose and one.speed > 12.0:
			var to := car.where - one.where
			var back := -to.dot(one.forward())
			if back > 0.0 and back < WAKE and absf(to.cross(one.forward())) < 10.0 + back * 0.15:
				return true
	return false


## The guarded car and those around it get away.
func _hurry(k: int) -> void:
	var car := cars[k]
	var pace := way.pace[way.spot(car.u)]
	var ahead := INF
	for one: Pest in pests.values():
		if one.near and one.nerves > ENOUGH:
			ahead = minf(ahead, way.apart(cars[guarded].u, one.u))
	if ahead < INF and ahead > TEASES and _before(k) < 0:
		car.target = minf(car.target, pace * lerpf(1.0, 0.72, clampf((ahead - TEASES) / 50.0, 0.0, 1.0)))
	elif ahead < INF:
		car.target = minf(car.target, pace * (FLEES if _before(k) < 0 or k == guarded else 1.06))
