class_name ForestStock
extends RefCounted
## The trees that KitForest strews, grown from code: their meshes, the pictures of
## needles and twigs on their cards, and the pictures of far tree lines. Everything
## is drawn once with fixed seeds, on several threads while the forest is being laid out. That is why values
## out of lists say here what they are, and whole numbers are never divided: memory/godot-threads.md.
##
## All of a tree is one mesh with one material, so a kind of tree costs one draw call.
## In a mesh: COLOR.rgb paint, COLOR.a how readily snow stays; UV a place in the picture,
## or for bark 0 to 1 around and metres up; UV2.x what it is made of (see CARD and so on),
## UV2.y how much light gets there.

enum {CARD, PINE_BARK, BIRCH_BARK, GREY_BARK, TWIGS, LOOSE} # needles, bark, fine twigs, and twigs or blades that sway in the wind

## Numbers of the meshes. A near one and the cheap one with the same number are the same tree.
const PINE := 0
const SPRUCE := 4
const BIRCH := 7
const LEAF := 10
const CHEAP := 12 # more than this is the cheap copy of the one so many before it
const YOUNG := 24
const SHRUB := 26
const GRASS := 28
const REEDS := 29
const FALLEN := 30
const SHADE := 31 # of a pine, a spruce, a bare tree: never seen, they only throw shadows
const FAR := 34 # any tree so far away that a piece of a tree line will do
const MESHES := 35

const SIZE := 1024
const BOUGH := Rect2(0.0, 0.0, 0.5, 0.25)
const PADS: Array[Rect2] = [Rect2(0.5, 0.0, 0.25, 0.25), Rect2(0.75, 0.0, 0.25, 0.25)]
const HANGING := Rect2(0.0, 0.25, 0.5, 0.5)
const RISING := Rect2(0.5, 0.25, 0.5, 0.5)
const STEMS := Rect2(0.0, 0.75, 0.5, 0.25)
const BLADES := Rect2(0.5, 0.75, 0.25, 0.25)
const PLUMES := Rect2(0.75, 0.75, 0.25, 0.25)

const LINE_WIDE := 32.0 # metres of forest on a picture of a tree line
const LINE_TALL := 25.0
const LINES := 3 # pines, spruces, bare trees, one above the other
const SLICE := 7.0 # and of the piece that stands for a single tree
const LINE_SIZE := Vector2i(1024, 512)

const NEEDLES := Color(0.020, 0.034, 0.018)
const PINE_NEEDLES := Color(0.030, 0.042, 0.020)
const BIRCH_TWIG := Color(0.060, 0.044, 0.038)
const GREY_TWIG := Color(0.085, 0.074, 0.064)
const STRAW := Color(0.33, 0.27, 0.17)

var meshes: Array[ArrayMesh] = []
var picture: ImageTexture
var lines: ImageTexture
var spots := PackedVector2Array() # evenly but irregularly strewn over 64 x 64 m that repeat; any first part of them is so too

var _heaps: Array[Heap] = []
var _tiles: Array[Image] = []
var _work := -1


func _init() -> void:
	_heaps.resize(MESHES)
	_tiles.resize(8 + LINES)
	spots = _strew(64.0, 2.4)
	_work = WorkerThreadPool.add_group_task(_make, MESHES + _tiles.size(), -1, true)


func _make(i: int) -> void:
	if i < MESHES:
		_heaps[i] = _grow(i)
	else:
		_tiles[i - MESHES] = _draw(i - MESHES)


## Wait for the threads and hand everything to the graphics card.
func ready() -> void:
	if _work < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_work)
	_work = -1
	for heap in _heaps:
		meshes.append(heap.mesh())
	var all := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for i in 8:
		var where: Rect2 = [BOUGH, PADS[0], PADS[1], HANGING, RISING, STEMS, BLADES, PLUMES][i]
		all.blit_rect(_tiles[i], Rect2i(Vector2i.ZERO, _tiles[i].get_size()), Vector2i(where.position * SIZE))
	all.generate_mipmaps()
	picture = ImageTexture.create_from_image(all)
	all = Image.create(LINE_SIZE.x, LINE_SIZE.y * LINES, false, Image.FORMAT_RGBA8)
	for i in LINES:
		all.blit_rect(_tiles[8 + i], Rect2i(Vector2i.ZERO, LINE_SIZE), Vector2i(0, LINE_SIZE.y * i))
	all.generate_mipmaps()
	lines = ImageTexture.create_from_image(all)
	_heaps.clear()
	_tiles.clear()


## Points with at least `apart` metres between them, those that stand freest first.
static func _strew(wide: float, apart: float) -> PackedVector2Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var cells := int(wide / (apart / 1.4143))
	var cell := wide / cells
	var taken := PackedInt32Array()
	taken.resize(cells * cells)
	taken.fill(-1)
	var found := PackedVector2Array()
	var gap := apart * 2.6
	while true:
		var ring := ceili(gap / cell)
		var room := gap * gap
		var missed := 0
		while missed < 500:
			var p := Vector2(dice.randf(), dice.randf()) * wide
			var x := int(p.x / cell)
			var y := int(p.y / cell)
			var free := taken[y * cells + x] < 0
			var dy := -ring
			while free and dy <= ring:
				for dx in range(-ring, ring + 1):
					var other := taken[posmod(y + dy, cells) * cells + posmod(x + dx, cells)]
					if other >= 0:
						var off := (found[other] - p).abs()
						off = Vector2(minf(off.x, wide - off.x), minf(off.y, wide - off.y))
						if off.length_squared() < room:
							free = false
							break
				dy += 1
			if free:
				taken[y * cells + x] = found.size()
				found.append(p)
				missed = 0
			else:
				missed += 1
		if gap <= apart:
			return found
		gap = maxf(gap * 0.80, apart)
	return found


# --- Meshes -----------------------------------------------------------------------

class Heap:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()


	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = looks
		arrays[Mesh.ARRAY_INDEX] = order
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return made


	func corner(at: Vector3, normal: Vector3, colour: Color, uv: Vector2, look: Vector2) -> void:
		points.append(at)
		normals.append(normal)
		colours.append(colour)
		uvs.append(uv)
		looks.append(look)


	## Faces between rows of so many points that were added one after another.
	func sheet(first: int, rows: int, across: int) -> void:
		for r in rows - 1:
			for c in across - 1:
				var i := first + r * across + c
				for k: int in [i, i + across, i + 1, i + 1, i + across, i + across + 1]:
					order.append(k)


	## Something round. `light` holds one value for its foot and one for its tip.
	func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, stuff: int, paint: Color, light := Vector2.ONE) -> void:
		var first := points.size()
		var across := Vector3.ZERO
		var long := path[0].y if absf(path[0].y) < 1.0 else 0.0
		for i in path.size():
			var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			if i == 0:
				across = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
			else:
				long += path[i].distance_to(path[i - 1])
			across = (across - ahead * across.dot(ahead)).normalized()
			var up := across.cross(ahead)
			var lit := lerpf(light.x, light.y, float(i) / (path.size() - 1))
			for k in sides + 1:
				var a := TAU * k / sides
				var out := across * cos(a) + up * sin(a)
				corner(path[i] + out * radii[i], out, paint, Vector2(float(k) / sides, long), Vector2(stuff, lit))
		sheet(first, path.size(), sides + 1)


	## A flat picture with its foot in the middle of the lower side.
	func card(foot: Vector3, across: Vector3, up: Vector3, tile: Rect2, normal: Vector3, paint: Color, light := Vector2.ONE, stuff := CARD) -> void:
		var first := points.size()
		for r in 2:
			for c in 2:
				var uv := tile.position + tile.size * Vector2(0.004 + 0.992 * c, 0.996 - 0.992 * r)
				corner(foot + across * (c - 0.5) + up * r, (normal + across * (c - 0.5) * 0.5 / across.length()).normalized(), paint, uv, Vector2(stuff, light.y if r else light.x))
		sheet(first, 2, 2)


