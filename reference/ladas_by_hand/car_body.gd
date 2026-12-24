class_name CarBody
## Builds Ladas from their real measurements. -Z is forward, the origin is on the
## ground in the middle of the car. Each body is one mesh with named surfaces, so
## a hundred parked cars can share it.

## Lengths in metres. Positions along the car (z) run from nose to tail.
const KINDS := {
	"2107": {"wide": 0.81, "nose": -2.00, "tail": 2.03, "axles": [-1.40, 1.02], "wheel": 0.290, "arch": 0.345, "sill": 0.235,
		"nose_y": 0.835, "hood_y": 0.905, "belt": 0.935, "roof": 1.435, "screen": [-0.80, -0.31], "rear": [1.27, 0.84], "deck_y": 0.915,
		"doors": [-0.66, 0.21, 0.99], "posts": [0.165, 0.255], "back_post": 0.17, "roof_wide": 0.600, "bulge": 0.055},
	"2104": {"wide": 0.81, "nose": -2.00, "tail": 2.05, "axles": [-1.40, 1.02], "wheel": 0.290, "arch": 0.345, "sill": 0.235,
		"nose_y": 0.835, "hood_y": 0.905, "belt": 0.935, "roof": 1.445, "screen": [-0.80, -0.31], "rear": [2.02, 1.74], "deck_y": -1.0,
		"doors": [-0.66, 0.21, 0.99], "posts": [0.165, 0.255], "back_post": 0.10, "extra_post": [0.98, 1.06], "roof_wide": 0.600, "bulge": 0.045},
	"2109": {"wide": 0.825, "nose": -1.97, "tail": 1.98, "axles": [-1.21, 1.25], "wheel": 0.288, "arch": 0.340, "sill": 0.225,
		"nose_y": 0.735, "hood_y": 0.905, "belt": 0.920, "roof": 1.390, "screen": [-1.02, -0.30], "rear": [1.80, 1.12], "deck_y": 0.925,
		"doors": [-0.80, 0.13, 0.93], "posts": [0.09, 0.175], "back_post": 0.20, "extra_post": [0.90, 0.96], "roof_wide": 0.585, "bulge": 0.075},
	"niva": {"wide": 0.840, "nose": -1.80, "tail": 1.82, "axles": [-1.12, 1.08], "wheel": 0.345, "arch": 0.410, "sill": 0.390,
		"nose_y": 0.975, "hood_y": 1.030, "belt": 1.065, "roof": 1.625, "screen": [-0.78, -0.38], "rear": [1.76, 1.47], "deck_y": -1.0,
		"doors": [-0.64, 0.36], "posts": [0.315, 0.405], "back_post": 0.13, "roof_wide": 0.625, "bulge": 0.045},
}
## Middle of the right-hand headlamp and tail lamp.
const LAMPS := {
	"2107": [Vector3(0.468, 0.695, -2.05), Vector3(0.440, 0.700, 2.07)], "2104": [Vector3(0.468, 0.695, -2.05), Vector3(0.690, 0.600, 2.09)],
	"2109": [Vector3(0.478, 0.655, -2.01), Vector3(0.590, 0.762, 2.02)], "niva": [Vector3(0.600, 0.800, -1.86), Vector3(0.700, 0.800, 1.86)],
}
## Colours these cars really came in: white, beige, cherry, dark blue, green, aubergine, wet asphalt, red.
const PAINTS := [Color(0.62, 0.62, 0.59), Color(0.44, 0.37, 0.25), Color(0.115, 0.010, 0.014), Color(0.018, 0.032, 0.095), Color(0.022, 0.060, 0.034), Color(0.050, 0.013, 0.042), Color(0.070, 0.074, 0.082), Color(0.34, 0.022, 0.012)]
const PLATE := Vector2(0.52, 0.112)

var spec: Dictionary
var kind: String
var tools := {} # surface name -> SurfaceTool
var surfaces := {} # surface name -> index in the finished mesh
var base := Transform3D.IDENTITY # where the next parts go


func _init(of: String) -> void:
	kind = of
	spec = KINDS[of]


func _add(surface: String, mesh: Mesh, at := Vector3.ZERO, turn := Vector3.ZERO) -> void:
	if not tools.has(surface):
		tools[surface] = SurfaceTool.new()
		tools[surface].begin(Mesh.PRIMITIVE_TRIANGLES)
	tools[surface].append_from(mesh, 0, base * Transform3D(Basis.from_euler(turn), at))


