class_name CarModel
extends RefCounted
## Bokom's driving model, ported from reference/bokom/car-model.mjs.
## tests/car_model_test.gd checks it against that file, so change them together.
##
## Units: metres, seconds, radians, newtons. Heading 0 faces -Z, +X is right,
## and a positive yaw turns right (the opposite of Godot's rotation.y).
## One front and one rear tyre, rear-wheel drive. Knows nothing about the game.

const MASS := 1420.0
const YAW_INERTIA := 2150.0
const FRONT_AXLE := 1.27 # centre of mass to front axle
const REAR_AXLE := 1.38
const WEIGHT_TRANSFER := 0.19
const WHEEL_RADIUS := 0.315
const WHEEL_INERTIA := 95.0 # expressed as mass at the tyre surface
const GEARS := [3.6, 2.25, 1.62, 1.24, 1.0]
const FINAL_DRIVE := 3.35
const SHIFT_UP_SPEED := [0.0, 13.0, 22.0, 31.0, 41.0]
const SHIFT_DOWN_SPEED := [0.0, 8.0, 16.0, 25.0, 34.0]
const SUBSTEP_HZ := 480.0
const GRAVITY := 9.81

var x := 0.0
var z := 0.0
var yaw := 0.0
var vx := 0.0 # forward speed in the car's own frame
var vy := 0.0 # sideways speed, positive to the right
var yaw_rate := 0.0
var wheel_speed := 0.0 # rear tyre surface speed
var steer := 0.0
var throttle := 0.0
var brake := 0.0
var gear := 0
var rpm := 900.0
var shift_timer := 0.0
var shifted := 0
var ax := 0.0
var ay := 0.0
var drift_angle := 0.0
var rear_slip := 0.0
var wheelspin := 0.0
var speed := 0.0


## Grip rises quickly, peaks, then falls only gently. That long flat tail is
## what makes a slide easy to hold.
static func tyre(slip: float) -> float:
	return sin(1.5 * atan(8.5 * slip))


static func engine_torque(at_rpm: float) -> float:
	return 330.0 * clampf(0.55 + 0.45 * sin(clampf((at_rpm - 700.0) / 5600.0, 0.0, 1.18) * PI * 0.86), 0.2, 1.0)


