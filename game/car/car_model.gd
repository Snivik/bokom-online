class_name CarModel
extends RefCounted
## How the car drives: a saloon with one front and one rear tyre, rear-wheel drive, an engine, a clutch
## and five gears. It began as Bokom's model and keeps its four assists; docs/reference-bokom.md says
## where it went another way, and why. tests/car_model_test.gd holds what it must be able to do, and
## tests/feel.gd prints how it drives.
##
## Units: metres, seconds, radians, newtons. Heading 0 faces -Z, +X is right,
## and a positive yaw turns right (the opposite of Godot's rotation.y).
## Knows nothing about the game: whoever drives it says what lies under the tyres.

const MASS := 1420.0
const YAW_INERTIA := 2150.0
const FRONT_AXLE := 1.27 # centre of mass to front axle
const REAR_AXLE := 1.38
const WHEELBASE := FRONT_AXLE + REAR_AXLE
const WEIGHT_TRANSFER := 0.19
const WHEEL_RADIUS := 0.315
const WHEEL_INERTIA := 95.0 # expressed as mass at the tyre surface
const SUBSTEP_HZ := 480.0
const GRAVITY := 9.81
const AIR := 0.60 # newtons at 1 m/s, growing with the square
const ROLLING := 170.0
const PRESS := 0.0 # newtons at 1 m/s that the air presses the car down with, growing with the square

# The engine of a VAZ that friends have tuned: strong low down, out of breath early, and short gears.
const GEARS: Array[float] = [3.30, 2.12, 1.54, 1.22, 1.01]
const FINAL_DRIVE := 5.13
const TORQUE := 215.0 # newton metres, at best
const IDLE := 850.0
const LIMIT := 6900.0 # the ignition cuts out
const SHIFT_UP := 6300.0 # at the latest, when the wheels spin
const SHIFTING := 0.17 # seconds that a change of gear takes
const HOLDS := 0.0 # a gear that it took because the wheels spun stays in down to this share of the speed. Long gears need it: they would change up and down for ever
const SPINS := 0.05 # slip from which on the wheels spin rather than roll
const REVS := 58.0 # how quickly a free engine follows: rpm per second for each newton metre
const BITE := 420.0 # newton metres that the clutch passes on while it slips
const RPM := 9.549 / WHEEL_RADIUS # of a wheel, for each metre per second

# Brakes, as shares of what the tyres hold. More at the front, or the car would swap ends.
const FRONT_BRAKE := 0.95
const REAR_BRAKE := 0.62
const HANDBRAKE := 11000.0 # newtons with the lever all the way up, enough to lock the wheels on anything
const PULLING := 0.6 # seconds that takes: a hand and a cable, nothing hydraulic

## What one car may have otherwise than another.
const OWN := {"MASS": MASS, "YAW_INERTIA": YAW_INERTIA, "FRONT_AXLE": FRONT_AXLE, "REAR_AXLE": REAR_AXLE, "WEIGHT_TRANSFER": WEIGHT_TRANSFER, "WHEEL_RADIUS": WHEEL_RADIUS,
	"WHEEL_INERTIA": WHEEL_INERTIA, "AIR": AIR, "ROLLING": ROLLING, "PRESS": PRESS, "GEARS": GEARS, "FINAL_DRIVE": FINAL_DRIVE, "TORQUE": TORQUE, "BITE": BITE, "LIMIT": LIMIT, "SHIFT_UP": SHIFT_UP, "SHIFTING": SHIFTING, "HOLDS": HOLDS}

const PEAK := 0.2 # slip at which a tyre holds best

# The numbers of this one car. The constants above are those of the first car of this game, which is gone; a car that has others brings them along by the same
# names, see `drive` in CarKit.KINDS.
var numbers := {}
var mass := MASS
var yaw_inertia := YAW_INERTIA
var front_axle := FRONT_AXLE
var rear_axle := REAR_AXLE
var weight_transfer := WEIGHT_TRANSFER
var wheel_radius := WHEEL_RADIUS
var wheel_inertia := WHEEL_INERTIA
var air := AIR
var rolling := ROLLING
var press := PRESS
var gears: Array[float] = GEARS
var final_drive := FINAL_DRIVE
var torque := TORQUE
var bite := BITE
var limit := LIMIT
var shift_up := SHIFT_UP
var shifting := SHIFTING
var holds := HOLDS
var wheelbase := WHEELBASE
var weighs := 1.0 # against MASS as it stands above, for which the forces of the snow were set: a lighter car sinks in less, and is held less.
# With the plain share of its weight the Öre could not be steered out of a bank any more at 90 km/h.
var turns := RPM # of a wheel, for each metre per second
var axles: Array[float] = [FRONT_AXLE, FRONT_AXLE, -REAR_AXLE, -REAR_AXLE] # of each wheel, ahead of the middle

