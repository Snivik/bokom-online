class_name PropCourt
extends RefCounted
## Things of a yard between tall houses: doors with round lamps beside them, a
## playground, painted tyres, what keeps strangers from parking. KitProps puts them
## in their places; the front of each looks along +Z.

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const IRON := Color(0.10, 0.10, 0.105, 0.26)
const GRANITE := Color(0.22, 0.205, 0.20, 0.30)
const STEP := Color(0.42, 0.40, 0.39, 0.35)
const CONCRETE := Color(0.52, 0.51, 0.49, 0.45)
const WHITE := Color(0.80, 0.80, 0.78, 0.35)
const RED := Color(0.72, 0.07, 0.05, 0.25)
const GREEN := Color(0.12, 0.46, 0.16, 0.25)
const YELLOW := Color(0.92, 0.66, 0.07, 0.25)
const BLUE := Color(0.08, 0.28, 0.66, 0.25)
const TEAL := Color(0.05, 0.50, 0.50, 0.25)
const ORANGE := Color(0.90, 0.33, 0.04, 0.25)
const WOOD := Color(0.45, 0.29, 0.17, 0.36)
const THUJA := Color(0.055, 0.105, 0.05, 0.48)
const RUBBER := Color(0.035, 0.035, 0.037, 0.45)
const WARM := Color(1.0, 0.80, 0.54)
const PALE := Color(1.0, 0.93, 0.82)
const IN := 0.26 # metres a glazed door stands in front of the wall
const RAILS: Array[Color] = [YELLOW, GREEN, BLUE, RED]

var picture: PropPrint


func _init(on: PropPrint) -> void:
	picture = on


func kinds() -> Dictionary:
	return {"arched_porch": arched_porch, "office_door": office_door, "globe_lamp": globe_lamp, "thuja": thuja, "shrub": shrub, "trough": trough, "tyres": tyres,
		"half_ball": half_ball, "striped_post": striped_post, "low_boom": low_boom, "yard_boom": yard_boom, "hatching": hatching, "trailer": trailer,
		"hut_front": hut_front, "colour_rail": colour_rail, "slide_tower": slide_tower, "play_house": play_house, "swing_boat": swing_boat, "climbing_arch": climbing_arch,
		"wall_pipe": wall_pipe, "wicket": wicket}


# --- Lamps ----------------------------------------------------------------------------

## A round lamp of milk glass.
func _globe(s: PropShape, centre: Vector3, light := 5.0) -> void:
	var outline := []
	for k in 9:
		var a := PI * k / 8.0
		outline.append_array([maxf(sin(a) * 0.17, 0.001), -cos(a) * 0.17])
	s.lathe(outline, PropShape.lit(PALE, 5.0), 12, centre, true)
	s.halo(centre, PALE, 2.0, 0.42)
	if light > 0.0:
		s.light(centre + Vector3(0, -0.1, 0.25), PALE, light, 9.0)