func _grow(i: int) -> Heap:
	if i < PINE + 4:
		return _pine(i, false)
	if i < SPRUCE + 3:
		return _spruce([18.0, 15.0, 21.0][i - SPRUCE], [2.7, 2.7, 3.0][i - SPRUCE], 200 + i)
	if i < BIRCH + 3:
		return _birch(i - BIRCH, false)
	if i < LEAF + 2:
		return _broadleaf(i - LEAF, false)
	if i < PINE + CHEAP + 4:
		return _pine(i - CHEAP, true)
	if i < SPRUCE + CHEAP + 3:
		return _cheap_spruce([18.0, 15.0, 21.0][i - CHEAP - SPRUCE], [2.7, 2.7, 3.0][i - CHEAP - SPRUCE], 200 + i)
	if i < BIRCH + CHEAP + 3:
		return _birch(i - CHEAP - BIRCH, true)
	if i < LEAF + CHEAP + 2:
		return _broadleaf(i - CHEAP - LEAF, true)
	if i < YOUNG + 2:
		return _spruce([3.4, 2.0][i - YOUNG], [1.0, 0.75][i - YOUNG], 300 + i, true)
	if i < SHRUB + 2:
		return _shrub(i - SHRUB)
	if i == GRASS or i == REEDS:
		return _tufts(i == REEDS)
	if i == FALLEN:
		return _fallen()
	if i == FAR:
		return _slice()
	return _shade(i - SHADE)


