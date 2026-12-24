class_name Traffic
extends Node3D
## Other cars. They keep to their lane, slow down for whatever is in front of
## them, and can be knocked about. Drawn only after `build`.

const LANE := 2.05
const HALF_LONG := 2.1
const HALF_WIDE := 0.84
const MASS := 1350.0
const YAW_INERTIA := 2050.0


class Car:
	var s := 0.0
	var d := 0.0 # sideways offset from its lane, eased away as it drives
	var turn := 0.0 # angle to its lane, eased away too
	var way := 1.0 # 1 drives up the street, -1 comes the other way
	var cruise := 12.0
	var speed := 0.0
	var braking := false
	var loose := false # knocked out of its lane
	var rest := 0.0 # seconds since it came to a stop after a knock
	var at := Vector2.ZERO # x, z
	var yaw := 0.0 # positive turns right, as in CarModel
	var velocity := Vector2.ZERO
	var yaw_rate := 0.0
	var node: Node3D
	var tail: OmniLight3D
	var glasses: Array # lamp glasses, brightened by `own_lamps`
	var lamp := Vector3(0.5, 0.66, -2.0) # right-hand headlamp
	var wheels: Array[Node3D] = []
	var wheel_size := 0.3
	var blink := 0.0
	var in_puddle := false
	var splashed := 0.0 # strength of a splash since last read, 0 to 1
	var ahead := 0.0 # metres in front of the player at the last look

	func forward() -> Vector2:
		return Vector2(sin(yaw), -cos(yaw))

	func right() -> Vector2:
		return Vector2(cos(yaw), sin(yaw))


var street: Street
var cars: Array[Car] = []


func setup(on: Street, count_oncoming := 4, count_ahead := 3) -> void:
	street = on
	for i in count_oncoming + count_ahead:
		var car := Car.new()
		var coming := i < count_oncoming
		car.way = -1.0 if coming else 1.0
		car.s = 130.0 + i * 235.0 if coming else 58.0 + (i - count_oncoming) * 290.0
		car.cruise = 12.0 + i * 1.3 if coming else 11.0 + (i - count_oncoming) * 1.2
		car.speed = car.cruise
		_follow_lane(car)
		cars.append(car)


func _follow_lane(car: Car) -> void:
	var spot := street.frame(car.s, LANE * car.way + car.d, 0.0, car.turn + (0.0 if car.way > 0.0 else PI))
	car.at = Vector2(spot.origin.x, spot.origin.z)
	car.yaw = -spot.basis.get_euler().y
	car.velocity = car.forward() * car.speed


## One fixed step. `player` may be null while the car drives itself.
func tick(dt: float, player: PlayerCar, near_s := 0.0) -> void:
	if player:
		near_s = player.s
	for car in cars:
		# The street is a loop: always use the copy closest to the driver.
		car.s += roundf((near_s - car.s) / Street.LENGTH) * Street.LENGTH
		if car.loose:
			_slide(car, dt, near_s)
		else:
			_drive(car, dt, player)
			var deep := maxf(street.puddle_at(car.s, LANE * car.way + car.d - 0.7), street.puddle_at(car.s, LANE * car.way + car.d + 0.7))
			if deep > 0.1 and not car.in_puddle:
				car.splashed = maxf(car.splashed, clampf(deep * car.speed / 12.0, 0.0, 1.0))
			car.in_puddle = deep > 0.1
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			if cars[i].at.distance_squared_to(cars[j].at) < 25.0:
				_collide(cars[i], cars[j], null)
		if player and cars[i].at.distance_squared_to(Vector2(player.model.x, player.model.z)) < 25.0:
			_collide(cars[i], null, player)


func _room(car: Car, other_s: float, other_d: float, other_along: float, room: float) -> float:
	var ahead := (other_s - car.s) * car.way
	if ahead <= 0.0 or ahead > 70.0 or absf(other_d - (LANE * car.way + car.d)) > 1.95:
		return room
	return minf(room, sqrt(6.0 * maxf(ahead - 7.5, 0.0)) + maxf(other_along * car.way, 0.0) * 0.95)


func _drive(car: Car, dt: float, player: PlayerCar) -> void:
	var target := car.cruise
	for other in cars:
		if other != car:
			var spot := street.locate(Vector3(other.at.x, 0.0, other.at.y)) if other.loose else Vector2(other.s, LANE * other.way + other.d)
			target = _room(car, spot.x, spot.y, other.speed * other.way if not other.loose else 0.0, target)
	if player:
		var road := street.forward(player.s)
		target = _room(car, player.s, player.d, player.model.velocity().dot(Vector2(road.x, road.z)), target)
	car.braking = target < car.speed - 0.4 or car.speed < 0.3
	car.speed = move_toward(car.speed, target, (6.0 if target < car.speed else 2.0) * dt)
	var road_step := car.speed * dt
	car.s += car.way * road_step / (street.centre(car.s + 0.5) - street.centre(car.s - 0.5)).length()
	car.d *= exp(-road_step / 9.0)
	car.turn *= exp(-road_step / 5.0)
	_follow_lane(car)


