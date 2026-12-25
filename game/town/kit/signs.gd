class_name KitSigns
extends RefCounted
## Road signs, boards, drums and traffic lights. Every function makes one shape;
## KitProps puts it in its places.

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const BLACK := Color(0.13, 0.13, 0.135, 0.28)
const CONCRETE := Color(0.52, 0.51, 0.49, 0.45)
const YELLOW := Color(0.88, 0.62, 0.05, 0.25)

const RED := Color(0.76, 0.05, 0.04)
const BLUE := Color(0.03, 0.17, 0.55)
const WHITE := Color(0.90, 0.90, 0.88)
const INK := Color(0.03, 0.03, 0.035)
const LEMON := Color(0.74, 0.92, 0.08)

const TURNS := {"←": PI, "↑": -PI * 0.5, "→": 0.0, "↖": -PI * 0.75, "↗": -PI * 0.25, "↙": PI * 0.75, "↘": PI * 0.25, "↓": PI * 0.5}
const LAMPS := {"red": Color(1.0, 0.06, 0.03), "amber": Color(1.0, 0.50, 0.05), "green": Color(0.08, 1.0, 0.55)}
## Outline and size of each kind of plate; the size is measured across its corners.
const PLATES := {"zebra": ["square", 0.95], "parking": ["square", 0.7], "hump": ["square", 0.7], "one_way": ["square", 0.7], "bus_stop": ["tall", 0.6],
	"main_road": ["diamond", 0.98], "give_way": ["down", 1.04], "children": ["up", 1.04], "slippery": ["up", 1.04]}

## All that draw_face knows; <N> is a number.
const FACES := ["speed_<N>", "no_stopping", "no_entry", "keep_right", "keep_left", "keep_both", "right_only", "straight_only", "main_road", "give_way", "children", "slippery", "zebra", "parking", "hump", "one_way", "bus_stop"]

var picture: PropPrint


func _init(on: PropPrint) -> void:
	picture = on


func kinds() -> Dictionary:
	return {"drum": drum, "chevron": chevron, "chevron_board": chevron_board, "keep_right": keep_right, "sign": sign_post, "zebra_pair": zebra_pair,
		"traffic_light": traffic_light, "gantry": gantry, "direction_board": direction_board}


# --- Plates -----------------------------------------------------------------------

## A sign plate with a grey back, its middle at `centre`.
func plate(s: PropShape, face: String, centre: Vector3) -> void:
	var how: Array = PLATES.get(face, ["round", 0.7])
	var size := Vector2.ONE * float(how[1])
	if how[0] == "tall":
		size.y *= 1.5
	var cell := picture.cell("sign " + face, size * 256.0, draw_face.bind(face))
	s.face(cell, size, centre + Vector3(0, 0, 0.012))
	if how[0] in ["square", "tall"]:
		s.box(Vector3(size.x - 0.01, size.y - 0.01, 0.02), centre, ZINC)
	else:
		var sides: int = {"round": 18, "diamond": 4, "down": 3, "up": 3}[how[0]]
		var spin: float = {"down": PI / 6.0, "up": PI * 0.5}.get(how[0], 0.0)
		s.moved(Transform3D(Basis(Vector3.BACK, spin) * Basis(Vector3.RIGHT, PI * 0.5), centre),
			s.lathe.bind([0.001, -0.01, size.x * 0.495, -0.01, size.x * 0.495, 0.01], ZINC, sides, Vector3.ZERO, false, sides < 5))
	if how[0] in ["square", "tall"]:
		s.drift(Vector2(size.x * 0.96, 0.05), centre + Vector3(0, size.y * 0.5, 0), 0.05, 4)