static func _dice(number: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	return dice


static func _around(turn: float, up := 0.0) -> Vector3:
	return Vector3(cos(turn), up, sin(turn))


## A trunk from under the ground to its tip: points and radii. `lean` and `bow` in metres.
static func _trunk(tall: float, thick: float, shares: Array, lean: Vector3, bow: Vector3, thin := 0.22) -> Array:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for t: float in shares:
		path.append(Vector3(0, t * tall, 0) + lean * pow(maxf(t, 0.0), 1.5) + bow * sin(clampf(t, 0.0, 1.0) * PI * 1.6))
		radii.append(thick * lerpf(1.0, thin, pow(maxf(t, 0.0), 0.9)) * (1.0 + 0.24 * exp(-maxf(t * tall, 0.0) * 2.6)))
	return [path, radii]


static func _on(trunk: Array, tall: float, t: float) -> Vector3:
	var path: PackedVector3Array = trunk[0]
	var y := t * tall
	for i in range(1, path.size()):
		if path[i].y >= y or i == path.size() - 1:
			return path[i - 1].lerp(path[i], clampf((y - path[i - 1].y) / (path[i].y - path[i - 1].y), 0.0, 1.0))
	return path[-1]


## A forest pine: a long bare trunk with a few dead stubs, and high up a loose crown of flat clouds.
func _pine(variant: int, cheap: bool) -> Heap:
	var heap := Heap.new()
	var dice := _dice(100 + variant)
	var tall: float = [21.5, 24.0, 19.5, 22.5][variant]
	var thick: float = [0.20, 0.25, 0.165, 0.22][variant]
	var from: float = [0.66, 0.70, 0.60, 0.63][variant] # share of its height where the crown begins
	var wide: float = [2.7, 3.3, 2.2, 3.0][variant]
	var lean: Vector3 = [Vector3(0.5, 0, 0.2), Vector3(-0.3, 0, 0.7), Vector3(1.3, 0, -0.4), Vector3(-0.9, 0, -0.6)][variant]
	var bow: Vector3 = _around(dice.randf() * TAU) * float([0.10, 0.14, 0.20, 0.26][variant])
	var bark := Color(1, 1, 1, 0.75)
	var fine := _trunk(tall, thick, [-0.04, 0.0, 0.015, 0.05, 0.16, 0.30, 0.45, 0.60, 0.74, 0.87, 0.97], lean, bow)
	if cheap:
		var rough := _trunk(tall, thick, [-0.04, 0.02, 0.30, 0.62, 0.95], lean, bow)
		heap.tube(rough[0], rough[1], 5, PINE_BARK, bark)
	else:
		heap.tube(fine[0], fine[1], 12, PINE_BARK, bark)
	for i in [7, 5, 9, 6][variant]: # branches that died in the shade
		var t := dice.randf_range(0.30, from)
		var turn := dice.randf() * TAU
		var long := dice.randf_range(0.35, 1.5)
		var tip := _around(turn, dice.randf_range(-0.35, 0.25)) * long
		if not cheap:
			var foot := _on(fine, tall, t)
			heap.tube(PackedVector3Array([foot, foot + tip]), PackedFloat32Array([0.022, 0.006]), 3, GREY_BARK, Color(1, 1, 1, 0.5))
	var many: int = [16, 19, 14, 17][variant]
	for i in many:
		var s := (i + dice.randf_range(-0.3, 0.3)) / many
		var t := lerpf(from, 0.96, clampf(s, 0.0, 1.0))
		var turn := i * 2.4 + dice.randf_range(-0.5, 0.5)
		var long := wide * pow(sin(PI * (0.20 + 0.68 * clampf(s, 0.0, 1.0))), 0.8) * dice.randf_range(0.62, 1.15)
		var rise := lerpf(0.10, 0.85, s) + dice.randf_range(-0.12, 0.12)
		var foot := _on(fine, tall, t)
		var out := _around(turn)
		var path := PackedVector3Array([foot, foot + out * long * 0.5 + Vector3(0, long * 0.5 * rise * 0.6, 0), foot + out * long * 0.95 + Vector3(0, long * rise, 0)])
		var paint := Color(PINE_NEEDLES, 0.75)
		var shaded := lerpf(0.62, 1.0, s)
		if cheap:
			if i & 1:
				heap.tube(PackedVector3Array([path[0], path[2]]), PackedFloat32Array([0.045, 0.012]), 3, PINE_BARK, bark, Vector2(0.7, 0.8))
			var at := path[1].lerp(path[2], 0.40)
			var size := Vector2(maxf(long * 1.25, 2.2), maxf(long * 0.72, 1.55)) * dice.randf_range(0.95, 1.1)
			for k in 2:
				_cloud(heap, at, turn + 0.5 + k * PI * 0.5, size, PADS[(i + k) & 1], paint, shaded, out)
			dice.randf()
			continue
		heap.tube(path, PackedFloat32Array([0.05, 0.032, 0.012]), 3, PINE_BARK, bark, Vector2(0.7, 0.9))
		for k in 4 if long > 1.7 else 3:
			var at := path[1].lerp(path[2], [1.0, 0.45, -0.10, -0.65][k]) + out.cross(Vector3.UP) * dice.randf_range(-0.38, 0.38) * long * 0.5 * float(k > 0) + Vector3(0, dice.randf_range(-0.1, 0.25), 0)
			var size := Vector2(dice.randf_range(1.5, 2.1), dice.randf_range(1.05, 1.45)) * (1.0 if k else 1.1)
			var spin := dice.randf() * PI
			for m in 2:
				_cloud(heap, at, spin + m * PI * 0.5, size, PADS[(i + k + m) & 1], paint, shaded, out)
			var x := _around(spin + 0.7, dice.randf_range(-0.2, 0.2)) * size.x
			var z := x.cross(Vector3.UP).normalized() * size.x * 0.9 + Vector3(0, dice.randf_range(-0.25, 0.25), 0)
			heap.card(at - z * 0.5 + Vector3(0, size.y * 0.12, 0), x, z, PADS[k & 1], Vector3(0, 1, 0), paint, Vector2.ONE * shaded * 0.8)
	return heap


## One upright card of a pine's crown.
static func _cloud(heap: Heap, at: Vector3, turn: float, size: Vector2, tile: Rect2, paint: Color, light: float, out: Vector3) -> void:
	heap.card(at - Vector3(0, size.y * 0.45, 0), _around(turn) * size.x, Vector3(0, size.y, 0), tile, out * 0.5 + Vector3(0, 0.8, 0), paint, Vector2(light * 0.55, light))


## Its boughs hang in rounds from the ground to the tip, each one bent down on both sides.
func _spruce(tall: float, wide: float, number: int, young := false) -> Heap:
	var heap := Heap.new()
	var dice := _dice(number)
	var paint := Color(NEEDLES, 1.0)
	# What one sees between the boughs is the dark inside of the tree.
	heap.tube(PackedVector3Array([Vector3(0, -0.6, 0), Vector3(0, 0.3, 0), Vector3(0, tall * 0.12, 0), Vector3(0, tall * 0.5, 0), Vector3(0, tall * 0.97, 0)]), PackedFloat32Array([0.26, 0.20, wide * 0.30, wide * 0.17, 0.02]) if not young else PackedFloat32Array([0.04, 0.04, 0.05, 0.03, 0.008]), 6, GREY_BARK, Color(0.30, 0.28, 0.26, 0.0), Vector2(0.2, 0.4))
	var y := 0.05
	var turn := 0.0
	while y < tall * 0.95:
		var t := y / tall
		var reach := wide * pow(1.0 - t, 0.80) * lerpf(0.90, 1.0, smoothstep(0.0, 0.10, t)) + 0.12
		var many := roundi(lerpf(9.0, 4.0, pow(t, 0.8))) if not young else 7
		turn += 0.9
		for i in many:
			var a := turn + TAU * i / many + dice.randf_range(-0.25, 0.25)
			var long := reach * dice.randf_range(0.76, 1.16)
			var half := (0.27 * long + 0.15) * dice.randf_range(0.85, 1.15)
			var low := y + dice.randf_range(-0.2, 0.2) * (1.0 if not young else 0.3)
			var out := _around(a)
			var side := (out.cross(Vector3.UP) + Vector3(0, dice.randf_range(-0.3, 0.3), 0)).normalized()
			var lift := lerpf(0.72, 0.62, t) * long * dice.randf_range(0.8, 1.2) if not young else 0.30 * long # the older, the lower they hang
			var three := t < (0.45 if young else 0.62)
			var first := heap.points.size()
			for r in 3:
				var along: float = [0.05, 0.56, 1.0][r]
				var at := out * long * along + Vector3(0, low + lift * float([1.0, 0.40, 0.0][r]), 0)
				var w := half * float([0.7, 1.0, 0.75][r])
				var light: float = [0.22, 0.72, 1.0][r]
				for c in (3 if three else 2):
					var v := float(c) / (2 if three else 1)
					var off := v * 2.0 - 1.0
					var hang := absf(off) * w * (0.62 if three else 0.2)
					heap.corner(at + side * off * w - Vector3(0, hang, 0), (out * 0.62 + side * off * 0.5 + Vector3(0, 0.75, 0)).normalized(), paint, BOUGH.position + BOUGH.size * Vector2(0.01 + 0.98 * along, 0.01 + 0.98 * v), Vector2(CARD, light))
			heap.sheet(first, 3, 3 if three else 2)
		y += lerpf(0.86, 0.48, t) if not young else lerpf(0.27, 0.15, t) * sqrt(tall / 2.5)
	# The leader
	for k in 2:
		heap.card(Vector3(0, tall * 0.91, 0), _around(k * PI * 0.5 + 0.4) * tall * 0.028, Vector3(0, tall * 0.09, 0), PADS[k], Vector3(0, 1, 0), paint)
	return heap


## Nine skirts whose rims are the tips of boughs.
func _cheap_spruce(tall: float, wide: float, number: int) -> Heap:
	var heap := Heap.new()
	var dice := _dice(number)
	var paint := Color(NEEDLES, 1.0)
	heap.tube(PackedVector3Array([Vector3(0, -0.6, 0), Vector3(0, 0.25, 0), Vector3(0, tall * 0.13, 0), Vector3(0, tall * 0.95, 0)]), PackedFloat32Array([0.2, 0.2, wide * 0.36, 0.02]), 5, GREY_BARK, Color(0.22, 0.25, 0.21, 0.0), Vector2(0.25, 0.5))
	const SKIRTS := 9
	for k in SKIRTS:
		var t := pow(float(k) / SKIRTS, 0.92)
		var next := pow(float(k + 1) / SKIRTS, 0.92)
		var many := 8 if k < 3 else (7 if k < 6 else 5)
		var reach := wide * pow(1.0 - t, 0.82) + 0.12
		var spin := dice.randf() * TAU
		var low := 0.05 + t * tall
		var high := minf(0.2 + next * tall + reach * 0.35, tall)
		for i in many:
			var first := heap.points.size()
			var a := spin + TAU * i / many
			var b := spin + TAU * (i + 1.12) / many
			var long := reach * dice.randf_range(0.85, 1.18)
			var drop := dice.randf_range(-0.25, 0.25) if k else dice.randf_range(-0.1, 0.15)
			for r in 2:
				for c in 2:
					var out := _around(b if c else a)
					var at := out * (long if r else reach * 0.12) + Vector3(0, low + drop if r else high, 0)
					heap.corner(at, (out * 0.7 + Vector3(0, 0.75, 0)).normalized(), paint, BOUGH.position + BOUGH.size * Vector2(0.99 if r else 0.12, 0.02 + 0.96 * c), Vector2(CARD, 1.0 if r else 0.35))
			heap.sheet(first, 2, 2)
	return heap


## White, slender, a little crooked, with fine twigs that hang from steep branches.
func _birch(variant: int, cheap: bool) -> Heap:
	var heap := Heap.new()
	var dice := _dice(400 + variant)
	var stems: int = [1, 2, 1][variant]
	for stem in stems:
		var tall := float([16.0, 13.5, 18.0][variant]) * (1.0 if stem == 0 else 0.86)
		var thick: float = [0.115, 0.09, 0.14][variant]
		var way := dice.randf() * TAU
		var lean := _around(way) * float([0.8, 1.5, 0.5][variant]) * (1.0 if stem == 0 else -1.0)
		var bow := _around(way + 1.3) * float([0.16, 0.12, 0.22][variant])
		var white := Color(1, 1, 1, 0.45)
		var fine := _trunk(tall, thick, [-0.05, 0.0, 0.03, 0.12, 0.25, 0.40, 0.56, 0.72, 0.88, 0.99], lean, bow, 0.10)
		if stem:
			var beside: PackedVector3Array = fine[0]
			for i in beside.size():
				beside[i] += _around(way) * -0.16
			fine[0] = beside
		if cheap:
			var rough: Array = [PackedVector3Array(), PackedFloat32Array()]
			for i: int in [0, 2, 5, 7]:
				rough[0].append(fine[0][i])
				rough[1].append(fine[1][i])
			heap.tube(rough[0], rough[1], 4, BIRCH_BARK, white)
		else:
			heap.tube(fine[0], fine[1], 9, BIRCH_BARK, white)
		var many: int = [14, 9, 16][variant]
		for i in many:
			var s := float(i) / many
			var t := lerpf(0.30, 0.95, s)
			var turn := i * 2.4 + dice.randf_range(-0.4, 0.4)
			var long := tall * 0.215 * pow(sin(PI * (0.22 + 0.66 * s)), 0.7) * dice.randf_range(0.7, 1.15)
			var foot := _on(fine, tall, t)
			var out := _around(turn)
			var path := PackedVector3Array([foot])
			for k in 3:
				path.append(foot + out * long * float([0.26, 0.58, 0.95][k]) + Vector3(0, long * float([0.40, 0.72, 0.80][k]), 0))
			var twigs := Color(BIRCH_TWIG, 0.35)
			if cheap:
				if i & 1:
					heap.tube(PackedVector3Array([path[0], path[3]]), PackedFloat32Array([0.026, 0.008]), 3, GREY_BARK, Color(0.7, 0.6, 0.55, 0.4))
				for k in 2:
					heap.card(path[1], _around(turn + float([0.35, 1.7][k])) * long * 1.25, Vector3(0, long * 1.05, 0) + out * long * 0.55, HANGING, Vector3(0, 1, 0) + out * 0.4, twigs, Vector2.ONE, TWIGS)
				continue
			heap.tube(path, PackedFloat32Array([0.030, 0.021, 0.013, 0.005]), 3, GREY_BARK, Color(0.75, 0.66, 0.62, 0.5))
			for k in 6:
				var at := path[0].lerp(path[1], 0.6) if k == 0 else path[1].lerp(path[2], 0.5 * (k - 1)) if k < 3 else path[2].lerp(path[3], 0.35 * (k - 3))
				var size := dice.randf_range(1.75, 2.6) * lerpf(1.0, 0.8, s)
				heap.card(at, _around(turn + k * 1.9 + dice.randf_range(-0.5, 0.5)) * size, Vector3(0, size * 0.85, 0) + (out * 0.55 + _around(turn + k * 2.6) * 0.45) * size, HANGING, Vector3(0, 1, 0) + out * 0.4, twigs, Vector2.ONE, TWIGS)
		for k in 2: # the top itself
			var top: Vector3 = fine[0][-1]
			heap.card(top - Vector3(0, 1.5, 0), _around(k * PI * 0.5) * 1.5, Vector3(0, 2.1, 0), HANGING, Vector3(0, 1, 0), Color(BIRCH_TWIG, 0.35), Vector2.ONE, TWIGS)
	return heap


## An alder, a lime, a maple: grey, forked, with a wide airy crown.
func _broadleaf(variant: int, cheap: bool) -> Heap:
	var heap := Heap.new()
	var dice := _dice(500 + variant)
	var tall: float = [14.0, 17.0][variant]
	var thick: float = [0.17, 0.21][variant]
	var fork: float = [0.34, 0.42][variant]
	var bark := Color(1, 1, 1, 0.6)
	var twigs := Color(GREY_TWIG, 0.40)
	var trunk := _trunk(tall, thick, [-0.05, 0.0, 0.03, 0.12, 0.24, fork], _around(dice.randf() * TAU) * 1.2, _around(dice.randf() * TAU) * 0.12, 0.35)
	if cheap:
		heap.tube(PackedVector3Array([trunk[0][0], trunk[0][3], trunk[0][5]]), PackedFloat32Array([trunk[1][0], trunk[1][3], trunk[1][5]]), 4, GREY_BARK, bark)
	else:
		heap.tube(trunk[0], trunk[1], 10, GREY_BARK, bark)
	var leaders: int = [4, 5][variant]
	for i in leaders:
		var turn := TAU * i / leaders + dice.randf_range(-0.35, 0.35)
		var long := tall * (1.0 - fork) * dice.randf_range(0.82, 1.0)
		var wide := 0.15 if i == 0 else dice.randf_range(0.34, 0.55)
		var foot := _on(trunk, tall, fork - 0.05 * posmod(i, 3))
		var out := _around(turn)
		var path := PackedVector3Array([foot])
		for k in 3:
			path.append(foot + out * long * wide * float([0.42, 0.72, 0.95][k]) + Vector3(0, long * float([0.30, 0.64, 0.98][k]), 0) + _around(dice.randf() * TAU) * 0.14)
		if cheap:
			heap.tube(PackedVector3Array([path[0], path[1], path[3]]), PackedFloat32Array([0.09, 0.06, 0.012]), 3, GREY_BARK, bark)
		else:
			heap.tube(path, PackedFloat32Array([0.10, 0.072, 0.042, 0.010]), 5, GREY_BARK, bark)
		for k in 6:
			var s := (k + 1.0) / 6.0
			var at := path[1].lerp(path[2], s * 2.0) if s < 0.5 else path[2].lerp(path[3], s * 2.0 - 1.0)
			var aside := _around(turn + k * 2.2 + dice.randf_range(-0.5, 0.5))
			var arm := lerpf(2.3, 0.7, s) * dice.randf_range(0.75, 1.2)
			var tip := at + aside * arm + Vector3(0, arm * 0.75, 0)
			var size := lerpf(2.6, 1.9, s) * dice.randf_range(0.85, 1.1)
			if cheap:
				if k & 1 == 0:
					for m in 2:
						heap.card(at.lerp(tip, 0.3) - Vector3(0, size * 0.25, 0), _around(turn + k + m * 1.5) * size * 1.6, Vector3(0, size * 1.45, 0) + aside * size * 0.4, RISING, Vector3(0, 1, 0) + aside * 0.4, twigs, Vector2.ONE, TWIGS)
				continue
			if arm > 0.9:
				heap.tube(PackedVector3Array([at, at.lerp(tip, 0.55) + Vector3(0, -arm * 0.05, 0), tip]), PackedFloat32Array([0.032, 0.020, 0.008]), 3, GREY_BARK, bark)
			var spin := dice.randf() * PI
			for m in 2:
				heap.card(at.lerp(tip, 0.55) - Vector3(0, size * 0.10, 0), _around(spin + m * PI * 0.5) * size, Vector3(0, size, 0) + aside * size * 0.45, RISING, Vector3(0, 1, 0) + aside * 0.4, twigs, Vector2.ONE, TWIGS)
			heap.card(at, _around(spin + 0.8) * size * 0.9, Vector3(0, size * 0.75, 0) - aside * size * 0.5, RISING, Vector3(0, 1, 0), twigs, Vector2.ONE, TWIGS)
	return heap


func _shrub(variant: int) -> Heap:
	var heap := Heap.new()
	var dice := _dice(600 + variant)
	var size: Vector2 = [Vector2(2.6, 1.7), Vector2(2.0, 2.3)][variant]
	for i in 7:
		var turn := i * 0.9 + dice.randf_range(-0.2, 0.2)
		var off := _around(dice.randf() * TAU) * dice.randf_range(0.0, 0.55)
		var tall := size.y * dice.randf_range(0.65, 1.1)
		heap.card(off - Vector3(0, 0.12, 0), _around(turn) * size.x * dice.randf_range(0.7, 1.1), Vector3(0, tall, 0) + off * 0.5, STEMS, Vector3(0, 1, 0), Color(GREY_TWIG * float([1.0, 0.8][variant]), 0.4), Vector2(0.75, 1.0), LOOSE)
	return heap


func _tufts(reeds: bool) -> Heap:
	var heap := Heap.new()
	var dice := _dice(700 + int(reeds))
	for i in 4 if reeds else 5:
		var off := _around(i * 2.4) * (0.45 if reeds else 0.62) * sqrt(i) * dice.randf_range(0.6, 1.3)
		var tall := dice.randf_range(1.3, 2.1) if reeds else dice.randf_range(0.5, 1.1)
		var tint := STRAW * dice.randf_range(0.7, 1.1)
		var turn := dice.randf() * PI
		for k in 3:
			var wide := tall * (dice.randf_range(0.45, 0.65) if reeds else dice.randf_range(0.95, 1.25))
			heap.card(off - Vector3(0, 0.08 * tall, 0), _around(turn + k * PI / 3.0) * wide, Vector3(0, tall * dice.randf_range(0.85, 1.1), 0) + _around(turn * 5.0 + k * 2.1) * dice.randf_range(0.04, 0.16) * tall, PLUMES if reeds else BLADES, Vector3(0, 1, 0), Color(tint, 0.35), Vector2(0.6, 1.0), LOOSE)
	return heap


## Lies along its Z, the broken end at the back.
func _fallen() -> Heap:
	var heap := Heap.new()
	var dice := _dice(800)
	var bark := Color(0.9, 0.85, 0.8, 1.0)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 8:
		var t := i / 7.0
		path.append(Vector3(sin(t * 4.0) * 0.12, lerpf(0.42, 0.24, t) + 0.05 * sin(t * 7.0), lerpf(-5.5, 5.5, t)))
		radii.append(lerpf(0.21, 0.07, t))
	heap.tube(path, radii, 9, GREY_BARK, bark)
	for i in 7: # splinters where it broke
		var a := TAU * i / 7.0 + dice.randf_range(-0.3, 0.3)
		var rim := Vector3(cos(a), sin(a), 0) * 0.13
		heap.tube(PackedVector3Array([path[0] + rim + Vector3(0, 0, 0.1), path[0] + rim * 1.1 - Vector3(0, 0, dice.randf_range(0.12, 0.55))]), PackedFloat32Array([0.075, 0.012]), 4, GREY_BARK, Color(1.5, 1.2, 0.9, 0.3))
	for i in 9:
		var foot := path[2 + posmod(i, 6)]
		var tip := Vector3(dice.randf_range(-1, 1), dice.randf_range(0.2, 1.0), dice.randf_range(0.0, 0.8)).normalized() * dice.randf_range(0.5, 1.7)
		heap.tube(PackedVector3Array([foot, foot + tip]), PackedFloat32Array([0.035, 0.008]), 3, GREY_BARK, bark)
	for k in 3:
		heap.card(path[7 - k] - Vector3(0, 0.1, 0), _around(k * 1.1) * 2.0, Vector3(0, 1.3, 0.5), RISING, Vector3(0, 1, 0), Color(GREY_TWIG, 0.6), Vector2.ONE, TWIGS)
	return heap


## Two crossed pieces of a tree line, one metre wide and high; its copies say which piece and how large.
func _slice() -> Heap:
	var heap := Heap.new()
	for k in 2:
		var across := Vector3(0.5, 0, 0) if k else Vector3(0, 0, 0.5)
		var first := heap.points.size()
		for r in 2:
			for c in 2:
				heap.corner(across * (c * 2.0 - 1.0) + Vector3(0, 1.0 - r * 1.03, 0), Vector3(0, 1, 0), Color.WHITE, Vector2(c, r), Vector2.ONE)
		heap.sheet(first, 2, 2)
	return heap


func _shade(what: int) -> Heap:
	var heap := Heap.new()
	var none := Color.BLACK
	if what == 1:
		var dice := _dice(900)
		for k in 6: # a stack of ragged cones
			var t := k / 6.0
			var many := 6
			var tip := Vector3(0, minf(t + 0.34, 1.0) * 17.0, 0)
			var first := heap.points.size()
			heap.corner(tip, Vector3.UP, none, Vector2.ZERO, Vector2.ZERO)
			for i in many * 2:
				var r := 2.6 * pow(1.0 - t, 0.82) * (dice.randf_range(0.95, 1.1) if i & 1 else 0.62)
				heap.corner(_around(PI * i / many + k) * r + Vector3(0, 0.25 + t * 17.0, 0), Vector3.UP, none, Vector2.ZERO, Vector2.ZERO)
			for i in many * 2:
				heap.order.append_array([first, first + 1 + posmod(i + 1, many * 2), first + 1 + i])
		return heap
	var thick := 0.17 if what == 0 else 0.09
	heap.tube(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 0.6, 0), Vector3(0, 13.0, 0)]), PackedFloat32Array([thick * 1.2, thick, thick * 0.6]), 5, GREY_BARK, none)
	if what == 2:
		var dice := _dice(901)
		for i in 9:
			var foot := Vector3(0, 4.5 + i * 0.9, 0)
			var out := _around(i * 2.4, 1.1) * dice.randf_range(1.6, 2.6)
			heap.tube(PackedVector3Array([foot, foot + out]), PackedFloat32Array([0.04, 0.012]), 3, GREY_BARK, none)
	return heap