func _box(surface: String, size: Vector3, at: Vector3, radius := 0.008, turn := Vector3.ZERO) -> void:
	_add(surface, MeshKit.rounded_box(size, minf(radius, minf(size.x, minf(size.y, size.z)) * 0.49), 1 if radius < 0.013 else 2), at, turn)


func _pair(surface: String, size: Vector3, at: Vector3, radius := 0.008, turn := Vector3.ZERO) -> void:
	_box(surface, size, at, radius, turn)
	_box(surface, size, at * Vector3(-1, 1, 1), radius, turn * Vector3(1, -1, -1))


## Height of the body's upper edge: bonnet, window line, boot.
func _top(z: float) -> float:
	var front: float = spec.screen[0]
	var back: float = spec.rear[0]
	if z < front:
		return lerpf(spec.nose_y, spec.hood_y, pow(clampf((z - spec.nose) / (front - spec.nose), 0.0, 1.0), 0.8))
	if z > back and spec.deck_y > 0.0:
		return lerpf(spec.belt, spec.deck_y, smoothstep(back, back + 0.12, z)) - 0.02 * smoothstep(back, spec.tail, z)
	return lerpf(spec.hood_y, spec.belt, smoothstep(front, front + 0.25, z))


func _bottom(z: float) -> float:
	var low: float = spec.sill
	# The panels under the bumpers are higher than the door sills.
	if z < spec.axles[0] - spec.arch or z > spec.axles[1] + spec.arch:
		low += 0.075
	for axle: float in spec.axles:
		var off := absf(z - axle)
		if off < spec.arch:
			low = maxf(low, spec.wheel + sqrt(spec.arch * spec.arch - off * off))
	return low


## Half width of the body at a height.
func _side(z: float, y: float) -> float:
	var top := _top(z)
	var up := clampf((y - spec.sill) / (spec.belt - spec.sill), 0.0, 1.0)
	var x := lerpf(0.945, 1.0, smoothstep(0.0, 0.42, up)) - 0.040 * smoothstep(0.55, 1.0, up)
	if up > 0.60: # the pressed line along the doors
		x -= 0.008
	x *= spec.wide
	x -= 0.030 * pow(clampf(1.0 - (top - y) / 0.045, 0.0, 1.0), 2.0)
	x -= 0.045 * pow(clampf(1.0 - (z - spec.nose) / 0.5, 0.0, 1.0), 2.0) + 0.040 * pow(clampf(1.0 - (spec.tail - z) / 0.5, 0.0, 1.0), 2.0)
	for near_end: float in [z - spec.nose, spec.tail - z]:
		var round_off := clampf(1.0 - near_end / 0.05, 0.0, 1.0)
		x -= 0.045 * (1.0 - sqrt(1.0 - round_off * round_off))
	return x


func _stations() -> PackedFloat32Array:
	var all := {}
	var z: float = spec.nose
	while z < spec.tail:
		all[snappedf(z, 0.0001)] = true
		z += 0.09
	for end: Array in [[spec.nose, 1.0], [spec.tail, -1.0]]:
		for step: float in [0.0, 0.006, 0.018, 0.035, 0.055]:
			all[snappedf(end[0] + step * end[1], 0.0001)] = true
	for axle: float in spec.axles:
		for i in 25:
			all[snappedf(axle - spec.arch * cos(PI * i / 24.0), 0.0001)] = true
		for off: float in [-1.0, 1.0]: # a crisp vertical end to the arch
			all[snappedf(axle + off * (spec.arch + 0.002), 0.0001)] = true
	var list := all.keys()
	list.sort()
	return PackedFloat32Array(list)


