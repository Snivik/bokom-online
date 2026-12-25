class_name HousePieces
## The small things that hang on houses: balconies, doors, pipes, chimneys.
## Each is one mesh for shaders/kit_house_piece.gdshader, drawn many at once.
## It stands on the wall: z = 0 is the wall and +z leads away from it, y = 0 is
## the floor of its storey, x = 0 its middle.

enum {PLAIN, PAINTED, SNOW, GLASS, GLOW, BARS, BALUSTERS, GUARD, NET, SHEET, ICE, FAN, IRON, GLOW_PAINT, WINDOW, BRICKS}

## How far off each is drawn, metres; 1 more for a shadow in the head lamps.
const SEEN := {
	"balcony_iron": 150.0, "balcony_board": 150.0, "balcony_stone": 170.0, "balcony_sheet": 150.0, "balcony_glazed": 170.0, "balcony_wood": 170.0,
	"loggia": 170.0, "ac": 90.0, "dish": 80.0, "guard": 60.0, "sill": 60.0, "door_yard": 121.0, "door_grand": 121.0, "pipe": 120.0, "pipe_foot": 60.0,
	"pipe_head": 90.0, "bar": 80.0, "cable": 70.0, "chimney": 260.0, "vent": 200.0, "antenna": 160.0, "hut": 420.0, "icicles": 70.0, "star": 420.0,
	"cap": 600.0, "scaffold": 141.0, "net": 320.0, "board": 200.0, "awning": 120.0, "gate": 121.0,
}

const CONCRETE := Color(0.30, 0.29, 0.275)
const STONE := Color(0.46, 0.43, 0.38)
const DARK := Color(0.032, 0.033, 0.037)
const WHITE := Color(0.60, 0.61, 0.60)
const BROWN := Color(0.17, 0.10, 0.055)
const ALL := Color(1, 1, 1)


## A mesh in the making.
class Shape:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()

	## Corners run against the clock as seen from the front; UV starts at `a`, in metres.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color, stuff: int, from := Vector2.ZERO) -> void:
		var i := points.size()
		var side := (b - a).normalized()
		var normal := (c - a).cross(d - b).normalized()
		points.append_array([a, b, c, d])
		var wide := a.distance_to(b)
		var high := a.distance_to(d)
		uvs.append_array([from, from + Vector2(wide, 0), from + Vector2(wide, high), from + Vector2(0, high)])
		var colour := Color(paint, stuff / 255.0)
		for k in 4:
			normals.append(normal)
			tangents.append_array([side.x, side.y, side.z, 1.0])
			colours.append(colour)
		order.append_array([i, i + 2, i + 1, i, i + 3, i + 2])

	## A box between two corners; its top may be smaller by `slope` on all sides but the wall's.
	func box(low: Vector3, high: Vector3, paint: Color, stuff := PLAIN, slope := 0.0) -> void:
		var a := Vector3(low.x, low.y, high.z)
		var b := Vector3(high.x, low.y, high.z)
		var c := Vector3(high.x, low.y, low.z)
		var d := low
		var e := Vector3(low.x + slope, high.y, high.z - slope)
		var f := Vector3(high.x - slope, high.y, high.z - slope)
		var g := Vector3(high.x - slope, high.y, low.z)
		var h := Vector3(low.x + slope, high.y, low.z)
		quad(a, b, f, e, paint, stuff)
		quad(b, c, g, f, paint, stuff)
		quad(d, a, e, h, paint, stuff)
		quad(e, f, g, h, paint, stuff)
		if low.y > 0.3 or low.y < 0.0:
			quad(d, c, b, a, paint, stuff)

	func snow(low: Vector3, high: Vector3) -> void:
		box(low, high, ALL, SNOW, minf((high.y - low.y) * 0.45, minf(high.x - low.x, high.z - low.z) * 0.3))

	func tube(from: Vector3, to: Vector3, radius: float, sides: int, paint: Color, stuff := PLAIN, to_radius := -1.0) -> void:
		var ahead := (to - from).normalized()
		var across := ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := across.cross(ahead)
		var thin := radius if to_radius < 0.0 else to_radius
		for k in sides:
			var one := across * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			var two := across * cos(TAU * (k + 1) / sides) + up * sin(TAU * (k + 1) / sides)
			quad(from + two * radius, from + one * radius, to + one * thin, to + two * thin, paint, stuff)

	## A bracket below a balcony, `deep` out from the wall and `tall` down it.
	func bracket(x: float, wide: float, deep: float, top: float, tall: float, paint: Color, stuff := PLAIN) -> void:
		var l := x - wide * 0.5
		var r := x + wide * 0.5
		quad(Vector3(l, top - tall, 0.02), Vector3(r, top - tall, 0.02), Vector3(r, top - 0.12, deep), Vector3(l, top - 0.12, deep), paint, stuff)
		quad(Vector3(l, top - 0.12, deep), Vector3(r, top - 0.12, deep), Vector3(r, top, deep), Vector3(l, top, deep), paint, stuff)
		quad(Vector3(r, top - tall, 0), Vector3(r, top, 0), Vector3(r, top, deep), Vector3(r, top - 0.12, deep), paint, stuff)
		quad(Vector3(l, top - tall, 0), Vector3(l, top - 0.12, deep), Vector3(l, top, deep), Vector3(l, top, 0), paint, stuff)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = order
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return made


