class_name KitHauntsGrowth
## What grows on and beside the haunts, withered and snowed in: creeper on a wall, plants in tubs
## and on hooks, clipped bushes. All of it goes into a heap for `kit_haunts_growth.gdshader`,
## only the bare stems are for `kit_fence_twigs.gdshader`.


## A sheet of leaves and twigs between x0 and x1, from below the ground up to `top`, thicker in the
## middle, with a rounded shoulder on which snow lies.
static func ivy(on: Transform3D, x0: float, x1: float, top: float, thick: float, colour: Color, rng: RandomNumberGenerator, into: KitMarkHeap) -> void:
	const HIGH := [-1.6, 0.0, 0.35, 0.7, 0.9, 1.0]
	var many := maxi(2, roundi((x1 - x0) / 0.7))
	var rows: Array[PackedVector3Array] = []
	var bulge := PackedFloat32Array()
	var crest := PackedFloat32Array()
	for k in many + 1:
		bulge.append(rng.randf_range(0.75, 1.35))
		crest.append(rng.randf_range(-0.16, 0.14))
	for r in HIGH.size() + 1:
		var row := PackedVector3Array()
		for k in many + 1:
			var x := lerpf(x0, x1, float(k) / many) + (rng.randf_range(-0.12, 0.12) if k > 0 and k < many else 0.0)
			if r == HIGH.size():
				row.append(on * Vector3(x, top + crest[k] + 0.06, -0.05))
				continue
			var part: float = HIGH[r]
			var z := thick * bulge[k] * (0.75 + 0.25 * sin(clampf(part, 0.0, 1.0) * PI)) * (0.55 if r == HIGH.size() - 1 else 1.0) * rng.randf_range(0.85, 1.15)
			row.append(on * Vector3(x, part if part < 0.0 else part * top + crest[k] * part, z))
		rows.append(row)
	for r in rows.size() - 1:
		for k in many:
			into.use(colour.lerp(Color(0.30, 0.15, 0.11), rng.randf() * 0.6), [0.12, 0.14, 0.28, 0.55, 0.85, 1.0][r])
			into.quad(rows[r][k], rows[r + 1][k], rows[r + 1][k + 1], rows[r][k + 1])


## Bare stems a hand's breadth in front of the leaves, up to the sill and a little over it.
static func stems(on: Transform3D, x0: float, x1: float, top: float, out: float, into: KitMarkHeap) -> void:
	into.lamp = 3.7
	for row: Array in [[-0.6, top * 0.75, 0.75], [top * 0.75, top + 0.35, 0.5]]:
		into.use(Color.WHITE, row[2])
		into.quad(on * Vector3(x0, row[0], out), on * Vector3(x0, row[1], out * (1.0 if row[0] < 0.0 else 0.55)), on * Vector3(x1, row[1], out * (1.0 if row[0] < 0.0 else 0.55)), on * Vector3(x1, row[0], out))


## A withered plant that hangs from a hook, or stands if `up`.
static func tuft(into: KitMarkHeap, at: Vector3, r: float, tall: float, colour: Color, up: bool, rng: RandomNumberGenerator) -> void:
	var shape := [0.55, 0.85, 1.0, 0.9, 0.95, 0.7, 0.35] if up else [0.10, 0.28, 0.42, 0.62, 0.85, 1.0, 0.55]
	ragged(into, at - Vector3(0, 0.0 if up else tall, 0), shape.map(func(one: float) -> float: return one * r), tall, colour, colour.darkened(0.45), 0.5, int(70.0 + 60.0 * tall), rng, 0.13 if up else -0.17)


## A dark heart and leaves all round it, with the radius of each ring from the foot up. The tips
## point up, or down if `tip` is negative.
static func ragged(into: KitMarkHeap, at: Vector3, radii: Array, tall: float, tone: Color, deep: Color, snow: float, leaves: int, rng: RandomNumberGenerator, tip := 0.16) -> void:
	const SIDES := 7
	var step := tall / radii.size()
	var wide := func(r: float) -> float: return lerpf(radii[mini(int(r), radii.size() - 1)], radii[int(r) + 1] if int(r) + 1 < radii.size() else 0.0, fposmod(r, 1.0))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for r in radii.size():
		for k in SIDES:
			for corner: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 0)]:
				var way := Vector2.from_angle(TAU * (k + corner.x) / SIDES)
				var far: float = wide.call(float(r + corner.y)) * 0.82
				points.append(at + Vector3(way.x * far, (r + corner.y) * step, way.y * far))
				normals.append(Vector3(way.x, 0.25, way.y).normalized())
	into.use(deep, snow * 0.5)
	into._push(points, normals)
	for k in leaves:
		var r := pow(rng.randf(), 1.15) * radii.size()
		var way := Vector2.from_angle(rng.randf() * TAU)
		var far: float = wide.call(r) * rng.randf_range(0.70, 0.98)
		var out := Vector3(way.x, 0, way.y)
		var side := Vector3(-way.y, 0, way.x) * rng.randf_range(0.035, 0.075)
		var foot := at + out * far + Vector3(0, r * step, 0)
		var end := foot + out * rng.randf_range(0.02, 0.09) + Vector3(0, tip * rng.randf_range(0.7, 1.4), 0) + side * rng.randf_range(-1.0, 1.0)
		var normal := (out + Vector3(0, 0.45, 0) + side * rng.randf_range(-6.0, 6.0)).normalized()
		into.use(tone.lerp(deep, rng.randf() * 0.8), snow * rng.randf_range(0.6, 1.3))
		into._push(PackedVector3Array([foot + side, end, foot - side]), PackedVector3Array([normal, normal, normal]))


## Three looks of a thuja that the frost has browned.
static func bush(look: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + look
	var heap := KitMarkHeap.new()
	var tone: Color = [Color(0.78, 0.56, 0.26), Color(0.68, 0.54, 0.26), Color(0.80, 0.52, 0.27)][look]
	ragged(heap, Vector3.ZERO, [0.17, 0.24, 0.27, 0.27, 0.25, 0.23, 0.19, 0.14, 0.09], 1.66, tone, Color(0.38, 0.33, 0.16), 0.12, 150, rng)
	return heap.mesh()
