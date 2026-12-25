class_name KitVillaHouse
extends RefCounted
## One villa of Рублёвка, raised on the outline the map has of it: the outline becomes a few
## rectangles (`blocks`), each a wing with walls, windows and a roof of its own that grow into
## each other. Its front, the side with the good windows, the door and the balcony, looks
## along +z of its own space; x runs to the right, 0 is the ground.

const STYLES := ["castle", "hip", "gable", "modern", "old"]
const TALLEST := 13.8

const PLASTERS: Array[Color] = [Color(0.72, 0.65, 0.52), Color(0.74, 0.70, 0.61), Color(0.70, 0.60, 0.44), Color(0.68, 0.57, 0.49), Color(0.66, 0.66, 0.62), Color(0.74, 0.68, 0.50), Color(0.62, 0.64, 0.55)]
const YELLOWS: Array[Color] = [Color(0.66, 0.54, 0.35), Color(0.70, 0.60, 0.43), Color(0.62, 0.50, 0.33)]
const REDS: Array[Color] = [Color(0.46, 0.24, 0.17), Color(0.40, 0.20, 0.15), Color(0.50, 0.29, 0.20)]
const ROOFS: Array[Color] = [Color(0.36, 0.12, 0.10), Color(0.27, 0.17, 0.12), Color(0.22, 0.235, 0.26), Color(0.13, 0.26, 0.19), Color(0.42, 0.20, 0.13), Color(0.19, 0.19, 0.20)]
const TIMBERS: Array[Color] = [Color(0.30, 0.17, 0.09), Color(0.24, 0.13, 0.07), Color(0.40, 0.25, 0.13)]
const DACHAS: Array[Color] = [Color(0.20, 0.32, 0.22), Color(0.30, 0.19, 0.11), Color(0.44, 0.33, 0.16), Color(0.22, 0.32, 0.38), Color(0.34, 0.15, 0.10)]
const TRIM := Color(0.70, 0.68, 0.62)
const WHITE := Color(0.72, 0.72, 0.69)
const DARK := Color(0.17, 0.17, 0.18)


class Block:
	var box: Rect2 # x and z
	var floors: int
	var top: float # of its walls
	var lengthwise: bool # the ridge runs along x
	var pitch: float


var rng := RandomNumberGenerator.new()
var heap: KitVillaHeap
var style: String
var blocks: Array[Block] = []
var place: Transform3D # its middle on the ground, +z to the front
var plinth: float
var storey: float
var wall: Color
var stuff: int
var flags: int
var trim: Color
var board: Color
var roof: Color
var roof_stuff: int
var cover: float # of the roofs with snow
var share: float # of lit windows
var near: float
var tall := 0.0
var glows: Array[Vector3] = [] # lamps by the doors, in its own space
var _hidden: Array[Rect2] = [] # where no window can be on the front: x and y


# --- From an outline to wings -------------------------------------------------------

## The way most of its walls run, as an angle from 0 to a quarter turn.
static func lie(ring: PackedVector2Array) -> float:
	var sum := Vector2.ZERO
	for i in ring.size():
		var step := ring[(i + 1) % ring.size()] - ring[i]
		sum += Vector2.from_angle(step.angle() * 4.0) * step.length()
	return sum.angle() * 0.25


## Where a house stands on its outline: its middle, with +z towards `front`.
static func stand(ring: PackedVector2Array, base: float, front: Vector2) -> Transform3D:
	var angle := lie(ring)
	var out := Vector2.from_angle(angle)
	for k in 4:
		var one := Vector2.from_angle(angle + k * PI * 0.5)
		if one.dot(front) > out.dot(front):
			out = one
	var x := Vector2(out.y, -out.x)
	var box := Rect2(Vector2(x.dot(ring[0]), out.dot(ring[0])), Vector2.ZERO)
	for p in ring:
		box = box.expand(Vector2(x.dot(p), out.dot(p)))
	var middle := x * box.get_center().x + out * box.get_center().y
	return Transform3D(Basis(Vector3(x.x, 0, x.y), Vector3.UP, Vector3(out.x, 0, out.y)), Vector3(middle.x, base, middle.y))


## Covers an outline (x and z in the house's space) with up to `most` rectangles, the largest first.
static func rectangles(ring: PackedVector2Array, most := 5) -> Array[Rect2]:
	var box := Rect2(ring[0], Vector2.ZERO)
	var area := 0.0
	for i in ring.size():
		box = box.expand(ring[i])
		area += ring[i].cross(ring[(i + 1) % ring.size()]) * 0.5
	area = absf(area)
	var found: Array[Rect2] = []
	if area > box.get_area() * 0.93:
		found.append(box)
		return found
	var cell := clampf(sqrt(area) / 18.0, 0.55, 1.3)
	var wide := maxi(2, ceili(box.size.x / cell))
	var deep := maxi(2, ceili(box.size.y / cell))
	var step := box.size / Vector2(wide, deep)
	var free := PackedByteArray()
	free.resize(wide * deep)
	for z in deep:
		for x in wide:
			free[z * wide + x] = int(Geometry2D.is_point_in_polygon(box.position + step * Vector2(x + 0.5, z + 0.5), ring))
	for turn in most:
		var one := _largest(free, wide, deep)
		var rect := Rect2(box.position + step * Vector2(one.position), step * Vector2(one.size))
		if minf(rect.size.x, rect.size.y) < 2.2 or rect.get_area() < maxf(7.0, area * 0.04):
			break
		for z in range(one.position.y, one.end.y):
			for x in range(one.position.x, one.end.x):
				free[z * wide + x] = 0
		found.append(_snapped(rect, ring, cell * 0.8))
	if found.is_empty():
		found.append(box.grow(-minf(box.size.x, box.size.y) * 0.12))
	return found


## The largest rectangle of cells that are still free.
static func _largest(free: PackedByteArray, wide: int, deep: int) -> Rect2i:
	var high := PackedInt32Array()
	high.resize(wide + 1)
	var best := 0
	var found := Rect2i()
	for z in deep:
		var stack := PackedInt32Array()
		for x in wide + 1:
			if x < wide:
				high[x] = high[x] + 1 if free[z * wide + x] else 0
			while stack.size() > 0 and high[stack[-1]] >= high[x]:
				var tallest := high[stack[-1]]
				stack.remove_at(stack.size() - 1)
				var from := stack[-1] + 1 if stack.size() > 0 else 0
				if tallest * (x - from) > best:
					best = tallest * (x - from)
					found = Rect2i(from, z - tallest + 1, x - from, tallest)
			stack.append(x)
	return found


## Moves the sides of a rectangle of cells to the nearest real walls.
static func _snapped(rect: Rect2, ring: PackedVector2Array, within: float) -> Rect2:
	var from := rect.position
	var to := rect.end
	var off := [within, within, within, within]
	for p in ring:
		for k in 4:
			var side: float = [rect.position.x, rect.position.y, rect.end.x, rect.end.y][k]
			var away := absf((p.x if k % 2 == 0 else p.y) - side)
			if away < off[k]:
				off[k] = away
				match k:
					0: from.x = p.x
					1: from.y = p.y
					2: to.x = p.x
					3: to.y = p.y
	return Rect2(from, to - from)


# --- The look -------------------------------------------------------------------------