static func make(what: String) -> ArrayMesh:
	var s := Shape.new()
	match what:
		"balcony_iron": _iron(s, false)
		"balcony_board": _iron(s, true)
		"balcony_stone": _stone(s)
		"balcony_sheet": _sheet(s)
		"balcony_glazed": _glazed(s, WHITE, 3)
		"balcony_wood": _glazed(s, BROWN, 5)
		"loggia": _loggia(s)
		"door_yard": _door_yard(s)
		"door_grand": _door_grand(s)
		"gate": _gate(s)
		"icicles": _icicles(s)
		"star": _star(s)
		"cap": _cap(s)
		"scaffold": _scaffold(s)
		_: _small(s, what)
	return s.mesh()


static func _iron(s: Shape, boarded: bool) -> void:
	s.box(Vector3(-1.45, -0.10, 0), Vector3(1.45, 0.02, 0.98), CONCRETE)
	s.box(Vector3(-1.38, -0.18, 0), Vector3(1.38, -0.10, 0.90), CONCRETE)
	for x: float in [-1.0, 1.0]:
		s.bracket(x, 0.16, 0.62, -0.18, 0.52, STONE)
	s.snow(Vector3(-1.45, 0.02, 0.92), Vector3(1.45, 0.07, 0.99))
	_rail(s, BARS, DARK)
	if boarded:
		s.quad(Vector3(-1.36, 0.10, 0.90), Vector3(1.36, 0.10, 0.90), Vector3(1.36, 0.90, 0.90), Vector3(-1.36, 0.90, 0.90), ALL, SHEET)
		for x: float in [-1.36, 1.36]:
			s.quad(Vector3(x, 0.10, 0.0), Vector3(x, 0.10, 0.90), Vector3(x, 0.90, 0.90), Vector3(x, 0.90, 0.0), ALL, SHEET)
		s.box(Vector3(0.5, 0.0, 0.05), Vector3(1.2, 1.5, 0.5), BROWN)
	else:
		# What people keep out there: a cupboard, a pair of skis, a crate.
		s.box(Vector3(-1.3, 0.0, 0.05), Vector3(-0.75, 0.85, 0.5), Color(0.26, 0.20, 0.13))
		s.snow(Vector3(-1.32, 0.85, 0.05), Vector3(-0.73, 0.95, 0.52))
		s.tube(Vector3(1.22, 0.0, 0.5), Vector3(1.05, 1.95, 0.06), 0.025, 3, Color(0.35, 0.09, 0.05))
		s.tube(Vector3(1.32, 0.0, 0.45), Vector3(1.18, 1.95, 0.06), 0.025, 3, Color(0.35, 0.09, 0.05))


## Rails on three sides with a hand rail and the snow on it.
static func _rail(s: Shape, stuff: int, paint: Color) -> void:
	s.quad(Vector3(-1.41, 0, 0.93), Vector3(1.41, 0, 0.93), Vector3(1.41, 1.0, 0.93), Vector3(-1.41, 1.0, 0.93), paint, stuff)
	for x: float in [-1.41, 1.41]:
		s.quad(Vector3(x, 0, 0), Vector3(x, 0, 0.93), Vector3(x, 1.0, 0.93), Vector3(x, 1.0, 0), paint, stuff)
		s.box(Vector3(x - 0.02, 0, 0.91), Vector3(x + 0.02, 1.02, 0.95), paint, IRON)
		s.box(Vector3(x - 0.025, 0.98, 0), Vector3(x + 0.025, 1.02, 0.95), paint, IRON)
		s.snow(Vector3(x - 0.035, 1.02, 0), Vector3(x + 0.035, 1.075, 0.94))
	s.box(Vector3(-1.43, 0.98, 0.905), Vector3(1.43, 1.02, 0.955), paint, IRON)
	s.snow(Vector3(-1.44, 1.02, 0.89), Vector3(1.44, 1.09, 0.97))


