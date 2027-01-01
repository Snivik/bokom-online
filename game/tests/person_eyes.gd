class_name PersonEyes
extends Racer
## How a scripted person in the tests sees the traffic and picks a way through it. This is what the street racers did on
## 2027-01-01, kept as it was: when the computer's drivers learn something, the person they are measured against must not
## learn it too, or nobody could tell whether they have become harder to beat.


func _init(drives: FreeCar, along: Rival.Line, among: Traffic, number := 0, on: RacingRoads = null) -> void:
	super(drives.plan, number, on)
	car = drives
	line = along
	traffic = among


func _allowed(speed: float) -> float:
	var rest := maxf(line.line.length - u - 6.0, 0.0) # as long as it does not know how to go on
	if _turning:
		return 7.0
	var dares := super(speed)
	if prey: # on a straight everybody puts their foot down, and a long bend is wide enough to cut it a bit
		var could := line.speed_at(u + speed * 0.12)
		dares = minf(lerpf(dares, could * pace * 1.1, smoothstep(24.0, 34.0, could)), _follows)
	return minf(minf(dares * _nerves(), TOP_HUNTING if prey else CAST[who].top if chased or hurries else ROAMS), sqrt((10.0 if prey else 7.0) * rest))


## Where everybody ahead will be by the time it gets there, and the way through them that stays clear for longest.
func _look_out(others: Array[FreeCar]) -> Vector2:
	_across = line.line.locate(car.at(), u, 20.0).y
	_look = not _look
	if not _look:
		return _seen
	_close = false
	if _is_behind_ploughs():
		_seen = _slip(others)
		return _seen
	var speed := car.model.speed
	var blocks := []
	var reach := 40.0 + speed * 5.0
	var shy := INF
	for other in traffic.near(car.at(), reach):
		if _is_level(other.where, other.high):
			_notice(blocks, other.where, _where_to(other), other.half, other.forward())
			shy = minf(shy, _shy(other.where, other.velocity, other.half, other.forward()))
	for other in others:
		if other != car and other.at().distance_squared_to(car.at()) < reach * reach and _is_level(other.at(), other.high):
			_notice(blocks, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward())
			shy = minf(shy, _shy(other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.forward()))
	_seen = Vector2(0.0, INF) if blocks.is_empty() else _through(blocks, speed)
	_seen.y = minf(_seen.y, shy)
	return _seen


## It looks so far ahead that they may be well up a hill.
func _is_level(there: Vector2, high: float) -> bool:
	return absf(high - car.high) < 3.0 + 0.1 * there.distance_to(car.at())


## How somebody in the traffic will move until they meet: along their lane, and round the corner if they turn.
func _where_to(other: Traffic.Car) -> Vector2:
	if other.loose or other.convoy or other.speed < 1.0 or not (other.joining or other.ends() - other.u < 30.0):
		return other.velocity
	var when := clampf(other.where.distance_to(car.at()) / maxf((car.model.velocity() - other.velocity).length(), 6.0), 0.6, 2.5)
	return (other.ahead_at(maxf(other.speed, 4.0) * when) - other.where) / when


## How many metres further along its line a place on it is. A line that runs in a circle begins again at 0.
func _on(there: float) -> float:
	var long := line.line.length
	return wrapf(there - u, -long * 0.5, long * 0.5) if line.line.closed else there - u


## How somebody is in the way: metres on, metres off the line, how fast along it and across, how near one may come,
## and whether there is a way past them at all: before the next corner, on the left, on the right.
func _notice(blocks: Array, there: Vector2, moving: Vector2, half: Vector2, facing: Vector2) -> void:
	var to := (there - car.at()).dot(car.forward())
	if to < -14.0:
		return
	var spot := line.line.locate(there, maxf(u + to, 0.0), 40.0)
	var along := line.line.heading(spot.x)
	var across := Track.right_of(along)
	var side := moving.dot(across)
	if absf(spot.y) > 9.0 and absf(spot.y + side * clampf(to / maxf(car.model.speed, 5.0), 0.5, 2.5)) > 6.0: # another road, and does not come here
		return
	var askew := absf(facing.dot(across))
	var long := lerpf(half.x, half.y, askew) + Bump.HALF_LONG
	var wide := half.y * sqrt(1.0 - minf(askew * askew, 1.0)) + half.x * askew + Bump.HALF_WIDE
	var on := _on(spot.x)
	var pace_of_it := moving.dot(along)
	var stays := 0.0 # behind it: they get to the next corner before it could be past
	if pace_of_it > 1.0 and on > 0.0:
		for turn: Array in turns:
			var to_turn := _on(turn[0])
			if to_turn > 4.0:
				var takes := (on + long) / maxf(car.model.speed - pace_of_it, 1.5)
				stays = float(to_turn < 90.0 and takes * maxf(car.model.speed, pace_of_it) > to_turn - 8.0)
				break
	var left := 1.0
	var right := 1.0
	if absf(pace_of_it) < 3.0 and on > 0.0: # the road may be narrower there than here
		left = float(plan_room(spot.x, spot.y - wide - 0.35) > ROOM)
		right = float(plan_room(spot.x, spot.y + wide + 0.35) > ROOM)
	blocks.append(PackedFloat32Array([on, spot.y, pace_of_it, side if absf(side) > 0.7 else 0.0, long, wide, stays, left, right]))


