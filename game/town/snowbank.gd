class_name Snowbank
extends RefCounted
## One car and the snowbank it meets. Its nose digs in and is held there, a front corner that drags
## along is sucked in, and a tail that swings into it is pushed back and helps to straighten the car.
## THE numbers for all of this are here. Forces are newtons at a depth of one metre.

const DEEPEST := 1.5 # metres that a corner can dig into a bank of the usual width; behind that it is like a wall
const SOFT := 9000.0 # what it takes to push a corner in, growing with the depth
const HARD := 42000.0 # and with its square

# A front corner that ploughs along.
const DRAG := 11500.0 # holds that corner back
const GRABS := 0.3 # metres: it does so from the first touch as if it were that much deeper in
const SUCK := 6000.0 # pulls it further in at speed
const LIFTED := 0.15 # share of the pull that is left when the foot is off the gas
const EASED := 0.6 # and of the drag
const SHOVES := 0.15 # share of what it takes to push the snow aside that brakes the car
const FLOATS := 0.5 # share of their grip that front wheels lose in deep snow
const SPINS := 0.5 # share of their grip that rear wheels lose on the gas, when the snow holds the nose back: they spin, and the tail comes round
const DIGS := 0.82 # share that is left to tyres that slide while the nose is in: there is nothing firm to dig into, see Surfaces.DIGS

# A tail.
const BACK := 0.5 # share of the push that is left when the snow springs back
const SCRAPE := 0.26 # share of the push that brakes the car
const RUBS := 0.8 # the same when the nose is in as well: a whole side that leans on the bank is nobody's friend

# A strip of snow between two carriageways, with road again behind it.
const STRIP := 1.5 # metres further in: if the snow is hardly deeper there, it is no bank but a strip
const CRAWLS := 1.5 # metres per second: below that the snow of a strip gives way to wheels that pull. Otherwise a car could stand across it for ever
const YIELDS := 0.12 # share of the push that is left then

const ROLLS := 5.0 # metres per second: below that the snow drags less and less, so that a car which is not held can crawl out

# Held by the snow, until the wheels have made enough room behind them, see `_hold`.
const HOLDS_FROM := 0.5 # metres: a nose less deep than this is only a nudge
const ROOM := 0.18 # metres that the car can roll at first
const NEED := 0.95 # metres it takes to get out from the greatest depth
const LEAST := 0.3 # and from any other
const PACKED := 7000.0 # newtons it takes to push the snow behind the wheels together
const GRIPS := 2600.0 # newtons that wheels pull more as long as they do not spin
const CREEP := 0.12 # metres of room a second for somebody who only pulls
const DIG := 0.10 # metres of room lost a second to wheels that spin with the nose in the snow
const SPIN := 15.0 # metres per second of wheels that spin
const POLISH := 0.5 # share of their grip lost by that

const CORNERS: Array[Vector2] = [Vector2(FreeCar.HALF_LONG, -FreeCar.HALF_WIDE), Vector2(FreeCar.HALF_LONG, FreeCar.HALF_WIDE), Vector2(-FreeCar.HALF_LONG, -FreeCar.HALF_WIDE), Vector2(-FreeCar.HALF_LONG, FreeCar.HALF_WIDE)] # forward and to the right

# What one sees of it.
const LIFTS := 0.02 # radians that a nose buried to the greatest depth is raised
const TILTS := 0.03 # and a side that runs up on the bank
const SPILLS := 0.45 # metres a corner digs for each lump of snow it throws on the road

const BLOW := 0.06 # seconds after the first touch until it is clear how hard a blow is
const AGAIN := 0.4 # and until the next one counts

const KNOCKED := 2.5 # metres per second: a knock like that from another car sets it free

var force := 0.0 # 0 to 1, how hard the bank is pushing now
var side := 0.0 # -1 left, 1 right, 0 clear of the banks
var nose := 0.0 # metres that the deepest front corner is in the snow
var tail := 0.0 # and the deepest rear one
var ploughs := 0.0 # snow the nose is throwing up as it drags along, 0 to 1
var buried := 0.0 # how hard the nose went in since last read, 0 to 1
var thump := 0.0 # and the tail
var pitch := 0.0 # radians that the snow under the car lifts its nose
var roll := 0.0 # and its right side
var gives := false # it crawls over a strip of snow
var roofed := false # no snow falls there, and there is only a kerb
var held := false
var room := 0.0 # metres the car can roll back and forth while it is held
var need := 0.0 # and what it takes to be free
var spin := 0.0 # metres per second of the wheels, backwards below 0
var grip_front := 1.0 # shares of what the tyres hold
var grip_rear := 1.0

