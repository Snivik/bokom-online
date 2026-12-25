class_name PropShape
extends RefCounted
## One thing for the street, put together from painted parts. However many parts
## it has, it ends up as one mesh for each of these materials:
## "solid" paint, snow and lamps; "print" signs and adverts; "glass".

const SNOW := Color(0.85, 0.865, 0.895, 0.45) # the last number is half the roughness

var at := Transform3D.IDENTITY # where the next parts go
var snow := 0.45 # how readily snow stays on them, 0 to 1
var metal := 0.0
var blink := 0.0 # flashes a second, for lamps
var seen := 120.0
var shadows := true
var halos := [] # [place, colour, size, strength, blink]
var lights := [] # [place, colour, energy, reach]
var bulb := Vector3.ZERO # for street lamps: where the real light belongs
var parts := {}

var _pieces := [] # part, its first point and the one after its last
var _outlines := []

static var _sharp := PackedInt32Array()
static var _bevelled := PackedInt32Array()


class Part:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var others := PackedVector2Array()
	var order := PackedInt32Array()


## Paint for a part that shines by itself.
static func lit(colour: Color, energy: float) -> Color:
	return Color(colour, 0.5 + 0.5 * sqrt(energy / 40.0))


func meshes() -> Dictionary:
	var out := {}
	for kind: String in parts:
		var part: Part = parts[kind]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.points
		arrays[Mesh.ARRAY_NORMAL] = part.normals
		arrays[Mesh.ARRAY_COLOR] = part.colours
		arrays[Mesh.ARRAY_TEX_UV] = part.uvs
		if part.others:
			arrays[Mesh.ARRAY_TEX_UV2] = part.others
		arrays[Mesh.ARRAY_INDEX] = part.order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out[kind] = mesh
	return out


## What it covers on the ground, as [x and z, from this height, to this one], parts that touch
## taken together: what can be run into, what hangs above that, and what is high enough to
## reach over a road.
func outlines() -> Array:
	if _outlines:
		return _outlines
	for storey: Vector2 in [Vector2(0.12, Taken.LOW), Vector2(Taken.LOW, Taken.CLEAR), Vector2(Taken.CLEAR, INF)]:
		var found := []
		for piece: Array in _pieces:
			var points: PackedVector3Array = piece[0].points.slice(piece[1], piece[2])
			var low := INF
			var high := -INF
			for p in points:
				low = minf(low, p.y)
				high = maxf(high, p.y)
			if high <= storey.x or low >= storey.y:
				continue
			# Something slanted counts with its whole length only if no point of it lies in here.
			var inside := []
			for p in points:
				if p.y >= storey.x and p.y <= storey.y:
					inside.append(p)
			var box := Rect2()
			var any := false
			for p: Vector3 in (Array(points) if inside.is_empty() or low < storey.x and high > storey.y else inside):
				box = box.expand(Vector2(p.x, p.z)) if any else Rect2(p.x, p.z, 0, 0)
				any = true
			found.append([box, maxf(low, 0.0 if storey.x < 1.0 else storey.x), minf(high, storey.y)])
		var joined := true
		while joined:
			joined = false
			for i in range(found.size() - 1, 0, -1):
				for k in i:
					if (found[k][0] as Rect2).grow(0.15).intersects(found[i][0], true):
						found[k] = [(found[k][0] as Rect2).merge(found[i][0]), minf(found[k][1], found[i][1]), maxf(found[k][2], found[i][2])]
						found.remove_at(i)
						joined = true
						break
		_outlines.append_array(found)
	return _outlines


## Turns and moves the parts that `build` adds.
func moved(to: Transform3D, build: Callable) -> void:
	var was := at
	at = was * to
	build.call()
	at = was


func turned(angle: float, build: Callable, centre := Vector3.ZERO) -> void:
	moved(Transform3D(Basis(Vector3.UP, angle), centre), build)


# --- Lamps --------------------------------------------------------------------