func _pick(from: Array[Color]) -> Color:
	var one := from[rng.randi() % from.size()]
	var by := rng.randf_range(0.92, 1.07)
	return Color(one.r * by, one.g * by * rng.randf_range(0.98, 1.02), one.b * by * rng.randf_range(0.95, 1.05))


static func style_for(area: float, dice: RandomNumberGenerator) -> String:
	var pick := dice.randf()
	if area < 130.0:
		return "old" if pick < 0.45 else ("gable" if pick < 0.88 else "hip")
	if area < 260.0:
		return "gable" if pick < 0.42 else ("hip" if pick < 0.74 else ("modern" if pick < 0.86 else "castle"))
	return "castle" if pick < 0.34 else ("hip" if pick < 0.64 else ("modern" if pick < 0.84 else "gable"))


## Raises one villa into a heap. `spot` is where the house stands in the mesh; ring is in its own space.
func raise(into: KitVillaHeap, spot: Transform3D, ring: PackedVector2Array, options: Dictionary) -> void:
	heap = into
	place = spot
	heap.at = spot
	heap.foot = 0.0
	rng.seed = hash(int(options.get("seed", 1)))
	heap.own = rng.randf() * 10.0
	var area := 0.0
	for i in ring.size():
		area += ring[i].cross(ring[(i + 1) % ring.size()]) * 0.5
	area = absf(area)
	style = options.get("style", style_for(area, rng))
	near = options.get("near", 30.0)
	share = options.get("lit", 0.0 if rng.randf() < 0.18 else rng.randf_range(0.06, 0.22))
	heap.lit = options.get("flood", rng.randf_range(0.6, 1.0) if rng.randf() < {"castle": 0.45, "modern": 0.6, "old": 0.0}.get(style, 0.2) else rng.randf_range(0.14, 0.34))
	var floors := clampi(int(options.get("floors", 0)), 0, 3)
	if floors == 0:
		floors = 1 if style == "old" else (2 if area > 90.0 else 1)
		if area > 380.0 and style == "castle" and rng.randf() < 0.4:
			floors = 3
	storey = {"castle": 3.15, "hip": 3.1, "gable": 3.0, "modern": 3.25, "old": 2.75}[style]
	plinth = {"castle": 0.9, "hip": 0.8, "gable": 0.6, "modern": 0.35, "old": 0.55}[style] + rng.randf() * 0.25
	cover = rng.randf_range(0.42, 0.85)
	roof = options.get("roof", _pick(ROOFS))
	board = [WHITE, TIMBERS[0], roof.darkened(0.2), DARK][rng.randi() % 4]
	trim = TRIM
	_lay_blocks(ring, floors)
	match style:
		"castle": _castle(options)
		"hip": _hip(options)
		"gable": _gable(options)
		"modern": _modern(options)
		"old": _old(options)


## Wings and their heights. The smaller ones reach into the largest as far as its ridge, so that
## their roofs run into its roof.
func _lay_blocks(ring: PackedVector2Array, floors: int) -> void:
	var rects := rectangles(ring)
	for i in rects.size():
		var one := Block.new()
		one.box = rects[i]
		one.lengthwise = one.box.size.x >= one.box.size.y
		one.floors = floors
		if i > 0:
			var hold: Block = null
			var most := 0.0
			var way := 0
			for other in blocks:
				var a := one.box
				var b := other.box
				var over := Vector2(minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x), minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y))
				# 0 it lies left of the other, 1 right, 2 behind, 3 in front
				var gaps := [b.position.x - a.end.x, a.position.x - b.end.x, b.position.y - a.end.y, a.position.y - b.end.y]
				for k in 4:
					var touch := over.y if k < 2 else over.x
					if absf(gaps[k]) < 1.6 and touch > most:
						most = touch
						hold = other
						way = k
			if hold:
				var into := (hold.box.size.x if way < 2 else hold.box.size.y) * 0.5
				if style == "modern":
					into = minf(into, 1.0)
				var from := one.box.position
				var to := one.box.end
				match way:
					0: to.x = hold.box.position.x + into
					1: from.x = hold.box.end.x - into
					2: to.y = hold.box.position.y + into
					3: from.y = hold.box.end.y - into
				one.box = Rect2(from, to - from)
				one.lengthwise = way < 2
			var small := rects[i].get_area() < rects[0].get_area() * 0.35
			if floors > 1 and (small and rng.randf() < 0.65 or rng.randf() < 0.2):
				one.floors = floors - 1
		one.top = plinth + one.floors * storey + (0.25 if i == 0 else 0.0)
		blocks.append(one)


func _frames(b: Block) -> Array[Transform3D]:
	var c := b.box.get_center()
	return [Transform3D(Basis.IDENTITY, Vector3(c.x, 0, b.box.end.y)), KitVillaHeap.facing(Vector3(b.box.end.x, 0, c.y), Vector3.RIGHT),
			KitVillaHeap.facing(Vector3(c.x, 0, b.box.position.y), Vector3.FORWARD), KitVillaHeap.facing(Vector3(b.box.position.x, 0, c.y), Vector3.LEFT)]


## Is a point just outside a wall of one block inside another one?
func _covered(p: Vector3, of: Block, up_to := 0.0) -> bool:
	for other in blocks:
		if other != of and other.top > p.y - up_to and other.box.grow(-0.02).has_point(Vector2(p.x, p.z)):
			return true
	return false


func _walls(b: Block) -> void:
	var on := _frames(b)
	for k in 4:
		var half := (b.box.size.x if k % 2 == 0 else b.box.size.y) * 0.5
		if _covered(on[k] * Vector3(-half + 0.1, b.top - 0.2, 0.1), b) and _covered(on[k] * Vector3(half - 0.1, b.top - 0.2, 0.1), b) and _covered(on[k] * Vector3(0, b.top - 0.2, 0.1), b):
			continue
		heap.of(stuff, wall, flags)
		heap.wall_of(on[k], -half, half, b.top, plinth, storey)


func _is_lit(on: Transform3D, x: float, row: int) -> bool:
	# Two windows beside each other often belong to one room.
	var room := on * Vector3(floorf(x / 4.2) * 4.2, 0, 0)
	return share > 0.0 and fposmod(sin(room.x * 1.93 + room.z * 3.17 + row * 7.7 + heap.own * 5.0) * 4375.85, 1.0) < share


## Rows of windows on all sides of a block, few on its back. `h` half a window; `every` metres between
## them; the sill is `low` above its floor.
func _windows(b: Block, h: Vector2, every: float, low: float, look: int, margin := 0.14, upper := -1) -> void:
	var on := _frames(b)
	for k in 4:
		var wide := b.box.size.x if k % 2 == 0 else b.box.size.y
		var many := floori((wide - h.x * 2.0 - 0.7) / every) + 1
		if many < 1 or wide < h.x * 2.0 + 0.9:
			continue
		var gap := wide / many
		for row in b.floors:
			for i in many:
				var x := (i + 0.5) * gap - wide * 0.5
				if k == 2 and rng.randf() < 0.55 or k % 2 == 1 and rng.randf() < 0.18:
					continue
				var y := plinth + row * storey + low + h.y
				var clear := true
				for side: float in [-h.x - 0.35, h.x + 0.35]:
					clear = clear and not _covered(on[k] * Vector3(x + side, y, 0.25), b, h.y + 0.9)
				if k == 0 and clear:
					for hidden in _hidden:
						var middle := on[k] * Vector3(x, y, 0)
						clear = clear and not hidden.grow_individual(h.x + 0.1, h.y, h.x + 0.1, h.y).has_point(Vector2(middle.x, middle.y))
				if clear:
					heap.window(on[k], x, y, h, trim, upper if upper >= 0 and row == b.floors - 1 else look, _is_lit(on[k], x, row), margin)
					if k == 0 and near < 45.0 and margin > 0.0 and (style == "castle" or b.box.size.x * b.floors < 24.0):
						_sill(on[k], x, y - h.y, h.x)