func draw_face(pen: PropPrint, size: Vector2, face: String) -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	if face.begins_with("speed_"):
		_round(pen, c, r, WHITE, RED)
		pen.write(face.trim_prefix("speed_"), c + Vector2(0, r * 0.38), r * 1.05, INK, 0.5, 0.0, true)
		return
	match face:
		"no_stopping":
			_round(pen, c, r, BLUE, RED)
			for way: float in [-1.0, 1.0]:
				pen.draw_line(c + Vector2(-0.6, -0.6 * way) * r, c + Vector2(0.6, 0.6 * way) * r, RED, r * 0.18, true)
		"no_entry":
			_round(pen, c, r, RED, WHITE, 0.05)
			pen.draw_rect(Rect2(c - Vector2(0.68, 0.17) * r, Vector2(1.36, 0.34) * r), WHITE)
		"keep_right", "keep_left", "right_only", "straight_only":
			_round(pen, c, r, BLUE, WHITE, 0.05)
			pen.arrow(c, {"keep_right": PI * 0.25, "keep_left": PI * 0.75, "right_only": 0.0, "straight_only": -PI * 0.5}[face], r * 1.45, WHITE)
		"keep_both":
			_round(pen, c, r, BLUE, WHITE, 0.05)
			for way: float in [0.32, 0.68]:
				pen.arrow(c + Vector2(r * 0.34 * (1.0 if way < 0.5 else -1.0), r * 0.1), PI * way, r * 1.0, WHITE)
		"main_road":
			pen.shape([0, -1, 1, 0, 0, 1, -1, 0], WHITE, c, r)
			pen.shape([0, -0.70, 0.70, 0, 0, 0.70, -0.70, 0], INK, c, r)
			pen.shape([0, -0.66, 0.66, 0, 0, 0.66, -0.66, 0], Color(0.90, 0.66, 0.05), c, r)
		"give_way":
			pen.shape([0.866, -0.5, 0, 1, -0.866, -0.5], RED, c, r)
			pen.shape([0.55, -0.32, 0, 0.64, -0.55, -0.32], WHITE, c, r)
		"children", "slippery":
			pen.shape([-0.866, 0.5, 0, -1, 0.866, 0.5], RED, c, r)
			pen.shape([-0.62, 0.36, 0, -0.71, 0.62, 0.36], WHITE, c, r)
			if face == "children":
				_walker(pen, c + Vector2(-0.12, 0.08) * r, r * 0.52)
				_walker(pen, c + Vector2(0.18, 0.13) * r, r * 0.42)
			else:
				pen.plate(Rect2(c + Vector2(-0.17, -0.22) * r, Vector2(0.34, 0.24) * r), INK, r * 0.05)
				for x: float in [-0.12, 0.12]:
					pen.draw_polyline([c + Vector2(x, 0.05) * r, c + Vector2(x + 0.07, 0.13) * r, c + Vector2(x - 0.07, 0.22) * r, c + Vector2(x, 0.30) * r], INK, r * 0.05, true)
		"zebra":
			pen.plate(Rect2(Vector2.ZERO, size), LEMON, r * 0.08)
			pen.plate(Rect2(c - Vector2.ONE * r * 0.74, Vector2.ONE * r * 1.48), BLUE, r * 0.05)
			pen.shape([-0.62, 0.52, 0, -0.62, 0.62, 0.52], WHITE, c, r)
			_walker(pen, c + Vector2(0, 0.06) * r, r * 0.68)
			for k in 4:
				pen.draw_rect(Rect2(c + Vector2(-0.45 + k * 0.24, 0.41) * r, Vector2(0.15, 0.08) * r), INK)
		"parking":
			_blue(pen, size)
			pen.write("P", c + Vector2(0, r * 0.62), r * 1.75, WHITE, 0.5, 0.0, true)
		"one_way":
			_blue(pen, size)
			pen.arrow(c, -PI * 0.5, r * 1.6, WHITE)
		"hump":
			_blue(pen, size)
			pen.shape([-0.7, 0.45, 0, -0.75, 0.7, 0.45], WHITE, c, r)
			pen.shape([-0.45, 0.35, -0.25, 0.28, -0.12, 0.05, 0.12, 0.05, 0.25, 0.28, 0.45, 0.35], INK, c, r)
		"bus_stop":
			_blue(pen, size)
			pen.plate(Rect2(c - Vector2(0.76, 0.9) * r, Vector2(1.52, 1.52) * r), WHITE, r * 0.05)
			pen.plate(Rect2(c - Vector2(0.5, 0.62) * r, Vector2(1.0, 0.78) * r), INK, r * 0.1)
			for k in 3:
				pen.draw_rect(Rect2(c + Vector2(-0.42 + k * 0.29, -0.52) * r, Vector2(0.24, 0.24) * r), WHITE)
			for x: float in [-0.27, 0.27]:
				pen.draw_circle(c + Vector2(x, 0.2) * r, r * 0.12, INK)
			pen.write("М6  Н2", c + Vector2(0, 1.22) * r, r * 0.42, WHITE, 0.5, size.x * 0.8)


