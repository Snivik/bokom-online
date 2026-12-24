class_name PlayerCar
extends RefCounted
## The car you drive: Bokom's model plus controls, snowbanks and other cars.
## Runs at a fixed rate, so it behaves the same at any frame rate and can later
## be run by a server too.

const TICK := 1.0 / 120.0
const LANE := 2.05
const GRIP := 0.80
const HALF_LONG := 2.15
const HALF_WIDE := 0.85
const BANK := 4.85 # metres from the middle of the road to where the snowbank starts
const BANK_DEEP := 1.5 # how far a car can dig in

var street: Street
var model := CarModel.new()
var s := 0.0 # along the street
var d := 0.0 # across it, positive to the right
var reversing := false
var steering := 0.0 # after key smoothing
var bank_side := 0.0 # -1 left, 1 right, 0 clear of the banks
var bank_force := 0.0 # 0 to 1, how hard the bank is pushing now
var hit := 0.0 # strongest knock since last read, metres per second
var slush := 0.0 # slush ploughed up since last read, 0 to 1
var slush_side := 0.0 # -1 left wheels, 1 right
var drop := 0.0 # how hard a wheel fell into a hole since last read, 0 to 1

var _left_over := 0.0
var _was := Vector3.ZERO # x, z, yaw one tick ago
var _in_puddle := [0.0, 0.0]


func _init(on: Street) -> void:
	street = on


## Put the car on the street. `turn` is its angle to the road, positive to the left.
func place(at_s: float, at_d: float, turn := 0.0, speed := 0.0) -> void:
	var spot := street.frame(at_s, at_d, 0.0, turn)
	model = CarModel.new()
	model.x = spot.origin.x
	model.z = spot.origin.z
	model.yaw = -spot.basis.get_euler().y
	model.vx = speed
	model.speed = speed
	model.wheel_speed = speed
	while model.gear < 4 and speed > CarModel.SHIFT_UP_SPEED[model.gear + 1]:
		model.gear += 1
	_was = Vector3(model.x, model.z, model.yaw)
	_left_over = 0.0
	steering = 0.0
	reversing = false
	s = at_s
	d = at_d


## `steer` runs from -1 (left) to 1. `analog` is true for a stick.
func advance(delta: float, steer: float, gas: float, brakes: float, handbrake: bool, analog: bool, traffic: Traffic = null) -> void:
	_left_over += delta
	while _left_over >= TICK:
		_left_over -= TICK
		_was = Vector3(model.x, model.z, model.yaw)
		# Same key smoothing as Bokom: quicker when changing direction.
		var rate := 14.0 if analog else 9.0 if signf(steer) == -signf(steering) else 5.5
		steering += clampf(steer - steering, -TICK * rate, TICK * rate)
		if brakes > 0.0 and gas <= 0.0 and model.vx < 0.6:
			reversing = true
		if gas > 0.0 or brakes <= 0.0:
			reversing = false
		model.step(steering, gas, brakes, handbrake, reversing, GRIP, TICK)
		_banks()
		_puddles()
		if traffic:
			traffic.tick(TICK, self)


## Where to draw the car now, between the last two ticks.
func pose() -> Transform3D:
	var t := _left_over / TICK
	return Transform3D(Basis(Vector3.UP, -lerpf(_was.z, model.yaw, t)), Vector3(lerpf(_was.x, model.x, t), 0.0, lerpf(_was.y, model.z, t)))


## Heading compared with the road, positive to the left. 0 is up the street.
func turn() -> float:
	return wrapf(-model.yaw - Basis.looking_at(street.forward(s)).get_euler().y, -PI, PI)


## Slush drags on the wheels that run through it and sprays out to that side.
func _puddles() -> void:
	var pace := model.speed
	for i in 2:
		var across := -0.70 if i == 0 else 0.70
		var deep := street.puddle_at(s + 1.3 * cos(turn()), d + across) if pace > 0.5 else 0.0
		if deep > 0.0:
			var pull := 850.0 * deep * clampf(pace / 12.0, 0.0, 1.2)
			model.push(-model.velocity().normalized() * pull * TICK, 1.3, across)
			if _in_puddle[i] <= 0.0:
				var strength := clampf(deep * pace / 16.0, 0.0, 1.0)
				if strength > slush:
					slush = strength
					slush_side = signf(across)
				if deep > 0.75:
					drop = maxf(drop, clampf(pace / 20.0, 0.1, 1.0))
		_in_puddle[i] = deep


## Soft at first, then packed solid: a glancing slide bounces off, a hard one digs in.
func _banks() -> void:
	var here := street.locate(Vector3(model.x, 0.0, model.z))
	s = here.x
	d = here.y
	bank_force = move_toward(bank_force, 0.0, TICK * 4.0)
	if absf(d) < BANK - 2.4:
		bank_side = 0.0
		return
	var out_3d := street.forward(s).cross(Vector3.UP) * signf(d)
	var out := Vector2(out_3d.x, out_3d.z)
	var along := Vector2(-out.y, out.x)
	var deepest := 0.0
	for ahead: float in [HALF_LONG, -HALF_LONG]:
		for across: float in [HALF_WIDE, -HALF_WIDE]:
			var reach := (model.forward() * ahead + model.right() * across).dot(out)
			var depth := absf(d) + reach - BANK
			if depth <= 0.0:
				continue
			deepest = maxf(deepest, depth)
			var moving := model.velocity_at(ahead, across)
			var outward := moving.dot(out)
			var press := (9000.0 * depth + 34000.0 * depth * depth) * TICK
			if outward > 0.0:
				press += model.mass_at(ahead, across, out) * outward * minf(depth * 0.16, 0.5)
				hit = maxf(hit, outward * minf(depth * 2.0, 1.0) * 0.55)
			else:
				press *= 0.45 # crushed snow does not spring back
			if depth > BANK_DEEP and outward > 0.0:
				press = maxf(press, model.mass_at(ahead, across, out) * outward)
			model.push(-out * press, ahead, across)
			# Snow drags on whatever is ploughing through it.
			var sliding := model.velocity_at(ahead, across).dot(along)
			var drag := minf(0.20 * press + 1500.0 * depth * TICK, model.mass_at(ahead, across, along) * absf(sliding) * 0.5)
			model.push(-along * signf(sliding) * drag, ahead, across)
			bank_force = maxf(bank_force, clampf(press / 160.0, 0.0, 1.0))
	bank_side = signf(d) if deepest > 0.0 else 0.0
	if deepest > BANK_DEEP:
		var back := out * (deepest - BANK_DEEP)
		model.x -= back.x
		model.z -= back.y
