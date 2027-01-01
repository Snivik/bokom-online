class_name Bump
## Two cars running into each other. Works on anything with the last few
## functions of FreeCar, Traffic.Car and Standing.

const HALF_LONG := 2.1
const HALF_WIDE := 0.84


static func _half(car: Object) -> Vector2:
	return Vector2(HALF_LONG, HALF_WIDE) if car is FreeCar else car.half


static func _corners(car: Object) -> PackedVector2Array:
	var half := _half(car)
	var f: Vector2 = car.forward() * half.x
	var r: Vector2 = car.right() * half.y
	var at: Vector2 = car.at()
	return PackedVector2Array([at + f + r, at + f - r, at - f - r, at - f + r])


## Two boxes: find the shallowest overlap, push them apart and trade momentum.
## Returns true if they touched.
static func touch(a: Object, b: Object) -> bool:
	var a_at: Vector2 = a.at()
	var b_at: Vector2 = b.at()
	if a_at.distance_squared_to(b_at) > pow(_half(a).length() + _half(b).length(), 2.0):
		return false
	var mine := _corners(a)
	var theirs := _corners(b)
	var a_f: Vector2 = a.forward()
	var a_r: Vector2 = a.right()
	var b_f: Vector2 = b.forward()
	var b_r: Vector2 = b.right()
	var depth := INF
	var normal := Vector2.ZERO # from b towards a
	for axis: Vector2 in [a_f, a_r, b_f, b_r]:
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
			return false
		if overlap < depth:
			depth = overlap
			normal = axis if (a_at - b_at).dot(axis) > 0.0 else -axis
	# Touching point: the middle of all corners that are inside the other box.
	var spot := Vector2.ZERO
	var count := 0
	var half := _half(b)
	for p in mine:
		if absf((p - b_at).dot(b_f)) <= half.x and absf((p - b_at).dot(b_r)) <= half.y:
			spot += p
			count += 1
	half = _half(a)
	for p in theirs:
		if absf((p - a_at).dot(a_f)) <= half.x and absf((p - a_at).dot(a_r)) <= half.y:
			spot += p
			count += 1
	spot = spot / count if count else (a_at + b_at) * 0.5

	var arm_a := spot - a_at
	var arm_b := spot - b_at
	var apart: Vector2 = a.velocity_at(arm_a) - b.velocity_at(arm_b)
	var closing := apart.dot(normal)
	a.shift(normal * depth * 0.5)
	b.shift(-normal * depth * 0.5)
	if closing < 0.0:
		var side := Vector2(-normal.y, normal.x)
		var scrape := apart.dot(side)
		var spin_a := arm_a.cross(normal)
		var spin_b := arm_b.cross(normal)
		var give: float = 1.0 / a.MASS + 1.0 / b.MASS + spin_a * spin_a / a.INERTIA + spin_b * spin_b / b.INERTIA
		var bounce := 0.22 if closing < -1.5 else 0.0
		var j := -(1.0 + bounce) * closing / give
		var impulse := normal * j - side * signf(scrape) * minf(0.25 * j, absf(scrape) * 0.25 / give)
		a.shove(impulse, arm_a)
		b.shove(-impulse, arm_b)
	a.struck(maxf(-closing, 0.0))
	b.struck(maxf(-closing, 0.0))
	return true


## Are two cars within `air` metres of each other? Says so without moving them.
static func reaches(a: Object, b: Object, air: float) -> bool:
	var between: Vector2 = a.at() - b.at()
	var mine := _half(a) + Vector2(air, air)
	var theirs := _half(b)
	var a_f: Vector2 = a.forward()
	var a_r: Vector2 = a.right()
	var b_f: Vector2 = b.forward()
	var b_r: Vector2 = b.right()
	for axis: Vector2 in [a_f, a_r, b_f, b_r]:
		if absf(between.dot(axis)) > absf(a_f.dot(axis)) * mine.x + absf(a_r.dot(axis)) * mine.y + absf(b_f.dot(axis)) * theirs.x + absf(b_r.dot(axis)) * theirs.y:
			return false
	return true