func globe_lamp(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 170.0
	s.lathe([0.13, 0.0, 0.13, 0.05, 0.045, 0.09, 0.04, 2.35, 0.09, 2.37, 0.09, 2.44, 0.001, 2.45], IRON, 8)
	_globe(s, Vector3(0, 2.6, 0))
	s.cap(0.13, Vector3(0, 2.74, 0), 0.07, 8)
	return s


## Little lamps along a line, each a colour of its own if `colours` has several.
func _fairy(s: PropShape, path: PackedVector3Array, colours: Array, apart := 0.16) -> void:
	var before := 0.0
	var count := 0
	for i in range(1, path.size()):
		var long := path[i].distance_to(path[i - 1])
		var u := before
		while u < long:
			var at := path[i - 1].lerp(path[i], u / long) + Vector3(0, -0.02 * (count % 3), 0.02 * (count % 2))
			s.box(Vector3.ONE * 0.032, at, PropShape.lit(colours[count % colours.size()], 7.0))
			count += 1
			u += apart
		before = u - long


# --- Ways in --------------------------------------------------------------------------

## What is to be seen through a glazed door: a lamp under the ceiling, a floor, the doors of a lift
## or a counter, a board with notices. All of it stands in front of the wall and its window sills.
func _hall(s: PropShape, size: Vector2, floor_at: float, counter := false) -> void:
	var see := func(x: float, y: float, wide: float, high: float, colour: Color, glow: float) -> void:
		s.box(Vector3(wide, high, 0.012), Vector3(x, floor_at + y, IN + 0.008 + 0.006 * high / size.y), PropShape.lit(colour, glow))
	s.box(Vector3(size.x, size.y, IN), Vector3(0, floor_at + size.y * 0.5, IN * 0.5), PropShape.lit(WARM, 0.42))
	see.call(0.0, size.y * 0.90, size.x * 0.98, size.y * 0.18, Color(1.0, 0.86, 0.66), 0.75)
	see.call(size.x * 0.05, size.y * 0.93, size.x * 0.34, 0.07, Color(1.0, 0.95, 0.86), 4.0)
	see.call(0.0, size.y * 0.08, size.x * 0.98, size.y * 0.15, Color(0.42, 0.24, 0.13), 0.30)
	if counter:
		see.call(-size.x * 0.16, size.y * 0.27, size.x * 0.56, size.y * 0.24, Color(0.75, 0.42, 0.20), 0.30)
		see.call(size.x * 0.27, size.y * 0.55, size.x * 0.22, size.y * 0.22, Color(0.45, 0.62, 0.78), 0.45)
	else:
		see.call(-size.x * 0.30, size.y * 0.44, size.x * 0.20, size.y * 0.58, Color(0.60, 0.62, 0.62), 0.34) # the lift
		see.call(-size.x * 0.30, size.y * 0.44, 0.015, size.y * 0.58, Color(0.2, 0.2, 0.2), 0.05)
		see.call(size.x * 0.31, size.y * 0.52, size.x * 0.20, size.y * 0.24, Color(0.35, 0.50, 0.70), 0.35) # letter boxes
		see.call(size.x * 0.11, size.y * 0.54, size.x * 0.09, size.y * 0.16, Color(0.95, 0.95, 0.90), 0.5)


## The yard entrance of the round tower: a glass barrel roof between flat white pillars, hung with
## fir and silver balls, light from the hall, a railing along the ramp.
func arched_porch(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 260.0
	for k in 3:
		s.box(Vector3(5.4 + k * 0.6, 0.15, 2.5 + k * 0.35), Vector3(0, 0.375 - k * 0.15, 1.25 + k * 0.17), STEP, 0.01)
	const FLOOR := 0.45
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(0.62, 4.6, 0.44), Vector3(side * 2.15, FLOOR + 2.3, 0.22), WHITE, 0.02)
		s.box(Vector3(0.78, 0.22, 0.46), Vector3(side * 2.15, FLOOR + 4.7, 0.2), WHITE, 0.02)
		s.box(Vector3(0.16, 2.75, 0.16), Vector3(side * 1.72, FLOOR + 1.37, 2.15), ZINC, 0.02)
	# The hall behind the doors.
	_hall(s, Vector2(3.3, 2.72), FLOOR)
	for x: float in [-1.65, -0.86, 0.0, 0.86, 1.65]:
		s.box(Vector3(0.09, 2.75, 0.09), Vector3(x, FLOOR + 1.37, IN + 0.08), IRON, 0.01)
	for y: float in [0.05, 2.2, 2.75]:
		s.box(Vector3(3.4, 0.09, 0.09), Vector3(0, FLOOR + y, IN + 0.08), IRON, 0.01)
	for x: float in [-0.12, 0.12]:
		s.bar(Vector3(x, FLOOR + 0.9, IN + 0.16), Vector3(x, FLOOR + 1.5, IN + 0.16), 0.035, ZINC)
	s.glass(Vector2(3.3, 2.7), Vector3(0, FLOOR + 1.36, IN + 0.11))
	# Barrel roof: grey ribs, sheet between them, a fan of bars in the front.
	const HIGH := 2.78
	const R := 1.86
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	var over := [PackedVector3Array(), PackedVector3Array()]
	for k in 15:
		var a := PI * (1.0 - k / 14.0)
		var p := Vector3(cos(a) * R, FLOOR + HIGH + sin(a) * R * 0.82, 0)
		back.append(p + Vector3(0, 0, 0.1))
		front.append(p + Vector3(0, 0, 2.3))
		if k > 3 and k < 11:
			var up := 0.05 + 0.10 * sin((k - 4) / 6.0 * PI)
			over[0].append(p + Vector3(0, up, 0.1))
			over[1].append(p + Vector3(0, up, 2.25))
	s.skin([back, front], Color(0.36, 0.38, 0.40, 0.18))
	var under := [front.duplicate(), back.duplicate()]
	s.skin(under, Color(0.36, 0.38, 0.40, 0.18))
	s.skin(over, PropShape.SNOW)
	for row: PackedVector3Array in [front, back]:
		s.tube(row, [0.055], ZINC, 6)
	s.bar(front[0], front[-1], 0.09, ZINC)
	for side: int in [0, -1]:
		s.bar(back[side], front[side], 0.09, ZINC)
	var hub := Vector3(0, FLOOR + HIGH, 2.3)
	for k: int in [3, 5, 7, 9, 11]:
		s.bar(hub, front[k], 0.035, ZINC)
	s.light(Vector3(0, FLOOR + 2.4, 1.9), WARM, 9.0, 10.0)
	# Fir garland round the arch, balls and little lamps in it.
	var garland := PackedVector3Array()
	for p in front:
		garland.append(p + Vector3(0, 0.03, 0.10))
	s.snow = 0.2
	s.tube(garland, [0.10], THUJA, 6)
	s.snow = 0.45
	_fairy(s, garland, [Color(1.0, 0.72, 0.34)], 0.13)
	s.metal = 0.7
	for k: int in [1, 3, 5, 7, 9, 11, 13]:
		var c := garland[k] + Vector3(0, -0.12, 0.08)
		s.lathe([0.001, -0.10, 0.07, -0.07, 0.10, 0.0, 0.07, 0.07, 0.001, 0.10], [Color(0.75, 0.76, 0.78, 0.10), Color(0.60, 0.05, 0.05, 0.10)][k / 2 % 2], 10, c, true)
	s.metal = 0.0
	for side: float in [-1.0, 1.0]:
		s.moved(Transform3D(Basis.IDENTITY, Vector3(side * 3.1, 0, 2.5)), func() -> void:
			s.lathe([0.12, 0.0, 0.12, 0.05, 0.045, 0.09, 0.04, 2.1, 0.09, 2.12, 0.09, 2.19, 0.001, 2.2], IRON, 8)
			_globe(s, Vector3(0, 2.35, 0)))
	# Ramp with its railing, to the left as you come out.
	s.box(Vector3(4.2, 0.24, 1.2), Vector3(5.1, 0.08, 0.95), STEP)
	for z: float in [0.42, 1.5]:
		_railing(s, Vector3(3.2, 0.2, z), Vector3(7.0, 0.05, z), 0.95)
	return s


func _railing(s: PropShape, from: Vector3, to: Vector3, high: float, colour := ZINC) -> void:
	var up := Vector3(0, high, 0)
	s.tube([from + up, to + up], [0.028], colour, 6)
	s.tube([from + up * 0.55, to + up * 0.55], [0.018], colour, 5)
	var count := maxi(1, roundi(from.distance_to(to) / 1.2))
	for k in count + 1:
		var foot := from.lerp(to, float(k) / count)
		s.tube([foot, foot + up], [0.024], colour, 6)


## An office on the ground floor: steps, a railing, a glazed door, round lamps on the wall.
## `text` on a lit board over it, `tone` its colour, `fairy` coloured lamps round the door;
## `beside`: where there is no room in front the steps go down along the wall.
func office_door(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 200.0
	const FLOOR := 0.6
	var beside: bool = o.get("beside", false)
	for k in 4:
		if beside:
			s.box(Vector3(2.8 + k * 0.32, 0.15, 1.2), Vector3(k * 0.16, FLOOR - 0.075 - k * 0.15, 0.6), STEP, 0.01)
		else:
			s.box(Vector3(2.6, 0.15, 1.5 + k * 0.32), Vector3(0, FLOOR - 0.075 - k * 0.15, 0.75 + k * 0.16), STEP, 0.01)
	if beside:
		_railing(s, Vector3(-1.35, FLOOR, 1.14), Vector3(1.35, FLOOR, 1.14), 0.95)
		_railing(s, Vector3(-1.35, FLOOR, 0.1), Vector3(-1.35, FLOOR, 1.14), 0.95)
		s.tube([Vector3(1.35, FLOOR + 0.95, 1.14), Vector3(2.45, 0.95, 1.14), Vector3(2.5, 0.0, 1.14)], [0.028], ZINC, 6)
	for side: float in [-1.0, 1.0]:
		if not beside:
			_railing(s, Vector3(side * 1.22, FLOOR, 0.1), Vector3(side * 1.22, FLOOR, 1.4), 0.95)
			s.tube([Vector3(side * 1.22, FLOOR + 0.95, 1.4), Vector3(side * 1.22, 0.95, 2.35), Vector3(side * 1.22, 0.0, 2.42)], [0.028], ZINC, 6)
		s.box(Vector3(0.30, 2.9, 0.40), Vector3(side * 0.98, FLOOR + 1.45, 0.20), WHITE, 0.01)
		s.bar(Vector3(side * 1.62, FLOOR + 1.95, 0.0), Vector3(side * 1.62, FLOOR + 1.95, 0.24), 0.05, IRON)
		_globe(s, Vector3(side * 1.62, FLOOR + 2.16, 0.26), 4.0 if side > 0.0 else 0.0)
	_hall(s, Vector2(1.6, 2.25), FLOOR, true)
	for x: float in [-0.78, 0.0, 0.78]:
		s.box(Vector3(0.08, 2.3, 0.08), Vector3(x, FLOOR + 1.15, IN + 0.06), IRON, 0.01)
	for y: float in [0.2, 2.25]:
		s.box(Vector3(1.6, 0.32 if y < 1.0 else 0.09, 0.07), Vector3(0, FLOOR + y, IN + 0.06), IRON, 0.01)
	s.box(Vector3(0.04, 0.5, 0.04), Vector3(-0.12, FLOOR + 1.15, IN + 0.12), ZINC)
	s.box(Vector3(5.2, 0.72, 0.42), Vector3(0, FLOOR + 3.0, 0.21), WHITE, 0.02)
	s.drift(Vector2(5.1, 0.4), Vector3(0, FLOOR + 3.36, 0.21), 0.10)
	if o.has("text"):
		var text: String = o.text
		var tone: Color = Color(o.tone[0], o.tone[1], o.tone[2]) if o.has("tone") else Color(1, 1, 1)
		var size := Vector2(minf(text.length() * 0.36 + 0.4, 5.0), 0.5)
		var cell := picture.cell("over a door %s %s" % [text, tone], size * 128.0, func(pen: PropPrint, room: Vector2) -> void:
			pen.draw_rect(Rect2(Vector2.ZERO, room), Color(0.10, 0.11, 0.13))
			pen.write(text, Vector2(room.x * 0.5, room.y * 0.80), room.y * 0.78, tone, 0.5, room.x * 0.94, true))
		s.face(cell, size, Vector3(0, FLOOR + 3.0, 0.43), 1.6)
		s.light(Vector3(0, FLOOR + 2.8, 1.2), tone, 3.5, 7.0)
	if o.get("fairy", false):
		_fairy(s, [Vector3(-0.86, FLOOR, 0.42), Vector3(-0.86, FLOOR + 2.5, 0.42), Vector3(0.86, FLOOR + 2.5, 0.42), Vector3(0.86, FLOOR, 0.42)], [Color(1.0, 0.15, 0.08), Color(1.0, 0.68, 0.10), Color(0.12, 0.9, 0.25), Color(0.15, 0.4, 1.0)], 0.14)
	return s


## Blue iron doors of a transformer house, with its warning triangles.
func hut_front(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 140.0
	const PANEL := Color(0.10, 0.24, 0.50, 0.30)
	for x: float in [-1.6, 0.55]:
		s.box(Vector3(2.0, 2.3, 0.06), Vector3(x, 1.4, 0.03), PANEL, 0.01)
		s.box(Vector3(0.03, 2.3, 0.07), Vector3(x, 1.4, 0.035), IRON)
		s.box(Vector3(0.22, 0.05, 0.05), Vector3(x + 0.18, 1.35, 0.08), ZINC)
		var cell := picture.cell("high voltage", Vector2(96, 96), func(pen: PropPrint, size: Vector2) -> void:
			pen.draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5, 2), Vector2(size.x - 2, size.y - 6), Vector2(2, size.y - 6)]), Color(0.03, 0.03, 0.03))
			pen.draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5, 14), Vector2(size.x - 13, size.y - 12), Vector2(13, size.y - 12)]), Color(0.95, 0.75, 0.05))
			pen.draw_colored_polygon(PackedVector2Array([Vector2(54, 28), Vector2(38, 62), Vector2(50, 60), Vector2(44, 82), Vector2(62, 52), Vector2(50, 54)]), Color(0.03, 0.03, 0.03)))
		s.face(cell, Vector2(0.34, 0.34), Vector3(x - 0.5, 1.8, 0.075))
	s.box(Vector3(1.0, 1.5, 0.45), Vector3(2.3, 0.85, 0.25), Color(0.13, 0.32, 0.60, 0.3), 0.02)
	s.drift(Vector2(1.0, 0.45), Vector3(2.3, 1.6, 0.25), 0.12)
	for k in 2:
		s.box(Vector3(2.4, 0.2, 0.5 + k * 0.3), Vector3(-1.6, 0.2 - k * 0.15, 0.25 + k * 0.15), CONCRETE, 0.01)
	return s