# --- Pictures ---------------------------------------------------------------------
# Red is light and dark, green is where snow lies, blue is wood among needles, alpha what is there at all.

class Sketch:
	var image: Image
	var dice := RandomNumberGenerator.new()
	var size: Vector2i


	func _init(of: Vector2i, number: int) -> void:
		size = of
		dice.seed = number
		image = Image.create(of.x, of.y, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.45, 0.30, 0.0, 0.0))


	func line(a: Vector2, b: Vector2, colour: Color, wide := 1) -> void:
		var steps := maxi(ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))), 1)
		var by := (b - a) / steps
		var p := a - Vector2.ONE * (wide - 1) * 0.5
		for i in steps + 1:
			var x := int(p.x)
			var y := int(p.y)
			if x > 1 and y > 1 and x < size.x - 2 - wide and y < size.y - 1 - wide:
				if wide == 1:
					image.set_pixel(x, y, colour)
				else:
					image.fill_rect(Rect2i(x, y, wide, wide), colour)
			p += by


	## Something soft and round with a ragged rim. Goes on at the other end of the picture.
	func blob(at: Vector2, half: Vector2, colour: Color, ragged := 0.25) -> void:
		for y in range(int(at.y - half.y), int(at.y + half.y) + 1):
			var t := (y - at.y) / half.y
			if y < 1 or y >= size.y - 1 or absf(t) >= 1.0:
				continue
			var w := half.x * sqrt(1.0 - t * t)
			var from := int(at.x - w * dice.randf_range(1.0 - ragged, 1.0 + ragged))
			var to := int(at.x + w * dice.randf_range(1.0 - ragged, 1.0 + ragged))
			row(from, to, y, colour)


	func row(from: int, to: int, y: int, colour: Color, tall := 1) -> void:
		image.fill_rect(Rect2i(from, y, to - from + 1, tall), colour)
		if from < 0:
			image.fill_rect(Rect2i(from + size.x, y, to - from + 1, tall), colour)
		elif to >= size.x:
			image.fill_rect(Rect2i(from - size.x, y, to - from + 1, tall), colour)