func halo(centre: Vector3, colour: Color, size: float, strength: float) -> void:
	halos.append([at * centre, colour, size, strength, blink])


func light(centre: Vector3, colour: Color, energy: float, reach: float) -> void:
	lights.append([at * centre, colour, energy, reach])


# --- Parts --------------------------------------------------------------------

func box(size: Vector3, centre: Vector3, colour: Color, edge := 0.0) -> void:
	if _sharp.is_empty():
		_sharp = _box_order(false)
		_bevelled = _box_order(true)
	var part := _part("solid")
	var base := part.points.size()
	var half := size * 0.5
	var inner := half - Vector3.ONE * edge
	for axis in 3:
		for code in 8:
			var way := Vector3(1 if code & 1 else -1, 1 if code & 2 else -1, 1 if code & 4 else -1)
			var p := way * inner
			p[axis] = way[axis] * half[axis]
			var normal := Vector3.ZERO
			normal[axis] = way[axis]
			part.points.append(at * (centre + p))
			part.normals.append((at.basis * normal).normalized())
	_finish_part(part, base, colour, _bevelled if edge > 0.0 else _sharp)


## A thin square bar from one point to another.
func bar(from: Vector3, to: Vector3, thick: float, colour: Color) -> void:
	var along := (to - from).normalized()
	moved(Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.99 else Vector3.RIGHT), (from + to) * 0.5),
		box.bind(Vector3(thick, thick, from.distance_to(to)), Vector3.ZERO, colour))


func tube(path: PackedVector3Array, radii: PackedFloat32Array, colour: Color, sides := 8) -> void:
	var rows := []
	var across := Vector3.ZERO
	for i in path.size():
		var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i == 0:
			across = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
		across = (across - ahead * across.dot(ahead)).normalized()
		var ring := PackedVector3Array()
		for k in sides + 1:
			ring.append(path[i] + across.rotated(ahead, -TAU * k / sides) * radii[mini(i, radii.size() - 1)])
		rows.append(ring)
	skin(rows, colour, true)


## Turned on a lathe. The outline is a flat list of radius, height, radius, height ... from the foot up.
## `facets` gives flat sides (4 for a square pillar), and `flute` presses every other rib in.
func lathe(outline: Array, colour: Color, sides := 12, centre := Vector3.ZERO, smooth := false, facets := false, flute := 0.0) -> void:
	var part := _part("solid")
	var count := outline.size() / 2 - 1
	var slopes: Array[Vector2] = []
	for i in count:
		slopes.append(Vector2(outline[i * 2 + 3] - outline[i * 2 + 1], outline[i * 2] - outline[i * 2 + 2]).normalized())
	for i in count:
		var low := (slopes[i] + slopes[maxi(i - 1, 0)]).normalized() if smooth else slopes[i]
		var high := (slopes[i] + slopes[mini(i + 1, count - 1)]).normalized() if smooth else slopes[i]
		var base := part.points.size()
		var order := PackedInt32Array()
		for k in (sides * 2 if facets else sides + 1):
			var a := TAU * ((k + 1) / 2 if facets else k) / sides
			var facing := TAU * (k / 2 + 0.5) / sides if facets else a
			var pressed := 1.0 - flute * float(((k + 1) / 2) % 2)
			for end in 2:
				var r: float = outline[(i + 1 - end) * 2] * pressed
				var tilt := high if end == 0 else low
				part.points.append(at * (centre + Vector3(cos(a) * r, outline[(i + 1 - end) * 2 + 1], -sin(a) * r)))
				part.normals.append((at.basis * Vector3(cos(facing) * tilt.x, tilt.y, -sin(facing) * tilt.x)).normalized())
			if (k % 2 == 1) if facets else k > 0:
				order.append_array([k * 2 - 2, k * 2, k * 2 + 1, k * 2 - 2, k * 2 + 1, k * 2 - 1])
		_finish_part(part, base, colour, order)