## steering: -1 to 1. gas and brakes: 0 to 1.
## grip: 0.76 to 0.82 on Bokom's snowy roads; here it is that of the front tyres, and the rear ones may have another.
func step(steering: float, gas: float, brakes: float, handbrake: bool, reverse: bool, grip: float, dt: float, grip_rear := -1.0) -> void:
	if grip_rear < 0.0:
		grip_rear = grip
	const WHEELBASE := FRONT_AXLE + REAR_AXLE
	var steps := maxi(1, ceili(dt * SUBSTEP_HZ))
	var h := dt / steps

	throttle += clampf(gas - throttle, -dt * 7.0, dt * 5.0)
	brake += clampf(brakes - brake, -dt * 9.0, dt * 6.0)

	for i in steps:
		var moving := clampf((vx - 3.0) / 6.0, 0.0, 1.0)
		var direction := -1.0 if vx < -0.5 else 1.0
		# 0 = gripping, 1 = fully sideways. Drives every assist below.
		var drifting := clampf((absf(drift_angle) - 0.07) / 0.16, 0.0, 1.0) * moving

		# Assist 1: the front wheels counter-steer into the slide by themselves.
		var travel := atan2(vy + FRONT_AXLE * yaw_rate, maxf(2.0, absf(vx))) * moving
		var lock := (0.56 / (1.0 + maxf(0.0, vx - 5.0) * 0.052)) * (1.0 - drifting) + 0.4 * drifting
		var steer_target := clampf(steering * lock + travel * (0.35 + 0.55 * drifting), -0.74, 0.74)
		steer += clampf(steer_target - steer, -h * 5.2, h * 5.2)

		var load_front := (MASS * GRAVITY * REAR_AXLE) / WHEELBASE - MASS * ax * WEIGHT_TRANSFER
		var load_rear := (MASS * GRAVITY * FRONT_AXLE) / WHEELBASE + MASS * ax * WEIGHT_TRANSFER
		var roll_speed := maxf(3.0, absf(vx))

		# Front tyre: sideways force, reduced while braking.
		var slip_front := atan2(vy + FRONT_AXLE * yaw_rate, roll_speed) - steer * direction
		var front_side := -grip * 1.05 * load_front * tyre(slip_front) * sqrt(1.0 - pow(brake * 0.62, 2.0))
		var front_brake := brake * grip * load_front * 0.72

		# Engine and gearbox.
		var ratio: float = GEARS[gear] * FINAL_DRIVE
		rpm = maxf(850.0, (absf(wheel_speed) / WHEEL_RADIUS) * ratio * 9.549)
		var connected := 0.0 if shift_timer > 0.0 or rpm > 7000.0 else 1.0
		shift_timer -= h
		# Assist 2: traction control that allows far more wheelspin mid-drift.
		var traction := clampf(1.0 - (wheelspin - (0.3 + 0.5 * drifting)) * 5.0, 0.0, 1.0)
		var drive := -3800.0 * brake if reverse else ((throttle * connected * traction * engine_torque(rpm) * ratio) / WHEEL_RADIUS) * 0.98
		if handbrake:
			drive = 0.0
		elif not reverse:
			drive -= ((1.0 - throttle) * rpm * 0.11 * signf(wheel_speed) * GEARS[gear]) / 2.0

		# Rear tyre: drive and cornering share one grip budget.
		var slip_long := (wheel_speed - vx) / roll_speed
		var slip_side := (vy - REAR_AXLE * yaw_rate) / roll_speed
		var slip_total := sqrt(slip_long * slip_long + slip_side * slip_side) + 1e-5
		var rear_grip := grip_rear * load_rear * tyre(slip_total)
		var rear_long := (rear_grip * slip_long) / slip_total
		var rear_side := (-rear_grip * slip_side) / slip_total

		var rear_brake := (0.0 if reverse else brake * grip_rear * load_rear * 0.45) + (11000.0 if handbrake else 0.0)
		wheel_speed += ((drive - rear_long) / WHEEL_INERTIA) * h
		var brake_step := (rear_brake / WHEEL_INERTIA) * h
		wheel_speed = 0.0 if absf(wheel_speed) < brake_step else wheel_speed - signf(wheel_speed) * brake_step
		wheelspin = slip_long
		rear_slip = slip_total

		var rolling := signf(vx) * minf(1.0, absf(vx))
		var drag := 0.42 * vx * absf(vx) + 130.0 * rolling + (0.0 if reverse else front_brake * rolling)
		var force_long := rear_long - front_side * sin(steer) - drag
		var force_side := front_side * cos(steer) + rear_side

		drift_angle = atan2(vy, maxf(1.5, absf(vx))) * moving
		# Assist 3: past about 35 degrees the car is pushed back, so it rarely spins.
		var over := maxf(0.0, absf(drift_angle) - 0.62) * signf(drift_angle)
		var yaw_torque := FRONT_AXLE * front_side * cos(steer) - REAR_AXLE * rear_side + over * YAW_INERTIA * 26.0 - yaw_rate * YAW_INERTIA * (0.5 + 1.5 * drifting)
		if absf(over) > 0.0 and signf(yaw_rate) == -signf(drift_angle):
			yaw_torque -= yaw_rate * YAW_INERTIA * 4.0

		var acc_long := force_long / MASS
		var acc_side := force_side / MASS
		vx += (acc_long + vy * yaw_rate) * h
		vy += (acc_side - vx * yaw_rate) * h
		yaw_rate += (yaw_torque / YAW_INERTIA) * h

		if absf(vx) < 3.0:
			var settle := exp(-h * (3.0 - absf(vx)) * 5.0)
			vy *= settle
			yaw_rate *= settle if absf(vx) < 0.4 else 1.0
		# Assist 4: a small free push so drifting on the gas does not kill speed.
		vx += drifting * throttle * 1.7 * h

		ax += (acc_long - ax) * h * 12.0
		ay += (acc_side - ay) * h * 12.0
		yaw += yaw_rate * h
		var sine := sin(yaw)
		var cosine := cos(yaw)
		x += (vx * sine + vy * cosine) * h
		z += (-vx * cosine + vy * sine) * h

	speed = sqrt(vx * vx + vy * vy)
	if shift_timer <= 0.0 and not handbrake:
		if rpm > 6600.0 and gear < 4 and vx > SHIFT_UP_SPEED[gear] * 0.62:
			gear += 1
			shift_timer = 0.16
			shifted = 1
		elif gear > 0 and (wheel_speed / WHEEL_RADIUS) * GEARS[gear - 1] * FINAL_DRIVE * 9.549 < 4300.0 and vx < SHIFT_DOWN_SPEED[gear]:
			gear -= 1
			shift_timer = 0.1
			shifted = -1


# Everything below is new: contact with the world. Vectors are (x, z).

func forward() -> Vector2:
	return Vector2(sin(yaw), -cos(yaw))


func right() -> Vector2:
	return Vector2(cos(yaw), sin(yaw))


func velocity() -> Vector2:
	return forward() * vx + right() * vy


## Velocity of a point of the car, `ahead` and `across` metres from its middle.
func velocity_at(ahead: float, across: float) -> Vector2:
	return forward() * (vx - yaw_rate * across) + right() * (vy + yaw_rate * ahead)


## How heavy the car feels when pushed at that point in a direction.
func mass_at(ahead: float, across: float, direction: Vector2) -> float:
	var lever := ahead * direction.dot(right()) - across * direction.dot(forward())
	return 1.0 / (1.0 / MASS + lever * lever / YAW_INERTIA)


## Apply a sudden push (newton seconds) at a point of the car.
func push(impulse: Vector2, ahead: float, across: float) -> void:
	var along := impulse.dot(forward())
	var side := impulse.dot(right())
	vx += along / MASS
	vy += side / MASS
	yaw_rate += (ahead * side - across * along) / YAW_INERTIA