func _draw(i: int) -> Image:
	match i:
		0: return _draw_bough()
		1, 2: return _draw_pad(20 + i)
		3: return _draw_hanging()
		4: return _draw_rising()
		5: return _draw_stems()
		6: return _draw_blades()
		7: return _draw_plumes()
		8: return _draw_pines()
		9: return _draw_spruces()
	return _draw_bare()


## A spruce bough from above, its foot at the left: twigs like the teeth of a comb, snow along the middle.
func _draw_bough() -> Image:
	var s := Sketch.new(Vector2i(512, 256), 31)
	var dice := s.dice
	for turn in 2: # the lower twigs are darker
		var x := 6.0
		while x < 500.0:
			for side: float in [-1.0, 1.0]:
				var t := x / 512.0
				var long := 122.0 * minf(1.0, 0.42 + t * 2.6) * pow(1.0 - t, 0.62) * dice.randf_range(0.72, 1.12) + 6.0
				var dir := Vector2(0.62, side * 0.86).rotated(dice.randf_range(-0.14, 0.14))
				var at := Vector2(x, 128.0 + dice.randf_range(-2.0, 2.0))
				var walked := 0.0
				while walked < long:
					var end := walked / long
					var needle := lerpf(13.0, 7.0, end)
					var bright := (0.30 if turn == 0 else 0.55) + 0.35 * end + dice.randf_range(-0.12, 0.12)
					var snow := clampf(1.1 - 0.9 * end + dice.randf_range(-0.35, 0.25), 0.0, 1.0)
					for way: float in [-0.85, 0.85]:
						s.line(at, at + dir.rotated(way) * needle * dice.randf_range(0.7, 1.15), Color(bright, snow, 0.0))
					at += dir * 2.6
					walked += 2.6
			x += 15.0 if turn == 0 else 19.0
	for i in 26: # cushions of snow
		var t := i / 26.0
		var at := Vector2(10.0 + t * 440.0, 128.0 + dice.randf_range(-9.0, 9.0) * (1.0 - t))
		s.blob(at, Vector2(dice.randf_range(13.0, 24.0), lerpf(15.0, 5.0, t) * dice.randf_range(0.7, 1.3)), Color(1.0, 1.0, 0.0), 0.3)
	for i in 26:
		var x := dice.randf_range(30.0, 330.0)
		var side := -1.0 if i & 1 else 1.0
		var far := dice.randf_range(25.0, 78.0)
		for k in 4:
			s.blob(Vector2(x + far * 0.65 + k * 5.0, 128.0 + side * (far + k * 6.0)), Vector2(8.0, 5.0) * dice.randf_range(0.7, 1.2), Color(0.95, 0.95, 0.0), 0.4)
	return s.image


