class_name FreeCar
extends RefCounted
## A car with Bokom's driving physics that can go anywhere in the town. Whoever
## drives it sets `steer`, `gas`, `brakes` and `handbrake`: you, a rival, or
## later a friend on another computer. Sim steps it at a fixed rate.

const MASS := CarModel.MASS
const INERTIA := CarModel.YAW_INERTIA
const HALF_LONG := 2.15
const HALF_WIDE := 0.85
const BANK_DEEP := 1.5 # how far a car can dig into a snowbank of the usual width

var plan: TownPlan
var model := CarModel.new()
var snow: Snow # what lies on the roads; without it there is the same packed snow everywhere
var tread := Tread.new()

var steer := 0.0 # -1 left to 1 right
var gas := 0.0
var brakes := 0.0
var handbrake := false
var analog := false # true for a stick or a computer, which need no smoothing

var reversing := false
var steering := 0.0 # after key smoothing
var edge := -9.0 # metres to the edge of the road, below 0 on it
var bank_side := 0.0 # -1 left, 1 right, 0 clear of the banks
var bank_force := 0.0 # 0 to 1, how hard the bank is pushing now
var hit := 0.0 # strongest knock since last read, metres per second
var slush := 0.0 # slush ploughed up since last read, 0 to 1
var slush_side := 0.0 # -1 left wheels, 1 right
var drop := 0.0 # how hard a wheel fell into a hole since last read, 0 to 1
var held := false # on the start line: engine runs, wheels do not
var towed := false # something else moves it, see `tow`
var given := Vector2.ZERO # impulse a mirrored car got here from others, for its own computer to know
var given_spin := 0.0
var mirrored := false # somebody drives it on another computer, see `mirror`
var rolled := 0.0 # metres driven, for the wheels
var level := 0 # which of the roads above each other it is on, see TownPlan.level_at
var high := 0.0 # height of the ground under it

var _was := Vector3.ZERO # x, z, yaw one tick ago
var _in_puddle := [0.0, 0.0]


func _init(on: TownPlan) -> void:
	plan = on


func place(at: Vector2, forward: Vector2, speed := 0.0, on_level := 0) -> void:
	model = CarModel.new()
	model.x = at.x
	model.z = at.y
	model.yaw = atan2(forward.x, -forward.y)
	model.vx = speed
	model.speed = speed
	model.wheel_speed = speed
	while model.gear < 4 and speed > CarModel.SHIFT_UP_SPEED[model.gear + 1]:
		model.gear += 1
	_was = Vector3(model.x, model.z, model.yaw)
	level = on_level
	high = plan.height(at, level)
	steering = 0.0
	reversing = false
	bank_force = 0.0
	hit = 0.0


func tick(dt: float) -> void:
	if towed or mirrored:
		return
	_was = Vector3(model.x, model.z, model.yaw)
	# Same key smoothing as Bokom: quicker when changing direction.
	var rate := 14.0 if analog else 9.0 if signf(steer) == -signf(steering) else 5.5
	steering += clampf(steer - steering, -dt * rate, dt * rate)
	if brakes > 0.0 and gas <= 0.0 and model.vx < 0.6:
		reversing = true
	if gas > 0.0 or brakes <= 0.0:
		reversing = false
	if held:
		model.throttle = move_toward(model.throttle, gas, dt * 6.0)
		model.rpm = lerpf(model.rpm, 900.0 + 4200.0 * gas, dt * 5.0)
		return
	rolled += model.vx * dt
	_tread()
	model.step(steering, gas, brakes, handbrake, reversing, tread.front, dt, tread.rear)
	tread.pull(model, dt)
	_climb()
	if plan.relief:
		model.push(-plan.climb(at(), level) * CarModel.MASS * 9.81 * dt, 0.0, 0.0) # rolls downhill
	_banks(dt)
	_puddles(dt)


func _tread() -> void:
	if snow:
		tread.roll(self, snow)


func _climb() -> void:
	level = plan.level_at(at(), high)
	high = plan.height(at(), level)


## Put the car where the autopilot says, and make up what its engine and springs would do.
func tow(to: Vector2, forward_to: Vector2, speed: float, dt: float) -> void:
	_was = Vector3(model.x, model.z, model.yaw)
	var yaw := model.yaw + wrapf(atan2(forward_to.x, -forward_to.y) - model.yaw, -PI, PI)
	model.yaw_rate = lerpf(model.yaw_rate, (yaw - model.yaw) / dt, dt * 12.0)
	model.ax = lerpf(model.ax, clampf((speed - model.vx) / dt, -8.0, 5.0), dt * 6.0)
	model.ay = lerpf(model.ay, model.yaw_rate * speed, dt * 6.0)
	model.x = to.x
	model.z = to.y
	model.yaw = yaw
	model.vx = speed
	model.vy = 0.0
	model.speed = speed
	model.wheel_speed = speed
	model.rear_slip = 0.0
	model.drift_angle = 0.0
	model.steer = atan2(2.65 * model.yaw_rate, maxf(speed, 3.0))
	model.gear = 0
	while model.gear < 4 and speed > CarModel.SHIFT_UP_SPEED[model.gear + 1] * 0.8:
		model.gear += 1
	model.rpm = lerpf(model.rpm, maxf(900.0, speed / CarModel.WHEEL_RADIUS * CarModel.GEARS[model.gear] * CarModel.FINAL_DRIVE * 9.549), dt * 8.0)
	model.throttle = 0.35
	bank_force = 0.0
	bank_side = 0.0
	_climb()
	_tread()
	_puddles(dt)


