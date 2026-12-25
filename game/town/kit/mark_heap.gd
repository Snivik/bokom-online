class_name KitMarkHeap
extends RefCounted
## Gathers painted boxes, posts, domes, plates and walls into one mesh, so that a
## whole landmark is a few draw calls. The shaders kit_mark_* read what it writes:
## COLOR is the paint, and its alpha the glow (on window walls: 1 where there are
## windows). UV is in metres on window walls. UV2 tells how floodlights fall on a
## part: the height where they stand, and how strong they are.

const CUBE_SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]

static var _cube := PackedVector3Array()
static var _cube_normals := PackedVector3Array()

var at := Transform3D.IDENTITY # everything is added relative to this
var paint := Color(0.5, 0.5, 0.5, 0.0)
var lamp := 0.0
var lit := 0.0

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()
var _uvs := PackedVector2Array()
var _floods := PackedVector2Array()


func _init() -> void:
	if _cube:
		return
	for out in CUBE_SIDES:
		var up := Vector3.UP if absf(out.y) < 0.5 else Vector3.BACK
		var right := up.cross(out)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			_cube.append((out + right * corner.x + up * corner.y) * 0.5)
			_cube_normals.append(out)


func is_empty() -> bool:
	return _points.is_empty()


func triangles() -> int:
	return _points.size() / 3


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _floods
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## Paint, and the floodlights that fall on it.
func use(colour: Color, glow := 0.0) -> KitMarkHeap:
	paint = Color(colour, glow)
	return self


func flood(from: float, strength: float) -> KitMarkHeap:
	lamp = from
	lit = strength
	return self


func _push(points: PackedVector3Array, normals: PackedVector3Array, uvs := PackedVector2Array()) -> void:
	_points.append_array(at * points)
	_normals.append_array(Transform3D(at.basis, Vector3.ZERO) * normals)
	var many := points.size()
	var colours := PackedColorArray()
	colours.resize(many)
	colours.fill(paint)
	_colours.append_array(colours)
	var floods := PackedVector2Array()
	floods.resize(many)
	floods.fill(Vector2(lamp, lit))
	_floods.append_array(floods)
	if uvs.is_empty():
		uvs.resize(many)
	_uvs.append_array(uvs)