## Brushes of long needles at the ends of a few twigs, seen from the side.
func _draw_pad(number: int) -> Image:
	var s := Sketch.new(Vector2i(256, 256), number)
	var dice := s.dice
	var tufts := []
	for i in 44:
		var a := dice.randf_range(PI * 1.02, PI * 1.98)
		var r := sqrt(dice.randf_range(0.02, 1.0))
		tufts.append(Vector2(128.0 + cos(a) * r * 104.0, 176.0 + sin(a) * r * 128.0 + dice.randf_range(0.0, 22.0)))
	tufts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for at: Vector2 in tufts:
		var middle := Vector2(128.0, 190.0).lerp(at, 0.5) + Vector2(0, 12)
		s.line(Vector2(128, 206), middle, Color(0.7, 0.2, 1.0), 3)
		s.line(middle, at, Color(0.7, 0.2, 1.0), 2)
	for k in tufts.size():
		var at: Vector2 = tufts[k]
		var out := (at - Vector2(128, 210)).normalized()
		var bright := lerpf(0.35, 0.8, float(k) / tufts.size())
		for i in 64:
			var dir := (Vector2.from_angle(dice.randf() * TAU) + out * 0.75).normalized()
			var long := dice.randf_range(13.0, 25.0)
			var snow := clampf(0.55 - dir.y * 0.6 + dice.randf_range(-0.3, 0.2), 0.0, 1.0)
			s.line(at + dir * 2.0, at + dir * long, Color(bright * dice.randf_range(0.6, 1.2), snow, 0.0), 2 if posmod(i, 3) == 0 else 1)
		if dice.randf() < 0.65:
			s.blob(at + Vector2(0, -7), Vector2(dice.randf_range(8.0, 16.0), dice.randf_range(3.0, 7.0)), Color(1.0, 1.0, 0.0), 0.35)
	return s.image


