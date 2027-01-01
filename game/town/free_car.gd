class_name FreeCar
extends RefCounted
## A car with Bokom's driving physics that can go anywhere in the town. Whoever
## drives it sets `steer`, `gas`, `brakes` and `handbrake`: you, a rival, or
## later a friend on another computer. Sim steps it at a fixed rate.

const HALF_LONG := 2.15
const HALF_WIDE := 0.85
const HORN := 1 # what `signals` is made of
const FLASH := 2
const LEFT := 4
const RIGHT := 8
const WADES := 2.2 # metres per second squared that the snow behind a racer costs whoever sits in it
const DUG_OUT := 6.0 # seconds it costs to be put back on the road, a bit more than rocking out well

var plan: TownPlan
var model := CarModel.new()
var MASS := CarModel.MASS # as for everything that can be bumped into, see Bump
var INERTIA := CarModel.YAW_INERTIA
var snow: Snow # what lies on the roads; without it there is the same packed snow everywhere
var tread := Tread.new()
var bank := Snowbank.new()

var steer := 0.0 # -1 left to 1 right
var gas := 0.0
var brakes := 0.0
var handbrake := false
var signals := 0 # horn, flashing headlamps and indicators, as long as each is on
var analog := false # true for a stick or a computer, which need no smoothing

var reversing := false
var steering := 0.0 # after key smoothing
var edge := -9.0 # metres to the edge of the road, below 0 on it
var hit := 0.0 # strongest knock since last read, metres per second
var slush := 0.0 # slush ploughed up since last read, 0 to 1
var slush_side := 0.0 # -1 left wheels, 1 right
var drop := 0.0 # how hard a wheel fell into a hole since last read, 0 to 1
var held := false # on the start line: engine runs, wheels do not
var wait := 0.0 # seconds until it may drive on after it was put back on the road
var towed := false # something else moves it, see `tow`
var given := Vector2.ZERO # impulse a mirrored car got here from others, for its own computer to know
var given_spin := 0.0
var races := false # one of the computer's racers, whose wheels throw up far more snow than others, see Wake
var through := 0.0 # how thick the snow is that a racer in front throws at it, set from outside; it holds the car back
var mirrored := false # somebody drives it on another computer, see `mirror`
var rolled := 0.0 # metres driven, for the wheels
var level := 0 # which of the roads above each other it is on, see TownPlan.level_at
var high := 0.0 # height of the ground under it

var _was := Vector3.ZERO # x, z, yaw one tick ago
var _in_puddle := [0.0, 0.0]


func _init(on: TownPlan) -> void:
	plan = on


## From now on it drives like another car: the numbers that differ from CarModel's own, see CarKit.KINDS.
func becomes(numbers: Dictionary) -> void:
	if numbers == model.numbers:
		return
	model.takes(numbers)
	MASS = model.mass
	INERTIA = model.yaw_inertia


func place(at: Vector2, forward: Vector2, speed := 0.0, on_level := 0) -> void:
	model = CarModel.new(model.numbers)
	model.x = at.x
	model.z = at.y
	model.yaw = atan2(forward.x, -forward.y)
	model.vx = speed
	model.speed = speed
	model.wheel_speed = speed
	model.gear = model.gear_at(speed)
	model.rpm = maxf(CarModel.IDLE, speed * model.turns * model.gears[model.gear] * model.final_drive)
	_was = Vector3(model.x, model.z, model.yaw)
	level = on_level
	high = plan.height(at, level)
	steering = 0.0
	reversing = false
	bank.clear()
	hit = 0.0
	wait = 0.0
	through = 0.0