func _through(blocks: Array, speed: float) -> Vector2:
	const SEES_ON := 5.0 # seconds
	const LATE := 0.7 # seconds to spare before somebody comes the other way
	var near := u + 6.0 + speed * 0.5
	var far := u + 12.0 + speed * 1.2
	var kind := car.plan.kind_at(line.line.at(far), car.level)
	var middle := 0.0 if kind.one_way else 1.5 if prey else _on_road(far).y # how far right of it the line runs
	var blind := clampf(absf(line.line.heading(u + 10.0).angle_to(line.line.heading(u + 75.0))) * 1.2, 0.0, 1.0)
	var wish := clampf(_allowed(speed), 6.0, speed + 7.0) # it would be faster without them
	var best := Vector2(aside, INF)
	var most := -INF
	for i in range(-16, 17):
		var x := i * 0.7
		if absf(x) > 0.1 and (plan_room(near, x) < ROOM or plan_room(far, x) < ROOM):
			continue
		var clear := SEES_ON
		var allowed := INF
		var comes := INF # seconds until it meets somebody there
		var passes := 0.0 # and until it is past everybody that it passes there
		for block: PackedFloat32Array in blocks:
			if block[0] < -block[4]: # behind it
				continue
			var gap := block[0] - block[4] - 1.0
			var wide := block[5] + 0.35 + 0.02 * maxf(-block[2], 0.0) # more room for who comes fast: motorcades keep to the middle
			if gap <= 0.0:
				_close = true
				var free := absf(x - block[1]) > wide
				if block[0] > block[4] - 0.8 and absf(_across - block[1]) < wide - 0.3: # its nose is at their tail
					clear = minf(clear, 2.0 if free else 0.5)
					allowed = minf(allowed, maxf(block[2] - 1.5, 0.0))
				elif not free: # beside it
					clear = minf(clear, 0.0 if absf(x - block[1]) <= absf(_across - block[1]) else 1.5)
					if clear == 0.0:
						allowed = minf(allowed, maxf(block[2] - 1.0, 1.0))
				continue
			var closing := maxf(wish - block[2], 0.4)
			var from := gap / closing
			if from > SEES_ON:
				continue
			var then_at := block[1] + block[3] * from
			var last_at := block[1] + block[3] * minf((block[0] + block[4]) / closing, 6.0)
			var low := minf(then_at, last_at) - wide if block[7] else -INF
			var high := maxf(then_at, last_at) + wide if block[8] else INF
			var meets := gap * minf(speed / closing, 1.0) if block[2] < 0.0 else gap # who comes towards it uses up the rest
			var behind := _up_to(maxf(block[2], 0.0), meets)
			if x > low and x < high or block[6] > 0.0:
				clear = minf(clear, from)
				if block[2] < -1.0:
					comes = minf(comes, from)
				allowed = minf(allowed, behind)
				continue
			var there := move_toward(_across, x, from * ACROSS)
			if there > low and there < high: # it takes longer to get over there
				var takes := ((low - _across) if x <= low else (_across - high)) / -ACROSS
				clear = minf(clear, SEES_ON - 0.4 - takes * 0.3)
				allowed = minf(allowed, maxf(gap / maxf(takes, 0.1) + block[2], minf(behind, 2.0)))
			if block[2] > -1.0:
				passes = maxf(passes, (gap + block[4] * 2.0 + 3.0) / closing)
		if comes < passes + LATE:
			clear = minf(clear, 0.3) # better behind them
		var worth := clear - absf(x - _seen.x) * 0.10 - absf(x) * 0.07
		if not kind.one_way and middle + x < 0.7:
			worth -= 0.25 + 1.6 * blind # who knows who comes round there
		if worth > most:
			most = worth
			best = Vector2(x, allowed)
	return best