## A door in an iron fence, with notices on it.
func wicket(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 110.0
	for x: float in [-0.62, 0.62]:
		s.box(Vector3(0.10, 2.3, 0.10), Vector3(x, 1.15, 0), IRON, 0.01)
	for y: float in [0.15, 1.1, 2.0]:
		s.box(Vector3(1.2, 0.05, 0.04), Vector3(0, y, 0), IRON)
	for k in 8:
		s.box(Vector3(0.02, 2.0, 0.02), Vector3(-0.49 + k * 0.14, 1.1, 0), IRON)
	for at: Array in [[-0.18, 1.45, 0.30, 0.42], [0.24, 1.52, 0.30, 0.21], [0.24, 1.26, 0.21, 0.30]]:
		s.box(Vector3(at[2], at[3], 0.01), Vector3(at[0], at[1], 0.03), WHITE)
	return s


# --- Green things ----------------------------------------------------------------------

## A clipped conifer with snow in it; `tall` metres.
func thuja(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 170.0
	s.snow = 0.62
	var tall: float = o.get("tall", 3.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rows := []
	const RINGS := 30
	const ROUND := 30
	for r in RINGS:
		var t := r / (RINGS - 1.0)
		var row := PackedVector3Array()
		var wide := tall * 0.20 * pow(1.0 - t, 0.62) * (0.62 + 0.38 * smoothstep(0.0, 0.16, t)) + 0.02
		for c in ROUND:
			var a := -TAU * c / ROUND
			var tuft := wide * (1.0 + 0.10 * sin(a * 5.0 + r * 1.2) + (0.13 if (r + c) % 2 == 0 else -0.11)) + rng.randf_range(-0.03, 0.03) * (1.0 - t)
			row.append(Vector3(cos(a) * tuft, 0.12 + t * (tall - 0.12) - (0.09 if (r + c) % 2 == 0 else 0.0) * (1.0 - t), -sin(a) * tuft))
		row.append(row[0])
		rows.push_front(row)
	for row: PackedVector3Array in rows: # listed as seen from the front: from left to right
		row.reverse()
	s.skin(rows, THUJA)
	for k in 9:
		var a := k * 2.4
		var t := 0.18 + k * 0.08
		var wide := tall * 0.19 * pow(1.0 - t, 0.62)
		s.cap(0.24 * (1.1 - t), Vector3(cos(a) * wide * 0.85, t * tall, sin(a) * wide * 0.85), 0.10, 7)
	return s


## Bare twigs over a cushion of snow.
func shrub(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 90.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + int(o.get("pick", 0))
	s.lathe([0.75, -0.05, 0.62, 0.10, 0.35, 0.20, 0.001, 0.24], PropShape.SNOW, 10, Vector3.ZERO, true)
	for k in 22:
		var a := rng.randf() * TAU
		var lean := rng.randf_range(0.15, 0.75)
		var foot := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.28)
		var tip := foot + Vector3(cos(a) * lean, rng.randf_range(0.7, 1.35), sin(a) * lean)
		s.bar(foot, tip, 0.016, Color(0.16, 0.10, 0.08, 0.45))
		s.bar(foot.lerp(tip, 0.55), tip + Vector3(rng.randf_range(-0.3, 0.3), 0.05, rng.randf_range(-0.3, 0.3)), 0.010, Color(0.20, 0.12, 0.09, 0.45))
	return s


func trough(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 90.0
	s.box(Vector3(1.3, 0.42, 0.45), Vector3(0, 0.23, 0), GREEN, 0.03)
	s.drift(Vector2(1.26, 0.42), Vector3(0, 0.42, 0), 0.16)
	for k in 6:
		var foot := Vector3(-0.5 + k * 0.2, 0.45, 0.06 * sin(k * 2.7))
		s.bar(foot, foot + Vector3(0.10 * sin(k * 1.9), 0.30 + 0.10 * sin(k * 3.1), 0.08 * cos(k * 2.3)), 0.012, WOOD)
	return s


# --- Against strangers' cars ----------------------------------------------------------

## Old tyres half in the ground along X, painted in turn.
func tyres(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 100.0
	for k in int(o.get("count", 5)):
		var x: float = (k - (int(o.get("count", 5)) - 1) * 0.5) * 0.78
		var path := PackedVector3Array()
		for i in 9:
			var a := PI * i / 8.0
			path.append(Vector3(x - cos(a) * 0.27, sin(a) * 0.29 - 0.02, 0))
		s.tube(path, [0.095], GREEN if k % 2 == 0 else WHITE, 8)
		s.drift(Vector2(0.42, 0.16), Vector3(x, 0.345, 0), 0.07, 4)
	return s


func half_ball(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 100.0
	s.snow = 0.2
	s.lathe([0.30, 0.0, 0.31, 0.10, 0.27, 0.22, 0.17, 0.33, 0.001, 0.38], RED, 14, Vector3.ZERO, true)
	s.cap(0.16, Vector3(0, 0.33, 0), 0.10, 10)
	return s


func striped_post(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 110.0
	for k in 5:
		s.lathe([0.045, k * 0.2, 0.045, (k + 1) * 0.2], RED if k % 2 == 0 else WHITE, 8)
	s.cap(0.05, Vector3(0, 1.0, 0), 0.05, 6)
	return s


## A folding rail in red and white, `long` metres along X.
func low_boom(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 120.0
	var long: float = o.get("long", 2.4)
	for x: float in [-long * 0.5, long * 0.5]:
		s.tube([Vector3(x, 0, 0), Vector3(x, 0.72, 0)], [0.035], WHITE, 6)
	var parts := maxi(2, roundi(long / 0.4))
	for k in parts:
		s.box(Vector3(long / parts, 0.10, 0.05), Vector3((k + 0.5 - parts * 0.5) * long / parts, 0.70, 0), RED if k % 2 == 0 else WHITE)
	s.drift(Vector2(long, 0.06), Vector3(0, 0.75, 0), 0.05, 4)
	return s


## The barrier of the yard: a grey cabinet, its arm straight up. The arm would close along -X.
func yard_boom(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 170.0
	const GREY := Color(0.40, 0.41, 0.42, 0.28)
	s.box(Vector3(0.46, 0.10, 0.46), Vector3(0, 0.05, 0), CONCRETE, 0.02)
	s.box(Vector3(0.32, 1.0, 0.30), Vector3(0, 0.6, 0), GREY, 0.02)
	s.box(Vector3(0.36, 0.06, 0.34), Vector3(0, 1.13, 0), IRON, 0.02)
	s.drift(Vector2(0.36, 0.34), Vector3(0, 1.16, 0), 0.12)
	s.box(Vector3(0.05, 0.05, 0.02), Vector3(0.08, 1.0, 0.155), PropShape.lit(Color(0.1, 1.0, 0.3), 5.0))
	var long: float = o.get("arm", 4.6)
	s.moved(Transform3D(Basis(Vector3.BACK, deg_to_rad(-84.0)), Vector3(0, 0.98, 0.20)), func() -> void:
		s.box(Vector3(0.6, 0.14, 0.05), Vector3(0.05, 0, 0), IRON, 0.01)
		var parts := roundi(long / 0.46)
		for k in parts:
			s.box(Vector3(long / parts, 0.09, 0.045), Vector3(-0.25 - (k + 0.5) * long / parts, 0, 0), WHITE if k % 2 == 0 else RED)
		s.box(Vector3(0.02, 0.06, 0.05), Vector3(-0.27 - long, 0, 0), PropShape.lit(Color(1.0, 0.1, 0.04), 6.0)))
	return s


## Worn paint on the ground: red and white stripes, `wide` by `deep` metres.
func hatching(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 90.0
	s.shadows = false
	s.snow = 0.10
	var wide: float = o.get("wide", 4.4)
	var deep: float = o.get("deep", 2.6)
	var room := PackedVector2Array([Vector2(-wide, -deep) * 0.5, Vector2(wide, -deep) * 0.5, Vector2(wide, deep) * 0.5, Vector2(-wide, deep) * 0.5])
	var k := 0
	var x := -wide * 0.5 - deep
	while x < wide * 0.5:
		var band := PackedVector2Array([Vector2(x, deep * 0.5), Vector2(x + 0.34, deep * 0.5), Vector2(x + 0.34 + deep, -deep * 0.5), Vector2(x + deep, -deep * 0.5)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(band, room):
			if Geometry2D.is_polygon_clockwise(part):
				part.reverse()
			for i in range(1, part.size() - 1): # counter-clockwise in x and z is clockwise from above
				s.skin([PackedVector3Array([Vector3(part[0].x, 0.0, part[0].y), Vector3(part[i + 1].x, 0.0, part[i + 1].y)]), PackedVector3Array([Vector3(part[0].x, 0.0, part[0].y), Vector3(part[i].x, 0.0, part[i].y)])], Color(0.36, 0.09, 0.07, 0.40) if k % 2 == 0 else Color(0.44, 0.44, 0.43, 0.40))
		k += 1
		x += 0.42
	return s


## Somebody's car trailer under its black cover, here since autumn.
func trailer(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 120.0
	const COVER := Color(0.045, 0.047, 0.05, 0.22)
	s.box(Vector3(1.5, 0.45, 2.7), Vector3(0, 0.68, 0), ZINC, 0.02)
	s.box(Vector3(1.6, 0.75, 2.8), Vector3(0, 1.25, 0), COVER, 0.10)
	s.drift(Vector2(1.55, 2.7), Vector3(0, 1.6, 0), 0.26, 6)
	for side: float in [-1.0, 1.0]:
		s.moved(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(side * 0.88, 0.30, 0.15)), s.lathe.bind([0.18, -0.08, 0.30, -0.08, 0.30, 0.08, 0.18, 0.08], RUBBER, 14))
		s.bar(Vector3(side * 0.6, 0.48, -1.3), Vector3(0, 0.48, -2.5), 0.07, ZINC)
		s.box(Vector3(0.12, 0.12, 0.02), Vector3(side * 0.62, 0.62, 1.36), Color(0.45, 0.02, 0.02, 0.15))
	s.tube([Vector3(0, 0.0, -2.4), Vector3(0, 0.6, -2.4)], [0.03], ZINC, 6)
	return s


# --- For the children -------------------------------------------------------------------

## Two metres of a low railing; `pick` chooses the paint.
func colour_rail(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 130.0
	var paint := RAILS[int(o.get("pick", 0)) % RAILS.size()]
	for x: float in [-0.97, 0.97]:
		s.box(Vector3(0.05, 0.78, 0.05), Vector3(x, 0.39, 0), paint)
	for y: float in [0.18, 0.72]:
		s.box(Vector3(1.95, 0.045, 0.04), Vector3(0, y, 0), paint)
	for k in 9:
		s.box(Vector3(0.022, 0.54, 0.022), Vector3(-0.78 + k * 0.195, 0.45, 0), paint)
	s.drift(Vector2(1.95, 0.05), Vector3(0, 0.74, 0), 0.05, 4)
	return s


## Green tower with an orange roof and an orange slide along +X.
func slide_tower(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 200.0
	const DECK := 1.5
	for x: float in [-0.75, 0.75]:
		for z: float in [-0.75, 0.75]:
			s.box(Vector3(0.11, 2.9, 0.11), Vector3(x, 1.45, z), GREEN, 0.015)
	s.box(Vector3(1.6, 0.08, 1.6), Vector3(0, DECK, 0), WOOD, 0.01)
	s.drift(Vector2(1.5, 1.5), Vector3(0, DECK + 0.04, 0), 0.12)
	for z: float in [-0.75, 0.75]:
		s.box(Vector3(1.4, 0.7, 0.04), Vector3(0, DECK + 0.45, z), GREEN, 0.01)
		s.disc(0.17, Vector3(0, DECK + 0.47, z + 0.025), YELLOW, 0.02, 14)
	_roof(s, Vector3(0, 2.85, 0), Vector2(2.1, 2.1), 0.85, ORANGE)
	var rows := []
	for across: Array in [[-0.28, 0.24], [-0.27, 0.02], [0.0, 0.0], [0.27, 0.02], [0.28, 0.24]]:
		var row := PackedVector3Array()
		for k in 11:
			var u := k / 10.0
			row.append(Vector3(0.8 + u * 3.1, DECK * (1.0 - smoothstep(-0.10, 0.92, u)) * 1.03 + 0.22 + across[1], across[0]))
		rows.append(row)
	s.skin(rows, ORANGE)
	for row: PackedVector3Array in [rows[0], rows[4]]:
		s.tube(row, [0.03], ORANGE, 5)
	for k in 5:
		s.box(Vector3(0.05, 0.05, 0.7), Vector3(-0.85 - (4 - k) * 0.13, 0.28 + k * 0.29, 0), YELLOW)
	for z: float in [-0.37, 0.37]:
		s.bar(Vector3(-1.42, 0, z), Vector3(-0.78, 1.62, z), 0.055, GREEN)
	return s


## A roof with two slopes and snow on both.
func _roof(s: PropShape, at: Vector3, size: Vector2, rise: float, paint: Color) -> void:
	for way: float in [0.0, PI]:
		s.turned(way, func() -> void:
			var eave := [Vector3(-size.x * 0.5, 0, size.y * 0.5), Vector3(size.x * 0.5, 0, size.y * 0.5)]
			var ridge := [Vector3(-size.x * 0.5, rise, 0), Vector3(size.x * 0.5, rise, 0)]
			s.snow = 0.1
			s.skin([PackedVector3Array(ridge), PackedVector3Array(eave)], paint)
			s.skin([PackedVector3Array([eave[0], eave[1]]), PackedVector3Array([ridge[0] - Vector3(0, 0.03, 0), ridge[1] - Vector3(0, 0.03, 0)])], paint)
			s.snow = 0.45
			var lift := Vector3(0, 0.10, 0)
			s.skin([PackedVector3Array([ridge[0] + lift * 1.3, ridge[1] + lift * 1.3]), PackedVector3Array([ridge[0].lerp(eave[0], 0.5) + lift * 1.25, ridge[1].lerp(eave[1], 0.5) + lift * 1.25]), PackedVector3Array([ridge[0].lerp(eave[0], 0.82) + lift, ridge[1].lerp(eave[1], 0.82) + lift]), PackedVector3Array([ridge[0].lerp(eave[0], 0.86), ridge[1].lerp(eave[1], 0.86)])], PropShape.SNOW), at)


## A little house to crawl into, orange roof.
func play_house(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 160.0
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.6, 0.6]:
			s.box(Vector3(0.09, 1.5, 0.09), Vector3(x, 0.75, z), BLUE, 0.01)
	for side: float in [-0.6, 0.6]:
		s.box(Vector3(1.35, 0.55, 0.04), Vector3(0, 0.42, side), YELLOW if side < 0.0 else GREEN, 0.01)
	s.box(Vector3(0.04, 1.1, 1.15), Vector3(-0.7, 0.7, 0), RED, 0.01)
	s.box(Vector3(1.3, 0.05, 0.3), Vector3(0, 0.42, -0.4), WOOD, 0.01)
	_roof(s, Vector3(0, 1.48, 0), Vector2(1.8, 1.7), 0.7, ORANGE)
	return s


## Teal boat between two blue trestles, flowers painted on its side.
func swing_boat(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 170.0
	for z: float in [-0.7, 0.7]:
		for x: float in [-0.8, 0.8]:
			s.tube([Vector3(x, 0, z), Vector3(0, 2.1, z)], [0.045], BLUE, 6)
	s.tube([Vector3(0, 2.1, -0.75), Vector3(0, 2.1, 0.75)], [0.05], BLUE, 8)
	s.moved(Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0, 2.1, 0)), func() -> void:
		for z: float in [-0.42, 0.42]:
			var hull := PackedVector3Array()
			var rim := PackedVector3Array()
			for k in 9:
				var u := k / 8.0 * 2.0 - 1.0
				rim.append(Vector3(u * 1.35, -1.22 + 0.36 * u * u, z))
				hull.append(Vector3(u * 1.12, -1.72 + 0.30 * u * u, z * 0.9))
			s.skin([rim, hull], TEAL)
			s.skin([hull, rim], TEAL)
			s.tube(rim, [0.03], YELLOW, 5)
			s.bar(Vector3(-0.7, -1.12, z), Vector3(0, 0, z), 0.035, ZINC)
			s.bar(Vector3(0.7, -1.12, z), Vector3(0, 0, z), 0.035, ZINC)
			for x: float in [-0.6, 0.0, 0.6]:
				for petal in 5:
					var a := petal * TAU / 5.0
					s.box(Vector3(0.09, 0.09, 0.012), Vector3(x + cos(a) * 0.09, -1.45 + 0.3 * x * x * 0.5 + sin(a) * 0.09, z * 0.97 + signf(z) * 0.012), YELLOW if x == 0.0 else WHITE, 0.0)
		for x: float in [-0.75, 0.75]:
			s.box(Vector3(0.32, 0.05, 0.76), Vector3(x, -1.38, 0), WOOD, 0.01)
			s.drift(Vector2(0.32, 0.74), Vector3(x, -1.35, 0), 0.09, 4))
	return s


## Bent ladders to climb over.
func climbing_arch(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 150.0
	var sides := []
	for z: float in [-0.5, 0.5]:
		var path := PackedVector3Array()
		for k in 11:
			var a := PI * k / 10.0
			path.append(Vector3(-cos(a) * 1.25, sin(a) * 1.75, z))
		s.tube(path, [0.032], RED, 6)
		sides.append(path)
	for k in range(1, 10):
		s.tube([sides[0][k], sides[1][k]], [0.024], YELLOW if k % 2 else BLUE, 5)
	return s


## The gas pipe along the first floor of a house, `long` metres, its foot at the ground.
func wall_pipe(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 150.0
	var half: float = float(o.get("long", 20.0)) * 0.5
	var high: float = o.get("high", 3.5)
	const GAS := Color(0.80, 0.52, 0.06, 0.28)
	s.tube([Vector3(-half, high, 0.14), Vector3(half, high, 0.14)], [0.045], GAS, 6)
	var x := -half + 0.5
	while x < half:
		s.box(Vector3(0.04, 0.10, 0.16), Vector3(x, high, 0.07), IRON)
		x += 3.0
	for side: float in [-0.5, 0.45]:
		s.tube([Vector3(side * half, high, 0.14), Vector3(side * half, high + 1.2, 0.14), Vector3(side * half, high + 1.3, 0.0)], [0.028], GAS, 5)
	return s