## A sheet through rows of points, listed from the top left as seen from its front.
func skin(rows: Array, colour: Color, round_it := false) -> void:
	var part := _part("solid")
	var base := part.points.size()
	var cols: int = rows[0].size()
	var straight := at.basis.inverse().transposed()
	for r in rows.size():
		for c in cols:
			var row: PackedVector3Array = rows[r]
			var before := c - 1 if c > 0 else (cols - 2 if round_it else 0)
			var after := c + 1 if c < cols - 1 else (1 if round_it else c)
			var right := row[after] - row[before]
			var up: Vector3 = rows[maxi(r - 1, 0)][c] - rows[mini(r + 1, rows.size() - 1)][c]
			part.points.append(at * row[c])
			part.normals.append((straight * right.cross(up)).normalized())
	var order := PackedInt32Array()
	for r in rows.size() - 1:
		for c in cols - 1:
			var i := r * cols + c
			order.append_array([i, i + 1, i + cols + 1, i, i + cols + 1, i + cols])
	_finish_part(part, base, colour, order)


## Settled snow on a flat top: full in the middle, rounded off at the rim.
func drift(size: Vector2, centre: Vector3, depth: float, steps := 5) -> void:
	var rows := []
	var rim := minf(depth * 1.3 / minf(size.x, size.y), 0.45)
	var line := PackedFloat32Array([0.0, rim * 0.3])
	for k in steps - 2:
		line.append(lerpf(rim, 1.0 - rim, float(k) / maxi(steps - 3, 1)))
	line.append_array([1.0 - rim * 0.3, 1.0])
	for v in line:
		var row := PackedVector3Array()
		for u in line:
			var in_x := clampf(minf(u, 1.0 - u) / rim, 0.0, 1.0)
			var in_z := clampf(minf(v, 1.0 - v) / rim, 0.0, 1.0)
			var high := sqrt(1.0 - pow(1.0 - in_x, 2.0)) * sqrt(1.0 - pow(1.0 - in_z, 2.0))
			var wave := 1.0 + 0.16 * sin(u * 9.0 + centre.x * 5.0 + centre.z) * cos(v * 7.0 + centre.z * 3.0)
			row.append(centre + Vector3((u - 0.5) * size.x, depth * high * wave, (v - 0.5) * size.y))
		rows.append(row)
	skin(rows, SNOW)


## The same for a round top.
func cap(radius: float, centre: Vector3, depth: float, sides := 10) -> void:
	lathe([radius, 0.0, radius * 0.97, depth * 0.45, radius * 0.75, depth * 0.85, 0.001, depth], SNOW, sides, centre, true)


## A round plate that faces the front, a little domed.
func disc(radius: float, centre: Vector3, colour: Color, thick := 0.02, sides := 16) -> void:
	moved(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), centre), lathe.bind([radius, -thick, radius, 0.0, 0.001, thick * 0.5], colour, sides))


## Lamp numbers in seven strokes: digits, a minus, a point and a blank.
func digits(text: String, height: float, centre: Vector3, colour: Color) -> void:
	const STROKES := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": ""}
	var h := height * 0.5
	var w := height * 0.25
	var t := height * 0.075
	var step := height * 0.72
	var points := text.count(".")
	var x := -step * (text.length() - points - 1) * 0.5
	for letter in text:
		if letter == ".":
			box(Vector3(t * 2.0, t * 2.0, 0.004), centre + Vector3(x - step * 0.5, -h, 0), colour)
			continue
		for stroke: String in STROKES[letter]:
			var i := "abcdefg".find(stroke)
			var spot: Vector2 = [Vector2(0, h), Vector2(w, h * 0.5), Vector2(w, -h * 0.5), Vector2(0, -h), Vector2(-w, -h * 0.5), Vector2(-w, h * 0.5), Vector2.ZERO][i]
			var lying := i in [0, 3, 6]
			box(Vector3(w * 1.7 if lying else t * 2.0, t * 2.0 if lying else h * 0.85, 0.004), centre + Vector3(x + spot.x, spot.y, 0), colour)
		x += step


