class_name KitVillaHeap
extends KitMarkHeap
## A KitMarkHeap for shaders/kit_villa.gdshader: walls, windows, roofs and snow of whole
## houses in one mesh and one material. A part is told what it is made of (`of`), and
## walls, windows and roofs are laid on frames: x to the right as seen from the front,
## y up, z out towards whoever looks.

enum {PAINT, PLASTER, BRICK, STONE, BOARDS, PLANKS, TILES, SEAM, SLATE, SNOW, PANELS, CONCRETE, GLOW, WINDOW, HALL, SHOP, GOLD, RAIL, GARLAND, IRON}
## Flags of walls.
enum {CORNERS = 1, BELTS = 2, FOOT = 4, STRIPES = 8, TIMBERS = 16}
## Flags of windows.
enum {ROUND = 1, POINTED = 2, PANES = 4, WIDE = 8, STRUNG = 16, BARE = 32, BROWN = 64, DARK = 128}

const ALL := Color(1, 1, 1)
const HERE := Vector2(9999, 0) # UV of what is measured in space

var foot := 0.0 # height of the ground, measured from `at`
var own := 0.0 # a number that makes it differ from the next one
var ground := Callable() # (a point of the mesh) -> height of the ground there, in the mesh
var how := 0.0 # what it means depends on the stuff, see the shader
var _size := Vector2.ZERO
var _hows := PackedColorArray()


func of(stuff: int, colour := ALL, strength := 0.0, size := Vector2.ZERO) -> KitVillaHeap:
	paint = Color(colour, stuff / 255.0)
	how = strength
	_size = size
	return self


func _push(points: PackedVector3Array, normals: PackedVector3Array, uvs := PackedVector2Array()) -> void:
	_points.append_array(at * points)
	_normals.append_array(Transform3D(at.basis, Vector3.ZERO) * normals)
	var many := points.size()
	var colours := PackedColorArray()
	colours.resize(many)
	colours.fill(paint)
	_colours.append_array(colours)
	colours.fill(Color(at.origin.y + foot, own, how, lit))
	_hows.append_array(colours)
	var sizes := PackedVector2Array()
	sizes.resize(many)
	sizes.fill(_size)
	_floods.append_array(sizes)
	if uvs.is_empty():
		uvs.resize(many)
		uvs.fill(HERE)
	_uvs.append_array(uvs)


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _floods
	arrays[Mesh.ARRAY_CUSTOM0] = _hows.to_byte_array().to_float32_array()
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return made


# --- On a frame -----------------------------------------------------------------

## A place on a wall of which only the way it looks is known.
static func facing(middle: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), middle)


## A rectangle on a frame, `z` in front of it. UV in metres from `from`.
func face(on: Transform3D, x0: float, y0: float, x1: float, y1: float, z := 0.0, from := Vector2.ZERO) -> void:
	var a := on * Vector3(x0, y0, z)
	var b := on * Vector3(x0, y1, z)
	var c := on * Vector3(x1, y1, z)
	var d := on * Vector3(x1, y0, z)
	var out := on.basis.z
	var p := from + Vector2(x0, y0)
	var q := from + Vector2(x1, y1)
	_push(PackedVector3Array([a, b, c, a, c, d]), PackedVector3Array([out, out, out, out, out, out]),
			PackedVector2Array([p, Vector2(p.x, q.y), q, p, q, Vector2(q.x, p.y)]))


## Any flat outline on a frame (x, y), measured in space.
func panel(on: Transform3D, outline: PackedVector2Array, z := 0.0, measured := false, from := Vector2.ZERO) -> void:
	var order := Geometry2D.triangulate_polygon(outline)
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	for k in range(0, order.size(), 3):
		var a := outline[order[k]]
		var b := outline[order[k + 1]]
		var c := outline[order[k + 2]]
		if (b - a).cross(c - a) > 0.0:
			var swap := b
			b = c
			c = swap
		points.append_array([on * Vector3(a.x, a.y, z), on * Vector3(b.x, b.y, z), on * Vector3(c.x, c.y, z)])
		if measured:
			uvs.append_array([a + from, b + from, c + from])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(on.basis.z)
	_push(points, normals, uvs)


## A wall from x0 to x1 of a frame up to y1, which goes 2 m into the ground wherever that is.
## UV starts at its left end and at the floor, `floor_at` up; `storey` is for its belts.
func wall_of(on: Transform3D, x0: float, x1: float, y1: float, floor_at := 0.0, storey := 3.0) -> void:
	var left := ground_at(on * Vector3(x0, 0, 0))
	var right := ground_at(on * Vector3(x1, 0, 0))
	_size = Vector2(x1 - x0, storey)
	face(on, x0, minf(left, right) - 2.0, x1, y1, 0.0, Vector2(-x0, -floor_at))
	var many := _hows.size()
	for k: int in [6, 5, 3]:
		_hows[many - k].r = at.origin.y + left
	for k: int in [4, 2, 1]:
		_hows[many - k].r = at.origin.y + right