## A real sill, where one can see that it stands out.
func _sill(on: Transform3D, x: float, y: float, half: float) -> void:
	heap.of(KitVillaHeap.PAINT, trim)
	heap.crate(on, Vector3(x - half - 0.16, y - 0.15, 0), Vector3(x + half + 0.16, y - 0.05, 0.16), true)
	heap.snow(on, Vector3(x - half - 0.15, y - 0.05, 0.03), Vector3(x + half + 0.15, y + 0.05, 0.155))


## The end of a gabled roof: a triangle over the wall, of another stuff if asked for.
func _gable_ends(b: Block, paint: Color, what: int, h := Vector2.ZERO, look := 0, blind_front := false) -> void:
	var on := _frames(b)
	var half := (b.box.size.y if b.lengthwise else b.box.size.x) * 0.5
	for k: int in ([1, 3] if b.lengthwise else [0, 2]):
		if _covered(on[k] * Vector3(0, b.top + 0.5, 0.2), b):
			continue
		var high := half * b.pitch
		heap.of(what, paint, 0, Vector2(0, -0.19) if what == KitVillaHeap.BOARDS else Vector2.ZERO)
		heap.panel(on[k], PackedVector2Array([Vector2(-half, b.top), Vector2(half, b.top), Vector2(0, b.top + high)]), 0.0)
		if h.x > 0.0 and high > h.y * 2.0 + 1.0 and k != 2 and not (blind_front and k == 0):
			var y := b.top + 0.45 + h.y
			var room := half * (1.0 - (0.45 + h.y * 2.0) / high)
			if room > h.x * 3.2:
				for x: float in [-h.x * 1.6, h.x * 1.6]:
					heap.window(on[k], x, y, h, trim, look, _is_lit(on[k], 0, 7))
			else:
				heap.window(on[k], 0, y, h, trim, look, _is_lit(on[k], 0, 7))


func _roof_pitch(b: Block, wanted: float, reach := 0.0) -> float:
	var half := minf(b.box.size.x, b.box.size.y) * 0.5 if style in ["castle", "hip"] else (b.box.size.y if b.lengthwise else b.box.size.x) * 0.5
	return clampf(minf(wanted, (TALLEST - 0.6 - b.top) / (half + reach)), 0.12, 2.6)


func _note(top: float) -> void:
	tall = maxf(tall, top)


## A lamp beside the door.
func _porch_lamp(at: Vector3) -> void:
	heap.of(KitVillaHeap.GLOW, Color(1.0, 0.70, 0.38), 6.0)
	heap.crate(Transform3D(Basis.IDENTITY, at), Vector3(-0.08, -0.13, -0.08), Vector3(0.08, 0.13, 0.08), true)
	heap.of(KitVillaHeap.IRON, DARK)
	heap.crate(Transform3D(Basis.IDENTITY, at), Vector3(-0.13, 0.13, -0.13), Vector3(0.13, 0.19, 0.13), true)
	glows.append(at)


func _door(x: float, z: float, paint: Color) -> void:
	var on := Transform3D(Basis.IDENTITY, Vector3(x, plinth, z))
	heap.of(KitVillaHeap.PAINT, paint)
	heap.face(on, -0.75, 0.0, 0.75, 2.35, 0.04)
	heap.of(KitVillaHeap.PAINT, trim)
	heap.crate(on, Vector3(-0.95, 2.35, 0), Vector3(0.95, 2.52, 0.18), true)
	heap.of(KitVillaHeap.CONCRETE, Color(0.36, 0.35, 0.33))
	heap.crate(Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), Vector3(-1.6, -1.5, 0), Vector3(1.6, plinth, 1.7))


## A slab with a rail before a tall window. `rail` as the shader's RAIL wants it.
func _balcony(on: Transform3D, x: float, y: float, half: float, deep: float, rail: float, paint: Color) -> void:
	heap.of(KitVillaHeap.PAINT, paint.lerp(TRIM, 0.4))
	heap.crate(on, Vector3(x - half, y - 0.22, 0), Vector3(x + half, y, deep), true)
	heap.of(KitVillaHeap.RAIL, paint, rail)
	var o := on * Transform3D(Basis.IDENTITY, Vector3(x, y, 0))
	heap.face(o, -half + 0.05, 0.0, half - 0.05, 0.9, deep - 0.06)
	for s: float in [-1.0, 1.0]:
		var side := o * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (half - 0.05), 0, deep * 0.5))
		heap.face(side, -deep * 0.5, 0.0, deep * 0.5 - 0.06, 0.9, 0.0)
	heap.of(KitVillaHeap.PAINT, paint)
	heap.crate(o, Vector3(-half, 0.9, deep - 0.14), Vector3(half, 0.98, deep), true, true)
	heap.snow(o, Vector3(-half, 0.98, deep - 0.15), Vector3(half, 1.06, deep + 0.01))


func _pipe(b: Block) -> void:
	heap.of(KitVillaHeap.PAINT, board.lerp(roof, 0.4))
	for x: float in [b.box.position.x + 0.18, b.box.end.x - 0.18]:
		if not _covered(Vector3(x, b.top - 0.5, b.box.end.y + 0.1), b):
			heap.crate(Transform3D(Basis.IDENTITY, Vector3(x, 0, b.box.end.y)), Vector3(-0.055, 0.0, 0.04), Vector3(0.055, b.top - 0.1, 0.15))


## Chimneys on the back slope of the largest block, rising over its ridge.
func _chimneys(b: Block, ridge: float, many: int, paint: Color, what: int) -> void:
	var c := b.box.get_center()
	var half := minf(b.box.size.x, b.box.size.y) * 0.5
	for k in many:
		var along := rng.randf_range(0.10, 0.34) * (1.0 if k % 2 else -1.0) * (b.box.size.x if b.lengthwise else b.box.size.y)
		var off := half * rng.randf_range(0.12, 0.35) * (1.0 if rng.randf() < 0.4 else -1.0)
		var spot := Vector2(along, off) if b.lengthwise else Vector2(off, along)
		var foot := minf(b.top + 0.3, ridge - 1.0)
		var high := minf(ridge + rng.randf_range(0.5, 1.0), 13.6) - foot
		heap.chimney(Vector3(c.x + spot.x, foot, c.y + spot.y), rng.randf_range(0.55, 0.75), rng.randf_range(0.7, 1.2), high, paint, what)
		_note(foot + high + 0.4)