## Birch twigs: they rise from the middle of the lower side, bend over, and all their fine ends hang.
func _draw_hanging() -> Image:
	var s := Sketch.new(Vector2i(512, 512), 41)
	var dice := s.dice
	for main in 7:
		var at := Vector2(256, 508)
		var lean := (main - 3) / 3.0
		var way := Vector2(lean * 0.62 + dice.randf_range(-0.08, 0.08), -1.0).normalized()
		var steps := dice.randi_range(20, 27) - int(absf(lean) * 3.0)
		for i in steps:
			var t := float(i) / steps
			var next := at + way * 19.0
			way = (way + Vector2(signf(lean + 0.01) * 0.018, 0.075 * t * t + 0.012 * absf(lean))).normalized()
			s.line(at, next, Color(0.75, 0.5, 1.0), 3 if t < 0.3 else 2 if t < 0.7 else 1)
			at = next
			if i < 4:
				continue
			var p := at
			var arm := way.rotated((0.7 if i & 1 else -0.7) * dice.randf_range(0.6, 1.3))
			for k in dice.randi_range(3, 9):
				arm = (arm + Vector2(dice.randf_range(-0.12, 0.12), 0.10 + 0.10 * t)).normalized()
				var q := p + arm * 13.0
				s.line(p, q, Color(0.6, 0.3, 0.8))
				if dice.randf() < 0.45:
					var shoot := Vector2(arm.x * 0.6 + dice.randf_range(-0.3, 0.3), arm.y + 0.55).normalized() * dice.randf_range(12.0, 34.0)
					s.line(q, q + shoot, Color(0.5, 0.2, 0.8))
				p = q
	return s.image


## Twigs that fork upwards from the middle of the lower side.
func _draw_rising() -> Image:
	var s := Sketch.new(Vector2i(512, 512), 42)
	_fork(s, Vector2(256, 508), Vector2(0.05, -1).normalized(), 150.0, 4, 1)
	_fork(s, Vector2(250, 508), Vector2(-0.55, -1).normalized(), 125.0, 4, 2)
	_fork(s, Vector2(262, 508), Vector2(0.6, -1).normalized(), 120.0, 4, 2)
	return s.image


func _fork(s: Sketch, from: Vector2, way: Vector2, long: float, wide: int, deep: int) -> void:
	var dice := s.dice
	var at := from
	for i in 3:
		var next := at + way * long / 3.0
		s.line(at, next, Color(0.7 - deep * 0.05, 0.6, 1.0), maxi(wide - (i >> 1), 1))
		way = way.rotated(dice.randf_range(-0.16, 0.16))
		at = next
		if deep < 5 and i < 2:
			_fork(s, at, way.rotated((0.75 if (i + deep) & 1 else -0.75) * dice.randf_range(0.7, 1.25)), long * dice.randf_range(0.5, 0.72), maxi(wide - 2, 1), deep + 1)
	if deep < 5:
		for side: float in [-1.0, 1.0]:
			_fork(s, at, way.rotated(side * dice.randf_range(0.18, 0.5)), long * dice.randf_range(0.6, 0.8), maxi(wide - 1, 1), deep + 1)


func _draw_stems() -> Image:
	var s := Sketch.new(Vector2i(512, 256), 43)
	for i in 20:
		var t := s.dice.randf_range(-1.0, 1.0)
		_fork(s, Vector2(256.0 + t * 70.0, 253), Vector2(t * 0.95 + s.dice.randf_range(-0.2, 0.2), -1.0).normalized(), s.dice.randf_range(70.0, 118.0), 2, 3 if posmod(i, 3) == 0 else 4)
	return s.image


func _draw_blades() -> Image:
	var s := Sketch.new(Vector2i(256, 256), 44)
	var dice := s.dice
	for i in 80:
		var t := dice.randfn(0.0, 0.5)
		var at := Vector2(128.0 + t * 52.0, 254.0)
		var way := Vector2(t * 0.45 + dice.randf_range(-0.12, 0.12), -1.0).normalized()
		var long := dice.randf_range(90.0, 235.0) * (1.0 - 0.3 * absf(t))
		var bright := dice.randf_range(0.35, 1.0)
		var bend := dice.randf_range(-0.055, 0.055) + t * 0.02
		for k in 9:
			var next := at + way * long / 9.0
			s.line(at, next, Color(bright, 0.15 + 0.5 * float(k > 5), 0.0), 2 if k < 6 else 1)
			way = (way + Vector2(bend * k, 0.02 * k)).normalized()
			at = next
	return s.image


func _draw_plumes() -> Image:
	var s := Sketch.new(Vector2i(256, 256), 45)
	var dice := s.dice
	for i in 15:
		var x := dice.randf_range(28.0, 228.0)
		var at := Vector2(lerpf(x, 128.0, dice.randf_range(0.1, 0.5)), 254.0)
		var tip := Vector2(x + dice.randf_range(-10.0, 10.0), dice.randf_range(58.0, 140.0))
		var bright := dice.randf_range(0.45, 0.9)
		s.line(at, tip, Color(bright, 0.1, 0.0), 2 if i & 1 else 1)
		if i & 3: # leaves
			var p := at.lerp(tip, dice.randf_range(0.25, 0.65))
			var side := 1.0 if i & 1 else -1.0
			s.line(p, p + Vector2(side * 16.0, -26.0), Color(bright * 0.9, 0.1, 0.0), 2)
			s.line(p + Vector2(side * 16.0, -26.0), p + Vector2(side * 34.0, -18.0), Color(bright * 0.9, 0.2, 0.0), 1)
		if posmod(i, 3): # and the plume, a spindle that nods to one side
			var p := tip
			var way := Vector2(dice.randf_range(0.25, 0.6), -1.0).normalized()
			var long := dice.randi_range(30, 44)
			for k in long:
				var next := p + way * 1.4
				way = (way + Vector2(0.030, 0.022)).normalized()
				var half := 6.5 * sin(PI * pow((k + 1.0) / (long + 1.0), 0.7))
				var out := way.orthogonal()
				s.line(p - out * half * dice.randf_range(0.3, 1.0), next + way * 5.0, Color(bright * dice.randf_range(0.55, 0.9), 0.6, 0.0))
				s.line(p + out * half * dice.randf_range(0.3, 1.0), next + way * 5.0, Color(bright * dice.randf_range(0.55, 0.9), 0.6, 0.0))
				p = next
	return s.image


# --- Tree lines ---------------------------------------------------------------------

const PER_M := Vector2(1024.0 / LINE_WIDE, 512.0 / LINE_TALL) # dots