func _slide(car: Car, dt: float, near_s: float) -> void:
	car.at += car.velocity * dt
	car.yaw += car.yaw_rate * dt
	car.velocity = car.velocity.move_toward(Vector2.ZERO, 3.6 * dt)
	car.yaw_rate = move_toward(car.yaw_rate * exp(-0.9 * dt), 0.0, 0.8 * dt)
	var spot := street.locate(Vector3(car.at.x, 0.0, car.at.y))
	car.s = spot.x
	var limit := 5.0
	if absf(spot.y) > limit: # a snowbank stops it
		var out := street.forward(car.s).cross(Vector3.UP) * signf(spot.y)
		var side := Vector2(out.x, out.z)
		car.at -= side * (absf(spot.y) - limit)
		var pace := car.velocity.dot(side)
		if pace > 0.0:
			car.velocity -= side * pace * 1.15
			car.velocity *= 0.98
	car.speed = car.velocity.length()
	car.blink += dt
	if car.speed > 0.4 or absf(car.yaw_rate) > 0.1:
		car.rest = 0.0
		return
	car.rest += dt
	var ahead := -Basis.looking_at(street.forward(car.s)).get_euler().y + (0.0 if car.way > 0.0 else PI)
	var turned := wrapf(ahead - car.yaw, -PI, PI)
	if car.rest > 5.0 and absf(turned) < 1.0:
		car.loose = false # gathers its wits and drives on
		car.speed = 0.0
		car.d = spot.y - LANE * car.way
		car.turn = turned
	elif car.rest > 12.0 and absf(car.s - near_s) > 140.0:
		car.loose = false # out of sight: start afresh far away
		car.s = near_s + Street.LENGTH * 0.5
		car.d = 0.0
		car.turn = 0.0
		car.speed = car.cruise


func _corners(at: Vector2, f: Vector2, r: Vector2) -> Array[Vector2]:
	return [at + f * HALF_LONG + r * HALF_WIDE, at + f * HALF_LONG - r * HALF_WIDE, at - f * HALF_LONG - r * HALF_WIDE, at - f * HALF_LONG + r * HALF_WIDE]


## Two boxes: find the shallowest overlap, push them apart and trade momentum.
func _collide(a: Car, b: Car, player: PlayerCar) -> void:
	var other_at := b.at if b else Vector2(player.model.x, player.model.z)
	var other_f := b.forward() if b else player.model.forward()
	var other_r := b.right() if b else player.model.right()
	var mine := _corners(a.at, a.forward(), a.right())
	var theirs := _corners(other_at, other_f, other_r)
	var depth := INF
	var normal := Vector2.ZERO # from the other towards `a`
	for axis: Vector2 in [a.forward(), a.right(), other_f, other_r]:
		var low_a := INF
		var high_a := -INF
		var low_b := INF
		var high_b := -INF
		for k in 4:
			low_a = minf(low_a, mine[k].dot(axis))
			high_a = maxf(high_a, mine[k].dot(axis))
			low_b = minf(low_b, theirs[k].dot(axis))
			high_b = maxf(high_b, theirs[k].dot(axis))
		var overlap := minf(high_a, high_b) - maxf(low_a, low_b)
		if overlap <= 0.0:
			return
		if overlap < depth:
			depth = overlap
			normal = axis if (a.at - other_at).dot(axis) > 0.0 else -axis
	# Touching point: the middle of all corners that are inside the other box.
	var touch := Vector2.ZERO
	var count := 0
	for p in mine:
		if absf((p - other_at).dot(other_f)) <= HALF_LONG and absf((p - other_at).dot(other_r)) <= HALF_WIDE:
			touch += p
			count += 1
	for p in theirs:
		if absf((p - a.at).dot(a.forward())) <= HALF_LONG and absf((p - a.at).dot(a.right())) <= HALF_WIDE:
			touch += p
			count += 1
	touch = touch / count if count else (a.at + other_at) * 0.5

	var arm_a := touch - a.at
	var arm_b := touch - other_at
	var speed_a := a.velocity + Vector2(-arm_a.y, arm_a.x) * a.yaw_rate
	var speed_b: Vector2
	if b:
		speed_b = b.velocity + Vector2(-arm_b.y, arm_b.x) * b.yaw_rate
	else:
		speed_b = player.model.velocity_at(arm_b.dot(other_f), arm_b.dot(other_r))
	var closing := (speed_a - speed_b).dot(normal)
	a.at += normal * depth * 0.5
	if b:
		b.at -= normal * depth * 0.5
	else:
		player.model.x -= normal.x * depth * 0.5
		player.model.z -= normal.y * depth * 0.5
	if closing < 0.0:
		var side := Vector2(-normal.y, normal.x)
		var scrape := (speed_a - speed_b).dot(side)
		var spin_a := arm_a.cross(normal)
		var spin_b := arm_b.cross(normal)
		var other_mass := MASS if b else CarModel.MASS
		var other_inertia := YAW_INERTIA if b else CarModel.YAW_INERTIA
		var give := 1.0 / MASS + 1.0 / other_mass + spin_a * spin_a / YAW_INERTIA + spin_b * spin_b / other_inertia
		var bounce := 0.22 if closing < -1.5 else 0.0
		var j := -(1.0 + bounce) * closing / give
		var impulse := normal * j - side * signf(scrape) * minf(0.25 * j, absf(scrape) * 0.25 / give)
		_push(a, impulse, arm_a)
		if b:
			_push(b, -impulse, arm_b)
		else:
			player.model.push(-impulse, arm_b.dot(other_f), arm_b.dot(other_r))
			player.hit = maxf(player.hit, -closing)
	a.loose = true
	a.rest = 0.0
	if b:
		b.loose = true
		b.rest = 0.0