func box(middle: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	_push(Transform3D(turn * Basis.from_scale(size), middle) * _cube, Transform3D(turn, Vector3.ZERO) * _cube_normals)


## A box that stands on `foot`.
func block(foot: Vector3, size: Vector3) -> void:
	box(foot + Vector3(0, size.y * 0.5, 0), size)


## A square bar from one point to another.
func bar(a: Vector3, b: Vector3, thick: float, deep := 0.0) -> void:
	var along := b - a
	var side := Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.RIGHT
	box((a + b) * 0.5, Vector3(thick, deep if deep > 0.0 else thick, along.length()), Basis.looking_at(along, side))


## Corners clockwise as seen from the front.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs := PackedVector2Array()) -> void:
	var out := (c - a).cross(b - d).normalized()
	_push(PackedVector3Array([a, b, c, a, c, d]), PackedVector3Array([out, out, out, out, out, out]), uvs)


## Turns a profile of (radius, height) round an upright axis. `round_off` 0 keeps its edges sharp.
func lathe(foot: Vector3, profile: PackedVector2Array, sides := 16, smooth := true, spin := 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var slopes := PackedVector2Array()
	for i in profile.size() - 1:
		var step := profile[i + 1] - profile[i]
		slopes.append(Vector2(step.y, -step.x).normalized())
	var ways := PackedVector2Array()
	for k in sides + 1:
		ways.append(Vector2.from_angle(TAU * k / sides + spin))
	for i in profile.size() - 1:
		var low := profile[i]
		var high := profile[i + 1]
		if absf(low.x) < 0.001 and absf(high.x) < 0.001:
			continue
		var n0 := slopes[i]
		var n1 := slopes[i]
		# Smooth where the profile bends gently, sharp where it has an edge.
		if smooth and i > 0 and slopes[i - 1].dot(slopes[i]) > 0.75:
			n0 = (slopes[i - 1] + slopes[i]).normalized()
		if smooth and i < slopes.size() - 1 and slopes[i + 1].dot(slopes[i]) > 0.75:
			n1 = (slopes[i + 1] + slopes[i]).normalized()
		for k in sides:
			var u := ways[k]
			var v := ways[k + 1]
			var m := u if smooth else (u + v).normalized()
			var w := v if smooth else m
			points.append_array([_turned(low, u), _turned(high, v), _turned(high, u), _turned(low, u), _turned(low, v), _turned(high, v)])
			normals.append_array([_turned(n0, m), _turned(n1, w), _turned(n1, m), _turned(n0, m), _turned(n0, w), _turned(n1, w)])
	_push(Transform3D(Basis.IDENTITY, foot) * points, normals)


static func _turned(p: Vector2, way: Vector2) -> Vector3:
	return Vector3(p.x * way.x, p.y, p.x * way.y)


func post(foot: Vector3, low: float, high: float, tall: float, sides := 12) -> void:
	lathe(foot, PackedVector2Array([Vector2(low, 0), Vector2(high, tall), Vector2(0, tall)]), sides)


## A thick thread through points, with a radius for each.
func limb(path: PackedVector3Array, radii: PackedFloat32Array, sides := 7) -> void:
	var rings: Array[PackedVector3Array] = []
	var across := Vector3.ZERO
	for i in path.size():
		var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i == 0:
			across = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
		across = (across - ahead * across.dot(ahead)).normalized()
		var up := across.cross(ahead)
		var ring := PackedVector3Array()
		for k in sides + 1:
			ring.append(across * cos(TAU * k / sides) + up * sin(TAU * k / sides))
		rings.append(ring)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in path.size() - 1:
		for k in sides:
			for pair: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var out := rings[i + pair.x][k + pair.y]
				points.append(path[i + pair.x] + out * radii[i + pair.x])
				normals.append(out)
	_push(points, normals)


## Carries a section (x to the right, y up) along a road of frames. Smooth along
## it, sharp across. The section runs clockwise as seen by who drives forward (-Z).
func sweep(frames: Array[Transform3D], section: PackedVector2Array, ends := false) -> void:
	var sections: Array[PackedVector2Array] = []
	sections.resize(frames.size())
	sections.fill(section)
	loft(frames, sections)
	if ends:
		cap(frames[0], section, false)
		cap(frames[-1], section, true)


## The same with a section of its own for every frame. Here `lamp` is measured from
## the path, and UV is metres across (from the middle) and along.
func loft(frames: Array[Transform3D], sections: Array[PackedVector2Array]) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var floods := PackedVector2Array()
	var run := 0.0
	for i in frames.size() - 1:
		var near := frames[i]
		var far := frames[i + 1]
		var step := near.origin.distance_to(far.origin)
		var here := Vector2(near.origin.y + lamp, lit)
		var there := Vector2(far.origin.y + lamp, lit)
		for k in sections[i].size() - 1:
			var a := sections[i][k]
			var b := sections[i][k + 1]
			var c := sections[i + 1][k]
			var d := sections[i + 1][k + 1]
			var na := near.basis * Vector3(a.y - b.y, b.x - a.x, 0).normalized()
			var nb := far.basis * Vector3(c.y - d.y, d.x - c.x, 0).normalized()
			var p := near * Vector3(a.x, a.y, 0)
			var q := far * Vector3(c.x, c.y, 0)
			var r := far * Vector3(d.x, d.y, 0)
			var s := near * Vector3(b.x, b.y, 0)
			points.append_array([p, q, r, p, r, s])
			normals.append_array([na, nb, nb, na, nb, na])
			uvs.append_array([Vector2(a.x, run), Vector2(c.x, run + step), Vector2(d.x, run + step), Vector2(a.x, run), Vector2(d.x, run + step), Vector2(b.x, run)])
			floods.append_array([here, there, there, here, there, here])
		run += step
	_push(points, normals, uvs)
	for i in floods.size():
		_floods[_floods.size() - floods.size() + i] = floods[i]


## The cut end of a swept section (its outline need not be closed), seen from behind
## or from ahead.
func cap(frame: Transform3D, section: PackedVector2Array, ahead: bool) -> void:
	if section[0].is_equal_approx(section[-1]):
		section = section.slice(0, -1)
	var order := Geometry2D.triangulate_polygon(section)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for k in range(0, order.size(), 3):
		var three := [section[order[k]], section[order[k + 1]], section[order[k + 2]]]
		if ((three[1] - three[0]).cross(three[2] - three[0]) > 0.0) != ahead:
			three.reverse()
		for q: Vector2 in three:
			points.append(frame * Vector3(q.x, q.y, 0))
			normals.append(frame.basis.z * (-1.0 if ahead else 1.0))
	_push(points, normals)


## A flat plate over an outline (x, z), seen from above, or from below if `down`.
func plate(ring: PackedVector2Array, y: float, down := false) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := Geometry2D.triangulate_polygon(ring)
	for k in range(0, order.size(), 3):
		var three := [ring[order[k]], ring[order[k + 1]], ring[order[k + 2]]]
		if ((three[1] - three[0]).cross(three[2] - three[0]) > 0.0) == down:
			three.reverse()
		for p: Vector2 in three:
			points.append(Vector3(p.x, y, p.y))
			normals.append(Vector3.DOWN if down else Vector3.UP)
	_push(points, normals)


## A solid block over an outline, `reach` metres wider than it.
func prism(ring: PackedVector2Array, low: float, high: float, reach := 0.0, below := false) -> void:
	for outline in grown(ring, reach):
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			quad(Vector3(b.x, low, b.y), Vector3(b.x, high, b.y), Vector3(a.x, high, a.y), Vector3(a.x, low, a.y))
		plate(outline, high)
		if below:
			plate(outline, low, true)


static func grown(ring: PackedVector2Array, reach: float) -> Array[PackedVector2Array]:
	if absf(reach) < 0.01:
		return [ring]
	var out: Array[PackedVector2Array] = []
	for outline in Geometry2D.offset_polygon(ring, reach, Geometry2D.JOIN_MITER):
		if not Geometry2D.is_polygon_clockwise(outline):
			out.append(outline)
	return out


## Walls with windows round an outline, in whole bays. Walls much shorter than a bay get none.
func walls(ring: PackedVector2Array, low: float, high: float, bay: float, foot := 0.0, shut := 0.7) -> void:
	var run := 0.0
	var had := paint
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var wide := a.distance_to(b)
		if wide < 0.05:
			continue
		var bays := maxf(1.0, roundf(wide / bay))
		paint = Color(had, had.a if wide > bay * shut else 0.0)
		wall(a, b, low, high, run, run + bays * bay, low - foot)
		run += (bays + 10.0) * bay
	paint = had


## One wall; the house is on the left of the way from a to b, seen from above with z down.
func wall(a: Vector2, b: Vector2, low: float, high: float, u0: float, u1: float, v0: float) -> void:
	var v1 := v0 + high - low
	quad(Vector3(b.x, low, b.y), Vector3(b.x, high, b.y), Vector3(a.x, high, a.y), Vector3(a.x, low, a.y),
			PackedVector2Array([Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1), Vector2(u1, v0), Vector2(u0, v1), Vector2(u0, v0)]))


static func rect(wide: float, deep: float, middle := Vector2.ZERO) -> PackedVector2Array:
	var x := wide * 0.5
	var z := deep * 0.5
	return PackedVector2Array([middle + Vector2(-x, -z), middle + Vector2(x, -z), middle + Vector2(x, z), middle + Vector2(-x, z)])


static func circle(radius: float, sides: int, middle := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in sides:
		out.append(middle + Vector2.from_angle(TAU * k / sides) * radius)
	return out