## Windows lying in a slope that looks to `out`: `run` metres of it from the middle of the eave.
func _roof_lights(b: Block, many: int) -> void:
	if not b.lengthwise or b.pitch < 0.45:
		return
	var normal := Vector3(0, 1, b.pitch).normalized()
	var up := Vector3(0, b.pitch, -1).normalized()
	var c := b.box.get_center()
	var on := Transform3D(Basis(Vector3.RIGHT, up, normal), Vector3(c.x, b.top, b.box.end.y))
	for k in many:
		var x := ((k + 0.5) / many - 0.5) * b.box.size.x * 0.72
		if not _covered(on * Vector3(x, 2.2, 0.3), b, 2.0):
			heap.window(on, x, 2.2, Vector2(0.40, 0.62), DARK, KitVillaHeap.BARE | KitVillaHeap.DARK | KitVillaHeap.WIDE, rng.randf() < share * 1.6, 0.08, 0.08)


func _dormers(b: Block, many: int, wide: float, look: int, paint: Color, what: int) -> void:
	if b.pitch < 0.5:
		return
	var c := b.box.get_center()
	for k in many:
		var u := ((k + 0.5) / many - 0.5) * 0.78
		for s: float in ([1.0] if b.lengthwise else [-1.0, 1.0]):
			var deep := 1.5 + 0.9 / b.pitch
			var on := Transform3D(Basis.IDENTITY, Vector3(c.x + u * b.box.size.x, b.top + 0.45 * b.pitch, b.box.end.y - 0.45)) if b.lengthwise \
					else KitVillaHeap.facing(Vector3(c.x + s * (b.box.size.x * 0.5 - 0.45), b.top + 0.45 * b.pitch, c.y + u * b.box.size.y), Vector3(s, 0, 0))
			if not _covered(on.origin + Vector3(0, 0.8, 0.2), b, 2.6):
				heap.dormer(on, wide, 1.45, minf(1.9 / b.pitch, 4.0) if deep > 0.0 else 2.0, paint, what, trim, look, rng.randf() < share * 1.6, board, roof, roof_stuff, cover)


# --- Styles ---------------------------------------------------------------------------

## The taste of the nineties: pale walls with stone corners, a steep dark roof, a tower with a cone.
func _castle(options: Dictionary) -> void:
	stuff = KitVillaHeap.PLASTER if rng.randf() < 0.65 else KitVillaHeap.BRICK
	wall = options.get("paint", _pick(PLASTERS if stuff == KitVillaHeap.PLASTER else YELLOWS))
	flags = KitVillaHeap.CORNERS | KitVillaHeap.BELTS | KitVillaHeap.FOOT
	roof = options.get("roof", _pick([ROOFS[2], ROOFS[5], ROOFS[3], ROOFS[1]] as Array[Color]))
	roof_stuff = KitVillaHeap.SLATE if rng.randf() < 0.6 else KitVillaHeap.TILES
	cover = rng.randf_range(0.36, 0.62)
	board = TRIM if rng.randf() < 0.6 else DARK
	var main := blocks[0]
	var arched := rng.randf() < 0.7
	var look := KitVillaHeap.PANES | (KitVillaHeap.BROWN if rng.randf() < 0.4 else 0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	# The tower stands on a front corner of the largest block that no wing hides.
	for turn in 2:
		var corner := Vector3(main.box.get_center().x + side * main.box.size.x * 0.5, main.top - 0.3, main.box.end.y + 0.3)
		if _covered(corner + Vector3(-side * 0.6, 0, 0), main) or _covered(corner + Vector3(side * 0.6, 0, -0.9), main):
			side = -side
	var middle := main.box.get_center().x
	# A gable of its own in the middle of the front, with a tall window in it.
	var bay := clampf(main.box.size.x * 0.3, 3.4, 5.6)
	var bay_at := middle - side * main.box.size.x * 0.14
	if main.box.size.x > 10.0:
		var one := Block.new()
		one.box = Rect2(bay_at - bay * 0.5, main.box.get_center().y, bay, main.box.size.y * 0.5 + 0.9)
		one.floors = main.floors
		one.top = main.top
		one.lengthwise = false
		if not _covered(Vector3(bay_at, main.top - 1.0, one.box.end.y + 0.1), main) and not _covered(Vector3(bay_at - bay * 0.5, main.top - 1.0, one.box.end.y), main) and not _covered(Vector3(bay_at + bay * 0.5, main.top - 1.0, one.box.end.y), main):
			var on := Transform3D(Basis.IDENTITY, Vector3(bay_at, 0, one.box.end.y))
			_hidden.append(Rect2(bay_at - bay * 0.5, 0, bay, 20.0))
			heap.of(stuff, wall, flags)
			for frame in [_frames(one)[0], _frames(one)[1], _frames(one)[3]]:
				heap.of(stuff, wall, flags)
				var half := (bay if frame.basis.z.z > 0.5 else one.box.size.y) * 0.5
				heap.wall_of(frame, -half, half, one.top, plinth, storey)
			one.pitch = _roof_pitch(one, 1.45)
			_note(heap.gabled(one.box, false, one.top, one.pitch, 0.35, 0.35, board, roof, roof_stuff, cover))
			heap.of(stuff, wall)
			heap.panel(on, PackedVector2Array([Vector2(-bay * 0.5, one.top), Vector2(bay * 0.5, one.top), Vector2(0, one.top + bay * 0.5 * one.pitch)]))
			heap.window(on, 0, one.top + 0.95, Vector2(0.42, 0.62), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 8), 0.16)
			_door(bay_at, one.box.end.y, TIMBERS[1])
			_porch_lamp(Vector3(bay_at - 1.25, plinth + 2.0, one.box.end.y + 0.16))
			var y := plinth + storey
			if one.floors > 1:
				heap.window(on, 0, y + 1.32, Vector2(0.75, 1.24), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 1), 0.2)
				_balcony(on, 0, y, minf(bay * 0.5 - 0.2, 1.7), 1.15, 1.0, TRIM)
			if one.floors > 2:
				heap.window(on, 0, y + storey + 1.5, Vector2(0.62, 1.0), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 2), 0.2)
	_tower(Vector3(middle + side * (main.box.size.x * 0.5 - 0.5), 0, main.box.end.y - 0.5), main, look, options.get("tower", "round" if rng.randf() < 0.66 else "square"))
	var mansard := rng.randf() < 0.45
	for b in blocks:
		_walls(b)
		_windows(b, Vector2(0.52, 0.88), rng.randf_range(2.5, 3.1), 0.8, look, 0.17, look | KitVillaHeap.ROUND if arched else -1)
		b.pitch = _roof_pitch(b, rng.randf_range(1.0, 1.25))
		var box := b.box.grow(0.45)
		heap.of(KitVillaHeap.PAINT, trim) # a cornice under the eaves
		_cornice(b, 0.30, 0.16)
		if mansard and minf(b.box.size.x, b.box.size.y) > 6.0 and b.top + 3.4 < TALLEST:
			_note(_mansard(b, 2.3))
		else:
			_note(heap.hipped(box, b.top, b.pitch, 0.45, board, roof, roof_stuff, cover))
	if main.pitch > 0.7 and not mansard:
		_dormers(main, clampi(int(main.box.size.x / 5.5), 1, 3), 1.35, look | KitVillaHeap.ROUND if arched else look, wall, KitVillaHeap.PLASTER)
	_chimneys(main, minf(main.top + minf(main.box.size.x, main.box.size.y) * 0.5 * main.pitch, 12.6) if not mansard else main.top + 3.0, 1 + rng.randi() % 2, wall.darkened(0.12), stuff)