func _sides() -> void:
	var heights := PackedFloat32Array([0.0, 0.05, 0.16, 0.30, 0.42, 0.52, 0.595, 0.605, 0.72, 0.84, 0.92, 0.95, 0.975, 1.0])
	for side: float in [-1.0, 1.0]:
		var rows := []
		for z in _stations():
			var low := _bottom(z)
			var top := _top(z)
			var row := PackedVector3Array()
			for h in heights:
				# The upper rows follow the bonnet line, the lower ones stay level.
				var y := top - (1.0 - h) * 0.6 if h > 0.9 else clampf(lerpf(spec.sill, spec.belt, h), low, top - 0.055)
				row.append(Vector3(_side(z, y) * side, y, z))
			rows.append(row)
		_add("paint", MeshKit.skin(rows))
		for axle: float in spec.axles:
			# Rolled edge and the dark hollow behind the wheel.
			var lip := PackedVector3Array()
			var well := []
			for i in 25:
				var a := PI * i / 24.0
				var z: float = axle - spec.arch * cos(a)
				var y := maxf(spec.sill, spec.wheel + spec.arch * sin(a))
				lip.append(Vector3((_side(z, y) - 0.002) * side, y, z))
				well.append(PackedVector3Array([Vector3((_side(z, y) - 0.004) * side, y, z), Vector3((spec.wide - 0.30) * side, y, z)]))
			_add("paint", MeshKit.tube(lip, PackedFloat32Array([0.011]), 8))
			_add("dark", MeshKit.skin(well))
		# Door gaps.
		var doors: Array = spec.doors
		for i in doors.size():
			var z: float = doors[i]
			var line := PackedVector3Array()
			for k in 13:
				var y := lerpf(_bottom(z) + 0.03, _top(z) - 0.004, k / 12.0)
				line.append(Vector3((_side(z, y) + 0.0005) * side, y, z))
			_add("dark", MeshKit.tube(line, PackedFloat32Array([0.0042]), 5))
		var foot := PackedVector3Array()
		for k in 21:
			var z := lerpf(doors[0], doors[-1], k / 20.0)
			var y := _bottom(z) + 0.03
			foot.append(Vector3((_side(z, y) + 0.0005) * side, y, z))
		_add("dark", MeshKit.tube(foot, PackedFloat32Array([0.0042]), 5))
		for i in doors.size() - 1:
			_box("chrome" if kind != "2109" else "rubber", Vector3(0.020, 0.022, 0.125), Vector3((_side(doors[i + 1] - 0.13, spec.belt - 0.10) + 0.010) * side, spec.belt - 0.10, doors[i + 1] - 0.13), 0.008)
	# Underneath: nothing to see through.
	_box("dark", Vector3((spec.wide - 0.27) * 2.0, spec.nose_y - spec.sill - 0.17, spec.tail - spec.nose - 0.12), Vector3(0, (spec.nose_y + spec.sill) * 0.5 + 0.015, (spec.nose + spec.tail) * 0.5), 0.02)
	_box("dark", Vector3(spec.wide * 1.86, 0.05, spec.axles[1] - spec.axles[0] - spec.arch * 2.0), Vector3(0, spec.sill + 0.03, (spec.axles[0] + spec.axles[1]) * 0.5), 0.01)


## Bonnet or boot lid: a gently domed panel between the two upper edges.
func _lid(from: float, to: float, raised: float, raised_wide: float) -> void:
	var rows := []
	for i in 19:
		var z := lerpf(from, to, i / 18.0)
		var row := PackedVector3Array()
		for k in 33:
			var u := k / 16.0 - 1.0
			var top := _top(z)
			var ends := smoothstep(0.0, 0.05, z - spec.nose) * smoothstep(0.0, 0.05, spec.tail - z)
			var y := top + 0.030 * (1.0 - u * u) * ends + raised * (1.0 - smoothstep(raised_wide, raised_wide + 0.05, absf(u))) * smoothstep(from, from + 0.02, z)
			row.append(Vector3(_side(z, top) * u, y, z))
		rows.append(row)
	_add("paint", MeshKit.skin(rows))


## Upright panel closing the nose or the tail.
func _end(z: float, low: float, lean: float) -> void:
	var rows := []
	for i in 9:
		var t := i / 8.0
		var y := lerpf(_top(z), low, t)
		var row := PackedVector3Array()
		for k in 25:
			var u := k / 12.0 - 1.0
			row.append(Vector3(_side(z, y) * u, y, z + lean * t))
		rows.append(row)
	_add("paint", MeshKit.skin(rows))


## A point on the side windows: `v` runs from the window line to the roof.
func _glass_side(z: float, v: float) -> Vector3:
	return Vector3(lerpf(_side(0.0, spec.belt) - 0.012, spec.roof_wide, v) + 0.014 * sin(v * PI), lerpf(spec.belt - 0.004, spec.roof - 0.045, v), z)


func _patch(surface: String, side: float, from: Callable, to: Callable, low: float, high: float, depth := 0.0) -> void:
	var rows := []
	for i in 7:
		var v := lerpf(low, high, i / 6.0)
		var row := PackedVector3Array()
		for k in 5:
			var p := _glass_side(lerpf(from.call(v), to.call(v), k / 4.0), v)
			row.append(Vector3((p.x - depth) * side, p.y, p.z))
		rows.append(row)
	_add(surface, MeshKit.skin(rows))