## Darkness between trunks, and crowns above it that let the sky through at the top.
func _draw_pines() -> Image:
	var s := Sketch.new(LINE_SIZE, 51)
	var dice := s.dice
	s.image.fill_rect(Rect2i(0, 250, 1024, 262), Color(0.02, 0.0, 0.0))
	for deep in 3:
		for i in 11:
			var x := (i + dice.randf_range(0.1, 0.9)) * 1024.0 / 11.0
			var tall := dice.randf_range([19.0, 18.0, 16.5][deep], [24.3, 23.5, 22.5][deep])
			var top := 512.0 - tall * PER_M.y
			var bright := float([0.10, 0.20, 0.42][deep]) * dice.randf_range(0.75, 1.2)
			var wide := float([5.0, 7.0, 10.0][deep]) * dice.randf_range(0.75, 1.2)
			var lean := dice.randf_range(-20.0, 20.0)
			for y in range(int(top) + 26, 512, 6):
				var t := (512.0 - y) / (512.0 - top)
				var w := wide * lerpf(1.0, 0.35, t)
				var at := x + lean * t
				s.row(int(at - w * 0.5), int(at + w * 0.5), y, Color(bright, 0.0, 1.0), 6)
				if deep > 0:
					s.row(int(at + w * 0.2), int(at + w * 0.5), y, Color(bright * 0.45, 0.0, 1.0), 6)
			for k in 22: # the crown
				var up := dice.randf()
				var r := sin(PI * (0.15 + 0.75 * up)) * 74.0
				var at := Vector2(x + lean * 0.9 + dice.randf_range(-1.0, 1.0) * r, top + 14.0 + (1.0 - up) * tall * 0.33 * PER_M.y)
				_cluster(s, at, Vector2(dice.randf_range(15.0, 34.0), dice.randf_range(8.0, 15.0)), bright * 0.9)
	_thicket(s, 10, 6.0, 0.30)
	return s.image


## A cloud of needles with some snow on it.
func _cluster(s: Sketch, at: Vector2, half: Vector2, bright: float) -> void:
	var dice := s.dice
	s.blob(at, half, Color(bright * 0.6, 0.05, 0.0), 0.45)
	for i in 5:
		s.blob(at + Vector2(dice.randf_range(-0.95, 0.95) * half.x, dice.randf_range(-0.9, 0.5) * half.y), half * dice.randf_range(0.18, 0.42), Color(bright, 0.1, 0.0), 0.6)
	s.blob(at + Vector2(dice.randf_range(-0.3, 0.3) * half.x, -half.y * 0.75), Vector2(half.x * dice.randf_range(0.3, 0.6), 2.6), Color(1.0, 0.75, 0.0), 0.5)


## Low spruces and bushes that close the foot of a wood.
func _thicket(s: Sketch, many: int, tall: float, bright: float) -> void:
	for i in many:
		_one_spruce(s, (i + s.dice.randf()) * 1024.0 / many, tall * s.dice.randf_range(0.5, 1.2), s.dice.randf_range(0.9, 1.5), bright * s.dice.randf_range(0.7, 1.2))


func _one_spruce(s: Sketch, x: float, tall: float, half: float, bright: float) -> void:
	var dice := s.dice
	var top := 512.0 - tall * PER_M.y
	var tiers := tall * 1.55
	var y := int(top)
	var left := 1.0
	var right := 1.0
	var tier := -1
	while y < 512:
		var t := (y - top) / (512.0 - top)
		var phase := t * tiers
		if int(phase) != tier:
			tier = int(phase)
			left = dice.randf_range(0.72, 1.18)
			right = dice.randf_range(0.72, 1.18)
		var saw := fmod(phase, 1.0)
		var w := half * PER_M.x * pow(t, 0.85)
		var body := 0.55 + 0.45 * saw
		var from := x - w * body * left - 1.0
		var to := x + w * body * right + 1.0
		s.row(int(from), int(to), y, Color(bright * (0.35 + 0.45 * saw), 0.0, 0.0))
		# Snow lies on the ends of the boughs, just above where the next round begins.
		if saw > 0.45 and dice.randf() < 0.85:
			var long := (to - from) * 0.22 * saw
			var light := bright * 1.5
			s.row(int(from + dice.randf() * 3.0), int(from + long * dice.randf_range(0.4, 1.2)), y, Color(light, 0.75 * saw, 0.0))
			s.row(int(to - long * dice.randf_range(0.4, 1.2)), int(to - dice.randf() * 3.0), y, Color(light, 0.75 * saw, 0.0))
			if dice.randf() < 0.5:
				var at := lerpf(from, to, dice.randf_range(0.25, 0.75))
				s.row(int(at - long * 0.5), int(at + long * 0.5), y, Color(light * 0.8, 0.6 * saw, 0.0))
		y += 1


func _draw_spruces() -> Image:
	var s := Sketch.new(LINE_SIZE, 52)
	var dice := s.dice
	s.image.fill_rect(Rect2i(0, 330, 1024, 182), Color(0.02, 0.0, 0.0))
	for deep in 3:
		var many: int = [13, 11, 8][deep]
		for i in many:
			_one_spruce(s, (i + dice.randf_range(0.1, 0.9)) * 1024.0 / many, dice.randf_range([15.0, 13.0, 9.0][deep], [24.0, 21.0, 18.0][deep]), dice.randf_range(1.9, 2.7), float([0.16, 0.32, 0.6][deep]) * dice.randf_range(0.8, 1.15))
	return s.image


func _draw_bare() -> Image:
	var s := Sketch.new(LINE_SIZE, 53)
	var dice := s.dice
	s.image.fill_rect(Rect2i(0, 385, 1024, 127), Color(0.03, 0.0, 0.0))
	for deep in 3:
		for i in 12:
			var x := (i + dice.randf_range(0.1, 0.9)) * 1024.0 / 12.0
			var bright := float([0.16, 0.30, 0.55][deep]) * dice.randf_range(0.8, 1.2)
			var tall := dice.randf_range(14.0, 22.5) * PER_M.y
			var at := Vector2(x, 512.0)
			var way := Vector2(dice.randf_range(-0.06, 0.06), -1.0)
			var steps := 16
			for k in steps:
				var t := float(k) / steps
				var next := at + way * tall / steps
				_line(s, at, next, Color(bright * (2.0 if posmod(i, 3) == 0 and t < 0.6 else 1.0), 0.0, 1.0), maxi(int(lerpf(7.0, 1.0, t)), 1))
				way.x += dice.randf_range(-0.05, 0.05)
				at = next
				if k < 3:
					continue
				for side: float in [-1.0, 1.0, 1.0 if k & 1 else -1.0]:
					var p := at
					var arm := Vector2(side * dice.randf_range(0.45, 0.9), -1.0).normalized()
					var long := lerpf(105.0, 28.0, t) * dice.randf_range(0.6, 1.15)
					for m in 5:
						var q := p + arm * long / 5.0
						_line(s, p, q, Color(bright * 0.8, 0.25, 0.8), 2 if m < 2 else 1)
						for n in 4:
							var twig := arm.rotated(dice.randf_range(-1.0, 1.0)) * dice.randf_range(9.0, 26.0)
							_line(s, q, q + twig, Color(bright * 0.6, 0.35, 0.8), 1)
						arm = (arm + Vector2(dice.randf_range(-0.15, 0.15), 0.06)).normalized()
						p = q
	_thicket(s, 14, 5.0, 0.42)
	return s.image


## A line that goes on at the other end of the picture.
func _line(s: Sketch, a: Vector2, b: Vector2, colour: Color, wide: int) -> void:
	s.line(a, b, colour, wide)
	if minf(a.x, b.x) < 3.0:
		s.line(a + Vector2(1024, 0), b + Vector2(1024, 0), colour, wide)
	elif maxf(a.x, b.x) > 1020.0:
		s.line(a - Vector2(1024, 0), b - Vector2(1024, 0), colour, wide)