func _round(pen: PropPrint, c: Vector2, r: float, fill: Color, rim: Color, wide := 0.17) -> void:
	pen.draw_circle(c, r, rim)
	pen.draw_circle(c, r * (1.0 - wide), fill)


func _blue(pen: PropPrint, size: Vector2) -> void:
	pen.plate(Rect2(Vector2.ZERO, size), WHITE, size.x * 0.05)
	pen.plate(Rect2(Vector2.ONE * 4.0, size - Vector2.ONE * 8.0), BLUE, size.x * 0.04)


## A walking man. `size` is his height.
func _walker(pen: PropPrint, c: Vector2, size: float) -> void:
	pen.draw_circle(c + Vector2(0.02, -0.42) * size, size * 0.095, INK)
	for limb: Array in [[0.17, 0.0, -0.24, -0.02, 0.04], [0.10, -0.02, 0.04, -0.13, 0.25, -0.22, 0.48], [0.10, 0.0, 0.04, 0.12, 0.24, 0.20, 0.48], [0.075, 0.0, -0.26, 0.15, -0.10, 0.25, -0.05], [0.075, 0.0, -0.26, -0.14, -0.12, -0.18, 0.04]]:
		var line := PackedVector2Array()
		for i in range(1, limb.size(), 2):
			line.append(c + Vector2(limb[i], limb[i + 1]) * size)
			pen.draw_circle(line[-1], limb[0] * size * 0.5, INK)
		pen.draw_polyline(line, INK, limb[0] * size, true)


func _post(s: PropShape, height: float, radius := 0.03, x := 0.0, z := -0.04) -> void:
	s.tube([Vector3(x, 0, z), Vector3(x, height, z)], [radius], ZINC, 7)
	s.cap(radius * 1.1, Vector3(x, height, z), 0.03, 6)


# --- On posts ---------------------------------------------------------------------