static func _stone(s: Shape) -> void:
	s.box(Vector3(-1.52, -0.12, 0), Vector3(1.52, 0.02, 1.05), STONE)
	s.box(Vector3(-1.42, -0.24, 0), Vector3(1.42, -0.12, 0.95), STONE)
	for x: float in [-1.12, 1.12]:
		s.bracket(x, 0.24, 0.78, -0.24, 0.75, STONE)
	for x: float in [-1.36, 0.0, 1.36]:
		s.box(Vector3(x - 0.10, 0.02, 0.80), Vector3(x + 0.10, 0.92, 1.0), ALL, PAINTED)
	for x: float in [-1.36, 1.36]:
		s.quad(Vector3(x, 0.12, 0), Vector3(x, 0.12, 0.90), Vector3(x, 0.84, 0.90), Vector3(x, 0.84, 0), ALL, BALUSTERS)
		s.box(Vector3(x - 0.10, 0.84, 0), Vector3(x + 0.10, 0.95, 1.0), STONE)
		s.snow(Vector3(x - 0.10, 0.95, 0), Vector3(x + 0.10, 1.05, 1.0))
	s.quad(Vector3(-1.32, 0.12, 0.90), Vector3(1.32, 0.12, 0.90), Vector3(1.32, 0.84, 0.90), Vector3(-1.32, 0.84, 0.90), ALL, BALUSTERS)
	s.box(Vector3(-1.46, 0.02, 0.82), Vector3(1.46, 0.12, 1.0), STONE)
	s.box(Vector3(-1.48, 0.84, 0.78), Vector3(1.48, 0.95, 1.03), STONE)
	s.snow(Vector3(-1.48, 0.95, 0.78), Vector3(1.48, 1.07, 1.03))


static func _sheet(s: Shape) -> void:
	s.box(Vector3(-1.45, -0.14, 0), Vector3(1.45, 0.0, 0.92), CONCRETE)
	s.quad(Vector3(-1.42, 0.05, 0.93), Vector3(1.42, 0.05, 0.93), Vector3(1.42, 0.98, 0.93), Vector3(-1.42, 0.98, 0.93), ALL, SHEET)
	for x: float in [-1.42, 1.42]:
		s.quad(Vector3(x, 0.05, 0), Vector3(x, 0.05, 0.93), Vector3(x, 0.98, 0.93), Vector3(x, 0.98, 0), ALL, SHEET)
		s.snow(Vector3(x - 0.04, 1.02, 0), Vector3(x + 0.04, 1.08, 0.94))
	s.box(Vector3(-1.45, 0.98, 0.90), Vector3(1.45, 1.02, 0.96), DARK, IRON)
	s.snow(Vector3(-1.46, 1.02, 0.88), Vector3(1.46, 1.10, 0.98))
	s.box(Vector3(0.55, 0.0, 0.05), Vector3(1.25, 1.75, 0.45), Color(0.24, 0.19, 0.13))
	# Washing lines on their irons.
	for x: float in [-1.35, 1.35]:
		s.tube(Vector3(x, 1.05, 0.93), Vector3(x, 1.18, 1.38), 0.012, 3, DARK, IRON)
	for z: float in [1.12, 1.24, 1.36]:
		s.tube(Vector3(-1.35, 1.05 + (z - 0.93) * 0.29, z), Vector3(1.35, 1.05 + (z - 0.93) * 0.29, z), 0.006, 3, WHITE)