## Two bands under the eaves.
func _cornice(b: Block, high: float, out: float) -> void:
	var on := _frames(b)
	for k in 4:
		var half := (b.box.size.x if k % 2 == 0 else b.box.size.y) * 0.5 + out
		if k != 2:
			heap.crate(on[k], Vector3(-half, b.top - high - 0.25, 0), Vector3(half, b.top - 0.2, out), true)


## A steep roof with a flat hipped one on top, and windows in the steep part.
func _mansard(b: Block, high: float) -> float:
	var low := b.box.grow(0.42)
	var into := minf(1.1, minf(b.box.size.x, b.box.size.y) * 0.2)
	var top := b.box.grow(0.42 - into)
	var y := b.top
	heap.of(roof_stuff, roof, cover * 0.72)
	var a := [Vector3(low.position.x, y, low.end.y), Vector3(low.end.x, y, low.end.y), Vector3(low.end.x, y, low.position.y), Vector3(low.position.x, y, low.position.y)]
	var c := [Vector3(top.position.x, y + high, top.end.y), Vector3(top.end.x, y + high, top.end.y), Vector3(top.end.x, y + high, top.position.y), Vector3(top.position.x, y + high, top.position.y)]
	for k in 4:
		heap.of(roof_stuff, roof, cover * 0.72)
		heap.slope(a[k], a[(k + 1) % 4], c[(k + 1) % 4], c[k])
		heap.eave(a[k], a[(k + 1) % 4], [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT][k], 0.42, board, roof, roof_stuff, cover)
	var on := _frames(b)
	for k: int in [0, 1, 3]:
		var wide := b.box.size.x if k == 0 else b.box.size.y
		var many := int(wide / 3.6)
		for i in many:
			var x := ((i + 0.5) / many - 0.5) * wide * 0.92
			var spot := on[k] * Transform3D(Basis.IDENTITY, Vector3(x, y + 0.25, 0.10))
			var clear := not _covered(spot.origin + spot.basis.z * 0.4, b, 2.0)
			for hidden in _hidden:
				clear = clear and not (k == 0 and hidden.grow(0.8).has_point(Vector2(spot.origin.x, 5.0)))
			if clear:
				heap.dormer(spot, 1.25, 1.45, 1.3, wall, KitVillaHeap.PLASTER, trim, KitVillaHeap.PANES | KitVillaHeap.ROUND, rng.randf() < share * 1.6, board, roof, roof_stuff, cover)
	var pitch := minf(0.42, (TALLEST - 0.6 - y - high) / (minf(top.size.x, top.size.y) * 0.5 + 0.2))
	return heap.hipped(top.grow(0.16), y + high, maxf(pitch, 0.1), 0.16, board, roof, roof_stuff, minf(cover + 0.3, 1.0))


func _tower(foot: Vector3, main: Block, look: int, kind: String) -> void:
	var r := clampf(minf(main.box.size.x, main.box.size.y) * 0.17, 1.5, 2.3)
	var top := minf(main.top + rng.randf_range(0.9, 2.0), 10.4)
	var peak := minf(r * rng.randf_range(2.2, 3.0), 13.3 - top)
	var low := minf(heap.ground_at(foot), 0.0) - 2.0
	_hidden.append(Rect2(foot.x - r - 0.2, 0, r * 2.0 + 0.4, 20.0))
	var many := main.floors + (1 if top - main.top > 1.4 else 0)
	if kind == "square":
		for k in 4:
			var on := KitVillaHeap.facing(foot, Vector3.BACK.rotated(Vector3.UP, k * PI * 0.5)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, r))
			heap.of(stuff, wall, flags)
			heap.wall_of(on, -r, r, top, plinth, storey)
			heap.of(KitVillaHeap.PAINT, trim)
			heap.crate(on, Vector3(-r - 0.16, top - 0.45, 0), Vector3(r + 0.16, top - 0.2, 0.16), true)
			if k != 2:
				for row in range(1, many):
					heap.window(on, 0, plinth + row * storey + 1.45, Vector2(0.45, 0.85), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 20 + row), 0.17)
		_note(heap.hipped(Rect2(foot.x - r - 0.4, foot.z - r - 0.4, r * 2.0 + 0.8, r * 2.0 + 0.8), top, peak / (r + 0.4), 0.4, board, roof, roof_stuff, cover * 0.8))
	else:
		const SIDES := 14
		heap.of(stuff, wall)
		heap.turned(foot, [[r, low], [r, top]], SIDES)
		heap.of(KitVillaHeap.PAINT, trim)
		heap.turned(foot, [[r, top - 0.5], [r + 0.16, top - 0.42], [r + 0.16, top - 0.2], [r + 0.34, top - 0.12], [r + 0.34, top]], SIDES)
		for row in range(1, main.floors):
			heap.turned(foot, [[r, plinth + row * storey - 0.14], [r + 0.09, plinth + row * storey - 0.1], [r + 0.09, plinth + row * storey + 0.08], [r, plinth + row * storey + 0.12]], SIDES)
		heap.of(roof_stuff, roof, cover * 0.75)
		heap.turned(foot, [[r + 0.42, top - 0.02], [r * 0.72, top + peak * 0.26], [r * 0.40, top + peak * 0.58], [0.03, top + peak]], SIDES)
		for row in range(1, many):
			for turn: float in [-0.85, 0.0, 0.85]:
				var on := KitVillaHeap.facing(foot, Vector3.BACK.rotated(Vector3.UP, turn)) * Transform3D(Basis.IDENTITY, Vector3(0, 0, r - 0.03))
				heap.window(on, 0, plinth + row * storey + 1.45, Vector2(0.34, 0.82), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 20 + row), 0.12, 0.06)
		_note(top + peak)
	heap.of(KitVillaHeap.IRON, Color(0.30, 0.27, 0.18))
	heap.turned(foot + Vector3(0, top + peak - 0.1, 0), [[0.03, 0.0], [0.10, 0.14], [0.03, 0.28], [0.015, 0.75]], 6)


