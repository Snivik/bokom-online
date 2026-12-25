class_name PropYard
extends RefCounted
## Things of the yard and the pavement. Every function makes one shape; KitProps puts it in its places.

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const IRON := Color(0.17, 0.17, 0.175, 0.26)
const CREAM := Color(0.78, 0.72, 0.59, 0.44)
const CONCRETE := Color(0.52, 0.51, 0.49, 0.45)
const GRANITE := Color(0.42, 0.40, 0.39, 0.35)
const WOOD := Color(0.45, 0.29, 0.17, 0.36)
const BROWN := Color(0.33, 0.20, 0.13, 0.38)
const RED := Color(0.72, 0.09, 0.06, 0.25)
const BLUE := Color(0.08, 0.28, 0.66, 0.25)
const YELLOW := Color(0.90, 0.64, 0.08, 0.25)
const WHITE := Color(0.82, 0.82, 0.80, 0.25)
const SLUSH := Color(0.64, 0.625, 0.605, 0.45)

var picture: PropPrint


func _init(on: PropPrint) -> void:
	picture = on


func kinds() -> Dictionary:
	return {"boom_gate": boom_gate, "gate_leaves": gate_leaves, "playground": playground, "bench": bench, "bin_shelter": bin_shelter, "skip": skip,
		"clothes_line": clothes_line, "carpet_bar": carpet_bar, "manhole": manhole, "bollards": bollards, "planter": planter, "snow_heap": snow_heap,
		"flags": flags, "parapet_stair": parapet_stair}


# --- Ways in ------------------------------------------------------------------------