## Height of the ground under a point, measured from `at`.
func ground_at(p: Vector3) -> float:
	return ground.call(at * p) - at.origin.y if ground else foot


## A box on a frame between two corners.
func crate(on: Transform3D, low: Vector3, high: Vector3, below := false, back := false) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var x := on.basis.x
	var z := on.basis.z
	var c := [on * Vector3(low.x, low.y, high.z), on * Vector3(high.x, low.y, high.z), on * Vector3(high.x, low.y, low.z), on * low,
			on * Vector3(low.x, high.y, high.z), on * high, on * Vector3(high.x, high.y, low.z), on * Vector3(low.x, high.y, low.z)]
	var faces := [[0, 4, 5, 1, z], [1, 5, 6, 2, x], [3, 7, 4, 0, -x], [4, 7, 6, 5, on.basis.y]]
	if below:
		faces.append([3, 0, 1, 2, -on.basis.y])
	if back:
		faces.append([2, 6, 7, 3, -z])
	for f: Array in faces:
		points.append_array([c[f[0]], c[f[1]], c[f[2]], c[f[0]], c[f[2]], c[f[3]]])
		normals.append_array([f[4], f[4], f[4], f[4], f[4], f[4]])
	_push(points, normals)


## Snow on a flat top: a low heap with slanted sides.
func snow(on: Transform3D, low: Vector3, high: Vector3) -> void:
	var was := paint
	var had := how
	of(SNOW)
	var s := minf((high.y - low.y) * 0.8, minf(high.x - low.x, high.z - low.z) * 0.35)
	var a := [on * Vector3(low.x, low.y, high.z), on * Vector3(high.x, low.y, high.z), on * Vector3(high.x, low.y, low.z), on * low]
	var b := [on * Vector3(low.x + s, high.y, high.z - s), on * Vector3(high.x - s, high.y, high.z - s), on * Vector3(high.x - s, high.y, low.z + s), on * Vector3(low.x + s, high.y, low.z + s)]
	for k in 4:
		var m := (k + 1) % 4
		quad(a[k], b[k], b[m], a[m])
	quad(b[0], b[3], b[2], b[1])
	paint = was
	how = had


## A window with its frame; `flags` as in the enum above. x and y are its middle, h half its size.
func window(on: Transform3D, x: float, y: float, h: Vector2, trim: Color, flags := 0, lit_up := false, margin := 0.14, z := 0.03) -> void:
	var had := own
	own = fposmod(own * 7.31 + x * 0.737 + y * 0.293 + on.origin.x * 0.119 + on.origin.z * 0.071, 10.0)
	of(WINDOW, trim, flags + (0.4 if lit_up else 0.0), h)
	var top := h.y + margin
	if flags & 3:
		var curve := arch(h.x + margin, margin + 0.0, 2 if flags & POINTED else 1, h)
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var foot_at := Vector2(0, -h.y - margin)
		curve.insert(0, Vector2(-h.x - margin, -h.y - margin))
		curve.append(Vector2(h.x + margin, -h.y - margin))
		for k in curve.size() - 1:
			for p: Vector2 in [foot_at, curve[k], curve[k + 1]]:
				points.append(on * Vector3(x + p.x, y + p.y, z))
				uvs.append(p)
		var normals := PackedVector3Array()
		normals.resize(points.size())
		normals.fill(on.basis.z)
		_push(points, normals, uvs)
	else:
		face(on, x - h.x - margin, y - h.y - margin, x + h.x + margin, y + top, z, Vector2(-x, -y))
	own = had