## A balcony its owner has closed in, with a small roof of its own.
static func _glazed(s: Shape, frame: Color, panes: int) -> void:
	s.box(Vector3(-1.48, -0.14, 0), Vector3(1.48, 0.0, 0.96), CONCRETE)
	s.box(Vector3(-1.45, 0.0, 0), Vector3(1.45, 1.0, 0.93), ALL, PAINTED)
	_glazing(s, 1.45, 0.93, 1.0, 2.42, frame, panes)
	s.quad(Vector3(-1.52, 2.42, 1.06), Vector3(1.52, 2.42, 1.06), Vector3(1.52, 2.62, 0.0), Vector3(-1.52, 2.62, 0.0), Color(0.2, 0.2, 0.2), IRON)
	s.box(Vector3(-1.52, 2.40, 0), Vector3(1.52, 2.46, 1.06), frame)
	s.snow(Vector3(-1.52, 2.46, 0), Vector3(1.52, 2.66, 1.06))


static func _glazing(s: Shape, half: float, deep: float, low: float, high: float, frame: Color, panes: int) -> void:
	s.quad(Vector3(-half, low, deep - 0.03), Vector3(half, low, deep - 0.03), Vector3(half, high, deep - 0.03), Vector3(-half, high, deep - 0.03), ALL, GLASS)
	for side: float in [-1.0, 1.0]:
		var x := side * (half - 0.03)
		s.quad(Vector3(x, low, 0), Vector3(x, low, deep), Vector3(x, high, deep), Vector3(x, high, 0), ALL, GLASS)
		s.box(Vector3(x - 0.035, low, deep * 0.5 - 0.03), Vector3(x + 0.035, high, deep * 0.5 + 0.03), frame)
		s.box(Vector3(x - 0.04, low, 0), Vector3(x + 0.04, low + 0.06, deep), frame)
	for k in panes + 1:
		var x := lerpf(-half + 0.03, half - 0.03, float(k) / panes)
		s.box(Vector3(x - 0.03, low, deep - 0.05), Vector3(x + 0.03, high, deep + 0.015), frame)
	s.box(Vector3(-half, low, deep - 0.05), Vector3(half, low + 0.06, deep + 0.02), frame)
	s.box(Vector3(-half, high - 0.06, deep - 0.05), Vector3(half, high, deep + 0.015), frame)
	if panes > 3:
		s.box(Vector3(-half, high - 0.42, deep - 0.05), Vector3(half, high - 0.38, deep + 0.012), frame)


## One storey of a column of loggias in a panel house, 3.2 x 2.8 m.
static func _loggia(s: Shape) -> void:
	for x: float in [-1.53, 1.53]:
		s.box(Vector3(x - 0.07, -0.02, 0), Vector3(x + 0.07, 2.79, 1.0), Color(0.46, 0.46, 0.45))
	s.box(Vector3(-1.6, -0.10, 0), Vector3(1.6, 0.10, 1.03), Color(0.40, 0.40, 0.39))
	s.quad(Vector3(-1.46, 0.10, 0.97), Vector3(1.46, 0.10, 0.97), Vector3(1.46, 1.02, 0.97), Vector3(-1.46, 1.02, 0.97), ALL, PAINTED)
	s.quad(Vector3(-1.46, 1.02, 0.93), Vector3(1.46, 1.02, 0.93), Vector3(1.46, 2.70, 0.93), Vector3(-1.46, 2.70, 0.93), ALL, GLASS)
	for x: float in [-1.42, -0.5, 0.5, 1.42]:
		s.box(Vector3(x - 0.035, 1.02, 0.92), Vector3(x + 0.035, 2.70, 0.975), WHITE)
	for y: float in [1.02, 2.60]:
		s.box(Vector3(-1.46, y, 0.92), Vector3(1.46, y + 0.07, 0.985), WHITE)
	s.snow(Vector3(-1.46, 1.08, 0.96), Vector3(1.46, 1.12, 1.03))