## Orange-red cabinet; the arm reaches along -X. `stripe` is red or grey.
func boom_gate(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 160.0
	const CABINET := Color(0.80, 0.19, 0.06, 0.22)
	var long: float = o.get("arm", 4.5)
	s.box(Vector3(0.50, 0.10, 0.44), Vector3(0, 0.05, 0), CONCRETE, 0.02)
	s.box(Vector3(0.36, 0.98, 0.31), Vector3(0, 0.58, 0), CABINET, 0.025)
	s.box(Vector3(0.40, 0.07, 0.35), Vector3(0, 1.09, 0), Color(0.62, 0.13, 0.05, 0.22), 0.025)
	s.drift(Vector2(0.38, 0.33), Vector3(0, 1.12, 0), 0.11)
	s.box(Vector3(0.28, 0.66, 0.012), Vector3(0, 0.56, 0.156), Color(0.74, 0.17, 0.05, 0.2), 0.005)
	s.box(Vector3(0.035, 0.05, 0.02), Vector3(0.10, 0.66, 0.165), IRON)
	s.box(Vector3(0.16, 0.10, 0.004), Vector3(-0.02, 0.80, 0.164), WHITE)
	s.disc(0.07, Vector3(0, 0.92, 0.165), IRON, 0.05, 12)
	var bands := Color(0.70, 0.07, 0.05, 0.22) if o.get("stripe", "red") == "red" else Color(0.38, 0.39, 0.40, 0.25)
	var parts := maxi(roundi(long / 0.5), 2)
	var stripes := picture.cell("arm %s %d" % [bands, parts], Vector2(parts * 40, 12), func(pen: PropPrint, size: Vector2) -> void:
		for k in parts:
			pen.draw_rect(Rect2(size.x - (k + 1) * 40.0, 0, 40, size.y), Color(bands if k % 2 else WHITE, 1.0)))
	s.moved(Transform3D(Basis(Vector3.BACK, deg_to_rad(-83.0) if o.get("open", false) else 0.0), Vector3(0, 0.92, 0.23)), func() -> void:
		s.snow = 0.5
		s.box(Vector3(0.5, 0.13, 0.05), Vector3(0.05, 0, 0), ZINC, 0.01)
		s.box(Vector3(0.16, 0.20, 0.07), Vector3(0.28, 0, 0), IRON, 0.02)
		s.box(Vector3(long, 0.095, 0.045), Vector3(-0.2 - long * 0.5, 0, 0), WHITE, 0.006)
		for turn: float in [0.0, PI]: # reflecting film on both sides
			s.turned(turn, s.face.bind(stripes, Vector2(long, 0.082), Vector3(0, 0, 0.024)), Vector3(-0.2 - long * 0.5, 0, 0))
		s.box(Vector3(0.02, 0.11, 0.06), Vector3(-0.2 - long, 0, 0), IRON))
	if not o.get("open", false):
		s.tube([Vector3(-long + 0.05, 0, 0.23), Vector3(-long + 0.05, 0.82, 0.23)], [0.03], IRON, 6)
		s.box(Vector3(0.05, 0.04, 0.16), Vector3(-long + 0.05, 0.84, 0.23), IRON)
		for z: float in [0.16, 0.30]:
			s.box(Vector3(0.05, 0.14, 0.02), Vector3(-long + 0.05, 0.91, z), IRON)
	return s


## Two iron leaves folded back between cream pillars.
func gate_leaves(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	var half: float = o.get("width", 5.0) * 0.5
	for side: float in [-1.0, 1.0]:
		var x := side * (half + 0.31)
		s.box(Vector3(0.70, 0.45, 0.70), Vector3(x, 0.22, 0), GRANITE, 0.02)
		s.box(Vector3(0.56, 2.25, 0.56), Vector3(x, 1.45, 0), CREAM, 0.015)
		s.box(Vector3(0.66, 0.10, 0.66), Vector3(x, 2.40, 0), CREAM, 0.02)
		s.box(Vector3(0.76, 0.12, 0.76), Vector3(x, 2.61, 0), CREAM, 0.03)
		s.turned(PI * 0.25, s.lathe.bind([0.52, 0.0, 0.001, 0.26], CREAM, 4, Vector3.ZERO, false, true), Vector3(x, 2.67, 0))
		s.drift(Vector2(0.74, 0.74), Vector3(x, 2.68, 0), 0.20)
		# Folded back a little past square, on hinges at the inner face of the pillar.
		s.turned(side * deg_to_rad(o.get("open", 98.0)), _leaf.bind(s, half - 0.06, -side), Vector3(side * half, 0.12, -0.12))
	return s


## A gate leaf that reaches from its hinge along X * `way`.
func _leaf(s: PropShape, wide: float, way: float) -> void:
	for y: float in [0.05, 0.62, 1.62]:
		s.box(Vector3(wide, 0.045, 0.035), Vector3(way * wide * 0.5, y, 0), IRON)
	for x: float in [0.025, wide - 0.025]:
		s.box(Vector3(0.05, 1.95, 0.045), Vector3(way * x, 0.98, 0), IRON)
	var count := int(wide / 0.125)
	for k in range(1, count):
		var u := float(k) / count
		var high := 1.86 + 0.18 * sin(u * PI * 0.5)
		s.box(Vector3(0.018, high, 0.018), Vector3(way * wide * u, high * 0.5, 0), IRON)
		s.lathe([0.024, 0.0, 0.001, 0.10], IRON, 4, Vector3(way * wide * u, high, 0))
	s.bar(Vector3(way * 0.05, 0.08, 0.012), Vector3(way * (wide - 0.05), 0.60, 0.012), 0.03, IRON)
	s.box(Vector3(wide * 0.98, 0.50, 0.008), Vector3(way * wide * 0.5, 0.33, -0.01), IRON)


# --- The garden ------------------------------------------------------------------------

func playground(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 220.0
	# Blue round hut with a red roof.
	s.moved(Transform3D(Basis.IDENTITY, Vector3(-3.0, 0, -0.6)), func() -> void:
		for k in 4:
			var from := k * TAU / 4.0 + 0.32
			_arc(s, 1.25, from, from + TAU / 4.0 - 0.64, 0.05, 1.85, BLUE)
			_arc(s, 1.25, from - 0.64, from, 0.05, 0.62 if k != 2 else 0.05, BLUE)
			_arc(s, 1.25, from - 0.64, from, 1.55, 1.85, YELLOW)
			var f := Vector3(cos(from), 0, -sin(from)) * 1.27
			s.bar(f, f + Vector3(0, 1.88, 0), 0.07, YELLOW)
		s.snow = 0.22
		s.lathe([1.66, 1.78, 1.68, 1.84, 0.001, 2.86], RED, 14)
		s.snow = 0.45
		s.lathe([1.30, 2.09, 1.22, 2.18, 0.5, 2.66, 0.001, 2.98], PropShape.SNOW, 14, Vector3.ZERO, true))
	# Tower with a slide.
	s.moved(Transform3D(Basis(Vector3.UP, 0.12), Vector3(1.0, 0, -1.6)), _tower.bind(s))
	# Swing.
	for x: float in [2.2, 5.0]:
		for z: float in [-0.75, 0.75]:
			s.tube([Vector3(x, 0, 2.6 + z), Vector3(x, 2.2, 2.6)], [0.04], RED if x < 3.0 else BLUE, 6)
	s.tube([Vector3(2.1, 2.2, 2.6), Vector3(5.1, 2.2, 2.6)], [0.045], YELLOW, 6)
	for x: float in [3.0, 4.2]:
		for k: float in [-0.22, 0.22]:
			s.bar(Vector3(x + k, 2.18, 2.6), Vector3(x + k, 0.52, 2.68), 0.012, ZINC)
		s.box(Vector3(0.5, 0.04, 0.2), Vector3(x, 0.50, 2.68), WOOD)
		s.drift(Vector2(0.48, 0.2), Vector3(x, 0.52, 2.68), 0.07, 4)
	# Sandbox full of snow, a rocking horse on a spring, and a bench.
	for k in 4:
		s.turned(k * PI * 0.5, s.box.bind(Vector3(2.0, 0.28, 0.14), Vector3(0, 0.14, 0.95), [RED, YELLOW, BLUE, YELLOW][k], 0.02), Vector3(-2.6, 0, 2.6))
	s.drift(Vector2(1.8, 1.8), Vector3(-2.6, 0.1, 2.6), 0.26, 6)
	s.moved(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.1, 0, 2.7)), func() -> void:
		s.lathe([0.12, 0.0, 0.09, 0.35, 0.12, 0.36], ZINC, 8, Vector3.ZERO)
		s.box(Vector3(0.8, 0.34, 0.06), Vector3(0, 0.60, 0), YELLOW, 0.02)
		s.box(Vector3(0.24, 0.5, 0.06), Vector3(0.36, 0.88, 0), YELLOW, 0.02)
		s.box(Vector3(0.36, 0.05, 0.26), Vector3(-0.08, 0.78, 0), RED, 0.02)
		s.drift(Vector2(0.36, 0.26), Vector3(-0.08, 0.80, 0), 0.08, 4))
	s.turned(PI, _bench.bind(s), Vector3(-0.4, 0, 4.0))
	return s


## Part of a round wall from angle to angle.
func _arc(s: PropShape, radius: float, from: float, to: float, low: float, high: float, colour: Color) -> void:
	var rows := [PackedVector3Array(), PackedVector3Array()]
	for k in 6:
		var a := lerpf(from, to, k / 5.0)
		for end in 2:
			rows[end].append(Vector3(cos(a) * radius, high if end == 0 else low, -sin(a) * radius))
	s.skin(rows, colour)


func _tower(s: PropShape) -> void:
	const DECK := 1.35
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.7, 0.7]:
			s.box(Vector3(0.10, 2.75, 0.10), Vector3(x, 1.37, z), BLUE, 0.015)
	s.box(Vector3(1.5, 0.08, 1.5), Vector3(0, DECK, 0), WOOD, 0.01)
	s.drift(Vector2(1.4, 1.4), Vector3(0, DECK + 0.04, 0), 0.10)
	s.box(Vector3(1.3, 0.62, 0.04), Vector3(0, DECK + 0.42, 0.7), YELLOW, 0.01)
	s.box(Vector3(1.3, 0.62, 0.04), Vector3(0, DECK + 0.42, -0.7), RED, 0.01)
	s.box(Vector3(1.3, 0.55, 0.04), Vector3(0, 0.45, -0.7), BLUE, 0.01)
	s.disc(0.2, Vector3(0, DECK + 0.42, 0.725), RED, 0.02, 14)
	# Four roof sides in turn red and yellow, snow over the ridge.
	s.snow = 0.2
	for k in 4:
		s.turned(k * PI * 0.5, s.skin.bind([PackedVector3Array([Vector3(-0.02, 3.72, 0.02), Vector3(0.02, 3.72, 0.02)]), PackedVector3Array([Vector3(-0.98, 2.68, 0.98), Vector3(0.98, 2.68, 0.98)])], RED if k % 2 else YELLOW))
	s.snow = 0.45
	s.turned(PI * 0.25, s.lathe.bind([0.86, 3.12, 0.80, 3.20, 0.36, 3.56, 0.001, 3.84], PropShape.SNOW, 4, Vector3.ZERO, false, true))
	# Slide along +X.
	var rows := []
	for across: Array in [[-0.27, 0.22], [-0.26, 0.02], [0.0, 0.0], [0.26, 0.02], [0.27, 0.22]]:
		var row := PackedVector3Array()
		for k in 9:
			var u := k / 8.0
			row.append(Vector3(0.75 + u * 2.7, DECK * (1.0 - smoothstep(-0.12, 0.92, u)) * 1.04 + 0.22 + across[1], across[0]))
		rows.append(row)
	s.skin(rows, BLUE)
	for row: PackedVector3Array in [rows[0], rows[4]]:
		s.tube(row, [0.028], BLUE, 5)
	for k in 5:
		s.box(Vector3(0.05, 0.05, 0.6), Vector3(-0.8 - (4 - k) * 0.12, 0.25 + k * 0.26, 0), RED)
	for z: float in [-0.32, 0.32]:
		s.bar(Vector3(-1.32, 0, z), Vector3(-0.72, 1.45, z), 0.05, BLUE)