# --- Sheets of other materials, facing the front --------------------------------

## A cell of the shared picture: a sign that throws headlights back, or with a good `glow` a lit advert.
func face(cell: Rect2, size: Vector2, centre: Vector3, glow := 0.0, other := Rect2()) -> void:
	var part := _part("print")
	var colour := Color(1.0 if glow < 0.5 else 0.0, glow / 8.0, 1.0 if other.has_area() else 0.0)
	_sheet(part, size, centre, colour, cell.position, cell.size)
	part.others.append_array(_corners(other.position, other.size))


## A lit shop behind misted, frosted glass: the cell is only seen blurred.
func frosted(cell: Rect2, size: Vector2, centre: Vector3, glow: float) -> void:
	var part := _part("print")
	_sheet(part, size, centre, Color(size.y / 8.0, glow / 8.0, 0.25, size.x / 8.0), cell.position, cell.size)
	part.others.append_array(_corners(Vector2.ZERO, Vector2.ONE))


func glass(size: Vector2, centre: Vector3) -> void:
	_sheet(_part("glass"), size, centre, Color.WHITE, Vector2.ZERO, size)


func _sheet(part: Part, size: Vector2, centre: Vector3, colour: Color, from: Vector2, wide: Vector2) -> void:
	var base := part.points.size()
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		part.points.append(at * (centre + Vector3(corner.x * size.x, corner.y * size.y, 0)))
		part.normals.append((at.basis * Vector3.BACK).normalized())
		part.colours.append(colour)
	part.uvs.append_array(_corners(from, wide))
	for k: int in [0, 1, 2, 0, 2, 3]:
		part.order.append(base + k)
	_pieces.append([part, base, part.points.size()])


func _corners(from: Vector2, wide: Vector2) -> PackedVector2Array:
	return [from, from + Vector2(wide.x, 0), from + wide, from + Vector2(0, wide.y)]


func _part(kind: String) -> Part:
	return parts.get_or_add(kind, Part.new())


func _finish_part(part: Part, base: int, colour: Color, order: PackedInt32Array) -> void:
	var how := Vector2(blink if colour.a > 0.505 else metal, snow)
	for i in part.points.size() - base:
		part.colours.append(colour)
		part.uvs.append(how)
	for k in order:
		part.order.append(base + k)
	_pieces.append([part, base, part.points.size()])


## Corner `code` of a box (a bit for each of x, y, z) has one point for each axis: axis * 8 + code.
static func _box_order(with_edges: bool) -> PackedInt32Array:
	var found := []
	for axis in 3:
		var u := 1 << ((axis + 1) % 3)
		var v := 1 << ((axis + 2) % 3)
		for side: int in [0, 1 << axis]:
			found.append_array([[axis, side, axis, side | u, axis, side | u | v], [axis, side, axis, side | u | v, axis, side | v]])
		if with_edges:
			var a := (axis + 1) % 3
			var b := (axis + 2) % 3
			var along := 1 << axis
			for code: int in [0, u, v, u | v]:
				found.append_array([[a, code, a, code | along, b, code | along], [a, code, b, code | along, b, code]])
	if with_edges:
		for code in 8:
			found.append([0, code, 1, code, 2, code])
	var order := PackedInt32Array()
	for one: Array in found:
		var spots: Array[Vector3] = []
		for k in 3:
			var way := Vector3(1 if one[k * 2 + 1] & 1 else -1, 1 if one[k * 2 + 1] & 2 else -1, 1 if one[k * 2 + 1] & 4 else -1)
			var p := way * 0.8
			p[one[k * 2]] = way[one[k * 2]]
			spots.append(p)
		var clockwise := (spots[2] - spots[0]).cross(spots[1] - spots[0]).dot(spots[0] + spots[1] + spots[2]) > 0.0
		for k: int in ([0, 1, 2] if clockwise else [0, 2, 1]):
			order.append(one[k * 2] * 8 + one[k * 2 + 1])
	return order