## The way into a house from its yard: steps, an iron door with its intercom, a lamp under a small roof.
static func _door_yard(s: Shape) -> void:
	var grey := Color(0.25, 0.245, 0.235)
	s.box(Vector3(-1.35, 0, 0), Vector3(1.35, 0.45, 1.5), grey)
	s.box(Vector3(-1.35, 0, 1.5), Vector3(1.35, 0.30, 1.82), grey)
	s.box(Vector3(-1.35, 0, 1.82), Vector3(1.35, 0.15, 2.14), grey)
	for x: float in [-1.2, 1.0]:
		s.snow(Vector3(x - 0.15, 0.45, 0.1), Vector3(x + 0.35, 0.54, 1.45))
	# The door in its frame, one leaf wide and one narrow.
	s.box(Vector3(-0.85, 0.45, 0), Vector3(0.85, 2.78, 0.05), Color(0.38, 0.36, 0.33))
	s.box(Vector3(-0.74, 0.47, 0), Vector3(0.24, 2.62, 0.09), ALL, PAINTED)
	s.box(Vector3(0.27, 0.47, 0), Vector3(0.74, 2.62, 0.09), ALL, PAINTED)
	s.quad(Vector3(-0.42, 1.65, 0.095), Vector3(-0.10, 1.65, 0.095), Vector3(-0.10, 2.25, 0.095), Vector3(-0.42, 2.25, 0.095), ALL, WINDOW)
	s.box(Vector3(0.12, 1.25, 0.09), Vector3(0.17, 1.65, 0.14), Color(0.45, 0.45, 0.46), IRON)
	s.box(Vector3(0.95, 1.62, 0), Vector3(1.09, 1.92, 0.05), Color(0.35, 0.36, 0.37), IRON)
	s.box(Vector3(0.99, 1.84, 0.05), Vector3(1.05, 1.865, 0.055), Color(0.05, 0.45, 0.9), GLOW)
	# Notices.
	s.box(Vector3(-1.42, 1.45, 0), Vector3(-0.95, 2.05, 0.03), Color(0.30, 0.31, 0.32), IRON)
	for k in 3:
		s.box(Vector3(-1.38 + 0.14 * k, 1.52 + 0.09 * (k % 2), 0.03), Vector3(-1.27 + 0.14 * k, 1.80 + 0.07 * k, 0.035), Color(0.62, 0.61, 0.55))
	# The roof over it on two posts, with a lamp below.
	s.box(Vector3(-1.5, 2.95, 0), Vector3(1.5, 3.09, 1.7), Color(0.34, 0.33, 0.31))
	s.snow(Vector3(-1.5, 3.09, 0), Vector3(1.5, 3.33, 1.7))
	for x: float in [-1.32, 1.32]:
		s.tube(Vector3(x, 0.45, 1.42), Vector3(x, 2.95, 1.42), 0.045, 6, Color(0.16, 0.17, 0.18), IRON)
		s.tube(Vector3(x, 1.32, 1.42), Vector3(x, 0.95, 2.12), 0.022, 5, Color(0.16, 0.17, 0.18), IRON)
		s.tube(Vector3(x, 0.98, 2.10), Vector3(x, 0.0, 2.10), 0.022, 5, Color(0.16, 0.17, 0.18), IRON)
	s.box(Vector3(-0.17, 2.84, 0.12), Vector3(0.17, 2.94, 0.30), Color(1.0, 0.80, 0.52), GLOW)
	for k in 5:
		s.tube(Vector3(-1.1 + 0.5 * k, 2.97, 1.68), Vector3(-1.1 + 0.5 * k, 2.70 - 0.09 * ((k * 7) % 4), 1.68), 0.022, 3, ALL, ICE, 0.002)


## A tall wooden street door in a stone portal.
static func _door_grand(s: Shape) -> void:
	s.box(Vector3(-1.25, 0, 0), Vector3(1.25, 0.16, 0.75), Color(0.27, 0.26, 0.245))
	for x: float in [-1.12, 1.12]:
		s.box(Vector3(x - 0.19, 0.0, 0), Vector3(x + 0.19, 3.15, 0.22), STONE)
		s.box(Vector3(x - 0.23, 0.0, 0), Vector3(x + 0.23, 0.35, 0.27), STONE)
	s.box(Vector3(-1.38, 3.15, 0), Vector3(1.38, 3.50, 0.26), STONE)
	s.box(Vector3(-1.52, 3.50, 0), Vector3(1.52, 3.62, 0.46), STONE)
	s.snow(Vector3(-1.52, 3.62, 0), Vector3(1.52, 3.76, 0.46))
	s.box(Vector3(-0.93, 0.16, 0), Vector3(0.93, 3.15, 0.03), BROWN)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.44
		s.box(Vector3(x - 0.42, 0.18, 0), Vector3(x + 0.42, 2.42, 0.10), BROWN)
		s.box(Vector3(x - 0.28, 0.35, 0.10), Vector3(x + 0.28, 1.15, 0.125), BROWN * 0.75)
		s.quad(Vector3(x - 0.27, 1.35, 0.105), Vector3(x + 0.27, 1.35, 0.105), Vector3(x + 0.27, 2.25, 0.105), Vector3(x - 0.27, 2.25, 0.105), ALL, WINDOW)
		s.box(Vector3(side * 0.07 - 0.02, 1.05, 0.10), Vector3(side * 0.07 + 0.02, 1.45, 0.16), Color(0.45, 0.33, 0.12), IRON)
	s.quad(Vector3(-0.86, 2.52, 0.05), Vector3(0.86, 2.52, 0.05), Vector3(0.86, 3.08, 0.05), Vector3(-0.86, 3.08, 0.05), ALL, WINDOW)