# What it stands on. The numbers for every surface are in Surfaces.
var grip_front := 0.95 # 1 holds as much as the car weighs
var grip_rear := 0.95
var digs := 1.0 # share of that which is left to a tyre that slides: above 1 where it digs in
var swings := 0.62 # radians that the car goes sideways before it is held back
var carries := 1.6 # metres per second squared that a slide on the gas is helped along
var helped := 1.0 # 0 where something has hold of it, and nobody pushes it back into line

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
var lever := 0.0 # of the handbrake: it pulls the harder the longer it is held, up to 1, and drops when let go
var gear := 0
var rpm := 900.0 # of the engine, which turns freely while the clutch is out
var shift_timer := 0.0
var ax := 0.0
var ay := 0.0
var drift_angle := 0.0
var rear_slip := 0.0
var wheelspin := 0.0
var speed := 0.0

var _cut := 0.0 # seconds that the ignition is still off
var _spun := 0.0 # the speed at which it changed up because the wheels were spinning
var _pulled := 0.0 # follows the lever up, and is gone half a second after it


func _init(with := {}) -> void:
	if not with.is_empty():
		takes(with)


## Drives with other numbers from now on. It may be on its way.
func takes(with: Dictionary) -> void:
	numbers = with
	for name: String in OWN:
		if name != "GEARS":
			set(name.to_lower(), float(with.get(name, OWN[name])))
	gears = Array(with.get("GEARS", GEARS), TYPE_FLOAT, "", null)
	gear = mini(gear, gears.size() - 1)
	wheelbase = front_axle + rear_axle
	turns = 9.549 / wheel_radius
	weighs = pow(mass / MASS, 1.2)
	axles = [front_axle, front_axle, -rear_axle, -rear_axle]


## Grip rises quickly to its peak, and from there changes slowly to what is left to a sliding tyre.
## That long flat tail is what makes a slide easy to hold.
static func tyre(slip: float, left := 1.0) -> float:
	var much := absf(slip)
	return signf(slip) * (sin(1.5 * atan(8.5 * much)) if much < PEAK else lerpf(1.0, left, smoothstep(PEAK, 0.9, much)))


func engine_torque(at_rpm: float) -> float:
	var low := smoothstep(200.0, 3300.0, at_rpm)
	return torque * (0.62 + 0.38 * low) * (1.0 - 0.82 * smoothstep(5200.0, 7000.0, at_rpm))


## Newtons at the wheels in a gear at a speed, flat out.
func pull_in(at_gear: int, at_speed: float) -> float:
	var ratio := gears[at_gear] * final_drive
	var spins_at := absf(at_speed) * turns * ratio
	return engine_torque(maxf(spins_at, 2500.0)) * ratio / wheel_radius if spins_at < limit else 0.0


## The gear for a speed, as somebody chooses who is in no hurry to change.
func gear_at(at_speed: float) -> int:
	var found := 0
	while found < gears.size() - 1 and absf(at_speed) * turns * gears[found] * final_drive > shift_up * 0.9:
		found += 1
	return found


## What the engine does by itself, with the clutch out: it follows the gas.
func rev(gas: float, dt: float) -> void:
	throttle += clampf(gas - throttle, -dt * 7.0, dt * 5.0)
	_limit(dt)
	rpm = clampf(rpm + _push(1.0) * REVS * dt, IDLE, limit + 150.0)


## The ignition goes off for a moment at the limit, which makes it stutter there.
func _limit(dt: float) -> void:
	_cut = 0.06 if rpm > limit else maxf(_cut - dt, 0.0)


## How hard the engine works, 0 to 1, for the ear: it goes quiet while the gear changes and at the limit.
func pulls() -> float:
	return 0.1 if shift_timer > 0.0 or _cut > 0.0 else throttle


## Newton metres of the engine at its crankshaft, below 0 when it holds the car back.
func _push(traction: float) -> float:
	if _cut > 0.0:
		return -60.0
	return throttle * traction * engine_torque(rpm) - (1.0 - throttle) * (rpm - IDLE + 300.0) * 0.0095