## The head of an opening from left to right, round (1) or pointed (2), for a window of half size h
## whose outline is `margin` wider.
static func arch(half: float, margin: float, top: int, h: Vector2, steps := 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	if top == 1:
		for k in steps + 1:
			var a := PI * (1.0 - float(k) / steps)
			out.append(Vector2(cos(a) * half, h.y - h.x + sin(a) * half))
	else:
		var spring := h.y - h.x * 1.732
		var r := h.x * 2.0 + margin
		var end := acos(h.x / r)
		for k in steps + 1:
			var t := float(k) / steps * 2.0 - 1.0
			var a := (1.0 - absf(t)) * end
			out.append(Vector2(signf(t) * (cos(a) * r - h.x) if absf(t) > 0.001 else 0.0, spring + sin(a) * r))
	return out


## A wall with an arched way through it, from x0 to x1 and y0 to y1 of a frame; the opening stands on
## y = `sill`, is `h` (half wide, high) and goes `deep` back. Returns the head of the opening.
func gateway(on: Transform3D, x0: float, x1: float, y0: float, y1: float, middle: float, sill: float, h: Vector2, top: int, deep: float, steps := 8) -> PackedVector2Array:
	var curve := arch(h.x, 0.0, top, Vector2(h.x, h.y * 0.5), steps)
	for k in curve.size():
		curve[k] += Vector2(middle, sill + h.y * 0.5)
	face(on, x0, y0, curve[0].x, y1)
	face(on, curve[-1].x, y0, x1, y1)
	if y0 < sill:
		face(on, curve[0].x, y0, curve[-1].x, sill)
	var line := curve.duplicate()
	line.insert(0, Vector2(curve[0].x, sill))
	line.append(Vector2(curve[-1].x, sill))
	for k in curve.size() - 1:
		var a := curve[k]
		var b := curve[k + 1]
		quad(on * Vector3(a.x, a.y, 0), on * Vector3(a.x, y1, 0), on * Vector3(b.x, y1, 0), on * Vector3(b.x, b.y, 0))
	for k in line.size() - 1: # the inside of the opening
		var a := line[k]
		var b := line[k + 1]
		quad(on * Vector3(a.x, a.y, -deep), on * Vector3(a.x, a.y, 0), on * Vector3(b.x, b.y, 0), on * Vector3(b.x, b.y, -deep))
	return curve


## A band round the head of an opening, `wide` across and standing `z` out.
func hood(on: Transform3D, curve: PackedVector2Array, wide: float, z: float) -> void:
	var middle := (curve[0] + curve[-1]) * 0.5
	var outer := PackedVector2Array()
	for k in curve.size():
		var along := (curve[mini(k + 1, curve.size() - 1)] - curve[maxi(k - 1, 0)]).normalized()
		var out := Vector2(-along.y, along.x)
		outer.append(curve[k] + (out if out.dot(curve[k] - middle) > 0.0 else -out) * wide)
	for k in curve.size() - 1:
		var a := curve[k]
		var b := curve[k + 1]
		var c := outer[k + 1]
		var d := outer[k]
		quad(on * Vector3(a.x, a.y, z), on * Vector3(d.x, d.y, z), on * Vector3(c.x, c.y, z), on * Vector3(b.x, b.y, z))
		quad(on * Vector3(d.x, d.y, z), on * Vector3(d.x, d.y, 0), on * Vector3(c.x, c.y, 0), on * Vector3(c.x, c.y, z))
		quad(on * Vector3(a.x, a.y, 0), on * Vector3(a.x, a.y, z), on * Vector3(b.x, b.y, z), on * Vector3(b.x, b.y, 0))


# --- Roofs ------------------------------------------------------------------------

## A slope, `a` and `b` its foot from left to right as seen from outside, c and d above b and a.
## UV runs in metres along the foot and up the slope.
func slope(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var along := (b - a).normalized()
	var points := PackedVector3Array([a, d, c, a, c, b]) if not c.is_equal_approx(d) else PackedVector3Array([a, c, b])
	var normal := (b - a).cross(d - a).normalized() if not a.is_equal_approx(b) else Vector3.UP
	var rise := normal.cross(along)
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(normal)
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(Vector2(along.dot(p - a) + a.x + a.z, rise.dot(p - a)))
	_push(points, normals, uvs)


## The edge of a roof along its foot: snow on top of a board, as seen from the street, and the
## underside back to the wall.
func eave(a: Vector3, b: Vector3, inward: Vector3, reach: float, board: Color, roof: Color, stuff: int, cover: float, thick := 0.16) -> void:
	var lip := Vector3(0, 0.09, 0)
	var down := Vector3(0, -thick, 0)
	of(stuff, roof, cover)
	var along := (b - a).normalized()
	var u := a.x + a.z
	var out := -inward
	var long := a.distance_to(b)
	_push(PackedVector3Array([a - lip, a, b, a - lip, b, b - lip]), PackedVector3Array([out, out, out, out, out, out]),
			PackedVector2Array([Vector2(u, 0), Vector2(u, 0.05), Vector2(u + long, 0.05), Vector2(u, 0), Vector2(u + long, 0.05), Vector2(u + long, 0)]))
	of(PAINT, board)
	quad(a + down - lip, a - lip, b - lip, b + down - lip)
	if reach > 0.05:
		of(PAINT, board.darkened(0.25))
		var back := inward * reach
		quad(a + down - lip + back + along * reach, a + down - lip, b + down - lip, b + down - lip + back - along * reach)


## A hipped roof over a rectangle that already has its overhang. `ridge` 0 makes a pyramid of a square.
func hipped(box: Rect2, y: float, pitch: float, reach: float, board: Color, roof: Color, stuff: int, cover: float) -> float:
	var x0 := box.position.x
	var x1 := box.end.x
	var z0 := box.position.y
	var z1 := box.end.y
	var half := minf(box.size.x, box.size.y) * 0.5
	var top := y + half * pitch
	var one: Vector3
	var two: Vector3
	if box.size.x >= box.size.y:
		one = Vector3(x0 + half, top, z0 + half)
		two = Vector3(x1 - half, top, z0 + half)
	else:
		one = Vector3(x0 + half, top, z0 + half)
		two = Vector3(x0 + half, top, z1 - half)
	var a := Vector3(x0, y, z1)
	var b := Vector3(x1, y, z1)
	var c := Vector3(x1, y, z0)
	var d := Vector3(x0, y, z0)
	of(stuff, roof, cover)
	if box.size.x >= box.size.y:
		slope(a, b, two, one)
		slope(b, c, two, two)
		slope(c, d, one, two)
		slope(d, a, one, one)
	else:
		slope(a, b, two, two)
		slope(b, c, one, two)
		slope(c, d, one, one)
		slope(d, a, two, one)
	eave(a, b, Vector3.FORWARD, reach, board, roof, stuff, cover)
	eave(b, c, Vector3.LEFT, reach, board, roof, stuff, cover)
	eave(c, d, Vector3.BACK, reach, board, roof, stuff, cover)
	eave(d, a, Vector3.RIGHT, reach, board, roof, stuff, cover)
	return top


## A gabled roof, its ridge along x if `lengthwise`. `reach` over the long walls, `end` over the gables.
func gabled(box: Rect2, lengthwise: bool, y: float, pitch: float, reach: float, end: float, board: Color, roof: Color, stuff: int, cover: float) -> float:
	var was := at
	if not lengthwise:
		# Turned by a quarter, x of the roof runs along -z.
		at = at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		box = Rect2(-box.end.y, box.position.x, box.size.y, box.size.x)
	var x0 := box.position.x - end
	var x1 := box.end.x + end
	var z0 := box.position.y - reach
	var z1 := box.end.y + reach
	var middle := (z0 + z1) * 0.5
	var foot_y := y - reach * pitch
	var top := y + box.size.y * 0.5 * pitch
	of(stuff, roof, cover)
	slope(Vector3(x0, foot_y, z1), Vector3(x1, foot_y, z1), Vector3(x1, top, middle), Vector3(x0, top, middle))
	slope(Vector3(x1, foot_y, z0), Vector3(x0, foot_y, z0), Vector3(x0, top, middle), Vector3(x1, top, middle))
	eave(Vector3(x0, foot_y, z1), Vector3(x1, foot_y, z1), Vector3.FORWARD, 0.0, board, roof, stuff, cover)
	eave(Vector3(x1, foot_y, z0), Vector3(x0, foot_y, z0), Vector3.BACK, 0.0, board, roof, stuff, cover)
	# Undersides, and the boards along the gables with the snow above them.
	var down := Vector3(0, -0.24, 0)
	of(PAINT, board.darkened(0.25))
	quad(Vector3(x0, top, middle) + down, Vector3(x0, foot_y, z1) + down, Vector3(x1, foot_y, z1) + down, Vector3(x1, top, middle) + down)
	quad(Vector3(x1, top, middle) + down, Vector3(x1, foot_y, z0) + down, Vector3(x0, foot_y, z0) + down, Vector3(x0, top, middle) + down)
	var lip := Vector3(0, -0.07, 0)
	for s: float in [-1.0, 1.0]:
		var x := x0 if s < 0.0 else x1
		for z: float in [z0, z1]:
			var a := Vector3(x, foot_y, z)
			var b := Vector3(x, top, middle)
			if (z == z1) != (s > 0.0):
				var swap := a
				a = b
				b = swap
			# As seen from outside a is left of b.
			of(PAINT, board)
			quad(a + down, a + lip, b + lip, b + down)
			of(SNOW)
			quad(a + lip, a, b, b + lip)
	at = was
	return top


## A chimney with a cap and its snow.
func chimney(middle: Vector3, wide: float, deep: float, tall: float, colour: Color, stuff := BRICK) -> void:
	var on := Transform3D(Basis.IDENTITY, middle)
	var x := wide * 0.5
	var z := deep * 0.5
	of(stuff, colour)
	crate(on, Vector3(-x, 0, -z), Vector3(x, tall, z), false, true)
	of(CONCRETE, Color(0.40, 0.39, 0.37))
	crate(on, Vector3(-x - 0.09, tall, -z - 0.09), Vector3(x + 0.09, tall + 0.12, z + 0.09), true, true)
	snow(on, Vector3(-x - 0.08, tall + 0.12, -z - 0.08), Vector3(x + 0.08, tall + 0.36, z + 0.08))


## A box with a small gabled roof and a window standing out of a slope. The frame stands on the
## middle of its foot.
func dormer(on: Transform3D, wide: float, tall: float, deep: float, wall: Color, stuff: int, trim: Color, flags: int, lit_up: bool, board: Color, roof: Color, roof_stuff: int, cover: float) -> void:
	var x := wide * 0.5
	var peak := tall + wide * 0.42
	of(stuff, wall)
	quad(on * Vector3(-x, 0, 0), on * Vector3(-x, tall, 0), on * Vector3(x, tall, 0), on * Vector3(x, 0, 0))
	_push(PackedVector3Array([on * Vector3(-x, tall, 0), on * Vector3(0, peak, 0), on * Vector3(x, tall, 0)]), PackedVector3Array([on.basis.z, on.basis.z, on.basis.z]))
	quad(on * Vector3(-x, 0, -deep), on * Vector3(-x, tall, -deep), on * Vector3(-x, tall, 0), on * Vector3(-x, 0, 0))
	quad(on * Vector3(x, 0, 0), on * Vector3(x, tall, 0), on * Vector3(x, tall, -deep), on * Vector3(x, 0, -deep))
	var o := 0.22
	var foot_y := tall - o * 0.84
	of(roof_stuff, roof, cover)
	slope(on * Vector3(-x - o, foot_y, -deep), on * Vector3(-x - o, foot_y, o), on * Vector3(0, peak, o), on * Vector3(0, peak, -deep))
	slope(on * Vector3(x + o, foot_y, o), on * Vector3(x + o, foot_y, -deep), on * Vector3(0, peak, -deep), on * Vector3(0, peak, o))
	of(PAINT, board)
	var down := on.basis.y * -0.18
	quad(on * Vector3(-x - o, foot_y, o) + down, on * Vector3(-x - o, foot_y, o), on * Vector3(0, peak, o), on * Vector3(0, peak, o) + down)
	quad(on * Vector3(0, peak, o) + down, on * Vector3(0, peak, o), on * Vector3(x + o, foot_y, o), on * Vector3(x + o, foot_y, o) + down)
	var h := Vector2(x - 0.30, tall * 0.5 - 0.18)
	window(on, 0.0, tall * 0.5 + 0.04, h, trim, flags, lit_up, 0.10)


## Something round: a tower, a column, a cone.
func turned(foot_at: Vector3, profile: Array, sides: int, smooth := true, spin := 0.0) -> void:
	var line := PackedVector2Array()
	for p: Array in profile:
		line.append(Vector2(p[0], p[1]))
	lathe(foot_at, line, sides, smooth, spin)


## A chain or a wire between two points that hangs through by `sag`.
func hang(a: Vector3, b: Vector3, sag: float, thick: float, steps := 6) -> void:
	var path := PackedVector3Array()
	for k in steps + 1:
		var t := float(k) / steps
		path.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	limb(path, PackedFloat32Array(range(steps + 1).map(func(_k: int) -> float: return thick)), 3)


## A lantern of iron and yellow glass; returns the middle of its light.
func lantern(middle: Vector3, size: float, colour := Color(1.0, 0.66, 0.32), energy := 7.0) -> Vector3:
	of(GLOW, colour, energy)
	lathe(middle, PackedVector2Array([Vector2(size * 0.26, -size * 0.45), Vector2(size * 0.40, size * 0.35)]), 6, false)
	of(IRON, Color(0.17, 0.17, 0.18))
	lathe(middle, PackedVector2Array([Vector2(0.0, -size * 0.62), Vector2(size * 0.30, -size * 0.45)]), 6, false)
	lathe(middle, PackedVector2Array([Vector2(size * 0.55, size * 0.35), Vector2(size * 0.12, size * 0.75), Vector2(0.0, size * 1.1)]), 6, false)
	for k in 6:
		var way := Vector2.from_angle(TAU * k / 6.0)
		bar(middle + Vector3(way.x * size * 0.27, -size * 0.45, way.y * size * 0.27), middle + Vector3(way.x * size * 0.42, size * 0.36, way.y * size * 0.42), size * 0.055)
	return middle