func _cabin() -> void:
	var front := func(v: float) -> float: return lerpf(spec.screen[0], spec.screen[1], v)
	var back := func(v: float) -> float: return lerpf(spec.rear[0], spec.rear[1], v)
	var a_post := func(v: float) -> float: return front.call(v) + 0.055
	var c_post := func(v: float) -> float: return back.call(v) - spec.back_post
	var lines: Array = [front, a_post]
	for at: float in spec.posts + spec.get("extra_post", []):
		lines.append(func(_v: float) -> float: return at)
	lines.append_array([c_post, back])
	var trim := "rubber" if kind == "2109" or kind == "2104" else "chrome"
	for side: float in [-1.0, 1.0]:
		for i in lines.size() - 1:
			if i % 2 == 0:
				_patch("paint", side, lines[i], lines[i + 1], 0.0, 1.0)
				continue
			_patch("paint", side, lines[i], lines[i + 1], 0.0, 0.055)
			_patch("paint", side, lines[i], lines[i + 1], 0.915, 1.0)
			_patch("glass", side, lines[i], lines[i + 1], 0.045, 0.925, 0.012)
			var edge := PackedVector3Array()
			for corner: Array in [[i, 0.055], [i, 0.915], [i + 1, 0.915], [i + 1, 0.055], [i, 0.055]]:
				var p := _glass_side(lines[corner[0]].call(corner[1]), corner[1])
				var here := Vector3((p.x + 0.001) * side, p.y, p.z)
				if edge.size():
					for t: float in [0.03, 0.5, 0.97]:
						edge.append(edge[-1].lerp(here, t) if t < 0.9 else here.lerp(edge[-1], 0.02))
				edge.append(here)
			_add(trim, MeshKit.tube(edge, PackedFloat32Array([0.0065]), 5))
		# Rain gutter.
		var gutter := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			var v := smoothstep(0.0, 0.16, t)
			var p := _glass_side(lerpf(front.call(v), spec.rear[1], smoothstep(0.10, 1.0, t)), v)
			gutter.append(Vector3((p.x + 0.004) * side, p.y + 0.003, p.z))
		_add("paint" if kind != "2109" else "rubber", MeshKit.tube(gutter, PackedFloat32Array([0.0085]), 6))
		_box("rubber", Vector3(0.055, 0.085, 0.13), Vector3((_side(-0.5, spec.belt) + 0.085) * side, spec.belt + 0.085, spec.screen[0] + 0.34), 0.022, Vector3(0, 0.15 * side, 0))
	for screen: Array in [[front, -1.0], [back, 1.0]]:
		var curve: float = spec.bulge * screen[1]
		var point := func(u: float, v: float) -> Vector3:
			var edge := _glass_side(0.0, v)
			return Vector3(edge.x * u, edge.y, screen[0].call(v) + curve * (1.0 - u * u))
		for part: Array in [["paint", -1.0, -0.925, 0.0, 1.0], ["paint", 0.925, 1.0, 0.0, 1.0], ["paint", -0.925, 0.925, 0.93, 1.0], ["rubber", -0.925, 0.925, 0.0, 0.05], ["glass", -0.925, 0.925, 0.05, 0.93]]:
			var rows := []
			for i in 7:
				var row := PackedVector3Array()
				for k in 17:
					row.append(point.call(lerpf(part[1], part[2], k / 16.0), lerpf(part[3], part[4], i / 6.0)) - Vector3(0, 0, 0.010 * screen[1] if part[0] == "glass" else 0.0))
				rows.append(row)
			_add(part[0], MeshKit.skin(rows))
		var seal := PackedVector3Array()
		var corners := [Vector2(-0.925, 0.05), Vector2(-0.925, 0.93), Vector2(0.925, 0.93), Vector2(0.925, 0.05), Vector2(-0.925, 0.05)]
		for i in 4:
			for k in 10:
				var uv: Vector2 = corners[i].lerp(corners[i + 1], k / 9.0)
				seal.append(point.call(uv.x, uv.y))
		_add(trim, MeshKit.tube(seal, PackedFloat32Array([0.008]), 6))
	var roof := []
	for i in 15:
		var t := i / 14.0
		var row := PackedVector3Array()
		for k in 21:
			var u := k / 10.0 - 1.0
			var edge := _glass_side(0.0, 1.0)
			var bow := (1.0 - u * u)
			var z := lerpf(front.call(1.0) - spec.bulge * bow, back.call(1.0) + spec.bulge * bow, t)
			row.append(Vector3(edge.x * u, edge.y + 0.045 * (1.0 - pow(absf(u), 3.0)) * pow(sin(clampf(t, 0.0, 1.0) * PI), 0.35), z))
		roof.append(row)
	_add("paint", MeshKit.skin(roof))
	# Seats and wheel, seen through the glass.
	for x: float in [-0.35, 0.35]:
		_box("seat", Vector3(0.46, 0.58, 0.14), Vector3(x, spec.belt - 0.14, 0.18), 0.06, Vector3(0.2, 0, 0))
		_box("seat", Vector3(0.24, 0.16, 0.09), Vector3(x, spec.belt + 0.24, 0.27), 0.04, Vector3(0.2, 0, 0))
	_box("seat", Vector3(1.20, 0.50, 0.15), Vector3(0, spec.belt - 0.16, minf(1.0, spec.rear[0] - 0.30)), 0.06, Vector3(0.25, 0, 0))
	_box("dark", Vector3(1.34, 0.16, 0.34), Vector3(0, spec.belt - 0.03, spec.screen[0] + 0.24), 0.05)