## steering: -1 to 1. gas and brakes: 0 to 1.
func step(steering: float, gas: float, brakes: float, handbrake: bool, reverse: bool, dt: float) -> void:
	var steps := maxi(1, ceili(dt * SUBSTEP_HZ))
	var h := dt / steps

	throttle += clampf(gas - throttle, -dt * 7.0, dt * 5.0)
	brake += clampf(brakes - brake, -dt * 9.0, dt * 6.0)
	lever = minf(lever + dt / PULLING, 1.0) if handbrake else 0.0
	_pulled = maxf(lever, _pulled - dt * 2.0)

	for i in steps:
		speed = sqrt(vx * vx + vy * vy)
		var moving := clampf((speed - 3.0) / 6.0, 0.0, 1.0) * clampf(vx / 1.5, 0.0, 1.0)
		# 0 = gripping, 1 = fully sideways, by how the rear axle goes: in a tight circle the middle of the
		# car may point where it goes while the tail slides. Drives every assist below.
		var tail := atan2(vy - rear_axle * yaw_rate, maxf(3.0, absf(vx)))
		var drifting := clampf((absf(tail) - 0.07) / 0.16, 0.0, 1.0) * moving

		# Assist 1: the front wheels counter-steer into the slide by themselves.
		var travel := atan2(vy + front_axle * yaw_rate, maxf(2.0, absf(vx))) * moving
		var lock := (0.56 / (1.0 + maxf(0.0, vx - 5.0) * 0.052)) * (1.0 - drifting) + 0.4 * drifting
		var steer_target := clampf(steering * lock + travel * (0.35 + 0.55 * drifting), -0.74, 0.74)
		steer += clampf(steer_target - steer, -h * 5.2, h * 5.2)

		var load_front := (mass * GRAVITY * rear_axle) / wheelbase - mass * ax * weight_transfer + press * vx * vx * 0.5
		var load_rear := (mass * GRAVITY * front_axle) / wheelbase + mass * ax * weight_transfer + press * vx * vx * 0.5
		var roll_speed := maxf(3.0, absf(vx))

		# Front tyre: sideways force, a little less while braking.
		var slip_front := atan2(vy + front_axle * yaw_rate, roll_speed) - steer * clampf(vx / 3.0, -1.0, 1.0) # a wheel that hardly rolls hardly slips
		var front_side := -grip_front * 1.05 * load_front * tyre(slip_front, digs) * (1.0 - 0.12 * brake)
		var front_brake := brake * grip_front * load_front * FRONT_BRAKE

		var drive := _drive(handbrake, reverse, drifting, h)

		# Rear tyre: drive and cornering share one grip budget. On the gas it sits firmly until it slides.
		var slip_long := (wheel_speed - vx) / roll_speed
		var slip_side := (vy - rear_axle * yaw_rate) / roll_speed
		var slip_total := sqrt(slip_long * slip_long + slip_side * slip_side) + 1e-5
		var rear_grip := grip_rear * load_rear * tyre(slip_total, digs)
		var rear_long := (rear_grip * slip_long) / slip_total
		var rear_side := (-rear_grip * slip_side) / slip_total * (1.0 + 0.16 * throttle * (1.0 - drifting) - 0.12 * throttle * drifting)

		var rear_brake := (0.0 if reverse else brake * grip_rear * load_rear * REAR_BRAKE) + HANDBRAKE * lever
		wheel_speed += ((drive - rear_long) / wheel_inertia) * h
		var brake_step := (rear_brake / wheel_inertia) * h
		wheel_speed = 0.0 if absf(wheel_speed) < brake_step else wheel_speed - signf(wheel_speed) * brake_step
		wheelspin = slip_long
		rear_slip = slip_total

		var rolls := signf(vx) * minf(1.0, absf(vx))
		var drag := air * vx * absf(vx) + rolling * rolls + (0.0 if reverse else front_brake * rolls)
		var force_long := rear_long - front_side * sin(steer) - drag
		var force_side := front_side * cos(steer) + rear_side

		drift_angle = atan2(vy, maxf(1.5, absf(vx))) * moving
		# Assist 3: wheel and gas say how far sideways the car goes. Beyond that it is pushed back, so it rarely spins.
		var into := clampf(-steering * signf(drift_angle), 0.0, 1.0)
		var most := lerpf(swings * (0.4 + 0.6 * into) * (0.5 + 0.5 * throttle), 1.35, _pulled)
		var over := maxf(0.0, absf(drift_angle) - most) * signf(drift_angle) * helped
		var path := (ay * vx - ax * vy) / maxf(speed * speed, 9.0) # how quickly the way it goes turns
		var yaw_torque := front_axle * front_side * cos(steer) - rear_axle * rear_side + over * yaw_inertia * 14.0 - (yaw_rate - path * moving) * yaw_inertia * (0.5 + 2.0 * drifting)
		if absf(over) > 0.0 and signf(yaw_rate) == -signf(drift_angle):
			yaw_torque -= (yaw_rate - path * moving) * yaw_inertia * 2.0

		var acc_long := force_long / mass
		var acc_side := force_side / mass
		vx += (acc_long + vy * yaw_rate) * h
		vy += (acc_side - vx * yaw_rate) * h
		yaw_rate += (yaw_torque / yaw_inertia) * h

		if absf(vx) < 3.0:
			var settle := exp(-h * (3.0 - absf(vx)) * 5.0)
			vy *= settle
			yaw_rate *= settle if absf(vx) < 0.4 else 1.0
		# Assist 4: a small free push so drifting on the gas does not kill speed.
		vx += drifting * throttle * carries * h

		ax += (acc_long - ax) * h * 12.0
		ay += (acc_side - ay) * h * 12.0
		yaw += yaw_rate * h
		var sine := sin(yaw)
		var cosine := cos(yaw)
		x += (vx * sine + vy * cosine) * h
		z += (-vx * cosine + vy * sine) * h

	speed = sqrt(vx * vx + vy * vy)
	_choose_gear(handbrake, reverse)