## Cream plaster under a wide hipped roof, columns at the door.
func _hip(options: Dictionary) -> void:
	stuff = KitVillaHeap.PLASTER if rng.randf() < 0.85 else KitVillaHeap.BRICK
	wall = options.get("paint", _pick(PLASTERS if stuff == KitVillaHeap.PLASTER else YELLOWS))
	flags = KitVillaHeap.FOOT | (KitVillaHeap.CORNERS if rng.randf() < 0.45 else 0) | (KitVillaHeap.BELTS if rng.randf() < 0.6 else 0)
	roof_stuff = KitVillaHeap.TILES
	board = WHITE if rng.randf() < 0.6 else TIMBERS[1]
	var main := blocks[0]
	var look := KitVillaHeap.PANES if rng.randf() < 0.5 else (KitVillaHeap.BROWN if rng.randf() < 0.5 else 0)
	var grand := main.floors > 1 and rng.randf() < 0.45
	for spot: Array in [[main, rng.randf_range(-0.12, 0.12)], [main, 0.24], [main, -0.24], [blocks[-1], 0.0], [blocks[blocks.size() / 2], 0.0]]:
		var b: Block = spot[0]
		var x := b.box.get_center().x + b.box.size.x * float(spot[1])
		var clear := b.box.size.x > 5.4 and b.floors == main.floors
		for side: float in [-2.6, 0.0, 2.6]:
			clear = clear and not _covered(Vector3(x + side, 3.0, b.box.end.y + 1.2), b) and not _covered(Vector3(x + side, 3.0, b.box.end.y + 0.1), b)
		if clear:
			_portico(x, b.box.end.y, b, look, grand)
			break
	for b in blocks:
		_walls(b)
		_windows(b, Vector2(0.60, 0.80), rng.randf_range(2.6, 3.3), 0.85, look, 0.15)
		b.pitch = _roof_pitch(b, rng.randf_range(0.44, 0.62), 1.0)
		_note(heap.hipped(b.box.grow(1.0), b.top, b.pitch, 1.0, board, roof, roof_stuff, cover))
		_pipe(b)
	_dormers(main, 1 if main.box.size.x < 15.0 else 2, 1.6, look, wall, KitVillaHeap.PLASTER)
	_chimneys(main, main.top + (minf(main.box.size.x, main.box.size.y) * 0.5 + 1.0) * main.pitch, 1 + rng.randi() % 2, YELLOWS[1] if rng.randf() < 0.5 else REDS[0], KitVillaHeap.BRICK)


## Columns before the door: two storeys high with a pediment, or one with a balcony on top.
func _portico(x: float, z: float, main: Block, look: int, grand: bool) -> void:
	var on := Transform3D(Basis.IDENTITY, Vector3(x, 0, z))
	var half := 2.5 if grand else 2.0
	var deep := 2.1
	var top := main.top - 0.55 if grand else plinth + storey - 0.35
	_hidden.append(Rect2(x - 1.3, 0, 2.6, 20.0))
	_door(x, z, TIMBERS[1])
	heap.of(KitVillaHeap.CONCRETE, Color(0.42, 0.40, 0.37))
	heap.crate(on, Vector3(-half - 0.3, -1.6, 0), Vector3(half + 0.3, plinth, deep + 0.35))
	heap.of(KitVillaHeap.PLASTER, WHITE)
	var places: Array = [-half, -half * 0.36, half * 0.36, half] if grand else [-half, half]
	var r := 0.27 if grand else 0.20
	for c: float in places:
		heap.turned(on * Vector3(c, plinth, deep), [[r * 1.5, 0.0], [r * 1.5, 0.16], [r, 0.3], [r * 0.84, top - plinth - 0.35], [r * 1.5, top - plinth - 0.08]], 8)
	heap.of(KitVillaHeap.PAINT, TRIM)
	heap.crate(on, Vector3(-half - 0.45, top, 0), Vector3(half + 0.45, top + 0.42, deep + 0.4), true)
	if grand:
		var b := top + 0.42
		heap.of(stuff, wall)
		heap.panel(on, PackedVector2Array([Vector2(-half - 0.3, b), Vector2(half + 0.3, b), Vector2(0, b + (half + 0.3) * 0.55)]), deep + 0.2)
		_note(heap.gabled(Rect2(x - half - 0.45, z - 3.0, half * 2.0 + 0.9, deep + 3.2), false, b, 0.55, 0.15, 0.2, TRIM, roof, roof_stuff, cover))
		heap.window(on, 0, plinth + storey + 1.35, Vector2(0.8, 1.2), trim, look | KitVillaHeap.ROUND, _is_lit(on, 0, 1), 0.18)
		_balcony(on, 0, plinth + storey, 1.5, 1.0, 0.0, DARK)
	else:
		heap.snow(on, Vector3(-half - 0.4, top + 0.42, 0.05), Vector3(half + 0.4, top + 0.55, deep + 0.35))
		if main.floors > 1:
			heap.window(on, 0, plinth + storey + 1.25, Vector2(0.75, 1.15), trim, look, _is_lit(on, 0, 1), 0.16)
			heap.of(KitVillaHeap.RAIL, TRIM, 1.0)
			var o := on * Transform3D(Basis.IDENTITY, Vector3(0, top + 0.42, 0))
			heap.face(o, -half - 0.3, 0, half + 0.3, 0.8, deep + 0.25)
			for s: float in [-1.0, 1.0]:
				heap.face(o * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (half + 0.3), 0, deep * 0.5)), -deep * 0.5, 0, deep * 0.5 + 0.2, 0.8)
			heap.of(KitVillaHeap.PAINT, TRIM)
			heap.crate(o, Vector3(-half - 0.42, 0.8, deep + 0.12), Vector3(half + 0.42, 0.94, deep + 0.38), true, true)
			heap.snow(o, Vector3(-half - 0.4, 0.94, deep + 0.13), Vector3(half + 0.4, 1.05, deep + 0.37))
	_porch_lamp(on * Vector3(1.05, plinth + 2.05, 0.18))


## Brick with a gable of brown boards, dormers and a wooden balcony.
func _gable(options: Dictionary) -> void:
	stuff = KitVillaHeap.BRICK if rng.randf() < 0.8 else KitVillaHeap.PLASTER
	var red := rng.randf() < 0.5
	wall = options.get("paint", _pick(PLASTERS if stuff == KitVillaHeap.PLASTER else (REDS if red else YELLOWS)))
	flags = KitVillaHeap.FOOT | (KitVillaHeap.CORNERS if rng.randf() < 0.3 else 0)
	roof_stuff = KitVillaHeap.TILES if rng.randf() < 0.75 else KitVillaHeap.SEAM
	board = TIMBERS[1] if rng.randf() < 0.65 else WHITE
	var timber := _pick(TIMBERS)
	var main := blocks[0]
	var look := KitVillaHeap.BROWN if rng.randf() < 0.45 else 0
	trim = TRIM if red or rng.randf() < 0.5 else timber
	# The gable of a house that is not too long looks at the road, more often than not.
	if main.box.size.x < minf(main.box.size.y * 1.35, 14.5) and rng.randf() < 0.75:
		main.lengthwise = false
	elif main.box.size.y < main.box.size.x * 1.25:
		main.lengthwise = true
	var front := _frames(main)[0]
	var balcony := not main.lengthwise and main.box.size.x > 5.5 and not _covered(front * Vector3(0, main.top - 0.5, 0.8), main)
	for b in blocks:
		_walls(b)
		b.pitch = _roof_pitch(b, rng.randf_range(0.78, 1.0))
		_note(heap.gabled(b.box, b.lengthwise, b.top, b.pitch, 0.7, 0.75, board, roof, roof_stuff, cover))
		_gable_ends(b, timber, KitVillaHeap.BOARDS, Vector2(0.50, 0.66), look, b == main and balcony)
	if main.lengthwise:
		if main.box.size.x > 9.0 and rng.randf() < 0.6 and not _covered(Vector3(main.box.get_center().x, main.top - 1.0, main.box.end.y + 0.8), main):
			_cross_gable(main, timber, look)
		else:
			_dormers(main, clampi(int(main.box.size.x / 5.0), 1, 3), 1.5, look, timber, KitVillaHeap.BOARDS)
	else:
		_roof_lights(main, 2)
		if balcony:
			heap.window(front, 0, main.top + 1.08, Vector2(0.72, 1.0), trim, look, _is_lit(front, 0, 7), 0.12, 0.06)
			_balcony(front, 0, main.top, 1.9, 1.2, 1.0, timber)
			for s: float in [-1.0, 1.0]:
				if main.box.size.x > 10.0 and main.box.size.x * 0.5 * main.pitch > 4.0:
					heap.window(front, s * 2.9, main.top + 0.95, Vector2(0.42, 0.6), trim, look, _is_lit(front, s * 2.9, 7), 0.11)
				heap.of(KitVillaHeap.PAINT, timber.darkened(0.2))
				heap.bar(front * Vector3(s * 1.7, main.top - 1.3, 0.04), front * Vector3(s * 1.7, main.top - 0.2, 1.05), 0.14)
	for b in blocks:
		_windows(b, Vector2(0.66 if b == main else 0.5, 0.72), rng.randf_range(2.5, 3.2), 0.85, look, 0.11)
		_pipe(b)
	var x := main.box.get_center().x + main.box.size.x * 0.28
	if not _covered(Vector3(x, 1.5, main.box.end.y + 0.3), main):
		_door(x, main.box.end.y, TIMBERS[1])
		heap.of(KitVillaHeap.PAINT, timber)
		for s: float in [-1.3, 1.3]:
			heap.crate(Transform3D(Basis.IDENTITY, Vector3(x + s, plinth, main.box.end.y + 1.5)), Vector3(-0.07, 0, -0.07), Vector3(0.07, 2.5, 0.07), false, true)
		heap.gabled(Rect2(x - 1.4, main.box.end.y - 0.1, 2.8, 1.7), false, plinth + 2.5, 0.5, 0.2, 0.15, timber, roof, roof_stuff, minf(cover + 0.2, 1.0))
		_porch_lamp(Vector3(x - 1.0, plinth + 2.0, main.box.end.y + 0.16))
	_chimneys(main, main.top + (main.box.size.y if main.lengthwise else main.box.size.x) * 0.5 * main.pitch, 1 if main.box.get_area() < 150.0 else 2, REDS[1] if rng.randf() < 0.6 else wall, KitVillaHeap.BRICK)