## The speed to come up behind somebody with, so many metres from their tail.
func _up_to(theirs: float, gap: float) -> float:
	var spare := gap - 1.5 - theirs * 0.4
	return sqrt(theirs * theirs + (9.6 if chased else 7.2) * spare) if spare > 0.0 else maxf(theirs + spare, 0.0)


## Whatever it had in mind: is it about to run into somebody? Then so fast at most.
func _shy(there: Vector2, moving: Vector2, half: Vector2, facing: Vector2) -> float:
	var to := there - car.at()
	var towards := moving - car.model.velocity()
	var ahead := to.dot(car.forward())
	if ahead < 1.0 or towards.length_squared() < 1.0:
		return INF
	var when := -to.dot(towards) / towards.length_squared()
	if when < 0.0 or when > 2.5:
		return INF
	var askew := absf(facing.dot(car.right()))
	var long := lerpf(half.x, half.y, askew) + Bump.HALF_LONG
	var wide := lerpf(half.y, half.x, askew) + Bump.HALF_WIDE
	var past := to + towards * when
	if absf(past.dot(car.right())) > wide + 0.1 or absf(past.dot(car.forward())) > long + 0.5:
		return INF
	return maxf(moving.dot(car.forward()), 0.0) + sqrt(8.0 * maxf(ahead - long - 0.5, 0.0))


## Ploughs drive side by side but not level with each other, so there is a way through if one looks at when
## each of them will be where. Returns how many metres off the line to drive, and how fast.
func _slip(others: Array[FreeCar]) -> Vector2:
	const LONG := 0.8 # metres of air ahead and behind
	const WIDE := 0.25 # and to the side
	var track := line.line
	var mine := track.locate(car.at(), u, 20.0).y
	var blocks := [] # each: metres on, metres off the line, its speed, how near it may be along and across
	for other in traffic.near(car.at(), 90.0):
		if _is_level(other.where, other.high):
			_mark(blocks, other.where, other.velocity, other.half + Vector2(LONG, WIDE))
	for other in others:
		if other != car and other.at().distance_to(car.at()) < 40.0 and _is_level(other.at(), other.high):
			_mark(blocks, other.at(), other.model.velocity(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE + WIDE))
	var here := INF # how fast it may go as long as it is still behind somebody
	for block: Array in blocks:
		if block[0] > 3.0 and absf(mine - block[1]) < block[4] - WIDE:
			here = minf(here, _close_up(block))
	var best := Vector2(aside, here)
	var longest := -1.0
	for i in range(-14, 15):
		var x := i * 0.75
		if plan_room(u + 8.0, x) < 1.0 or plan_room(u + 25.0, x) < 1.0 or plan_room(u + 12.0 + car.model.speed * 1.4, x) < 1.0:
			continue
		var clear := 5.0 # seconds until it would hit something on the way there
		var pace := here
		for block: Array in blocks:
			var gap: float = block[0] - block[3]
			if block[0] < -block[3]:
				continue
			if gap <= 0.0: # beside it, or right behind: do not come any nearer
				if absf(x - block[1]) < block[4] and absf(x - block[1]) <= absf(mine - block[1]) or (x - block[1]) * (mine - block[1]) < 0.0: # nor to the other side, through it
					clear = 0.0
				continue
			var closing := maxf(car.model.speed - block[2], 0.5)
			var a := move_toward(mine, x, gap / closing * nimble)
			var b := move_toward(mine, x, (block[0] + block[3]) / closing * nimble)
			if maxf(a, b) > block[1] - block[4] and minf(a, b) < block[1] + block[4] and gap / closing < clear:
				clear = gap / closing
				pace = minf(here, _close_up(block))
		var worth := clear - absf(x - mine) * 0.06 - absf(x) * 0.02
		if worth > longest:
			longest = worth
			best = Vector2(x, pace)
	return best


func _mark(blocks: Array, there: Vector2, moving: Vector2, near: Vector2, _facing := Vector2.ZERO) -> void:
	var spot := line.line.locate(there, u + (there - car.at()).dot(car.forward()), 30.0)
	var on := spot.x - u
	if line.line.closed:
		on = wrapf(on, -line.line.length * 0.5, line.line.length * 0.5)
	blocks.append([on, spot.y, moving.dot(line.line.heading(spot.x)), near.x + Bump.HALF_LONG, near.y + Bump.HALF_WIDE])