## Iron doors of a garage or a store room.
static func _gate(s: Shape) -> void:
	s.box(Vector3(-1.4, 0, 0), Vector3(1.4, 2.6, 0.06), DARK * 2.0, IRON)
	for side: float in [-1.0, 1.0]:
		s.quad(Vector3(side * 0.67 - 0.64, 0.06, 0.09), Vector3(side * 0.67 + 0.64, 0.06, 0.09), Vector3(side * 0.67 + 0.64, 2.52, 0.09), Vector3(side * 0.67 - 0.64, 2.52, 0.09), ALL, PAINTED)
		s.tube(Vector3(side * 0.67 - 0.6, 0.1, 0.10), Vector3(side * 0.67 + 0.6, 2.48, 0.10), 0.02, 3, DARK, IRON)
	s.snow(Vector3(-1.4, 0, 0.09), Vector3(1.4, 0.12, 0.42))


static func _icicles(s: Shape) -> void:
	for k in 13:
		var x := -1.0 + k * 0.165 + 0.05 * sin(k * 5.1)
		var long := 0.16 + 0.42 * absf(sin(k * 2.3)) * absf(cos(k * 0.9))
		s.tube(Vector3(x, 0, 0), Vector3(x + 0.01, -long, 0), 0.026, 3, ALL, ICE, 0.002)


## A golden five-pointed star, 1 m from its middle to a point.
static func _star(s: Shape) -> void:
	var gold := Color(1.0, 0.55, 0.13)
	for k in 10:
		var a := Vector3(sin(TAU * k / 10.0), cos(TAU * k / 10.0), 0) * (1.0 if k % 2 == 0 else 0.42)
		var b := Vector3(sin(TAU * (k + 1) / 10.0), cos(TAU * (k + 1) / 10.0), 0) * (1.0 if k % 2 else 0.42)
		var mid := Vector3(0, 0, 0.30)
		s.quad(mid, b + Vector3(0, 0, 0.12), (a + b) * 0.5 + Vector3(0, 0, 0.12), a + Vector3(0, 0, 0.12), gold * (0.34 if k % 2 else 0.20), GLOW)
		s.tube(a + Vector3(0, 0, 0.14), b + Vector3(0, 0, 0.14), 0.035, 4, Color(1.0, 0.62, 0.20), GLOW)


## A pointed roof over a corner of a tower, 1 x 1 m and 1 m high, to be scaled.
static func _cap(s: Shape) -> void:
	var low := 0.60
	s.box(Vector3(-0.56, -0.05, -0.56), Vector3(0.56, 0.04, 0.56), ALL, PAINTED)
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		s.quad(turn * Vector3(-0.54, 0.04, 0.54), turn * Vector3(0.54, 0.04, 0.54), turn * Vector3(0.30, low, 0.30), turn * Vector3(-0.30, low, 0.30), ALL, PAINTED)
		s.quad(turn * Vector3(-0.30, low, 0.30), turn * Vector3(0.30, low, 0.30), turn * Vector3(0.005, 1.0, 0.0), turn * Vector3(-0.005, 1.0, 0.0), ALL, PAINTED)
		s.quad(turn * Vector3(-0.57, 0.04, 0.57), turn * Vector3(0.57, 0.04, 0.57), turn * Vector3(0.49, 0.17, 0.49), turn * Vector3(-0.49, 0.17, 0.49), ALL, SNOW)


