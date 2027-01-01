class_name BusFolk
extends RefCounted
## The passengers of one city bus: mostly children. Ordinarily they look ahead or out of the window, over a phone or at each other. When
## a racer comes by they notice, one after the other, turn round, come to the glass, laugh and wave, also through the rear window.
## A knock startles them, and then they want to see who it was. Nobody is ever hurt.
##
## Who sits where and what anybody is like hangs on the number of the bus alone, and what they do on where the cars are. Both are the same for
## everybody who plays together, so all see about the same, and nothing has to be sent. It draws nothing: CityBus does, with what `pack` gives.

const SEES := 36.0 # metres from which a racer is noticed
const KEEPS := 48.0 # and up to which the eyes follow
const NECK := 1.15 # radians that a head turns
const WAVES := 8.5 # radians per second of a waving hand

enum {LOOK, WAVE, BOTH, PALMS, POINT}


class Person:
	var seat := Vector3.ZERO
	var child := true
	var who := 0 # looks and temper come from this
	var window := 0.0 # 1 and -1: right and left window next to it; 0 none
	var rear := false # sits in the last row
	var tall := 1.0
	# What it is like
	var curious := 0.2 # how much must happen before it looks up
	var slow := 0.4 # seconds until it does
	var lively := 0.7
	var lingers := 1.5 # seconds that it still looks after them
	# What it does
	var noticed := 0.0 # seconds since something worth a look is about
	var bored := 9.0 # and since there was none
	var count := 0 # of the things it did for this one
	var left := 0.0 # seconds until the next
	var does := LOOK
	var phase := 0.0
	# How it sits just now, and what that is on its way to
	var body := 0.0
	var head := 0.0
	var nod := 0.0
	var right := 0.0
	var left_arm := 0.0
	var up := 0.0
	var mood := 0.0
	var swing := 0.0


var people: Array[Person] = []
var driver: Person
var sees := Vector3.INF # the racer that is worth a look now, seen from the bus
var draws := 0.0 # and how much, 0 to about 2
var _watched: Object
var _startled := 9.0 # seconds since the last knock
var _from := Vector3.ZERO # and where it came from
var _sway := Vector2.ZERO


