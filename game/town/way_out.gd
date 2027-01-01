class_name WayOut
extends RefCounted
## How somebody gets going again who has got nowhere: looks at what stands around them, thinks of some ways to back off
## with the wheel turned and to drive on past it, and takes the best one. Then it keeps looking while it moves: it backs
## off only until there is a way ahead, and is done as soon as it is past. Works for any FreeCar that follows a line.
##
## Thinking of all ways is done once for each try, and the looks after that cost a tenth of it. It does not see how the snow pulls:
## whoever is held by a bank has to rock free first, see Rival._rock.

const MOVES := 1.6 # metres that count as getting on
const TIGHT := 0.24 # 1 / metres: how tight a car turns that creeps
const BACKS: Array[float] = [0.0, 2.4, 4.4, 7.0] # metres
const TURNS: Array[float] = [-1.0, 0.0, 1.0]
const STEERS: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
const STEP := 0.8 # metres between two places that are looked at
const ONS: Array[float] = [2.4, 4.8, 7.2] # metres forward with the wheel turned, and then back into the direction of the road
const LOOKS_ON := 13.0 # metres forward, all in all
const AGAIN := 0.25 # seconds between two looks while it moves
const CLEAR := 7.5 # what the way on may cost for it to stop backing
const WHEELS := [-1.25, 0.0, 1.25] # along the car: three circles are its shape
const WIDE := 0.92 # metres: half of it
const SQUEEZES := 0.15 # metres that it thinks itself narrower for every try that did not help: then it leans on a bumper or two
const AIR := 0.25 # metres it would like between itself and anything
const CREEPS := 5.5 # metres per second backwards
const GOES := 7.0 # and forwards, until it is past
const TURNS_AT := 5.0 # and with the wheel turned: any faster and it needs more room than it thinks
const PAST := 4.5 # metres forwards after which it is out of it, whatever lies beside it
const STRAYS := 4.0 # metres further off its line than it was that it may end up
const OVER := 1.5 # metres, with half the car in it: a strip of snow between two roads that is no deeper can be crawled over, see Snowbank._gives
const STEEP := 0.3 # but not up or down the slope between two roads
const BURIED := 0.4 # metres that a nose is in the snow and only goes back
const STIRS := 0.5 # metres: a try in which it moved less did nothing
const CRAWLS := 0.1 # metres per second: over a strip of snow that is getting on
const LOOKS := 5 # without a way, and it squeezes more
const GIVES_UP := 0.8 # seconds without moving in one part of a try

var patience := 2.0 # seconds without getting on before it looks for a way out
var tries := 0 # since it last got on
var busy := false
var since := 0.0 # seconds without getting on
var _at := Vector2.INF
var _back := 0.0 # metres to go backwards, and with the wheel how far round
var _back_turn := 0.0
var _on := 0.0
var _on_turn := 0.0
var _due := 0.0
var _still := 0.0
var _off := 0.0 # metres off its line where the try began
var _shut := false # no way on from here just now
var _gone := 0.0 # metres forwards in this try
var _moved := 0.0 # and in any direction
var _rolled := 0.0
var _deep := 0.0 # how far in the snow it is where it stands
var _looks := 0 # in a row that found no way at all
var _failed := {} # [back, turn] that did not help
var _tried := Vector2.ZERO # the one that it is trying


func reset() -> void:
	tries = 0
	_looks = 0
	busy = false
	since = 0.0
	_at = Vector2.INF
	_failed.clear()


## Is it getting anywhere? `may_wait`: it stands on purpose.
func watch(dt: float, car: FreeCar, may_wait: bool) -> void:
	if _at == Vector2.INF or car.at().distance_squared_to(_at) > MOVES * MOVES:
		if not busy:
			since = 0.0
		_at = car.at()
	elif not may_wait and not (car.bank.gives and car.model.speed > CRAWLS):
		since += dt
	if not busy and tries > 0 and car.model.vx > 6.0:
		reset()