## A strip of constant section running round a corner of the car, such as a bumper.
func _band(surface: String, path: PackedVector3Array, tall: float, thick: float) -> void:
	var rows := []
	for i in path.size():
		var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out := ahead.cross(Vector3.UP).normalized()
		var ring := PackedVector3Array()
		for k in 17:
			var a := TAU * k / 16.0
			var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45), signf(sin(a)) * pow(absf(sin(a)), 0.45))
			ring.append(path[i] + out * c.x * thick * 0.5 + Vector3(0, c.y * tall * 0.5, 0))
		rows.append(ring)
	_add(surface, MeshKit.skin(rows))


func _bumper(z: float, y: float, wrap: float, tall: float, thick: float, surface: String, out := 0.06) -> void:
	var way := signf(z)
	var x: float = spec.wide - 0.015
	var path := PackedVector3Array([Vector3(-x - 0.015, y, z - way * wrap), Vector3(-x - 0.012, y, z - way * wrap * 0.4)])
	for i in 7:
		var a := PI * 0.5 * i / 6.0
		path.append(Vector3(-x + 0.10 - cos(a) * 0.112, y, z + way * (out - 0.11 + sin(a) * 0.11)))
	for i in range(path.size() - 1, -1, -1):
		path.append(path[i] * Vector3(-1, 1, 1))
	_band(surface, path, tall, thick)


func _lathe(surface: String, profile: Array, at: Vector3, turn := Vector3.ZERO, sides := 28) -> void:
	var rows := []
	for p: Vector2 in profile:
		var ring := PackedVector3Array()
		for k in sides + 1:
			var a := TAU * k / sides
			ring.append(Vector3(cos(a) * p.x, sin(a) * p.x, p.y))
		rows.append(ring)
	_add(surface, MeshKit.skin(rows), at, turn)


func _plate(z: float, y: float) -> void:
	var way := signf(z)
	_box("rubber", Vector3(PLATE.x + 0.02, PLATE.y + 0.018, 0.012), Vector3(0, y, z), 0.005)
	var quad := QuadMesh.new()
	quad.size = PLATE
	var st := SurfaceTool.new()
	st.create_from(quad, 0)
	_add("plate", st.commit(), Vector3(0, y, z + way * 0.0085), Vector3(0, 0.0 if way > 0.0 else PI, 0))