var _depth: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _out: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] # away from the road, at each corner
var _dug: Array[float] = [0.0, 0.0] # how deep the hollows are that the front corners have made
var _most := DEEPEST
var _thick := 1.0 # low banks hold less
var _rest := Vector2.ZERO # where it was caught
var _loose := false # it has just got free, and the snow around its nose is trodden down
var _let_go := 0.0 # how deep the nose was then
var _spill := 0.0
var _blow: Array[float] = [0.0, 0.0] # the hardest of late, for nose and tail
var _since: Array[float] = [AGAIN, AGAIN] # seconds since it began


func clear() -> void:
	force = 0.0
	side = 0.0
	nose = 0.0
	tail = 0.0
	ploughs = 0.0
	held = false
	spin = 0.0
	pitch = 0.0
	roll = 0.0
	grip_front = 1.0
	grip_rear = 1.0
	_loose = false
	_dug.fill(0.0)


## Every tick, for a car that is driven here.
func meet(car: FreeCar, dt: float) -> void:
	force = move_toward(force, 0.0, dt * 4.0)
	grip_front = 1.0
	grip_rear = 1.0
	gives = false
	look(car, dt)
	for i in 4:
		if _depth[i] <= 0.0:
			continue
		if i < 2 and not roofed:
			_plough(car, i, dt)
		else:
			_push_back(car, i, dt)
		if _depth[i] > _most and _gives(car, i) == 1.0:
			car.shift(-_out[i] * (_depth[i] - _most))
	if nose <= 0.0 or nose > _let_go + 0.12: # out, or on into fresh snow
		_loose = false
	_hold(car, dt)


## How the car stands in the bank and what that throws up. For one that is driven on another computer
## this is all.
func look(car: FreeCar, dt: float) -> void:
	nose = 0.0
	tail = 0.0
	side = 0.0
	ploughs = 0.0
	if car.edge < -2.45:
		_depth.fill(0.0)
		_dug.fill(0.0)
	else:
		_feel(car, dt)
	buried = maxf(buried, _told(0, dt))
	thump = maxf(thump, _told(1, dt))
	var soft := 1.0 - exp(-dt * 9.0)
	pitch = lerpf(pitch, LIFTS * smoothstep(0.2, DEEPEST, nose), soft)
	roll = lerpf(roll, TILTS * side * smoothstep(0.1, 1.0, maxf(nose, tail)), soft)


func _feel(car: FreeCar, dt: float) -> void:
	var plan := car.plan
	var kind := plan.kind_at(car.at(), car.level)
	_most = DEEPEST * kind.spread
	_thick = minf(kind.bank + 0.2, 1.0)
	roofed = plan.sheltered(car.at(), car.level)
	var deepest := 0.0
	for i in 4:
		var at := car.at() + car.forward() * CORNERS[i].x + car.right() * CORNERS[i].y
		_depth[i] = maxf(plan.edge(at, car.level), 0.0)
		if _depth[i] == 0.0:
			if i < 2:
				_dug[i] = 0.0
			continue
		var out := plan.outward(at, car.level)
		_out[i] = out
		if _depth[i] > deepest:
			deepest = _depth[i]
			side = signf(out.dot(car.right()))
		if i < 2:
			nose = maxf(nose, _depth[i])
		else:
			tail = maxf(tail, _depth[i])
		var moving := car.model.velocity_at(CORNERS[i].x, CORNERS[i].y)
		var inward := moving.dot(out)
		if roofed:
			if inward > 1.5:
				car.hit = maxf(car.hit, inward * 0.4)
			continue
		if i < 2:
			ploughs = maxf(ploughs, _digs(car, out) * minf(_depth[i] / 0.6, 1.0) * _thick * clampf(moving.length() / 9.0, 0.0, 1.0))
			_blow[0] = maxf(_blow[0], clampf(inward / 11.0, 0.0, 1.0) * minf(_depth[i] * 3.0, 1.0))
		else:
			_blow[1] = maxf(_blow[1], clampf(inward / 7.0, 0.0, 1.0) * minf(_depth[i] * 4.0, 1.0))
		_spill += moving.length() * minf(_depth[i], 1.0) * dt
		if _spill > SPILLS:
			_spill = 0.0
			if car.snow:
				car.snow.spill(at - out * _depth[i], out, car.level, _thick)