## Looks for a way. False if there is none just now.
func look(car: FreeCar, line: Track, u: float, traffic: Traffic, others: Array[FreeCar]) -> bool:
	var things := _things(car, traffic, others)
	_deep = 0.0
	for w: float in WHEELS:
		_deep = maxf(_deep, car.plan.edge(car.at() + car.forward() * w, car.level) + WIDE + 0.3)
	var from := car.at()
	_off = absf(line.locate(from, u, 25.0).y)
	var yaw := car.model.yaw
	var best := INF
	var found := []
	var nose := car.at() + car.forward() * Bump.HALF_LONG
	var deeper := car.plan.outward(nose, car.level)
	var buried := car.plan.edge(nose, car.level) > BURIED and car.forward().dot(deeper) > 0.4 and not Snowbank.is_strip(car.plan, nose, deeper, car.level)
	for back in BACKS:
		if buried and back == 0.0: # nobody gets out of a bank through it
			continue
		for turn in TURNS if back > 0.0 else [0.0] as Array[float]:
			var at := from
			var angle := yaw
			var gone := 0.0
			var cost := 0.0
			while gone < back:
				at -= Vector2(sin(angle), -cos(angle)) * STEP
				angle -= turn * TIGHT * STEP
				gone += STEP
				cost += _bad(car, at, angle, things, gone)
				if cost > 50.0:
					break
			if cost > 50.0:
				continue
			var sum: float = cost + back * 0.9 + 1.5 * float(back > 0.0) + 7.0 * float(_failed.get(Vector2(back, turn), 0))
			if sum >= best:
				continue
			var on := _best_on(car, line, u, at, angle, things, back)
			if sum + on[0] < best:
				best = sum + on[0]
				found = [back, turn, on[1], on[2]]
	if found.is_empty() or best > 90.0:
		if _deep < WIDE: # somebody is all around it, and will drive on
			_looks += 1
			if _looks % LOOKS == 0: # or they wait for it: then it has to be content with less room
				tries += 1
			return false
		var out := car.plan.outward(car.at(), car.level) # deep in the snow: whatever leads back to the road
		found = [BACKS[2] if car.forward().dot(out) > -0.2 else 0.0, 0.0, -signf(car.right().dot(out)), ONS[1]]
	_looks = 0
	_back = found[0]
	_back_turn = found[1]
	_on_turn = found[2]
	_on = found[3]
	_due = AGAIN
	_shut = false
	_tried = Vector2(_back, _back_turn)
	_failed[_tried] = int(_failed.get(_tried, 0)) + 1
	_still = 0.0
	_gone = 0.0
	_moved = 0.0
	_rolled = car.rolled
	tries += 1
	busy = true
	since = 0.0
	return true


## The best way to drive on from there: what it costs, how far round the wheel, for how many metres.
func _best_on(car: FreeCar, line: Track, u: float, at: Vector2, angle: float, things: Array, before: float) -> PackedFloat32Array:
	var best := PackedFloat32Array([1e6, 0.0, 0.0])
	for steer in STEERS:
		for far in ONS if steer else [0.0] as Array[float]:
			var cost := absf(steer) * 0.3 + _drive_on(car, line, u, at, angle, steer, far, things, before)
			if cost < best[0]:
				best = PackedFloat32Array([cost, steer, far])
	return best


## What it costs to go on from there: with the wheel turned, and then along the road.
func _drive_on(car: FreeCar, line: Track, u: float, at: Vector2, angle: float, steer: float, far: float, things: Array, before: float) -> float:
	var cost := 0.0
	var gone := 0.0
	var start := line.locate(at, u, 25.0)
	while gone < LOOKS_ON:
		var bends := steer
		if gone >= far:
			var on := line.heading(start.x + gone)
			bends = clampf(wrapf(atan2(on.x, -on.y) - angle, -PI, PI) * 2.0, -1.0, 1.0)
		at += Vector2(sin(angle), -cos(angle)) * STEP
		angle += bends * TIGHT * STEP
		gone += STEP
		var bad := _bad(car, at, angle, things, before + gone)
		if bad > 50.0: # the further it gets the better
			return cost + (LOOKS_ON - gone) * 2.5 + (4.0 if gone > 5.0 else 20.0 if before > 0.0 else 200.0) # to have backed off is at least something
		cost += bad
	var ends := line.locate(at, start.x + gone, 25.0)
	var facing := line.heading(ends.x)
	var was := line.heading(start.x)
	if absf(wrapf(atan2(facing.x, -facing.y) - angle, -PI, PI)) > maxf(1.4, absf(was.angle_to(car.forward()))): # that is no way on, but a way round the block
		cost += 60.0
	cost += maxf(absf(ends.y) - _off - STRAYS, 0.0) * 8.0
	var got := ends.x - start.x
	if line.closed: # races on a ring start right where its line begins again at 0
		got = wrapf(got, -line.length * 0.5, line.length * 0.5)
	return cost + maxf(LOOKS_ON - got, 0.0) * 1.2 + absf(ends.y) * 0.15 + absf(wrapf(atan2(facing.x, -facing.y) - angle, -PI, PI)) * 3.0