## One field of scaffolding: 2.5 m wide, 2 m high, 1.1 m deep.
static func _scaffold(s: Shape) -> void:
	var steel := Color(0.19, 0.17, 0.15)
	for z: float in [0.25, 1.25]:
		s.tube(Vector3(-1.25, 0, z), Vector3(-1.25, 2.0, z), 0.026, 4, steel, IRON)
		s.tube(Vector3(-1.25, 1.95, z), Vector3(1.25, 1.95, z), 0.024, 4, steel, IRON)
	s.tube(Vector3(-1.25, 1.0, 1.25), Vector3(1.25, 1.0, 1.25), 0.020, 4, steel, IRON)
	s.tube(Vector3(-1.25, 0.0, 1.27), Vector3(1.25, 1.95, 1.27), 0.020, 4, steel, IRON)
	s.tube(Vector3(-1.25, 1.95, 0.25), Vector3(-1.25, 1.95, 1.25), 0.022, 4, steel, IRON)
	s.box(Vector3(-1.25, 1.97, 0.30), Vector3(1.25, 2.01, 1.15), Color(0.21, 0.155, 0.10))
	s.snow(Vector3(-1.25, 2.01, 0.55), Vector3(1.25, 2.07, 1.15))


static func _small(s: Shape, what: String) -> void:
	match what:
		"ac":
			s.box(Vector3(-0.40, 0, 0.09), Vector3(0.40, 0.55, 0.38), Color(0.50, 0.50, 0.49), FAN)
			for x: float in [-0.28, 0.28]:
				s.box(Vector3(x - 0.02, -0.05, 0), Vector3(x + 0.02, 0.0, 0.40), DARK, IRON)
			s.snow(Vector3(-0.40, 0.55, 0.09), Vector3(0.40, 0.68, 0.38))
			s.tube(Vector3(0.36, 0.1, 0.1), Vector3(0.5, 0.45, 0.02), 0.02, 3, WHITE)
		"dish":
			for k in 12:
				var a := Vector3(cos(TAU * k / 12.0) * 0.36, sin(TAU * k / 12.0) * 0.40, 0.06)
				var b := Vector3(cos(TAU * (k + 1) / 12.0) * 0.36, sin(TAU * (k + 1) / 12.0) * 0.40, 0.06)
				s.quad(Vector3(0, 0, -0.03), a, (a + b) * 0.5, b, Color(0.44, 0.44, 0.43), PLAIN)
			var turn := Transform3D(Basis(Vector3.RIGHT, -0.35) * Basis(Vector3.UP, 0.5), Vector3(0, 0.1, 0.38))
			for i in s.points.size():
				s.points[i] = turn * s.points[i]
				s.normals[i] = turn.basis * s.normals[i]
			s.tube(turn * Vector3(0, -0.36, 0.0), turn * Vector3(0, -0.05, 0.42), 0.015, 3, DARK, IRON)
			s.box(turn * Vector3(0, -0.05, 0.42) - Vector3.ONE * 0.04, turn * Vector3(0, -0.05, 0.42) + Vector3.ONE * 0.04, WHITE)
			s.tube(Vector3(0, -0.1, 0), Vector3(0, 0.05, 0.34), 0.025, 4, DARK, IRON)
		"guard":
			s.quad(Vector3(-0.8, 0, 0.09), Vector3(0.8, 0, 0.09), Vector3(0.8, 1.75, 0.09), Vector3(-0.8, 1.75, 0.09), ALL, GUARD)
		"sill":
			s.box(Vector3(-0.86, -0.04, 0), Vector3(0.86, 0.0, 0.15), Color(0.34, 0.34, 0.33), IRON)
			s.snow(Vector3(-0.85, 0.0, -0.02), Vector3(0.85, 0.085, 0.15))
		"pipe":
			s.tube(Vector3(0, 0, 0.13), Vector3(0, 1, 0.13), 0.065, 6, ALL, PAINTED)
		"pipe_foot":
			s.tube(Vector3(0, 0.62, 0.13), Vector3(0, 0.34, 0.13), 0.066, 6, ALL, PAINTED)
			s.tube(Vector3(0, 0.36, 0.12), Vector3(0, 0.17, 0.36), 0.066, 6, ALL, PAINTED)
			s.tube(Vector3(0, 0.21, 0.34), Vector3(0.01, 0.0, 0.40), 0.055, 5, ALL, ICE, 0.10)
			s.box(Vector3(-0.34, 0, 0.12), Vector3(0.30, 0.055, 1.15), ALL, ICE, 0.05)
			s.box(Vector3(-0.22, 0.05, 0.22), Vector3(0.18, 0.12, 0.72), ALL, ICE, 0.07)
		"pipe_head":
			s.tube(Vector3(0, 0.0, 0.16), Vector3(0, 0.32, 0.20), 0.07, 6, ALL, PAINTED, 0.19)
			s.tube(Vector3(0, 0.32, 0.20), Vector3(0, 0.42, 0.20), 0.19, 6, ALL, PAINTED)
			s.snow(Vector3(-0.17, 0.42, 0.04), Vector3(0.17, 0.52, 0.36))
		"bar":
			s.tube(Vector3(-0.5, 0, 0.10), Vector3(0.5, 0, 0.10), 0.028, 5, ALL, PAINTED)
		"cable":
			for k in 8:
				var x := -0.5 + k / 8.0
				s.tube(Vector3(x, 0.4 * (x * x - 0.25), 0.05), Vector3(x + 0.125, 0.4 * ((x + 0.125) * (x + 0.125) - 0.25), 0.05), 0.016, 3, DARK * 0.5, IRON)
		"chimney":
			s.box(Vector3(-0.65, -0.5, -0.32), Vector3(0.65, 1.35, 0.32), ALL, BRICKS)
			s.box(Vector3(-0.73, 1.35, -0.40), Vector3(0.73, 1.45, 0.40), STONE)
			s.snow(Vector3(-0.72, 1.45, -0.39), Vector3(0.72, 1.62, 0.39))
			for x: float in [-0.35, 0.05, 0.4]:
				s.tube(Vector3(x, 1.5, 0), Vector3(x, 1.95, 0), 0.10, 6, Color(0.22, 0.13, 0.09))
		"vent":
			s.tube(Vector3(0, -0.4, 0), Vector3(0, 0.9, 0), 0.20, 7, Color(0.28, 0.28, 0.28))
			s.tube(Vector3(0, 0.98, 0), Vector3(0, 1.18, 0), 0.34, 7, ALL, SNOW, 0.06)
		"antenna":
			s.tube(Vector3(0, -0.4, 0), Vector3(0, 3.2, 0), 0.025, 4, DARK, IRON)
			for k in 5:
				s.tube(Vector3(-0.45 + 0.04 * k, 3.1 - 0.02 * k, -0.5 + 0.25 * k), Vector3(0.45 - 0.04 * k, 3.1 - 0.02 * k, -0.5 + 0.25 * k), 0.010, 3, DARK, IRON)
			s.tube(Vector3(0, 3.06, -0.6), Vector3(0, 3.06, 0.6), 0.014, 3, DARK, IRON)
		"hut":
			s.box(Vector3(-2.6, -0.5, -1.8), Vector3(2.6, 2.7, 1.8), ALL, PAINTED)
			s.box(Vector3(-2.8, 2.7, -2.0), Vector3(2.8, 2.85, 2.0), CONCRETE)
			s.snow(Vector3(-2.8, 2.85, -2.0), Vector3(2.8, 3.10, 2.0))
			s.box(Vector3(-0.5, 0, 1.8), Vector3(0.45, 2.0, 1.84), DARK * 3.0, IRON)
		"net":
			s.quad(Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0), ALL, NET)
		"board":
			s.box(Vector3(-0.5, -0.31, 0), Vector3(0.5, 0.31, 0.19), Color(0.06, 0.06, 0.065), IRON)
			s.quad(Vector3(-0.49, -0.28, 0.195), Vector3(0.49, -0.28, 0.195), Vector3(0.49, 0.28, 0.195), Vector3(-0.49, 0.28, 0.195), Color(0.16, 0.16, 0.16), GLOW_PAINT)
			s.snow(Vector3(-0.5, 0.31, 0), Vector3(0.5, 0.39, 0.19))
		"awning":
			for k in 8:
				var x := -1.4 + 0.35 * k
				var paint := ALL if k % 2 else Color(0.7, 0.7, 0.68)
				s.quad(Vector3(x, 2.75, 1.1), Vector3(x + 0.35, 2.75, 1.1), Vector3(x + 0.35, 3.30, 0.04), Vector3(x, 3.30, 0.04), paint, PAINTED)
				s.quad(Vector3(x, 2.52, 1.1), Vector3(x + 0.35, 2.52, 1.1), Vector3(x + 0.35, 2.75, 1.1), Vector3(x, 2.75, 1.1), paint, PAINTED)
			s.quad(Vector3(-1.38, 2.98, 0.70), Vector3(1.38, 2.98, 0.70), Vector3(1.36, 3.40, 0.02), Vector3(-1.36, 3.40, 0.02), ALL, SNOW)