func _push(car: Car, impulse: Vector2, arm: Vector2) -> void:
	car.velocity += impulse / MASS
	car.yaw_rate += arm.cross(impulse) / YAW_INERTIA


## Give every car a body and lamps.
func build(beam_pattern: Texture2D) -> void:
	# The Bukhanka shares the street with four generations of Zhiguli.
	var kinds := ["2101", "2108", "uaz452", "2105", "2105", "uaz469", "2108"]
	var paints := [Color.BLACK, Color.BLACK, Color.BLACK, CarKit.PAINTS[2], CarKit.PAINTS[3], Color.BLACK, Color.BLACK] # black: as it came
	for i in cars.size():
		var car := cars[i]
		var kit := CarKit.of(kinds[i % kinds.size()], street.noise, street.plates)
		car.node = Node3D.new()
		add_child(car.node)
		var made := kit.assemble(car.node, paints[i % paints.size()], i / 8.0 + 0.05)
		car.glasses = made.lamps
		car.wheels = made.wheels
		car.wheel_size = kit.radius
		car.lamp = kit.about.head
		var front := []
		var back := []
		for side: float in [-1.0, 1.0]:
			front.append(Transform3D(Basis.IDENTITY, (kit.about.head as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, -0.06)))
			back.append(Transform3D(Basis.IDENTITY, (kit.about.tail as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, 0.06)))
		car.tail = OmniLight3D.new()
		car.tail.position = Vector3(0, kit.about.tail.y, kit.about.tail.z + 0.65)
		car.tail.light_color = Color(1.0, 0.05, 0.02)
		car.tail.omni_range = 9.0
		car.tail.omni_attenuation = 2.0
		car.tail.light_cull_mask = 1
		car.node.add_child(car.tail)
		street.halo(back, Color(1.0, 0.05, 0.02), 1.3, 0.8, car.node)
		street.halo(front, Color(1.0, 0.86, 0.66), 2.4, 1.5, car.node)
		var beam := SpotLight3D.new()
		beam.light_color = Color(1.0, 0.90, 0.74)
		beam.light_energy = 380.0
		beam.spot_range = 70.0
		beam.spot_angle = 34.0
		beam.spot_attenuation = 1.55
		beam.light_cull_mask = 1
		beam.position = Vector3(0, car.lamp.y, car.lamp.z - 0.35)
		beam.rotation.x = deg_to_rad(-1.4)
		beam.light_projector = beam_pattern
		beam.light_volumetric_fog_energy = 0.16
		beam.shadow_enabled = true
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 150.0
		beam.distance_fade_length = 40.0
		beam.distance_fade_shadow = 70.0
		car.node.add_child(beam)
	draw()


func draw() -> void:
	for car in cars:
		car.node.transform = Transform3D(Basis(Vector3.UP, -car.yaw), Vector3(car.at.x, 0.0, car.at.y))
		var level := 2.4 if car.braking else 1.0
		if car.loose:
			level = 2.4 if fmod(car.blink, 0.8) < 0.4 else 0.35 # hazard lights
		car.tail.light_energy = 3.0 * level
		var blinkers := 9.0 if car.loose and fmod(car.blink, 0.8) < 0.4 else 0.0
		for glass: MeshInstance3D in car.glasses:
			glass.set_instance_shader_parameter("own_lamps", Vector3(18.0, 5.0 if car.loose else 5.0 * level, blinkers))
		for wheel in car.wheels: # it turns with the distance driven
			wheel.rotation.x = fposmod(-car.s * car.way / car.wheel_size, TAU)