## A second gable across the front slope of a long roof.
func _cross_gable(main: Block, timber: Color, look: int) -> void:
	var wide := clampf(main.box.size.x * 0.36, 3.6, 6.5)
	var x := main.box.get_center().x + rng.randf_range(-0.2, 0.2) * main.box.size.x
	var on := Transform3D(Basis.IDENTITY, Vector3(x, 0, main.box.end.y + 0.02))
	var pitch := minf(main.pitch * 1.05, (TALLEST - 0.8 - main.top) / (wide * 0.5))
	heap.gabled(Rect2(x - wide * 0.5, main.box.get_center().y, wide, main.box.size.y * 0.5), false, main.top + 0.03, pitch, 0.45, 0.8, board, roof, roof_stuff, cover)
	heap.of(KitVillaHeap.BOARDS, timber, 0, Vector2(0, -0.19))
	heap.panel(on, PackedVector2Array([Vector2(-wide * 0.5, main.top - 0.05), Vector2(wide * 0.5, main.top - 0.05), Vector2(0, main.top + wide * 0.5 * pitch)]))
	heap.window(on, 0, main.top + 0.95, Vector2(0.62, 0.68), trim, look, _is_lit(on, 0, 7), 0.11)
	if main.floors > 1 and rng.randf() < 0.6:
		_hidden.append(Rect2(x - 1.4, plinth + storey, 2.8, storey))
		heap.window(on, 0, plinth + storey + 1.2, Vector2(0.95, 1.05), trim, look, _is_lit(on, 0, 1), 0.11)
		_balcony(on, 0, plinth + storey, 2.0, 1.2, 1.0, timber)


## White and timber boxes that do not quite sit on each other, with tall dark glass.
func _modern(options: Dictionary) -> void:
	stuff = KitVillaHeap.PLASTER
	wall = options.get("paint", _pick([Color(0.80, 0.80, 0.78), Color(0.78, 0.77, 0.73), Color(0.74, 0.72, 0.66)] as Array[Color]))
	flags = 0
	share = options.get("lit", maxf(share, 0.18) * 1.5)
	var wooden := rng.randf() < 0.45 # the upper storey, else only an accent of wood
	var timber := _pick([Color(0.50, 0.30, 0.15), Color(0.42, 0.24, 0.12), Color(0.30, 0.19, 0.12)] as Array[Color])
	var glass := KitVillaHeap.WIDE | KitVillaHeap.DARK | KitVillaHeap.BARE
	var main := blocks[0]
	for i in blocks.size():
		var b := blocks[i]
		var odd := i % 2 == 1
		b.top = plinth + b.floors * storey + 0.45
		# The upper storey is a box of its own, moved a little aside and out over the lower one.
		var split := b.floors > 1 and b.box.size.x > 6.0
		var low_top := plinth + storey * (b.floors - 1) + 0.15 if split else b.top
		var lower := b.box
		var upper := b.box
		if split:
			var by := minf(b.box.size.x * 0.14, 2.4) * (1.0 if (i + int(heap.own)) % 2 else -1.0)
			lower = Rect2(b.box.position + Vector2(maxf(by, 0.0), 0.0), b.box.size - Vector2(absf(by), 1.1))
			upper = Rect2(b.box.position - Vector2(minf(by, 0.0) * 0.0, 0.0), b.box.size)
		var wood_below := odd if not split else not wooden and not odd
		_box_of_glass(b, lower, -1.0, low_top, b.floors - 1 if split else b.floors, 0, timber if wood_below else wall, KitVillaHeap.BOARDS if wood_below else KitVillaHeap.PLASTER, glass, not split)
		if split:
			var wood_above := wooden != odd
			_box_of_glass(b, upper, low_top, b.top, 1, b.floors - 1, timber if wood_above else wall, KitVillaHeap.BOARDS if wood_above else KitVillaHeap.PLASTER, glass, true)
	_stair_box(main, wall if wooden else timber, KitVillaHeap.PLASTER if wooden else KitVillaHeap.BOARDS, glass)
	var c := main.box.get_center()
	heap.chimney(Vector3(c.x - main.box.size.x * 0.2, main.top, c.y - 1.0), 0.7, 1.6, 1.3, wall, KitVillaHeap.PLASTER)
	_note(main.top + 1.8)
	var x := main.box.get_center().x - main.box.size.x * 0.22
	_porch_lamp(Vector3(x, plinth + 2.3, main.box.end.y - 0.9))