func bench(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 90.0
	_bench(s)
	return s


## Cast iron sides and brown planks.
func _bench(s: PropShape) -> void:
	for x: float in [-0.8, 0.8]:
		s.tube([Vector3(x, 0, 0.26), Vector3(x, 0.24, 0.18), Vector3(x, 0.42, 0.24)], [0.03, 0.025], IRON, 5)
		s.tube([Vector3(x, 0, -0.26), Vector3(x, 0.26, -0.16), Vector3(x, 0.46, -0.20), Vector3(x, 0.92, -0.34)], [0.03, 0.025], IRON, 5)
		s.tube([Vector3(x, 0.40, 0.24), Vector3(x, 0.62, 0.20), Vector3(x, 0.66, -0.24)], [0.02], IRON, 5)
		s.box(Vector3(0.05, 0.04, 0.46), Vector3(x, 0.40, 0), IRON)
	for z: float in [-0.15, -0.03, 0.09, 0.21]:
		s.box(Vector3(1.9, 0.035, 0.09), Vector3(0, 0.44, z), BROWN, 0.006)
	for k in 3:
		s.moved(Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(0, 0.60 + k * 0.13, -0.22 - k * 0.04)), s.box.bind(Vector3(1.9, 0.095, 0.035), Vector3.ZERO, BROWN, 0.006))
	s.drift(Vector2(1.86, 0.44), Vector3(0, 0.455, 0.03), 0.13, 6)
	s.drift(Vector2(1.88, 0.07), Vector3(0, 0.92, -0.31), 0.06, 5)


