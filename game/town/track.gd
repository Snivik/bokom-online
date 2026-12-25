class_name Track
extends RefCounted
## A line through the town, measured in metres along it (`u`) and to the right
## of it (`d`). Points are evenly spaced, so finding a place on it is quick.
## Flat positions are Vector2(x, z). Forward is -Z when the heading is zero.

var points: PackedVector2Array
var step := 2.0
var length := 0.0
var closed := false


## A smooth curve through a few points.
static func through(knots: PackedVector2Array, is_closed := false) -> Track:
	var fine := PackedVector2Array()
	var n := knots.size()
	for i in (n if is_closed else n - 1):
		var a := knots[(i - 1 + n) % n] if is_closed or i > 0 else knots[0] * 2.0 - knots[1]
		var b := knots[i]
		var c := knots[(i + 1) % n]
		var e := knots[(i + 2) % n] if is_closed or i < n - 2 else c * 2.0 - b
		# Centripetal Catmull-Rom: never loops or overshoots.
		var t1 := sqrt(maxf(a.distance_to(b), 0.01))
		var t2 := t1 + sqrt(maxf(b.distance_to(c), 0.01))
		var t3 := t2 + sqrt(maxf(c.distance_to(e), 0.01))
		var parts := maxi(4, int(b.distance_to(c) / 1.5))
		for k in parts:
			var t := lerpf(t1, t2, float(k) / parts)
			var a1 := a.lerp(b, t / t1)
			var a2 := b.lerp(c, (t - t1) / (t2 - t1))
			var a3 := c.lerp(e, (t - t2) / (t3 - t2))
			fine.append(a1.lerp(a2, t / t2).lerp(a2.lerp(a3, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1)))
	fine.append(knots[0] if is_closed else knots[n - 1])
	return even(fine, is_closed)


## The same line with evenly spaced points.
static func even(line: PackedVector2Array, is_closed := false, spacing := 2.0) -> Track:
	var made := Track.new()
	made.closed = is_closed
	for i in range(1, line.size()):
		made.length += line[i].distance_to(line[i - 1])
	var count := maxi(1, roundi(made.length / spacing))
	made.step = made.length / count
	var i := 1
	var gone := 0.0
	for k in count:
		var want := k * made.step
		while i < line.size() - 1 and gone + line[i].distance_to(line[i - 1]) < want:
			gone += line[i].distance_to(line[i - 1])
			i += 1
		made.points.append(line[i - 1].lerp(line[i], clampf((want - gone) / maxf(line[i].distance_to(line[i - 1]), 1e-6), 0.0, 1.0)))
	made.points.append(line[line.size() - 1])
	return made


## A gentle turn from one place and direction to another.
static func turn_between(a: Vector2, going: Vector2, b: Vector2, leaving: Vector2) -> Track:
	var reach := a.distance_to(b) * 0.40
	var line := PackedVector2Array()
	for k in 25:
		line.append(a.bezier_interpolate(a + going * reach, b - leaving * reach, b, k / 24.0))
	return even(line, false, 1.0)


func at(u: float) -> Vector2:
	u = fposmod(u, length) if closed else clampf(u, 0.0, length)
	var i := mini(int(u / step), points.size() - 2)
	return points[i].lerp(points[i + 1], u / step - i)


func heading(u: float) -> Vector2:
	if not closed:
		u = clampf(u, 0.6, length - 0.6)
	return (at(u + 0.6) - at(u - 0.6)).normalized()


static func right_of(forward: Vector2) -> Vector2:
	return Vector2(-forward.y, forward.x)


func beside(u: float, d: float) -> Vector2:
	return at(u) + right_of(heading(u)) * d


## Placement on the line: -Z points along it, +X to the right.
func frame(u: float, d: float, y := 0.0, turn := 0.0) -> Transform3D:
	var f := heading(u)
	var spot := at(u) + right_of(f) * d
	return Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)) * Basis(Vector3.UP, turn), Vector3(spot.x, y, spot.y))


## Radians per metre, positive to the left.
func bend(u: float, over := 4.0) -> float:
	return -heading(u - over * 0.5).angle_to(heading(u + over * 0.5)) / over


## How far along (x) and to the right (y) a point is. Looks only near `about`,
## or everywhere if that is negative.
func locate(p: Vector2, about := -1.0, reach := 40.0) -> Vector2:
	var n := points.size() - 1
	var from := 0
	var to := n - 1
	if about >= 0.0:
		from = int(floorf((about - reach) / step))
		to = int(ceilf((about + reach) / step))
		if not closed:
			from = clampi(from, 0, n - 1)
			to = clampi(to, 0, n - 1)
	var best := INF
	var found := from
	var part := 0.0
	for i in range(from, to + 1):
		var k := posmod(i, n)
		var a := points[k]
		var ab := points[k + 1] - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var away := p.distance_squared_to(a + ab * t)
		if away < best:
			best = away
			found = k
			part = t
	var along := points[found + 1] - points[found]
	return Vector2((found + part) * step, along.normalized().cross(p - points[found] - along * part))


## Only the part from one place to another. On a closed line it may wrap.
func cut(from: float, to: float) -> Track:
	var line := PackedVector2Array([at(from)])
	var u := (floorf(from / step) + 1.0) * step
	while u < to - 0.01:
		line.append(at(u))
		u += step
	line.append(at(to) if not closed or absf(to - length) > 0.001 else points[points.size() - 1])
	return even(line)


## The same closed line, measured from another place on it.
func starting_at(u: float) -> Track:
	var line := PackedVector2Array()
	for i in points.size():
		line.append(at(u + i * step))
	return even(line, true)


## Moved sideways. `backwards` runs it the other way, still offset to its own right.
func shifted(d: float, backwards := false) -> Track:
	var line := PackedVector2Array()
	for i in points.size():
		line.append(beside(i * step, -d if backwards else d))
	if backwards:
		line.reverse()
	return even(line, closed)