func _face() -> void:
	var z: float = spec.nose
	var tail: float = spec.tail
	match kind:
		"2107", "2104":
			# The tall chromed radiator and square lamps.
			_box("chrome", Vector3(0.60, 0.285, 0.05), Vector3(0, 0.715, z - 0.018), 0.012)
			_box("dark", Vector3(0.545, 0.232, 0.03), Vector3(0, 0.712, z - 0.034), 0.004)
			for i in 17:
				_box("chrome", Vector3(0.009, 0.232, 0.014), Vector3(-0.248 + i * 0.031, 0.712, z - 0.046), 0.003)
			_box("chrome", Vector3(0.020, 0.250, 0.020), Vector3(0, 0.712, z - 0.050), 0.004)
			_pair("rubber", Vector3(0.485, 0.205, 0.03), Vector3(0.535, 0.695, z - 0.004), 0.012)
			_pair("chrome", Vector3(0.300, 0.180, 0.03), Vector3(0.468, 0.695, z - 0.012), 0.018)
			_pair("head", Vector3(0.275, 0.155, 0.03), Vector3(0.468, 0.695, z - 0.020), 0.016)
			_pair("amber", Vector3(0.115, 0.170, 0.05), Vector3(0.692, 0.695, z + 0.008), 0.014)
			_bumper(z, 0.445, 0.36, 0.125, 0.055, "rubber")
			_bumper(z, 0.500, 0.35, 0.020, 0.062, "chrome")
			_pair("amber", Vector3(0.15, 0.045, 0.03), Vector3(0.50, 0.375, z - 0.02), 0.01)
			_plate(z - 0.095, 0.440)
			_bumper(tail, 0.445, 0.40, 0.125, 0.055, "rubber")
			_bumper(tail, 0.500, 0.39, 0.020, 0.062, "chrome")
			if kind == "2107":
				_box("rubber", Vector3(1.38, 0.205, 0.02), Vector3(0, 0.700, tail + 0.004), 0.008)
				_pair("tail", Vector3(0.175, 0.170, 0.03), Vector3(0.440, 0.700, tail + 0.012), 0.010)
				_pair("white", Vector3(0.075, 0.170, 0.03), Vector3(0.310, 0.700, tail + 0.012), 0.010)
				_pair("amber", Vector3(0.150, 0.170, 0.04), Vector3(0.608, 0.700, tail + 0.007), 0.010)
				_plate(tail + 0.022, 0.690)
				_box("chrome", Vector3(1.36, 0.012, 0.022), Vector3(0, 0.812, tail + 0.006), 0.004)
			else:
				_pair("tail", Vector3(0.115, 0.150, 0.04), Vector3(0.690, 0.600, tail + 0.006), 0.010)
				_pair("amber", Vector3(0.115, 0.075, 0.04), Vector3(0.690, 0.715, tail + 0.006), 0.010)
				_pair("white", Vector3(0.090, 0.150, 0.03), Vector3(0.585, 0.600, tail + 0.008), 0.010)
				_plate(tail + 0.014, 0.690)
			for side: float in [-1.0, 1.0]: # rubbing strip along the doors
				_box("rubber", Vector3(0.018, 0.036, 1.62), Vector3((spec.wide + 0.004) * side, 0.535, -0.19), 0.007)
		"2109":
			_box("rubber", Vector3(1.50, 0.135, 0.03), Vector3(0, 0.655, z - 0.002), 0.010)
			for i in 4:
				_box("dark", Vector3(0.62, 0.012, 0.02), Vector3(0, 0.615 + i * 0.026, z - 0.014), 0.003)
			_pair("chrome", Vector3(0.265, 0.122, 0.03), Vector3(0.478, 0.655, z - 0.006), 0.010)
			_pair("head", Vector3(0.250, 0.108, 0.03), Vector3(0.478, 0.655, z - 0.012), 0.010)
			_pair("amber", Vector3(0.125, 0.118, 0.06), Vector3(0.688, 0.655, z + 0.012), 0.012)
			_bumper(z, 0.440, 0.44, 0.235, 0.085, "rubber", 0.075)
			_box("dark", Vector3(0.70, 0.050, 0.02), Vector3(0, 0.400, z - 0.115), 0.006)
			_plate(z - 0.122, 0.480)
			_bumper(tail, 0.440, 0.44, 0.235, 0.085, "rubber", 0.075)
			_pair("tail", Vector3(0.245, 0.092, 0.04), Vector3(0.590, 0.762, tail + 0.006), 0.010)
			_pair("amber", Vector3(0.245, 0.050, 0.04), Vector3(0.590, 0.690, tail + 0.006), 0.010)
			_pair("white", Vector3(0.085, 0.145, 0.03), Vector3(0.418, 0.738, tail + 0.008), 0.010)
			_box("rubber", Vector3(0.74, 0.165, 0.02), Vector3(0, 0.735, tail + 0.004), 0.008)
			_plate(tail + 0.022, 0.735)
			_box("rubber", Vector3(1.24, 0.035, 0.16), Vector3(0, 0.955, 1.83), 0.014, Vector3(-0.12, 0, 0))
			for side: float in [-1.0, 1.0]:
				_box("rubber", Vector3(0.020, 0.080, 1.62), Vector3((spec.wide + 0.004) * side, 0.500, 0.02), 0.009)
		"niva":
			_box("rubber", Vector3(1.02, 0.235, 0.03), Vector3(0, 0.800, z - 0.002), 0.012)
			for i in 6:
				_box("dark", Vector3(0.93, 0.010, 0.02), Vector3(0, 0.715 + i * 0.034, z - 0.016), 0.003)
			for i in 9:
				_box("rubber", Vector3(0.012, 0.215, 0.02), Vector3(-0.44 + i * 0.11, 0.800, z - 0.018), 0.003)
			for side: float in [-1.0, 1.0]:
				_lathe("chrome", [Vector2(0.122, 0.03), Vector2(0.126, -0.012), Vector2(0.112, -0.018), Vector2(0.104, 0.0)], Vector3(0.600 * side, 0.800, z - 0.012))
				_lathe("head", [Vector2(0.106, -0.004), Vector2(0.080, -0.022), Vector2(0.045, -0.030), Vector2(0.0, -0.033)], Vector3(0.600 * side, 0.800, z - 0.012))
				_box("amber", Vector3(0.185, 0.050, 0.05), Vector3(0.600 * side, 0.950, z + 0.010), 0.012)
				_box("rubber", Vector3(0.016, 0.030, 1.36), Vector3((spec.wide + 0.002) * side, 0.655, -0.02), 0.006)
			_bumper(z, 0.560, 0.26, 0.120, 0.050, "chrome")
			_pair("rubber", Vector3(0.055, 0.150, 0.05), Vector3(0.42, 0.560, z - 0.090), 0.015)
			_plate(z - 0.095, 0.560)
			_bumper(tail, 0.560, 0.26, 0.120, 0.050, "chrome")
			_pair("tail", Vector3(0.105, 0.120, 0.04), Vector3(0.700, 0.800, tail + 0.006), 0.010)
			_pair("amber", Vector3(0.105, 0.075, 0.04), Vector3(0.700, 0.905, tail + 0.006), 0.010)
			_pair("white", Vector3(0.085, 0.075, 0.04), Vector3(0.590, 0.800, tail + 0.006), 0.010)
			_plate(tail + 0.014, 0.745)
	# Wiper blades and an aerial.
	for x: float in [-0.42, 0.12]:
		_box("rubber", Vector3(0.48, 0.010, 0.014), Vector3(x + 0.12, spec.hood_y + 0.032, spec.screen[0] - 0.035), 0.004, Vector3(0, 0.04, 0.05))
	_add("rubber", MeshKit.tube(PackedVector3Array([Vector3(spec.wide - 0.13, spec.hood_y, spec.screen[0] - 0.10), Vector3(spec.wide - 0.12, spec.hood_y + 0.75, spec.screen[0] + 0.12)]), PackedFloat32Array([0.004, 0.0016]), 5))
	_add("chrome", MeshKit.tube(PackedVector3Array([Vector3(-0.42, spec.sill + 0.065, tail - 0.35), Vector3(-0.42, spec.sill + 0.045, tail + 0.05)]), PackedFloat32Array([0.021]), 10))


