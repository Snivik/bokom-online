extends SceneTree
## Draws the two pictures that every road is made of. Run it after changing something here:
##
##     godot --headless --path game -s "$PWD/tools/make_road.gd"
##
## textures/asphalt.png, 1.8 m of worn asphalt that repeats: which way the surface leans
## (red, green), how bright the stone is (blue), cracks (alpha).
## textures/road_signs.png, what is painted on lanes, after ГОСТ Р 51256: white (red), red
## (green) and black (blue) paint. The last two are iron: shape, height and grime.

const SIZE := 1024
const COLUMNS := 8
const CELL := Vector2i(128, 512)

var _dice := RandomNumberGenerator.new()


func _init() -> void:
	_dice.seed = 1905
	var folder := ProjectSettings.globalize_path("res://textures/")
	_asphalt().save_png(folder + "asphalt.png")
	_signs().save_png(folder + "road_signs.png")
	quit()


# --- Asphalt ------------------------------------------------------------------------

## Points scattered one to a cell of a grid that wraps round: x, y, size and tone.
func _stones(cells: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in cells * cells:
		out.append_array([_dice.randf_range(0.08, 0.92), _dice.randf_range(0.08, 0.92), _dice.randf(), _dice.randf()])
	return out


## The two nearest points: how far, in cells, and the number of the nearest.
static func _nearest(at: Vector2, cells: int, points: PackedFloat32Array) -> Vector3:
	var cell := Vector2i(at.floor())
	var first := 9.0
	var second := 9.0
	var which := 0
	for y in range(-1, 2):
		for x in range(-1, 2):
			var i := (posmod(cell.y + y, cells) * cells + posmod(cell.x + x, cells)) * 4
			var away := Vector2(cell.x + x + points[i], cell.y + y + points[i + 1]).distance_to(at)
			if away < first:
				second = first
				first = away
				which = i
			elif away < second:
				second = away
	return Vector3(first, second, which)


func _asphalt() -> Image:
	var big := _stones(72) # stones of up to 25 mm, polished by years of studded tyres
	var small := _stones(190)
	var plates := _stones(7) # what the cracks run between
	var chips := _stones(26)
	var soft := FastNoiseLite.new()
	soft.frequency = 0.006
	soft.fractal_octaves = 2
	var bend := soft.get_seamless_image(SIZE, SIZE)
	soft.seed = 5
	var other := soft.get_seamless_image(SIZE, SIZE)
	soft.frequency = 0.05
	var rough := soft.get_seamless_image(SIZE, SIZE)
	var tall := PackedFloat32Array()
	var tone := PackedFloat32Array()
	var crack := PackedFloat32Array()
	for list: PackedFloat32Array in [tall, tone, crack]:
		list.resize(SIZE * SIZE)
	var rows := []
	rows.resize(SIZE)
	var work := WorkerThreadPool.add_group_task(func(y: int) -> void:
		var row := PackedFloat32Array()
		for x in SIZE:
			var at := Vector2(x, y) / SIZE
			var wave := Vector2(bend.get_pixel(x, y).r, other.get_pixel(x, y).r)
			var a := _nearest(at * 72.0, 72, big)
			var b := _nearest(at * 190.0, 190, small)
			# Three stones in four stand out, flat on top; sand and tar fill the rest.
			var wide := 0.34 + 0.34 * big[int(a.z) + 2]
			var stone := smoothstep(wide, wide * 0.55, a.x) * (1.0 if big[int(a.z) + 3] > 0.25 else 0.0) * smoothstep(0.0, 0.16, a.y - a.x)
			var sand := smoothstep(0.55, 0.15, b.x)
			var height := maxf(stone, sand * 0.45) + (wave.x - 0.5) * 0.35
			var bright := stone * (0.35 + 0.65 * big[int(a.z) + 3]) + (1.0 - stone) * sand * 0.45 * small[int(b.z) + 3]
			var shake := Vector2(rough.get_pixel(x, y).r, rough.get_pixel((x + 333) % SIZE, (y + 517) % SIZE).r) - Vector2.ONE * 0.5
			# Long cracks, and where the road is tired a net of short ones.
			var c := _nearest(at * 7.0 + (wave - Vector2.ONE * 0.5) * 1.2 + shake * 0.30, 7, plates)
			var d := _nearest(at * 26.0 + shake * 0.55, 26, chips)
			var line := smoothstep(0.030, 0.006, c.y - c.x) * smoothstep(0.34, 0.46, wave.y)
			line = maxf(line, smoothstep(0.10, 0.03, d.y - d.x) * smoothstep(0.62, 0.70, wave.x) * 0.8)
			row.append_array([height, bright, line])
		rows[y] = row, SIZE, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(work)
	for y in SIZE:
		for x in SIZE:
			tall[y * SIZE + x] = rows[y][x * 3]
			tone[y * SIZE + x] = rows[y][x * 3 + 1]
			crack[y * SIZE + x] = rows[y][x * 3 + 2]
	var bytes := PackedByteArray()
	for y in SIZE:
		for x in SIZE:
			var lean_x := tall[y * SIZE + (x + 1) % SIZE] - tall[y * SIZE + posmod(x - 1, SIZE)]
			var lean_y := tall[(y + 1) % SIZE * SIZE + x] - tall[posmod(y - 1, SIZE) * SIZE + x]
			bytes.append_array([clampi(int(127.5 + lean_x * 150.0), 0, 255), clampi(int(127.5 + lean_y * 150.0), 0, 255), clampi(int(tone[y * SIZE + x] * 255.0), 0, 255), clampi(int(crack[y * SIZE + x] * 255.0), 0, 255)])
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes)


# --- Paint --------------------------------------------------------------------------

## Shapes in metres: x to the right, y forward, (0, 0) in the middle.
func _signs() -> Image:
	var all := Image.create(CELL.x * COLUMNS, CELL.y * 2, false, Image.FORMAT_RGBA8)
	all.fill(Color(0, 0, 0, 1))
	var ahead := [_box(-0.09, -2.5, 0.09, 0.5), PackedVector2Array([Vector2(-0.35, 0.45), Vector2(0.0, 2.5), Vector2(0.35, 0.45)])]
	var stem := [_box(-0.09, -2.5, 0.09, -0.2)]
	var right := [PackedVector2Array([Vector2(-0.09, -0.25), Vector2(0.09, -0.75), Vector2(0.30, 0.35), Vector2(0.30, 1.05), Vector2(0.16, 1.05)]), PackedVector2Array([Vector2(0.26, -0.2), Vector2(0.74, 0.9), Vector2(0.26, 1.75)])]
	var left := right.map(_mirrored)
	var sizes := Vector2(1.6, 5.2)
	# Where one may also go on, the head to the side sits below the other one.
	var lower := func(shape: PackedVector2Array) -> PackedVector2Array: return Transform2D(0.0, Vector2(0.0, -1.15)) * shape
	var words := {0: ahead, 1: stem + right, 2: stem + left, 3: ahead + right.map(lower), 4: ahead + left.map(lower), 5: stem + right + left}
	for i: int in words:
		_draw(all, i, sizes, [words[i]])
	_draw(all, 6, Vector2(1.7, 4.2), [_letter([[-0.68, -2.0, 0.0, 2.0], [0.68, -2.0, 0.0, 2.0], [-0.42, -0.62, 0.42, -0.62]], 0.24, 0.42)])
	for one: Array in [[7, "50"], [8, "60"], [9, "40"]]: # 1.24.2, the sign lying in the lane
		var digits := _digit(one[1][0], -0.30) + _digit(one[1][1], 0.30)
		_draw(all, one[0], Vector2(1.7, 4.2), [[_ring(0.80, 2.0)], [_ring(0.80, 2.0)], digits], _ring(0.62, 1.66))
	_draw(all, 10, sizes, [[_box(-0.09, -2.5, 0.09, -0.6), PackedVector2Array([Vector2(-0.09, -0.6), Vector2(0.09, -0.6), Vector2(-0.30, 1.1), Vector2(-0.46, 1.0)]), PackedVector2Array([Vector2(-0.12, 0.75), Vector2(-0.62, 2.5), Vector2(-0.70, 0.55)])]]) # 1.19, this lane ends
	_iron(all, 14, false)
	_iron(all, 15, true)
	return all


static func _box(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


static func _mirrored(shape: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in shape:
		out.append(Vector2(-p.x, p.y))
	return out


static func _ring(wide: float, long: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		out.append(Vector2(cos(i * TAU / 48.0) * wide, sin(i * TAU / 48.0) * long))
	return out


## Strokes as thick as `wide` across the lane and `long` along it, as painted letters are drawn out.
static func _letter(strokes: Array, wide: float, long: float) -> Array:
	var out := []
	for s: Array in strokes:
		var a := Vector2(s[0], s[1])
		var b := Vector2(s[2], s[3])
		var flat := absf(a.y - b.y) < absf(a.x - b.x)
		var half := Vector2(0, long * 0.5) if flat else Vector2(wide * 0.5, 0)
		out.append(PackedVector2Array([a - half, a + half, b + half, b - half]))
	return out


static func _digit(which: String, x: float) -> Array:
	var bars := {"0": "abcdef", "4": "bcfg", "5": "acdfg", "6": "acdefg"}
	var at := {"a": [-0.16, 0.95, 0.16, 0.95], "b": [0.16, 0.0, 0.16, 1.08], "c": [0.16, -1.08, 0.16, 0.0], "d": [-0.16, -0.95, 0.16, -0.95], "e": [-0.16, -1.08, -0.16, 0.0], "f": [-0.16, 0.0, -0.16, 1.08], "g": [-0.16, 0.0, 0.16, 0.0]}
	var out := []
	for bar: String in bars[which]:
		var s: Array = at[bar]
		out.append_array(_letter([[s[0] + x, s[1], s[2] + x, s[3]]], 0.13, 0.27))
	return out


## Up to three paints, one to a colour of the picture. `inner` keeps the second to a rim.
func _draw(all: Image, which: int, sizes: Vector2, paints: Array, inner := PackedVector2Array()) -> void:
	var corner := Vector2i(which % COLUMNS * CELL.x, which / COLUMNS * CELL.y)
	for y in CELL.y:
		for x in CELL.x:
			var share := [0.0, 0.0, 0.0]
			for k in 9:
				var p := Vector2((x + (k % 3 + 0.5) / 3.0) / CELL.x - 0.5, 0.5 - (y + (k / 3 + 0.5) / 3.0) / CELL.y) * sizes
				for i in paints.size():
					if paints[i].any(func(shape: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, shape)) and not (i == 1 and Geometry2D.is_point_in_polygon(p, inner)):
						share[i] += 1.0 / 9.0
			all.set_pixelv(corner + Vector2i(x, y), Color(share[0], share[1], share[2], 1.0))


## A round cover, or a grate over a drain. Red: the frame and all in it, green: height, blue: grime.
func _iron(all: Image, which: int, grate: bool) -> void:
	var corner := Vector2i(which % COLUMNS * CELL.x, which / COLUMNS * CELL.y)
	for y in CELL.y:
		for x in CELL.x:
			var p := Vector2((x + 0.5) / CELL.x - 0.5, 0.5 - (y + 0.5) / CELL.y) * 2.0
			var away := maxf(absf(p.x), absf(p.y)) if grate else p.length()
			var height := 0.8 if away > 0.84 else 0.0
			if away < 0.78:
				if grate:
					height = smoothstep(0.30, 0.42, absf(fposmod(p.y * 5.0, 1.0) - 0.5))
				else:
					var square := (p * 6.5).rotated(PI / 4.0)
					height = 0.35 + 0.65 * smoothstep(0.18, 0.28, minf(absf(fposmod(square.x, 1.0) - 0.5), absf(fposmod(square.y, 1.0) - 0.5)))
			all.set_pixelv(corner + Vector2i(x, y), Color(smoothstep(0.97, 0.94, away), height, smoothstep(0.76, 0.80, away) * smoothstep(0.86, 0.82, away), 1.0))