## A blow is told once, a moment after it began, when it has shown how hard it is.
func _told(end: int, dt: float) -> float:
	var before := _since[end]
	if before >= AGAIN:
		if _blow[end] > 0.06:
			_since[end] = 0.0
		return 0.0
	_since[end] += dt
	if _since[end] < BLOW:
		return 0.0
	var hard := _blow[end] if before < BLOW else 0.0
	_blow[end] = 0.0
	return hard


## 1 for a nose that points into the bank, 0 for one that points out of it.
static func _digs(car: FreeCar, out: Vector2) -> float:
	return smoothstep(-0.10, 0.04, car.forward().dot(out))


## What a corner pushes with: less if it only has to get over a strip, and the wheels pull that way.
func _gives(car: FreeCar, i: int) -> float:
	var m := car.model
	if held or m.speed > CRAWLS:
		return 1.0
	var foot := (-m.brake if car.reversing else m.throttle) * float(not car.handbrake)
	var out := _out[i]
	if absf(foot) < 0.05 or i > 1 and foot * car.forward().dot(out) < 0.05: # behind its top it pushes a tail on
		return 1.0
	var at := car.at() + car.forward() * CORNERS[i].x + car.right() * CORNERS[i].y
	if not is_strip(car.plan, at, out, car.level):
		return 1.0
	gives = true
	return YIELDS


## Is the snow here only a strip, with road again behind it?
static func is_strip(plan: TownPlan, at: Vector2, out: Vector2, level: int) -> bool:
	return plan.edge(at + out * STRIP, level) < plan.edge(at, level) + 0.9 # in a bank it is a metre for every metre


static func _drags(pace: float) -> float:
	return clampf(pace / ROLLS, 0.25, 1.0)


func _free() -> void:
	held = false
	_loose = true
	_let_go = nose


## Another car has run into this one.
func knocked(speed: float) -> void:
	if held and speed > KNOCKED:
		_free()


## A front corner: the snow gives way for good, drags, and pulls it in, as long as the nose points that way.
func _plough(car: FreeCar, i: int, dt: float) -> void:
	var m := car.model
	var depth := _depth[i]
	var out := _out[i]
	var steep := car.forward().dot(out)
	var ahead := CORNERS[i].x
	var middle := ahead * clampf(steep * 1.3, 0.4, 1.0) # at a shallow angle the whole side leans on the snow
	var across := CORNERS[i].y
	var along := Vector2(-out.y, out.x)
	var moving := m.velocity_at(ahead, across)
	var inward := moving.dot(out)
	var sliding := moving.dot(along)
	var digs := _digs(car, out)
	var share := _gives(car, i)
	_dug[i] = maxf(_dug[i] - absf(sliding) * dt, 0.0) # further along the snow is still whole
	if inward > 0.0 and depth > _dug[i]:
		var heavy := m.mass_at(middle, across, out) * inward * 0.6
		var press := minf((SOFT * depth + HARD * depth * depth) * m.weighs * dt, heavy)
		if depth > _most:
			press = heavy
			car.hit = maxf(car.hit, inward * 0.55)
		car.hit = maxf(car.hit, inward * minf(depth * 2.0, 1.0) * 0.35)
		if inward > 3.0:
			_loose = false
		press *= share
		m.push(-out * press - along * signf(sliding) * minf(press * SHOVES, m.mass_at(middle, across, along) * absf(sliding) * 0.5), middle, across)
		force = maxf(force, clampf(press / dt / 20000.0, 0.0, 1.0))
	_dug[i] = maxf(_dug[i], minf(depth, _most))
	var deep := minf(depth / 0.6, 1.0) * _thick
	grip_front -= FLOATS * 0.5 * deep * digs
	grip_rear = minf(grip_rear, 1.0 - SPINS * m.throttle * deep * digs * share)
	var pace := absf(sliding)
	var easy := 0.2 if held or _loose or m.vx < 0.0 else lerpf(0.35, 1.0, digs) * lerpf(EASED, 1.0, m.throttle)
	var back := DRAG * share * m.weighs * minf(depth + GRABS * minf(depth * 10.0, 1.0), 0.7) * _thick * easy * clampf(pace / 10.0, 0.75, 1.2) * _drags(pace) * dt
	m.push(-along * signf(sliding) * minf(back, m.mass_at(ahead, across, along) * pace * 0.5), ahead, across)
	if not held and not _loose and m.vx > 0.0:
		m.push(out * SUCK * m.weighs * deep * digs * minf(pace / 10.0, 1.0) * lerpf(LIFTED, 1.0, m.throttle) * dt, ahead, 0.0)
	force = maxf(force, ploughs * 0.8)