## The finished body. A parked car has its wheels built in.
func build(materials: Dictionary, with_wheels := false) -> ArrayMesh:
	if with_wheels:
		for place in wheel_places():
			base = Transform3D(Basis(Vector3.UP, 0.0 if place.x > 0.0 else PI), place)
			_wheel()
		base = Transform3D.IDENTITY
	_sides()
	_lid(spec.nose, spec.screen[0] + 0.03, 0.016 if kind in ["2107", "2104"] else 0.0, 0.40)
	if spec.deck_y > 0.0:
		_lid(spec.rear[0] - 0.03, spec.tail, 0.0, 0.5)
	_end(spec.nose, spec.sill + 0.075, 0.03 if kind != "2109" else -0.02)
	_end(spec.tail, spec.sill + 0.075, -0.03)
	_cabin()
	_face()
	return _finish(materials)


func _finish(materials: Dictionary) -> ArrayMesh:
	var mesh := ImporterMesh.new()
	surfaces.clear()
	for title: String in tools:
		surfaces[title] = mesh.get_surface_count()
		tools[title].index()
		mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, tools[title].commit_to_arrays(), [], {}, materials[title], title)
	tools.clear()
	mesh.generate_lods(60.0, 25.0, []) # simpler versions for when it is far away
	return mesh.get_mesh()


## One wheel, axle along X, outer face towards +X.
func build_wheel(materials: Dictionary) -> ArrayMesh:
	_wheel()
	return _finish(materials)


func _wheel() -> void:
	var r: float = spec.wheel
	var rim := r * 0.64
	var turn := Vector3(0, PI / 2, 0)
	_lathe("tyre", [Vector2(rim, 0.075), Vector2(rim + 0.012, 0.086), Vector2(lerpf(rim, r, 0.55), 0.092), Vector2(r - 0.018, 0.084), Vector2(r - 0.003, 0.066), Vector2(r, 0.045), Vector2(r, -0.045), Vector2(r - 0.018, -0.084), Vector2(rim, -0.075)], Vector3.ZERO, turn, 36)
	_lathe("rim", [Vector2(rim + 0.003, 0.078), Vector2(rim - 0.008, 0.080), Vector2(rim - 0.018, 0.062), Vector2(rim - 0.026, 0.034), Vector2(rim * 0.72, 0.028), Vector2(rim * 0.60, 0.044), Vector2(rim * 0.42, 0.050), Vector2(rim * 0.36, 0.038), Vector2(0.0, 0.036)], Vector3.ZERO, turn, 36)
	_lathe("chrome", [Vector2(rim * 0.30, 0.036), Vector2(rim * 0.29, 0.056), Vector2(rim * 0.18, 0.066), Vector2(0.0, 0.069)], Vector3.ZERO, turn, 20)
	for i in 12: # slots in the steel wheel
		var a := TAU * i / 12.0
		_box("dark", Vector3(0.006, 0.030, 0.020), Vector3(0.034, sin(a) * rim * 0.79, cos(a) * rim * 0.79), 0.002, Vector3(-a + PI / 2, 0, 0))
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		_box("chrome", Vector3(0.012, 0.014, 0.014), Vector3(0.050, sin(a) * rim * 0.36, cos(a) * rim * 0.36), 0.004)