## `face` is the upper plate, `more` lists plates below it.
func sign_post(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 110.0
	var stack: Array = [o.get("face", "main_road")] + o.get("more", [])
	var y: float = o.get("height", 2.2)
	for i in range(stack.size() - 1, -1, -1):
		var how: Array = PLATES.get(stack[i], ["round", 0.7])
		var high: float = how[1] * (1.5 if how[0] == "tall" else 1.0)
		plate(s, stack[i], Vector3(0, y + high * 0.5, 0))
		y += high + 0.05
	if o.get("post", true):
		_post(s, y)
	return s


## Zebra signs on both kerbs, to be read from both sides; the place is the middle of the road.
func zebra_pair(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 130.0
	for side: float in [-1.0, 1.0]:
		var x: float = side * (o.get("width", 9.0) * 0.5 + 0.8)
		_post(s, 3.3, 0.035, x, 0.0)
		for turn: float in [0.0, PI]:
			s.turned(turn, plate.bind(s, "zebra", Vector3(0, 2.75, 0.05)), Vector3(x, 0, 0))
	return s


func keep_right(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	plate(s, "keep_" + o.get("way", "right"), Vector3(0, 1.35, 0))
	_post(s, 1.72)
	s.box(Vector3(0.4, 0.1, 0.4), Vector3(0, 0.05, -0.04), CONCRETE, 0.02)
	return s


## The yellow plastic drum at the point where a road divides.
func drum(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	s.snow = 0.2
	s.lathe([0.47, 0.0, 0.47, 0.10, 0.44, 0.13, 0.44, 0.40, 0.41, 0.44, 0.41, 0.52, 0.44, 0.56, 0.44, 0.86, 0.41, 0.90, 0.41, 0.98, 0.43, 1.01, 0.43, 1.07, 0.36, 1.12, 0.001, 1.12], YELLOW, 18)
	s.cap(0.38, Vector3(0, 1.11, 0), 0.13, 12)
	s.tube([Vector3(0, 1.1, -0.04), Vector3(0, 2.05, -0.04)], [0.03], ZINC, 6)
	plate(s, "keep_" + o.get("way", "right"), Vector3(0, 1.68, 0))
	return s


## One square with an arrow on a post. `way` is where it points: left, right or both.
func chevron(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	var way: String = o.get("way", "right")
	var y: float = o.get("height", 1.0) + 0.35
	s.face(picture.cell("chevron " + way, Vector2(160, 160), _draw_chevrons.bind(way)), Vector2(0.7, 0.7), Vector3(0, y, 0.012))
	s.box(Vector3(0.69, 0.69, 0.02), Vector3(0, y, 0), ZINC)
	s.drift(Vector2(0.68, 0.05), Vector3(0, y + 0.35, 0), 0.05, 4)
	if o.get("post", true):
		_post(s, y + 0.35)
	return s


func chevron_board(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 200.0
	var way: String = o.get("way", "right")
	s.face(picture.cell("chevrons " + way, Vector2(500, 110), _draw_chevrons.bind(way)), Vector2(2.25, 0.5), Vector3(0, 1.35, 0.012))
	s.box(Vector3(2.24, 0.49, 0.02), Vector3(0, 1.35, 0), ZINC)
	s.drift(Vector2(2.2, 0.06), Vector3(0, 1.6, 0), 0.07, 6)
	for x: float in [-0.8, 0.8]:
		_post(s, 1.6, 0.03, x)
	return s


func _draw_chevrons(pen: PropPrint, size: Vector2, way: String) -> void:
	pen.draw_rect(Rect2(Vector2.ZERO, size), RED)
	var h := size.y
	if way == "both":
		for side: float in [-1.0, 1.0]:
			pen.shape([0.06 * side, 0.12, 0.24 * side, 0.12, 0.44 * side, 0.5, 0.24 * side, 0.88, 0.06 * side, 0.88, 0.26 * side, 0.5], WHITE, Vector2(h * 0.5, 0), h)
		return
	var count := roundi(size.x / h)
	for k in count:
		var middle := Vector2((k + 0.5) * size.x / count, 0)
		var side := 1.0 if way == "right" else -1.0
		pen.shape([-0.32 * side, 0.10, 0.0, 0.10, 0.34 * side, 0.5, 0.0, 0.90, -0.32 * side, 0.90, 0.02 * side, 0.5], WHITE, middle, h)


# --- Boards --------------------------------------------------------------------------

## Direction board on two posts. Lines may begin or end with an arrow: ← ↑ → ↖ ↗ ↙ ↘
func direction_board(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 200.0
	var lines: Array = o.get("lines", ["← 3-е кольцо", "← Хорошёвское ш.", "↖ Ходынская ул.", "1905 года ул. →"])
	var size := Vector2(o.get("wide", 3.4), 0.34 + lines.size() * 0.40)
	var foot: float = o.get("height", 2.0)
	_board(s, lines, o.get("colour", "white"), size, Vector3(0, foot + size.y * 0.5, 0))
	for x: float in [-size.x * 0.32, size.x * 0.32]:
		_post(s, foot + size.y - 0.05, 0.045, x, -0.09)
	return s


func _board(s: PropShape, lines: Array, colour: String, size: Vector2, centre: Vector3) -> void:
	var pixels := (size * 118.0).round()
	s.face(picture.cell("board %s %s %s" % [colour, size, lines], pixels, _draw_board.bind(lines, colour)), size, centre + Vector3(0, 0, 0.022), 0.16)
	s.box(Vector3(size.x, size.y, 0.04), centre, ZINC)
	for k in 2:
		s.box(Vector3(size.x * 0.96, 0.06, 0.05), centre + Vector3(0, size.y * (k - 0.5) * 0.6, -0.04), ZINC)
	s.drift(Vector2(size.x, 0.09), centre + Vector3(0, size.y * 0.5, 0), 0.08, 6)


func _draw_board(pen: PropPrint, size: Vector2, lines: Array, colour: String) -> void:
	var ink := INK if colour == "white" else WHITE
	pen.plate(Rect2(Vector2.ZERO, size), {"white": WHITE, "blue": BLUE, "green": Color(0.02, 0.32, 0.16)}[colour], 14, ink, 0)
	pen.plate(Rect2(Vector2.ONE * 6.0, size - Vector2.ONE * 12.0), Color.TRANSPARENT, 10, ink, 4)
	var step := (size.y - 30.0) / lines.size()
	for i in lines.size():
		var text: String = lines[i]
		var y := 15.0 + step * (i + 0.5)
		var from := 26.0
		var to := size.x - 26.0
		var tall := minf(step * 0.80, 56.0)
		if TURNS.has(text.left(1)):
			pen.arrow(Vector2(from + tall * 0.5, y), TURNS[text.left(1)], tall, ink, 0.16)
			from += tall * 1.35
			text = text.substr(1).strip_edges()
		elif TURNS.has(text.right(1)):
			pen.arrow(Vector2(to - tall * 0.5, y), TURNS[text.right(1)], tall, ink, 0.16)
			to -= tall * 1.35
			text = text.left(-1).strip_edges()
		pen.write(text, Vector2((from + to) * 0.5, y + tall * 0.34), tall * 0.95, ink, 0.5, to - from)


## Steel truss across the road; the place is the middle of the road. Each of `boards` is a list of
## lines, or {lines, colour, wide}.
func gantry(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 420.0
	s.snow = 0.4
	s.metal = 0.25
	var half: float = o.get("width", 18.0) * 0.5
	const LOW := 6.1
	const HIGH := 7.1
	for y: float in [LOW, HIGH]:
		for z: float in [-0.5, 0.5]:
			s.bar(Vector3(-half, y, z), Vector3(half, y, z), 0.13, ZINC)
	var bays := ceili(half * 2.0 / 1.5)
	var step := half * 2.0 / bays
	for i in bays:
		var x := -half + i * step
		var lean := i % 2 == 0
		for z: float in [-0.5, 0.5]:
			s.bar(Vector3(x, LOW, z), Vector3(x, HIGH, z), 0.07, ZINC)
			s.bar(Vector3(x, LOW if lean else HIGH, z), Vector3(x + step, HIGH if lean else LOW, z), 0.07, ZINC)
		for y: float in [LOW, HIGH]:
			s.bar(Vector3(x, y, -0.5), Vector3(x + (step if y == HIGH else 0.0), y, 0.5), 0.06, ZINC)
	for side: float in [-1.0, 1.0]:
		var x := side * half
		for z: float in [-0.5, 0.5]:
			s.bar(Vector3(x, 0.2, z * 1.8), Vector3(x, HIGH, z), 0.2, ZINC)
		for k in 4:
			var flip := 1.0 if k % 2 else -1.0
			s.bar(Vector3(x, 0.5 + k * 1.4, flip * (0.88 - k * 0.09)), Vector3(x, 1.9 + k * 1.4, -flip * (0.79 - k * 0.09)), 0.08, ZINC)
		s.box(Vector3(0.9, 0.75, 2.7), Vector3(x, 0.3, 0), CONCRETE, 0.05)
		s.drift(Vector2(0.85, 2.6), Vector3(x, 0.67, 0), 0.12)
	s.metal = 0.0
	var boards: Array = o.get("boards", [["↑ 3-е кольцо", "Кутузовский пр-т  5,3"], ["↑ Звенигородское ш.", "2,6"], {"lines": ["1905-го Года ул. ↗", "центр  250 м"], "colour": "blue"}])
	var most := minf((half * 2.0 - 1.0) / maxi(boards.size(), 1), 4.6)
	for i in boards.size():
		var one: Dictionary = boards[i] if boards[i] is Dictionary else {"lines": boards[i]}
		var size := Vector2(one.get("wide", most - 0.35), 0.55 + one.lines.size() * 0.62)
		_board(s, one.lines, one.get("colour", "white"), size, Vector3((i - (boards.size() - 1) * 0.5) * most, 6.75, 0.66))
	return s


# --- Traffic lights ----------------------------------------------------------------------

## Black post; with `arm` metres of mast arm over the road there is a second head at its end.
func traffic_light(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 260.0
	s.snow = 0.35
	var arm: float = o.get("arm", 0.0)
	var state: String = o.get("state", "amber_blink")
	if arm > 0.0:
		s.lathe([0.19, 0.0, 0.19, 0.05, 0.13, 0.08, 0.13, 1.0, 0.115, 1.03, 0.08, 6.55, 0.001, 6.6], BLACK, 10)
		s.tube([Vector3(0, 6.05, 0), Vector3(-arm * 0.5, 6.32, 0), Vector3(-arm, 6.45, 0)], [0.065, 0.05, 0.04], BLACK, 7)
		s.bar(Vector3(0, 6.5, 0), Vector3(-arm * 0.45, 6.32, 0), 0.02, BLACK)
		s.tube([Vector3(-arm + 0.1, 6.5, 0.0), Vector3(-arm + 0.1, 5.2, 0.0)], [0.03], BLACK, 6)
		_head(s, Vector3(-arm + 0.1, 5.75, 0.16), state, o.get("count", "38"), true)
		if o.get("zebra", false):
			for turn: float in [0.0, PI]:
				s.turned(turn, plate.bind(s, "zebra", Vector3(0, 5.75, 0.05)), Vector3(-arm * 0.55, 0, 0))
			s.bar(Vector3(-arm * 0.55, 5.8, 0), Vector3(-arm * 0.55, 6.33, 0), 0.03, BLACK)
	else:
		s.lathe([0.12, 0.0, 0.12, 0.05, 0.065, 0.07, 0.06, 3.95, 0.001, 4.0], BLACK, 9)
	_head(s, Vector3(0, 3.1, 0.2), state, o.get("count", "38"), o.get("board", false))
	return s


func _draw_edge(pen: PropPrint, size: Vector2) -> void:
	pen.draw_rect(Rect2(Vector2.ZERO, size), WHITE)
	pen.draw_rect(Rect2(Vector2.ONE * 6.0, size - Vector2.ONE * 12.0), INK)


func _head(s: PropShape, centre: Vector3, state: String, count: String, board: bool) -> void:
	const SHELL := Color(0.10, 0.10, 0.105, 0.22)
	if board:
		var size := Vector2(0.74, 1.72)
		s.box(Vector3(size.x, size.y, 0.012), centre + Vector3(0, 0.16, -0.13), SHELL)
		s.face(picture.cell("light board", size * 100.0, _draw_edge), size, centre + Vector3(0, 0.16, -0.122))
	s.box(Vector3(0.36, 1.36, 0.22), centre + Vector3(0, 0.16, 0), SHELL, 0.04)
	s.drift(Vector2(0.34, 0.2), centre + Vector3(0, 0.83, 0), 0.07, 4)
	for k in 3:
		var name: String = ["red", "amber", "green"][k]
		var middle := centre + Vector3(0, 0.33 - k * 0.33, 0.112)
		var on := state == name or (state == "amber_blink" and name == "amber")
		var colour: Color = LAMPS[name]
		if on:
			s.blink = 0.8 if state == "amber_blink" else 0.0
			s.disc(0.135, middle, PropShape.lit(colour, 15.0), 0.02, 14)
			s.halo(middle + Vector3(0, 0, 0.14), colour, 2.4, 1.5)
			s.blink = 0.0
		else:
			s.disc(0.135, middle, Color(colour.darkened(0.82), 0.1), 0.02, 14)
		var rows := [PackedVector3Array(), PackedVector3Array()]
		for i in 9:
			var a := PI * (1.12 - 1.24 * i / 8.0)
			for end in 2:
				rows[end].append(middle + Vector3(cos(a) * 0.15, sin(a) * 0.15, 0.17 * end * (0.55 + 0.45 * maxf(sin(a), 0.0))))
		s.skin(rows, SHELL)
	if state in ["red", "green"]:
		s.digits(count, 0.2, centre + Vector3(0, 0.66, 0.113), PropShape.lit(LAMPS[state], 9.0))