func _init(number: int, places: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = number * 7919 + 17
	var seats: Array = places.seats
	for i in seats.size():
		var one := Person.new()
		one.seat = Vector3(seats[i][0], seats[i][1], seats[i][2])
		one.rear = one.seat.z > 5.0
		one.window = signf(one.seat.x) if absf(one.seat.x) > 0.9 else 0.0
		var luck := dice.randf()
		if one.rear:
			one.child = luck < 0.9
			if i == seats.size() - 3 and luck < 0.3:
				continue
		elif one.window:
			if luck < 0.10:
				continue
			one.child = luck < 0.88
		else:
			if luck < 0.66:
				continue
			one.child = luck > 0.90
		_temper(one, dice)
		people.append(one)
	driver = Person.new()
	driver.child = false
	driver.seat = places.driver
	_temper(driver, dice)
	driver.window = -1.0


func _temper(one: Person, dice: RandomNumberGenerator) -> void:
	one.who = dice.randi() % 64
	one.tall = dice.randf_range(0.93, 1.06)
	one.curious = dice.randf_range(0.10, 0.38) if one.child else dice.randf_range(0.35, 0.8)
	one.slow = dice.randf_range(0.12, 0.9) if one.child else dice.randf_range(0.5, 1.6)
	one.lively = dice.randf_range(0.35, 1.0) if one.child else dice.randf_range(0.0, 0.45)
	one.lingers = dice.randf_range(0.8, 2.8)
	one.phase = dice.randf() * TAU


## How much there is to see in a racer that is `there`, seen from the bus (x right, z back), and moves so fast against it.
static func worth(there: Vector3, pace: Vector3, slides: float, signals: int) -> float:
	var far := Vector2(maxf(absf(there.x) - 1.3, 0.0), maxf(absf(there.z) - 6.1, 0.0)).length()
	if far > SEES or absf(there.x) > 22.0:
		return 0.0
	var sum := 0.34 + clampf(Vector2(pace.x, pace.z).length() / 14.0, 0.0, 0.8) + clampf(slides * 1.6, 0.0, 0.9)
	if signals & (FreeCar.HORN | FreeCar.FLASH):
		sum += 0.8
	return sum * (1.0 - smoothstep(10.0, SEES, far))


## Somebody ran into the bus, from `side` as seen from it.
func startle(side: Vector3) -> void:
	if _startled > 1.0:
		_startled = 0.0
		_from = side


## `bus` is where it stands, `moves` its velocity (x, z on the map), `push` how it is accelerated (right, ahead), `racers` all cars with somebody in them.
## `clock` runs the same for everybody.
func step(dt: float, bus: Transform3D, moves: Vector2, push: Vector2, racers: Array, clock: float) -> void:
	_startled += dt
	_sway = _sway.lerp(push.limit_length(6.0), 1.0 - exp(-dt * 4.0))
	_choose(bus, moves, racers)
	for one in people:
		_live(one, dt, clock)
	_drive(dt)


func _choose(bus: Transform3D, moves: Vector2, racers: Array) -> void:
	var back := bus.affine_inverse()
	var best := 0.0
	var found: Object = null
	for racer: FreeCar in racers:
		var at := racer.at()
		if Vector2(bus.origin.x, bus.origin.z).distance_squared_to(at) > KEEPS * KEEPS or absf(racer.high - bus.origin.y) > 4.0:
			continue
		var there := back * Vector3(at.x, bus.origin.y + 0.9, at.y)
		var speed: Vector2 = racer.model.velocity()
		if speed.length() < 1.5 and moves.length() < 1.5 and not racer.signals & (FreeCar.HORN | FreeCar.FLASH):
			continue # both stand at the lights
		var slip := absf(racer.forward().angle_to(speed)) if speed.length() > 5.0 else 0.0
		var value := worth(there, back.basis * Vector3(speed.x - moves.x, 0.0, speed.y - moves.y), minf(slip, PI - slip), racer.signals)
		if racer == _watched:
			value *= 1.3 # they stay with whom they have
			sees = there # also when it is out of reach
		if value > best:
			best = value
			found = racer
			if racer != _watched:
				sees = there
	draws = best
	if found:
		_watched = found


## What one of them wants to do now, and a part of the way there.
func _live(one: Person, dt: float, clock: float) -> void:
	var interested := draws > one.curious
	if interested:
		one.noticed += dt
		if one.noticed > one.slow:
			one.bored = 0.0
	else:
		one.bored += dt
		if one.bored > one.lingers:
			one.noticed = 0.0
			one.count = 0
			one.left = 0.0
	var body := 0.0
	var head := 0.0
	var nod := 0.0
	var right := 0.0
	var left := 0.0
	var up := 0.05 if one.child else 0.0
	var mood := 0.0
	var swing := 0.0
	var quick := 1.0
	if _startled < 1.3 or _startled < 4.0 and one.child and not (one.bored < one.lingers):
		var to := atan2(-_from.x, -_from.z) if _from else 0.0
		body = clampf(to, -0.5, 0.5) * (1.0 if one.child or not one.window else 0.3)
		head = clampf(wrapf(to - body, -PI, PI), -NECK, NECK)
		mood = 1.0
		if _startled < 0.9: # oh!
			right = 1.7
			left = 1.7
			up += 0.10 * sin(minf(_startled / 0.45, 1.0) * PI)
			quick = 2.2
	elif one.bored < one.lingers and sees.is_finite():
		var to := atan2(-(sees.x - one.seat.x), -(sees.z - one.seat.z)) # to the left, as Godot turns
		var at_window := one.window != 0.0 and signf(sees.x) == signf(one.window) and absf(sees.x) > 1.4 and absf(to) > 0.35 and absf(to) < 2.75
		var at_rear := one.rear and sees.z > 6.5 and absf(sees.x) < sees.z * 0.9
		var wants := one.child or one.lively > 0.3
		if at_rear:
			body = PI * signf(to if absf(to) < 3.0 else one.seat.x + 0.01)
			up = 0.50 if one.child else 0.14
		elif at_window:
			body = -one.window * PI / 2
			body += clampf(wrapf(to - body, -PI, PI), -0.55, 0.55)
			up = (0.10 + 0.13 * one.lively) * (1.0 if one.seat.y < 1.0 else 0.2) if one.child else 0.0 # those over the wheels sit high enough
			if not one.child:
				body *= 0.16 # long legs: there is no room to turn
		else:
			body = clampf(to, -0.7, 0.7) * (1.0 if one.child or not one.window else 0.3)
			up += 0.08 * one.lively if one.child else 0.0
		head = clampf(wrapf(to - body, -PI, PI), -NECK, NECK)
		nod = -atan2(one.seat.y + up + 0.5 - 0.9, maxf(Vector2(sees.x - one.seat.x, sees.z - one.seat.z).length(), 1.5)) * 0.8
		one.left -= dt
		if one.left <= 0.0:
			_think_of(one, at_window or at_rear)
		if wants:
			mood = 1.0 if one.lively > 0.3 and one.child or one.does != LOOK else 0.0
			match one.does:
				WAVE:
					right = 2.0
				BOTH:
					right = 2.0
					left = 2.0
					up += 0.07 * absf(sin(one.phase * 0.9)) * one.lively
				PALMS:
					right = 1.0
					left = 1.0
				POINT:
					right = 1.0 if to > 0.0 else 2.0
					left = 2.0 if to > 0.0 else 1.0
			if one.does == WAVE or one.does == BOTH:
				one.phase += dt * WAVES * (0.8 + 0.4 * one.lively)
				swing = sin(one.phase) * 0.55
			if one.who % 2 and one.does == WAVE: # half of them are left-handed
				left = right
				right = 1.0 if one.child else 0.0
	else: # nothing happens on this bus
		var turn := 5.0 + one.who % 5
		var now := floorf(clock / turn + one.who * 0.37)
		match absi(hash(Vector2i(one.who, int(now)))) % 8:
			0, 1:
				mood = -1.0
				nod = -0.5
			2, 3, 4:
				if one.window:
					body = -one.window * (0.9 if one.child else 0.2)
					head = -one.window * 0.5
					if one.child and one.who % 3 == 0:
						right = 1.0
			5:
				head = 0.9 if one.seat.x > 0.0 else -0.9 # at the neighbour
				mood = 1.0 if one.child else 0.0
			6:
				nod = -0.35 # asleep
				head = 0.2
			_:
				head = 0.25 * sin(clock * 0.3 + one.who)
	var turning := 1.0 - exp(-dt * (5.5 if one.child else 3.0) * quick)
	var moving := 1.0 - exp(-dt * 9.0 * quick)
	one.body = lerp(one.body, body, turning)
	one.head = lerp(one.head, head, moving)
	one.nod = lerp(one.nod, nod, moving)
	one.right = lerp(one.right, right, moving)
	one.left_arm = lerp(one.left_arm, left, moving)
	one.up = lerp(one.up, up, moving)
	one.swing = swing
	one.mood = mood


## The next thing for the one they look at: another one for each of them, and the first is mostly a wave.
func _think_of(one: Person, near: bool) -> void:
	var luck := absi(hash(Vector3i(one.who, one.count, int(one.seat.z * 10.0)))) % 100
	one.count += 1
	one.left = 1.4 + (luck * 37 % 100) * 0.022
	if luck > 40.0 + one.lively * 60.0: # shy, or tired of it
		one.does = LOOK if not one.child or luck % 2 else PALMS
	elif luck < 24:
		one.does = BOTH if one.child else WAVE
	elif luck < 62 or not near:
		one.does = WAVE
	elif luck < 82:
		one.does = PALMS
	else:
		one.does = POINT


## Whoever drives has to look ahead, but greets those who honk.
func _drive(dt: float) -> void:
	var greets := draws > 1.0 and sees.is_finite() and absf(sees.z) < 12.0
	driver.phase += dt * WAVES * 0.7
	driver.left_arm = lerpf(driver.left_arm, 2.0 if greets and driver.who % 3 else 3.0, 1.0 - exp(-dt * 5.0))
	driver.right = 3.0
	driver.swing = sin(driver.phase) * 0.4 if greets and driver.who % 3 else 0.0
	driver.head = lerpf(driver.head, clampf(atan2(-sees.x, -sees.z), -0.7, 0.7) if greets else 0.0, 1.0 - exp(-dt * 5.0))


## All children, or all others, as the buffer of a MultiMesh: 20 numbers for each.
func pack(children: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for one in people + [driver] as Array[Person]:
		if one.child != children:
			continue
		var kneels := clampf((absf(one.body) - 0.5) / 0.7, 0.0, 1.0) if one.child else 0.0
		var lean := Basis(Vector3.RIGHT, _sway.y * 0.012) * Basis(Vector3.BACK, _sway.x * 0.014)
		var turn := lean * Basis(Vector3.UP, one.body).scaled(Vector3.ONE * one.tall)
		var at := one.seat + Vector3(one.window * -0.015, one.up, 0.10 * kneels if one.rear else 0.0)
		# A waving hand swings across the window, a resting one not at all.
		out.append_array([turn.x.x, turn.y.x, turn.z.x, at.x, turn.x.y, turn.y.y, turn.z.y, at.y, turn.x.z, turn.y.z, turn.z.z, at.z,
			one.left_arm, one.swing * clampf(one.left_arm - 1.0, 0.0, 1.0), one.who + kneels * 0.9, one.mood,
			one.head, one.nod, one.right, -one.swing * clampf(one.right - 1.0, 0.0, 1.0)])
	return out


func many(children: bool) -> int:
	return people.filter(func(one: Person) -> bool: return one.child == children).size() + int(not children)