func wheel_places() -> Array[Vector3]:
	var places: Array[Vector3] = []
	for axle: float in spec.axles:
		for side: float in [-1.0, 1.0]:
			places.append(Vector3((spec.wide - 0.105) * side, spec.wheel, axle))
	return places


## A night's worth of snow lying on the roof, bonnet and boot.
func build_snow(material: Material, deep := 0.13) -> ArrayMesh:
	var lumps := FastNoiseLite.new()
	lumps.frequency = 1.3
	lumps.seed = hash(kind)
	var beds := [[spec.screen[1] - 0.05, spec.rear[1] + 0.05, func(_z: float) -> float: return spec.roof - 0.030, func(_z: float) -> float: return spec.roof_wide - 0.01, 1.0],
		[spec.nose + 0.02, spec.screen[0] + 0.02, func(z: float) -> float: return _top(z) + 0.012, func(z: float) -> float: return _side(z, _top(z)) - 0.02, 0.85]]
	if spec.deck_y > 0.0:
		beds.append([spec.rear[0] - 0.02, spec.tail - 0.01, func(z: float) -> float: return _top(z) + 0.012, func(z: float) -> float: return _side(z, _top(z)) - 0.02, 0.9])
	for bed: Array in beds:
		var rows := []
		for i in 21:
			var w := i / 10.0 - 1.0
			var z := lerpf(bed[0], bed[1], i / 20.0)
			var row := PackedVector3Array()
			for k in 21:
				var u := k / 10.0 - 1.0
				var x: float = bed[3].call(z) * u
				var fill := pow(1.0 - pow(absf(u), 7.0), 0.5) * pow(1.0 - pow(absf(w), 7.0), 0.5)
				row.append(Vector3(x, bed[2].call(z) + fill * deep * bed[4] * (0.80 + 0.45 * lumps.get_noise_2d(x * 1.5, z)), z))
			rows.append(row)
		_add("snow", MeshKit.skin(rows))
	return _finish({"snow": material})


## Surface materials shared by all cars. `noise` is any smooth repeating noise.
static func materials(noise: Texture2D, plates: Texture2D, parked := false) -> Dictionary:
	var plain := func(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.roughness = rough
		m.metallic = metal
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m
	var lens := func(colour: Color) -> StandardMaterial3D:
		var m: StandardMaterial3D = plain.call(colour, 0.12)
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = 0.0
		return m
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/car_paint.gdshader")
	paint.set_shader_parameter("noise", noise)
	paint.set_shader_parameter("cover", 0.75 if parked else 0.30)
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/car_glass.gdshader")
	glass.set_shader_parameter("noise", noise)
	glass.set_shader_parameter("snowed", 1.0 if parked else 0.12)
	var plate := ShaderMaterial.new()
	plate.shader = load("res://shaders/plate.gdshader")
	plate.set_shader_parameter("plates", plates)
	return {"paint": paint, "glass": glass, "plate": plate, "rubber": plain.call(Color(0.022, 0.022, 0.024), 0.62), "dark": plain.call(Color(0.004, 0.004, 0.004), 0.95),
		"chrome": plain.call(Color(0.62, 0.62, 0.64), 0.22, 0.95), "head": lens.call(Color(0.80, 0.80, 0.76)), "amber": lens.call(Color(0.62, 0.20, 0.015)), "tail": lens.call(Color(0.40, 0.008, 0.008)),
		"white": lens.call(Color(0.62, 0.62, 0.60)), "seat": plain.call(Color(0.035, 0.030, 0.028), 0.95), "tyre": plain.call(Color(0.016, 0.016, 0.017), 0.92), "rim": plain.call(Color(0.30, 0.30, 0.31), 0.45, 0.55)}