## A narrow box through all storeys and out of the roof, with one tall slot of light.
func _stair_box(main: Block, paint: Color, what: int, glass: int) -> void:
	if main.box.size.x < 9.0 or main.floors < 2:
		return
	var wide := rng.randf_range(2.4, 3.2)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var x := main.box.get_center().x + side * main.box.size.x * rng.randf_range(0.10, 0.30)
	var one := Block.new()
	one.box = Rect2(x - wide * 0.5, main.box.end.y - 4.6, wide, 5.0)
	one.top = main.top + 1.7
	var on := _frames(one)
	if _covered(on[0] * Vector3(0, 2.0, 0.3), main, 1.0):
		return
	for k in 4:
		var half := one.box.size.x * 0.5 if k % 2 == 0 else one.box.size.y * 0.5
		heap.of(what, paint, 0, Vector2(0, -0.14) if what == KitVillaHeap.BOARDS else Vector2.ZERO)
		heap.wall_of(on[k], -half, half, one.top, plinth, storey)
	var tall := main.floors * storey * 0.5 - 0.35
	heap.window(on[0], 0.0, plinth + tall + 0.35, Vector2(0.62, tall), DARK, glass, rng.randf() < 0.75, 0.07, 0.04)
	var rim := one.box.grow(0.12)
	var flat := Transform3D.IDENTITY
	heap.of(KitVillaHeap.PAINT, DARK)
	heap.crate(flat, Vector3(rim.position.x, one.top, rim.position.y), Vector3(rim.end.x, one.top + 0.2, rim.end.y), true, true)
	heap.snow(flat, Vector3(rim.position.x + 0.02, one.top + 0.2, rim.position.y + 0.02), Vector3(rim.end.x - 0.02, one.top + 0.48, rim.end.y - 0.02))
	_note(one.top + 0.5)


## One box: walls, a dark rim, a flat roof under snow, and few very large windows.
func _box_of_glass(b: Block, box: Rect2, low: float, top: float, rows: int, first: int, paint: Color, what: int, glass: int, roofed: bool) -> void:
	var one := Block.new()
	one.box = box
	one.top = top
	var on := _frames(one)
	for k in 4:
		var wide := box.size.x if k % 2 == 0 else box.size.y
		var half := wide * 0.5
		var size := Vector2(0, -0.14) if what == KitVillaHeap.BOARDS else Vector2.ZERO
		heap.of(what, paint, 0, size)
		if low < 0.0:
			heap.wall_of(on[k], -half, half, top, plinth, storey)
			heap._size = size
		else:
			heap.face(on[k], -half, low, half, top)
		for row in rows:
			var y := plinth + (first + row) * storey
			var x := -half + 0.8
			var n := 0
			while x < half - 1.4:
				var room := half - 0.8 - x
				var w := minf(rng.randf_range(1.9, 4.6), room) if k != 2 else minf(1.2, room)
				var full := rng.randf() < 0.75 and k != 2
				var skip := rng.randf() < (0.12 if k == 0 else (0.45 if k % 2 == 1 else 0.7))
				var middle := x + w * 0.5
				if w > 0.9 and not skip and not _covered(on[k] * Vector3(x, y + 1.6, 0.25), b, 1.6) and not _covered(on[k] * Vector3(x + w, y + 1.6, 0.25), b, 1.6):
					var h := Vector2(w * 0.5, 1.30 if full else 0.62)
					heap.window(on[k], middle, y + (1.45 if full else 1.95), h, DARK, glass, _is_lit(on[k], middle, first + row), 0.07, 0.04)
					if full and k == 0 and first + row > 0 and w > 2.4:
						heap.of(KitVillaHeap.RAIL, DARK, 2.0)
						heap.face(on[k], x - 0.1, y - 0.1, x + w + 0.1, y + 0.95, 0.22, Vector2(0, -y + 0.1))
				x += w + rng.randf_range(0.7, 2.2)
				n += 1
	var rim := box.grow(0.22 if roofed else 0.05)
	heap.of(KitVillaHeap.PAINT, DARK if roofed else paint)
	var flat := Transform3D.IDENTITY
	heap.crate(flat, Vector3(rim.position.x, top, rim.position.y), Vector3(rim.end.x, top + 0.24, rim.end.y), true, true)
	heap.snow(flat, Vector3(rim.position.x + 0.03, top + 0.24, rim.position.y + 0.03), Vector3(rim.end.x - 0.03, top + 0.52, rim.end.y - 0.03))
	_note(top + 0.5)
	if low > 0.0: # the underside where it stands over the lower box
		heap.of(KitVillaHeap.BOARDS, Color(0.40, 0.25, 0.14))
		heap.plate(KitMarkHeap.rect(box.size.x, box.size.y, box.get_center()), low, true)


## A timber dacha from before all that.
func _old(options: Dictionary) -> void:
	stuff = KitVillaHeap.BOARDS
	wall = options.get("paint", _pick(DACHAS))
	flags = KitVillaHeap.FOOT
	storey = 2.8
	roof = options.get("roof", _pick([Color(0.30, 0.30, 0.29), Color(0.30, 0.14, 0.10), Color(0.16, 0.24, 0.19)] as Array[Color]))
	roof_stuff = KitVillaHeap.SEAM
	cover = rng.randf_range(0.6, 0.95)
	board = WHITE if rng.randf() < 0.7 else wall.darkened(0.3)
	trim = WHITE
	var main := blocks[0]
	if main.box.size.x < main.box.size.y * 1.6:
		main.lengthwise = false
	for b in blocks:
		_walls(b)
		b.pitch = _roof_pitch(b, rng.randf_range(0.85, 1.15))
		_note(heap.gabled(b.box, b.lengthwise, b.top, b.pitch, 0.5, 0.5, board, roof, roof_stuff, cover))
		_gable_ends(b, wall.lightened(0.06), KitVillaHeap.BOARDS, Vector2(0.42, 0.52), KitVillaHeap.PANES)
	# A glazed veranda along the front, with small panes.
	var on := _frames(main)[0]
	var half := minf(main.box.size.x * 0.32, 2.6)
	if not _covered(on * Vector3(0, 1.5, 1.4), main) and main.box.size.x > 4.5:
		var deep := 2.0
		var top := plinth + 2.35
		_hidden.append(Rect2(on.origin.x - half, 0, half * 2.0, plinth + storey))
		var sides := [on * Transform3D(Basis.IDENTITY, Vector3(0, 0, deep)), on * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(half, 0, deep * 0.5)), on * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-half, 0, deep * 0.5))]
		var lamp := share > 0.0 and rng.randf() < 0.5
		for k in 3:
			var w := half if k == 0 else deep * 0.5
			heap.of(stuff, wall, flags)
			heap.wall_of(sides[k], -w, w, top, plinth, storey)
			heap.window(sides[k], 0, plinth + 1.55, Vector2(w - 0.16, 0.68), trim, KitVillaHeap.PANES, lamp, 0.12)
		heap.of(roof_stuff, roof, 0.95)
		heap.slope(on * Vector3(-half - 0.3, top - 0.05, deep + 0.35), on * Vector3(half + 0.3, top - 0.05, deep + 0.35), on * Vector3(half + 0.3, top + 0.85, -0.1), on * Vector3(-half - 0.3, top + 0.85, -0.1))
		heap.eave(on * Vector3(-half - 0.3, top - 0.05, deep + 0.35), on * Vector3(half + 0.3, top - 0.05, deep + 0.35), Vector3.FORWARD, 0.35, board, roof, roof_stuff, 0.95)
	for b in blocks:
		_windows(b, Vector2(0.46, 0.62), 2.2, 0.85, KitVillaHeap.PANES, 0.19)
	_porch_lamp(on * Vector3(minf(half + 0.45, main.box.size.x * 0.5 - 0.25), plinth + 2.05, 0.16))
	_chimneys(main, main.top + (main.box.size.y if main.lengthwise else main.box.size.x) * 0.5 * main.pitch, 1, REDS[0], KitVillaHeap.BRICK)