## Engine and clutch: the newtons that arrive at the driven wheels. While somebody changes gear or holds
## the handbrake the clutch is out. When it comes back in it slips until both sides turn alike, and
## whatever the engine has more of kicks the wheels.
func _drive(handbrake: bool, reverse: bool, drifting: float, h: float) -> float:
	var ratio := gears[gear] * final_drive
	var turning := absf(wheel_speed) * turns * ratio
	_limit(h)
	if reverse:
		rpm = maxf(turning, IDLE + 1500.0 * brake * float(turning < 2300.0))
		return -3800.0 * brake
	if shift_timer > 0.0: # with a dab of gas, or off it, to meet the new gear
		shift_timer -= h
		rpm = clampf(move_toward(rpm, turning, 26000.0 * h), IDLE, limit)
		return 0.0
	# Assist 2: traction control that allows far more wheelspin mid-drift.
	var traction := clampf(1.0 - (wheelspin - (0.3 + 0.5 * drifting)) * 5.0, 0.0, 1.0)
	if handbrake:
		rpm = clampf(rpm + _push(1.0) * REVS * h, IDLE, limit + 150.0)
		return 0.0
	if wheel_speed < 0.0:
		turning = -turning
	var apart := rpm - turning
	# In a low gear the engine moves the wheels by more than that within one step. Without the room for it the clutch let go and
	# bit again in turns, and the car stayed at 12 km/h on full gas.
	var jumps := absf(_push(traction)) * ratio / wheel_radius / wheel_inertia * h * turns * ratio
	if absf(apart) < 60.0 + (jumps * 1.5 if throttle > 0.3 and wheelspin < SPINS else 0.0) and turning > IDLE:
		rpm = turning
		return _push(traction) * ratio / wheel_radius * 0.96
	# It bites the harder the faster the engine turns, so that nobody can stall it.
	var grips := signf(apart) * bite * traction * clampf((maxf(rpm, turning) - IDLE) / 2600.0, 0.0, 1.0)
	rpm = clampf(rpm + (_push(1.0) - grips) * REVS * h, IDLE, limit + 150.0)
	if (rpm - turning) * apart < 0.0:
		rpm = maxf(turning, IDLE)
	return grips * ratio / wheel_radius * 0.96


func _choose_gear(handbrake: bool, reverse: bool) -> void:
	if handbrake: # the right one is in when the clutch comes back
		gear = mini(gear, gear_at(speed))
	elif reverse:
		gear = 0
	elif shift_timer <= 0.0: # whichever pulls best, so that no drag can trap it in one
		var here := pull_in(gear, vx)
		var spins := rpm > shift_up and vx * turns * gears[gear] * final_drive > shift_up * 0.72
		if gear < gears.size() - 1 and (spins or pull_in(gear + 1, vx) > here * 1.03):
			_spun = vx if spins else 0.0
			gear += 1
			shift_timer = shifting
		elif holds > 0.0 and _spun > 0.0 and vx > _spun * holds:
			pass # the lower gear would pull harder, and only spin again
		elif gear > 0 and pull_in(gear - 1, maxf(wheel_speed, vx)) > here * 1.2:
			_spun = 0.0
			gear -= 1
			shift_timer = shifting * 0.7


# Contact with the world. Vectors are (x, z).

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
	return 1.0 / (1.0 / mass + lever * lever / yaw_inertia)


## Apply a sudden push (newton seconds) at a point of the car.
func push(impulse: Vector2, ahead: float, across: float) -> void:
	var along := impulse.dot(forward())
	var side := impulse.dot(right())
	vx += along / mass
	vy += side / mass
	yaw_rate += (ahead * side - across * along) / yaw_inertia