## How bad it is to be there: more than 50 is not possible.
func _bad(car: FreeCar, at: Vector2, angle: float, things: Array, gone: float) -> float:
	var ahead := Vector2(sin(angle), -cos(angle))
	var cost := 0.0
	var wide := WIDE - minf(maxi(tries - 1, 0) * SQUEEZES, 0.45)
	for w: float in WHEELS:
		var p := at + ahead * w
		var snow := car.plan.edge(p, car.level) + WIDE
		if snow > 0.1:
			if snow > maxf(0.55, _deep - gone * 0.15) and (snow > OVER or car.plan.climb(p, car.level).length() > STEEP or not Snowbank.is_strip(car.plan, p, car.plan.outward(p, car.level), car.level)):
				return 100.0
			cost += minf(snow, 1.5) * 1.5
		for thing: PackedFloat32Array in things:
			var away := p - Vector2(thing[0], thing[1])
			var along := absf(away.x * thing[2] + away.y * thing[3]) - thing[4]
			var across := absf(away.x * thing[3] - away.y * thing[2]) - thing[5]
			var near := maxf(along, across) if along < 0.0 or across < 0.0 else sqrt(along * along + across * across)
			near -= wide
			if near < AIR:
				if near < 0.0 and gone > 1.0 or near < -0.35: # it may touch them where it stands now
					return 100.0
				cost += (AIR - near) * 3.0
	return cost


## Everything near: its middle, its direction, half its length and width. What moves is also where it will be soon.
func _things(car: FreeCar, traffic: Traffic, others: Array[FreeCar]) -> Array:
	var found := []
	var here := car.at()
	if traffic:
		for other in traffic.near(here, 20.0):
			if absf(other.high - car.high) < 3.0:
				_add(found, other.where, other.forward(), other.half, other.velocity)
	for other in others:
		if other != car and other.at().distance_squared_to(here) < 400.0 and absf(other.high - car.high) < 3.0:
			_add(found, other.at(), other.forward(), Vector2(Bump.HALF_LONG, Bump.HALF_WIDE), other.model.velocity())
	var plan := car.plan if car.level == 0 else car.plan.lower[car.level - 1]
	if plan.standing:
		var cell := Vector2i((here / Standing.CELL).floor())
		for y in range(-2, 3):
			for x in range(-2, 3):
				for parked: Standing in plan.standing.get(cell + Vector2i(x, y), []):
					_add(found, parked.at(), parked.forward(), parked.half, Vector2.ZERO)
	return found


func _add(found: Array, at: Vector2, along: Vector2, half: Vector2, moving: Vector2) -> void:
	found.append(PackedFloat32Array([at.x, at.y, along.x, along.y, half.x, half.y]))
	if moving.length_squared() > 2.0:
		at += moving * 0.9
		found.append(PackedFloat32Array([at.x, at.y, along.x, along.y, half.x, half.y]))


## Drives the way it has thought of. False once that is done, or got nowhere.
func drive(dt: float, car: FreeCar, line: Track, u: float, traffic: Traffic, others: Array[FreeCar]) -> bool:
	var moved := absf(car.rolled - _rolled)
	_rolled = car.rolled
	_moved += moved
	_still = _still + dt if absf(car.model.vx) < (CRAWLS if car.bank.gives else 0.35) else 0.0
	car.handbrake = false
	_due -= dt
	if _due <= 0.0:
		_due = AGAIN
		var on := _best_on(car, line, u, car.at(), car.model.yaw, _things(car, traffic, others), 0.0)
		if on[0] < CLEAR or _back <= 0.0 and on[0] < 40.0:
			if _back > 0.0:
				_still = 0.0
			_back = 0.0
			_on_turn = on[1]
			_on = on[2]
			_shut = false
			if on[1] == 0.0 and on[0] < CLEAR and car.model.vx > 1.5: # past it: from here on it is driving
				busy = false
				since = 0.0
				return false
		elif _back <= 0.0:
			_shut = true
	if _back > 0.0:
		_back -= moved if car.model.vx < 0.0 else 0.0
		if _still > GIVES_UP and _moved < STIRS:
			_failed[_tried] += 2 # no use at all, whatever it is that holds it
		if _still > GIVES_UP or _back <= 0.0:
			_back = 0.0
			_still = 0.0
		car.gas = 0.0
		car.brakes = 1.0 if car.model.vx > -CREEPS and _back > 0.3 else 0.0
		car.steer = _back_turn # backwards the same lock turns the nose the other way
		return true
	if car.model.vx > 0.0:
		_on -= moved
		_gone += moved
	if _gone > PAST and not _shut: # its own eyes do the rest, and the handbrake if it has to turn round
		busy = false
		since = 0.0
		return false
	if _still > GIVES_UP:
		if _moved < STIRS:
			_failed[_tried] += 3
		busy = false
		since = patience * 0.75
		return false
	car.gas = 1.0 if car.model.vx < (TURNS_AT if _on > 0.0 and _on_turn else GOES) and not _shut else 0.0
	car.brakes = 0.6 if _shut and car.model.vx > 0.3 else 0.0
	car.steer = _on_turn if _on > 0.0 else clampf(car.forward().angle_to(line.heading(u + 3.0)) * 2.5, -1.0, 1.0)
	return true