## Brown slats around the bins, open towards the road.
func bin_shelter(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	var half: float = o.get("long", 8.0) * 0.5
	const DEEP := 1.9
	const TOP := 2.0
	s.box(Vector3(half * 2.0 + 0.1, 0.10, DEEP + 0.1), Vector3(0, 0.05, 0), CONCRETE)
	var walls := roundi(half / 1.35)
	for k in walls + 1:
		var x := lerpf(-half, half, float(k) / walls)
		for z: float in ([-DEEP * 0.5, DEEP * 0.5] if k in [0, walls] or k % 2 == 0 else [-DEEP * 0.5]):
			s.box(Vector3(0.09, TOP, 0.09), Vector3(x, TOP * 0.5, z), IRON)
	for k in 12:
		var y := 0.22 + k * 0.155
		s.box(Vector3(half * 2.0, 0.115, 0.03), Vector3(0, y, -DEEP * 0.5 + 0.05), BROWN)
		for x: float in [-half, 0.0, half]:
			s.box(Vector3(0.03, 0.115, DEEP), Vector3(x, y, 0), BROWN)
	for k in 3:
		s.box(Vector3(half * 2.0 + 0.1, 0.115, 0.03), Vector3(0, TOP - 0.06 - k * 0.155, DEEP * 0.5 + 0.05), BROWN)
	s.box(Vector3(half * 2.0 + 0.24, 0.06, DEEP + 0.3), Vector3(0, TOP + 0.03, 0), Color(0.24, 0.15, 0.10, 0.35))
	s.drift(Vector2(half * 2.0 + 0.2, DEEP + 0.26), Vector3(0, TOP + 0.06, 0), 0.20, 10)
	s.box(Vector3(1.5, 0.28, 0.01), Vector3(-half * 0.5, TOP - 0.21, DEEP * 0.5 + 0.075), Color(0.05, 0.32, 0.62, 0.25))
	s.box(Vector3(1.5, 0.28, 0.01), Vector3(half * 0.5, TOP - 0.21, DEEP * 0.5 + 0.075), Color(0.45, 0.46, 0.47, 0.25))
	# Two bins on either side of the wall in the middle.
	for k in 4:
		var x := half * (-0.5 if k < 2 else 0.5) + (-0.82 if k % 2 == 0 else 0.82)
		_bin(s, Vector3(x, 0.10, -0.05 + 0.06 * (k % 3)), [BLUE, BLUE, Color(0.32, 0.33, 0.34, 0.27), BLUE][k], k == 2)
	for spot: Array in [[-half * 0.5, 0.60, IRON], [half * 0.5 - 0.1, 0.65, Color(0.30, 0.31, 0.34, 0.15)], [half * 0.5 + 0.35, 0.60, IRON]]:
		_bag(s, Vector3(spot[0], 0.1, spot[1]), 0.24, spot[2])
	return s


## A big container on wheels with a rounded lid, open when `gaping`.
func _bin(s: PropShape, foot: Vector3, colour: Color, gaping: bool) -> void:
	s.moved(Transform3D(Basis.IDENTITY, foot), func() -> void:
		s.moved(Transform3D(Basis.IDENTITY, Vector3(0, 0.68, 0)), func() -> void:
			var ring := func(y: float, half: Vector2) -> PackedVector3Array:
				return [Vector3(-half.x, y, half.y), Vector3(half.x, y, half.y), Vector3(half.x, y, -half.y), Vector3(-half.x, y, -half.y), Vector3(-half.x, y, half.y)]
			var high: PackedVector3Array = ring.call(0.46, Vector2(0.66, 0.50))
			var low: PackedVector3Array = ring.call(-0.50, Vector2(0.56, 0.40))
			for k in 4:
				s.skin([PackedVector3Array([high[k], high[k + 1]]), PackedVector3Array([low[k], low[k + 1]])], colour))
		s.box(Vector3(1.40, 0.07, 1.08), Vector3(0, 1.15, 0), colour, 0.02)
		if gaping:
			for k in 5:
				_bag(s, Vector3(-0.45 + k * 0.22, 1.08, 0.08 * (k % 2)), 0.2, [IRON, RED, IRON, Color(0.62, 0.62, 0.60, 0.2), IRON][k])
		else:
			var rows := []
			for k in 6:
				var a := PI * k / 5.0
				rows.append(PackedVector3Array([Vector3(-0.68, 1.18 + sin(a) * 0.20, -cos(a) * 0.52), Vector3(0.68, 1.18 + sin(a) * 0.20, -cos(a) * 0.52)]))
			s.skin(rows, colour.lightened(0.06))
		s.box(Vector3(0.40, 0.26, 0.008), Vector3(0.05, 0.80, 0.475), WHITE)
		for x: float in [-0.45, 0.45]:
			s.box(Vector3(0.06, 0.17, 0.17), Vector3(x, 0.08, 0.32), IRON, 0.02))


func _bag(s: PropShape, foot: Vector3, size: float, colour: Color) -> void:
	s.lathe([size * 0.85, 0.0, size * 1.08, size * 0.35, size * 0.98, size * 0.8, size * 0.55, size * 1.18, size * 0.14, size * 1.34, size * 0.11, size * 1.42, size * 0.24, size * 1.6], colour, 7, foot, true)


## Grey skip full of red rubbish bags.
func skip(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 160.0
	const GREY := Color(0.42, 0.44, 0.45, 0.3)
	var top := [Vector3(-1.9, 1.45, 0.95), Vector3(1.9, 1.45, 0.95), Vector3(1.9, 1.45, -0.95), Vector3(-1.9, 1.45, -0.95)]
	var low := [Vector3(-1.15, 0.12, 0.85), Vector3(1.15, 0.12, 0.85), Vector3(1.15, 0.12, -0.85), Vector3(-1.15, 0.12, -0.85)]
	for k in 4:
		var n := (k + 1) % 4
		s.skin([PackedVector3Array([top[k], top[n]]), PackedVector3Array([low[k], low[n]])], GREY)
		s.bar(top[k], top[n], 0.10, GREY)
		s.bar(low[k], low[n], 0.10, IRON)
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.bar(Vector3(x * 1.25, 1.42, z * 0.97), Vector3(x * 0.85, 0.14, z * 0.87), 0.09, GREY)
	for x: float in [-0.8, 0.8]:
		s.tube([Vector3(x, 0.9, 0.96), Vector3(x, 0.9, 1.1)], [0.05], IRON, 6)
	s.box(Vector3(3.4, 0.05, 1.8), Vector3(0, 1.0, 0), Color(0.22, 0.18, 0.15, 0.45))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 20:
		var spot := Vector3((k % 7 - 3) * 0.48 + rng.randf_range(-0.12, 0.12), 0.98 + 0.26 * float(k > 13) + rng.randf_range(0.0, 0.08), (k / 7 - 1) * 0.52 * float(k <= 13) + rng.randf_range(-0.2, 0.2))
		_bag(s, spot, rng.randf_range(0.27, 0.36), [Color(0.70, 0.06, 0.05, 0.16), Color(0.62, 0.05, 0.05, 0.16), Color(0.12, 0.12, 0.13, 0.14)][0 if k % 5 < 3 else k % 5 - 2])
	return s


## Frame for beating carpets.
func carpet_bar(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 110.0
	const GREEN := Color(0.16, 0.33, 0.24, 0.3)
	for x: float in [-1.5, 1.5]:
		s.tube([Vector3(x, 0, 0), Vector3(x, 1.9, 0)], [0.045], GREEN, 7)
	for y: float in [1.25, 1.88]:
		s.tube([Vector3(-1.5, y, 0), Vector3(1.5, y, 0)], [0.04], GREEN, 7)
		s.drift(Vector2(3.0, 0.07), Vector3(0, y + 0.035, 0), 0.05, 6)
	return s


## Two T posts with four lines, and what somebody forgot on them.
func clothes_line(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 90.0
	for x: float in [-3.0, 3.0]:
		s.tube([Vector3(x, 0, 0), Vector3(x, 2.1, 0)], [0.04], ZINC, 7)
		s.tube([Vector3(x, 2.1, -0.75), Vector3(x, 2.1, 0.75)], [0.03], ZINC, 6)
	for k in 4:
		var z := -0.66 + k * 0.44
		s.tube([Vector3(-3, 2.12, z), Vector3(-1.2, 2.02, z), Vector3(1.2, 2.02, z), Vector3(3, 2.12, z)], [0.006], WHITE, 3)
	s.snow = 0.15
	for one: Array in [[-1.3, -0.22, 0.75, 1.0, Color(0.72, 0.73, 0.76, 0.45)], [0.9, 0.22, 0.5, 0.62, Color(0.45, 0.13, 0.12, 0.45)]]:
		var rows := []
		for r in 3:
			var row := PackedVector3Array()
			for c in 7:
				row.append(Vector3(one[0] + (c / 6.0 - 0.5) * one[2], 2.03 - r * 0.5 * one[3], one[1] + 0.035 * sin(c * 2.1) * r * 0.5))
			rows.append(row)
		s.skin(rows, one[4])
	return s


# --- On the ground -------------------------------------------------------------------------

## An iron cover, warm from below: the snow around it has melted to wet asphalt.
func manhole(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 70.0
	s.shadows = false
	s.snow = 0.0
	const WET := Color(0.17, 0.17, 0.18, 0.10)
	var rows := [PackedVector3Array(), PackedVector3Array()]
	for k in 21:
		var a := TAU * k / 20.0
		var r := 0.88 * (1.0 + 0.09 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0))
		rows[0].append(Vector3(cos(a) * 0.3, 0.010, -sin(a) * 0.3))
		rows[1].append(Vector3(cos(a) * r, 0.006, -sin(a) * r))
	s.skin(rows, WET, true)
	s.lathe([0.36, 0.0, 0.36, 0.022, 0.32, 0.022, 0.32, 0.014, 0.30, 0.014, 0.30, 0.020, 0.001, 0.020], IRON, 20)
	for k in 5:
		s.box(Vector3(0.045, 0.008, 0.52 - absf(k - 2) * 0.09), Vector3((k - 2) * 0.10, 0.023, 0), ZINC)
	return s


## A row of round concrete stones along X, `count` of them.
func bollards(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 130.0
	var count: int = o.get("count", 5)
	for k in count:
		var x: float = (k - (count - 1) * 0.5) * o.get("step", 1.5)
		s.snow = 0.25
		s.lathe([0.26, 0.0, 0.26, 0.12, 0.33, 0.16, 0.41, 0.32, 0.42, 0.48, 0.36, 0.66, 0.22, 0.79, 0.001, 0.84], CONCRETE, 14, Vector3(x, 0, 0), true)
		s.snow = 0.45
		s.lathe([0.27, 0.745, 0.22, 0.83, 0.10, 0.90, 0.001, 0.92], PropShape.SNOW, 10, Vector3(x, 0, 0), true)
	return s


func planter(_o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 100.0
	s.box(Vector3(1.5, 0.62, 0.8), Vector3(0, 0.33, 0), GRANITE, 0.03)
	s.box(Vector3(1.6, 0.10, 0.9), Vector3(0, 0.62, 0), GRANITE, 0.02)
	s.drift(Vector2(1.5, 0.8), Vector3(0, 0.66, 0), 0.20)
	for k in 9:
		var foot := Vector3(-0.55 + k * 0.137, 0.7, 0.12 * sin(k * 2.7))
		s.bar(foot, foot + Vector3(0.12 * sin(k * 1.9), 0.42 + 0.14 * sin(k * 3.1), 0.12 * cos(k * 2.3)), 0.014, Color(0.26, 0.18, 0.13, 0.45))
	return s


## What the ploughs left at the kerb: grey, lumpy, up to 1.6 m high. `pick` chooses one of four.
func snow_heap(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 160.0
	s.snow = 0.72
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + o.get("pick", 0) % 4
	var size := Vector2(rng.randf_range(3.0, 4.2), rng.randf_range(1.7, 2.3))
	var high: float = o.get("height", rng.randf_range(1.0, 1.5))
	var lumps := []
	for k in 9:
		lumps.append([Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.6, 0.6)), rng.randf_range(0.28, 0.55), rng.randf_range(0.35, 1.0)])
	lumps[0] = [Vector2(rng.randf_range(-0.25, 0.25), 0), 0.75, 1.0]
	const COLS := 18
	const ROWS := 12
	var rows := []
	for r in ROWS + 1:
		var row := PackedVector3Array()
		for c in COLS + 1:
			var p := Vector2(c * 2.0 / COLS - 1.0, r * 2.0 / ROWS - 1.0)
			var h := 0.0
			for lump: Array in lumps:
				h = maxf(h, lump[2] * maxf(0.0, 1.0 - pow(p.distance_to(lump[0]) / lump[1], 2.0)))
			var rim := clampf((1.0 - pow(pow(p.x, 4.0) + pow(p.y, 4.0), 0.25)) * 4.0, 0.0, 1.0)
			var crumb := 0.12 * rng.randf() * rim
			row.append(Vector3(p.x * size.x * 0.5 + 0.05 * rng.randf(), (sqrt(h) * 0.85 + crumb) * high * rim - 0.15 * (1.0 - rim), p.y * size.y * 0.5))
		rows.append(row)
	s.skin(rows, SLUSH)
	# Frozen clods that rolled down.
	for k in 10:
		var a := rng.randf() * TAU
		var clod := rng.randf_range(0.05, 0.13)
		s.moved(Transform3D(Basis.from_euler(Vector3(a, a * 2.0, a * 3.0)), Vector3(cos(a) * size.x * 0.50, clod * 0.3, sin(a) * size.y * 0.52)), s.box.bind(Vector3(clod * 2.0, clod * 1.4, clod * 1.7), Vector3.ZERO, SLUSH, clod * 0.45))
	return s


## A row of poles with flags that hang in the cold.
func flags(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 220.0
	var cloths: Array = o.get("colours", [Color(0.80, 0.80, 0.80), Color(0.08, 0.20, 0.60), Color(0.70, 0.06, 0.06), Color(0.10, 0.36, 0.24)])
	for i in cloths.size():
		var x := (i - (cloths.size() - 1) * 0.5) * 1.6
		s.lathe([0.16, 0.0, 0.16, 0.06, 0.055, 0.08, 0.035, 7.4, 0.06, 7.42, 0.05, 7.52, 0.001, 7.55], WHITE, 8, Vector3(x, 0, 0))
		var rows := []
		for r in 7:
			var row := PackedVector3Array()
			var v := r / 6.0
			for c in 9:
				var u := c / 8.0
				row.append(Vector3(x + 0.05 + u * lerpf(0.75, 0.42, v), 7.25 - v * 1.7 - u * lerpf(0.85, 0.35, v), 0.11 * sin(u * 9.0 + v * 2.0 + i) * (0.3 + v)))
			rows.append(row)
		s.snow = 0.1
		s.skin(rows, Color(cloths[i], 0.45))
		s.snow = 0.45
	return s


## Granite parapets around stairs down to an underpass. One comes up towards the front;
## there is no real hole, only steps that grow lighter towards the lamps below.
func parapet_stair(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 200.0
	const WARM := Color(1.0, 0.70, 0.36)
	var half: float = o.get("wide", 3.4) * 0.5
	var long: float = o.get("long", 8.0)
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(0.42, 0.95, long), Vector3(side * (half + 0.21), 0.47, 0), GRANITE, 0.02)
		s.box(Vector3(0.54, 0.10, long + 0.1), Vector3(side * (half + 0.21), 0.99, 0), GRANITE, 0.02)
		s.drift(Vector2(0.52, long), Vector3(side * (half + 0.21), 1.03, 0), 0.15, 8)
		for k in 5:
			var z := long * 0.5 - (k + 0.5) * long / 5.0
			s.box(Vector3(0.012, 0.80, long / 5.0), Vector3(side * (half - 0.008), 0.50, z), PropShape.lit(WARM, 0.06 * pow(2.1, k)))
		s.tube([Vector3(side * (half - 0.10), 0.92, long * 0.5), Vector3(side * (half - 0.10), 0.55, -long * 0.5 + 0.5)], [0.025], ZINC, 6)
	s.box(Vector3(half * 2.0 + 0.84, 0.95, 0.42), Vector3(0, 0.47, -long * 0.5 - 0.21), GRANITE, 0.02)
	s.box(Vector3(half * 2.0 + 0.96, 0.10, 0.54), Vector3(0, 0.99, -long * 0.5 - 0.21), GRANITE, 0.02)
	s.drift(Vector2(half * 2.0 + 0.9, 0.52), Vector3(0, 1.03, -long * 0.5 - 0.21), 0.15, 8)
	s.box(Vector3(half * 2.0, 0.85, 0.012), Vector3(0, 0.50, -long * 0.5 + 0.01), PropShape.lit(WARM, 0.9))
	var steps := int(long / 0.32)
	for k in steps:
		var u := (k + 0.5) / steps
		var glow := 0.02 * exp(u * 3.6)
		s.box(Vector3(half * 2.0, 0.01, 0.23), Vector3(0, 0.025, long * (0.5 - u)), PropShape.lit(WARM, glow))
	s.box(Vector3(half * 2.0, 0.02, long), Vector3(0, 0.01, 0), Color(0.12, 0.11, 0.10, 0.3))
	s.light(Vector3(0, 1.7, -long * 0.3), WARM, 9.0, 9.0)
	s.halo(Vector3(0, 0.55, -long * 0.5 - 0.21), WARM, 6.5, 0.4)
	return s