## Put the car where its own computer says it is, and make up the rest: engine, wheels, slip.
func mirror(to: Vector2, yaw: float, velocity: Vector2, turning: float, news: Wire.State, dt: float) -> void:
	_was = Vector3(model.x, model.z, model.yaw)
	model.x = to.x
	model.z = to.y
	model.yaw += wrapf(yaw - model.yaw, -PI, PI)
	var f := model.forward()
	var ahead := velocity.dot(f)
	var side := velocity.dot(model.right())
	model.ax = lerpf(model.ax, clampf((ahead - model.vx) / dt, -10.0, 8.0), dt * 6.0)
	model.vx = ahead
	model.vy = side
	model.speed = velocity.length()
	model.yaw_rate = turning
	model.wheel_speed = news.wheels
	model.drift_angle = atan2(side, maxf(absf(ahead), 0.5)) if model.speed > 2.0 else 0.0
	model.rear_slip = clampf(absf(model.drift_angle) * 1.6 + absf(news.wheels - ahead) / 8.0, 0.0, 2.0)
	steering = news.steer
	steer = news.steer
	brakes = float(news.braking)
	handbrake = news.handbrake
	rolled += ahead * dt
	_climb()
	_tread()


## Where to draw the car, `t` of the way from the last tick to this one.
func pose(t: float) -> Transform3D:
	return plan.settle(Transform3D(Basis(Vector3.UP, -lerpf(_was.z, model.yaw, t)), Vector3(lerpf(_was.x, model.x, t), 0.0, lerpf(_was.y, model.z, t))), level)


## Slush drags on the wheels that run through it and sprays out to that side.
func _puddles(dt: float) -> void:
	var pace := model.speed
	for i in 2:
		var across := -0.70 if i == 0 else 0.70
		var deep := plan.puddle_at(at() + forward() * 1.3 + right() * across, level) if pace > 0.5 else 0.0
		if deep > 0.0:
			var pull := 850.0 * deep * clampf(pace / 12.0, 0.0, 1.2)
			model.push(-model.velocity().normalized() * pull * dt, 1.3, across)
			if _in_puddle[i] <= 0.0:
				var strength := clampf(deep * pace / 16.0, 0.0, 1.0)
				if strength > slush:
					slush = strength
					slush_side = signf(across)
				if deep > 0.75:
					drop = maxf(drop, clampf(pace / 20.0, 0.1, 1.0))
		_in_puddle[i] = deep


## Soft at first, then packed solid: a glancing slide bounces off, a hard one digs in.
func _banks(dt: float) -> void:
	edge = plan.edge(at(), level)
	bank_force = move_toward(bank_force, 0.0, dt * 4.0)
	if edge < -2.45:
		bank_side = 0.0
		return
	var most := BANK_DEEP * plan.kind_at(at(), level).spread
	var deepest := 0.0
	var way_back := Vector2.ZERO
	for ahead: float in [HALF_LONG, -HALF_LONG]:
		for across: float in [HALF_WIDE, -HALF_WIDE]:
			var corner := at() + forward() * ahead + right() * across
			var depth := plan.edge(corner, level)
			if depth <= 0.0:
				continue
			var out := plan.outward(corner, level)
			var along := Vector2(-out.y, out.x)
			if depth > deepest:
				deepest = depth
				way_back = -out
				bank_side = signf(out.dot(right()))
			var outward := model.velocity_at(ahead, across).dot(out)
			var press := (9000.0 * depth + 34000.0 * depth * depth) * dt
			if outward > 0.0:
				press += model.mass_at(ahead, across, out) * outward * minf(depth * 0.16, 0.5)
				hit = maxf(hit, outward * minf(depth * 2.0, 1.0) * 0.55)
			else:
				press *= 0.45 # crushed snow does not spring back
			if depth > most and outward > 0.0:
				press = maxf(press, model.mass_at(ahead, across, out) * outward)
			model.push(-out * press, ahead, across)
			# Snow drags on whatever is ploughing through it.
			var sliding := model.velocity_at(ahead, across).dot(along)
			var drag := minf(0.20 * press + 1500.0 * depth * dt, model.mass_at(ahead, across, along) * absf(sliding) * 0.5)
			model.push(-along * signf(sliding) * drag, ahead, across)
			bank_force = maxf(bank_force, clampf(press / 160.0, 0.0, 1.0))
	if deepest <= 0.0:
		bank_side = 0.0
	elif deepest > most:
		shift(way_back * (deepest - most))


# What Bump needs from anything that can be hit.

func at() -> Vector2:
	return Vector2(model.x, model.z)


func forward() -> Vector2:
	return model.forward()


func right() -> Vector2:
	return model.right()


func shift(by: Vector2) -> void:
	model.x += by.x
	model.z += by.y


func velocity_at(arm: Vector2) -> Vector2:
	return model.velocity_at(arm.dot(model.forward()), arm.dot(model.right()))


func shove(impulse: Vector2, arm: Vector2) -> void:
	if mirrored:
		given += impulse
		given_spin += arm.cross(impulse)
	model.push(impulse, arm.dot(model.forward()), arm.dot(model.right()))


func struck(speed: float) -> void:
	hit = maxf(hit, speed)