func tick(dt: float) -> void:
	if towed or mirrored:
		return
	_was = Vector3(model.x, model.z, model.yaw)
	# A key turns the wheel the more gently the faster the car goes, so that a tap is a small correction. Letting go is quick.
	var rate := 14.0 if analog else lerpf(6.0, 2.6, clampf(model.speed / 30.0, 0.0, 1.0)) if signf(steer) == signf(steering) or absf(steering) < 0.01 else 9.0
	steering += clampf(steer - steering, -dt * rate, dt * rate)
	if brakes > 0.0 and gas <= 0.0 and model.vx < 0.6:
		reversing = true
	if gas > 0.0 or brakes <= 0.0:
		reversing = false
	if held or wait > 0.0:
		wait = maxf(wait - dt, 0.0)
		model.vx = 0.0 # also when somebody runs into it
		model.vy = 0.0
		model.yaw_rate = 0.0
		model.rev(gas, dt)
		return
	rolled += model.vx * dt
	_tread()
	tread.carry(model, bank)
	model.step(steering, gas, brakes, handbrake, reversing, dt)
	tread.pull(model, dt)
	if through > 0.0:
		model.push(-model.velocity().normalized() * MASS * WADES * through * clampf(model.speed / 18.0, 0.0, 1.2) * dt, 0.0, 0.0)
	_climb()
	if plan.relief:
		model.push(-plan.climb(at(), level) * MASS * 9.81 * dt, 0.0, 0.0) # rolls downhill
	edge = plan.edge(at(), level)
	bank.meet(self, dt)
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
	model.steer = atan2(model.wheelbase * model.yaw_rate, maxf(speed, 3.0))
	model.gear = model.gear_at(speed * 1.3) # it is in no hurry
	model.rpm = lerpf(model.rpm, maxf(CarModel.IDLE, speed * model.turns * model.gears[model.gear] * model.final_drive), dt * 8.0)
	model.throttle = 0.35
	bank.clear()
	_climb()
	_tread()
	_puddles(dt)


## Put the car where its own computer says it is, and make up the rest: springs, slip.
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
	model.rpm = lerpf(model.rpm, news.revs, minf(dt * 18.0, 1.0))
	model.throttle = float(news.pulls)
	model.drift_angle = atan2(side, maxf(absf(ahead), 0.5)) if model.speed > 2.0 else 0.0
	model.rear_slip = clampf(absf(model.drift_angle) * 1.6 + absf(news.wheels - ahead) / 8.0, 0.0, 2.0)
	steering = news.steer
	steer = news.steer
	brakes = float(news.braking)
	handbrake = news.handbrake
	signals = news.signals
	rolled += ahead * dt
	_climb()
	_tread()
	edge = plan.edge(at(), level)
	bank.look(self, dt)


## Where to draw the car, `t` of the way from the last tick to this one.
func pose(t: float) -> Transform3D:
	var leans := Transform3D(Basis.from_euler(Vector3(bank.pitch, 0.0, bank.roll)), Vector3(0.0, bank.pitch * 1.3 + absf(bank.roll) * 0.7, 0.0)) # up on the snow
	return plan.settle(Transform3D(Basis(Vector3.UP, -lerpf(_was.z, model.yaw, t)), Vector3(lerpf(_was.x, model.x, t), 0.0, lerpf(_was.y, model.z, t))), level) * leans


## Slush drags on the wheels that run through it and sprays out to that side.
func _puddles(dt: float) -> void:
	var pace := model.speed
	for i in 2:
		var across := -0.70 if i == 0 else 0.70
		var deep := plan.puddle_at(at() + forward() * 1.3 + right() * across, level) if pace > 0.5 else 0.0
		if deep > 0.0:
			var pull := 420.0 * deep * clampf(pace / 12.0, 0.0, 1.2)
			model.push(-model.velocity().normalized() * pull * dt, 1.3, across)
			if _in_puddle[i] <= 0.0:
				var strength := clampf(deep * pace / 16.0, 0.0, 1.0)
				if strength > slush:
					slush = strength
					slush_side = signf(across)
				if deep > 0.75:
					drop = maxf(drop, clampf(pace / 20.0, 0.1, 1.0))
		_in_puddle[i] = deep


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
	bank.knocked(speed)