## A rear corner: springs back like a cushion, at the price of a little speed. The further the nose
## points away from the bank, the more of the push goes into turning the car straight, but not beyond.
func _push_back(car: FreeCar, i: int, dt: float) -> void:
	var m := car.model
	var depth := _depth[i]
	var out := _out[i]
	var across := CORNERS[i].y
	var crooked := -car.forward().dot(out) - m.yaw_rate * signf(out.dot(car.right())) * 0.35
	var ahead := CORNERS[i].x * clampf(crooked * 1.6, 0.0, 0.75)
	var along := Vector2(-out.y, out.x)
	var inward := m.velocity_at(CORNERS[i].x, across).dot(out)
	var press := (SOFT * depth + HARD * depth * depth) * m.weighs * dt
	if inward > 0.0:
		press += m.mass_at(ahead, across, out) * inward * minf(depth * 0.16, 0.5)
	else:
		press *= BACK
	if depth > _most and inward > 0.0:
		press = maxf(press, m.mass_at(ahead, across, out) * inward)
		car.hit = maxf(car.hit, inward * 0.55)
	press *= _gives(car, i)
	m.push(-out * press, ahead, across)
	var flat := clampf(nose * 4.0, 0.0, 1.0) # the whole side is in, and drags evenly
	across *= 1.0 - flat
	var sliding := m.velocity_at(ahead, across).dot(along)
	var back := minf((lerpf(SCRAPE, RUBS, flat) * press + 1500.0 * m.weighs * depth * dt) * _drags(absf(sliding)), m.mass_at(ahead, across, along) * absf(sliding) * 0.5)
	m.push(-along * signf(sliding) * back, ahead, across)
	force = maxf(force, clampf(press / 160.0, 0.0, 1.0))


## Held, the car can only roll back and forth in the room its wheels have made. Every time it runs
## against the end of that, it gains some: so rocking gets it out, and the longer the run the better.
func _hold(car: FreeCar, dt: float) -> void:
	var m := car.model
	if not held:
		spin = 0.0
		if _loose or nose < HOLDS_FROM or m.speed > 1.0:
			return
		var deeper := 0 if _depth[0] > _depth[1] else 1
		if is_strip(car.plan, car.at() + car.forward() * CORNERS[deeper].x + car.right() * CORNERS[deeper].y, _out[deeper], car.level):
			return
		held = true
		room = ROOM
		var deep := nose * 0.5 + (_depth[0] + _depth[1]) * 0.25 # one corner in is not as bad as both
		need = maxf(NEED * _thick * (deep - HOLDS_FROM + 0.1) / (DEEPEST - HOLDS_FROM + 0.1), LEAST)
		_rest = car.at()
	var foot := (-m.brake if car.reversing else m.throttle) * float(not car.handbrake)
	var wants := SPIN * smoothstep(0.6, 1.0, absf(foot)) * signf(foot)
	spin = move_toward(spin, wants, dt * 40.0)
	grip_rear = 1.0 - POLISH * absf(spin) / SPIN
	if absf(spin) > 0.3: # the engine is stronger than what this ground holds
		m.wheel_speed = clampf(m.wheel_speed, minf(spin, SPIN) if spin > 0.0 else -SPIN, SPIN if spin > 0.0 else spin)
	m.push(car.forward() * foot * GRIPS * m.weighs * (1.0 - absf(spin) / SPIN) * dt, 0.0, 0.0)
	var at := (car.at() - _rest).dot(car.forward())
	if at < -room and m.vx < 0.0 or at > 0.0 and m.vx > 0.0:
		m.vx = move_toward(m.vx, 0.0, PACKED / CarModel.MASS * (1.0 if at < 0.0 else 3.0) * dt)
	room = maxf(room, absf(at))
	if foot < 0.0:
		room += CREEP * -foot * (1.0 - 0.4 * absf(spin) / SPIN) * dt
	elif at > -0.1:
		room = maxf(room - DIG * absf(spin) / SPIN * dt, ROOM)
	if room >= need or car.at().distance_to(_rest) > need + 0.3:
		_free()
