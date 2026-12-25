class_name Skyline
extends RefCounted
## Everything beyond the map, as pictures on four round walls behind each other.
## Each wall stands still while the car drives inside it, so the near ones slide
## past the far ones. When the car has come too close to one, that wall is put up
## again round the car, turned so that what is straight ahead stays the same, and
## one picture melts into the other in the haze.
##
## The pictures are painted here once, out of rectangles: a dot of light for each
## lit window. A few towers a local would look for stand at their real places.
## The map says what is around it: "skyline": {"kind": "centre", "suburb" or
## "woods", "towers": [{"what": "city", "at": [x, z]}]}.

const WIDE := 4096
const TALL := 256
## Radius in metres, times the picture goes round, haze in front of it (so many times
## thinner by 1/e at the ground), strength of its lights. The nearest first.
const WALLS := [[720.0, 2, 1.5, 0.50], [1250.0, 2, 2.1, 0.70], [2100.0, 2, 2.8, 1.0], [3600.0, 2, 3.6, 1.5]]
const STRAY := 0.27 # share of the radius the car may go before a wall is put up again
const MELT := 6.0 # seconds
const WARM := Color(1.0, 0.62, 0.28)
const HOME := Color(1.0, 0.78, 0.50)
const COOL := Color(0.72, 0.86, 1.0)
const RED := Color(1.0, 0.05, 0.02)

## Name -> its corner in the picture of the towers, its size there in dots, and in metres.
const TOWERS := {
	"city": [Rect2i(0, 0, 560, 340), Vector2(700.0, 425.0), 2.9, 1.2],
	"stalin": [Rect2i(560, 0, 200, 220), Vector2(180.0, 198.0), 2.2, 0.9],
}
const TOWER_SHEET := Vector2i(768, 384)

var sky := Sky.new()
var material := ShaderMaterial.new()

var _at := [] # for each wall: [middle now, turn now, middle before, turn before, share of now]
var _eye := Vector2.INF
var _numbers := PackedFloat32Array()
var _state: ImageTexture
var _rng := RandomNumberGenerator.new()
var _image: Image # the one being painted
var _dot := 1.0 # its metres a dot
var _round := false # it goes on at the other end
var _puffs: Array[Image] = []


func _init(told: Dictionary, noise: Texture2D) -> void:
	material.shader = preload("res://shaders/skyline.gdshader")
	sky.sky_material = material
	sky.process_mode = Sky.PROCESS_MODE_QUALITY # its light is worked out once and stays
	var around: String = told.get("kind", "suburb")
	var pictures: Array[Image] = []
	var walls: Array[Vector4] = []
	for i in WALLS.size():
		var wall: Array = WALLS[i]
		_rng.seed = 77 + i * 31 + int(around == "centre")
		_new_picture(WIDE, TALL, TAU * wall[0] / (wall[1] * WIDE), true)
		match around:
			"centre": _centre(i)
			"woods": _woods(i)
			_: _suburb(i)
		_image.premultiply_alpha() # light is added, walls cover
		_image.generate_mipmaps()
		pictures.append(_image)
		walls.append(Vector4(wall[0], wall[1], wall[2], wall[3]))
		_at.append([Vector2.ZERO, 0.0, Vector2.ZERO, 0.0, 1.0])
	var layers := Texture2DArray.new()
	layers.create_from_images(pictures)
	material.set_shader_parameter("pictures", layers)
	material.set_shader_parameter("walls", walls)
	material.set_shader_parameter("noise", noise)
	_numbers.resize((1 + WALLS.size() * 2) * 4)
	_state = ImageTexture.create_from_image(_as_image())
	material.set_shader_parameter("state", _state)
	_stand(told.get("towers", []))


func _as_image() -> Image:
	return Image.create_from_data(_numbers.size() / 4, 1, false, Image.FORMAT_RGBAF, _numbers.to_byte_array())


func _stand(rows: Array) -> void:
	if rows.is_empty():
		return
	_rng.seed = 5
	_new_picture(TOWER_SHEET.x, TOWER_SHEET.y, 1.25, false)
	_city(TOWERS.city[0])
	_dot = 0.9
	_stalin(TOWERS.stalin[0])
	_image.generate_mipmaps()
	var spots: Array[Vector4] = []
	var cells: Array[Vector4] = []
	var looks: Array[Vector2] = []
	for row: Dictionary in rows.slice(0, 4):
		var kind: Array = TOWERS[row.what]
		var cell: Rect2i = kind[0]
		var size: Vector2 = kind[1] * float(row.get("size", 1.0))
		spots.append(Vector4(row.at[0], row.at[1], size.x, size.y))
		cells.append(Vector4(float(cell.position.x) / TOWER_SHEET.x, float(cell.position.y) / TOWER_SHEET.y, float(cell.size.x) / TOWER_SHEET.x, float(cell.size.y) / TOWER_SHEET.y))
		looks.append(Vector2(kind[2], kind[3]))
	material.set_shader_parameter("towers", ImageTexture.create_from_image(_image))
	material.set_shader_parameter("spots", spots)
	material.set_shader_parameter("cells", cells)
	material.set_shader_parameter("spot_look", looks)
	material.set_shader_parameter("spot_count", spots.size())


## Call every frame with the place of the eyes and the way they go.
func follow(eye: Vector2, forward: Vector2, clock: float, delta: float) -> void:
	_put(0, Vector4(eye.x, eye.y, clock, 0.0))
	var moved := eye.distance_to(_eye)
	_eye = eye
	for i in _at.size():
		var wall: Array = _at[i]
		var radius: float = WALLS[i][0]
		var strayed := eye.distance_to(wall[0])
		wall[4] = minf(wall[4] + maxf(delta / MELT, moved / (radius * 0.14)), 1.0)
		if moved > 60.0: # the car was put somewhere else
			wall[0] = eye
			wall[1] = 0.37 * i + (eye.x + eye.y) / radius
			wall[4] = 1.0
		elif strayed > radius * STRAY and wall[4] >= 1.0:
			var before := _round_at(i, wall[0], eye, forward) + float(wall[1])
			wall[2] = wall[0]
			wall[3] = wall[1]
			wall[0] = eye + forward * radius * STRAY * 0.6
			wall[1] = fposmod(before - _round_at(i, wall[0], eye, forward), 1.0)
			wall[4] = 0.0
		_put(1 + i * 2, Vector4(wall[0].x, wall[0].y, wall[1], smoothstep(0.0, 1.0, wall[4])))
		_put(2 + i * 2, Vector4(wall[2].x, wall[2].y, wall[3], 0.0))
	_state.update(_as_image())


func _put(at: int, four: Vector4) -> void:
	for k in 4:
		_numbers[at * 4 + k] = four[k]


## Where on its picture a wall is met, as in the shader.
static func _round_at(i: int, middle: Vector2, eye: Vector2, way: Vector2) -> float:
	var radius: float = WALLS[i][0]
	var off := eye - middle
	var along := off.dot(way)
	var hit := off + way * (sqrt(maxf(along * along + radius * radius - off.length_squared(), 0.0)) - along)
	return hit.angle() / TAU * WALLS[i][1]


# --- Painting -----------------------------------------------------------------------

func _new_picture(wide: int, tall: int, dot: float, endless: bool) -> void:
	_image = Image.create(wide, tall, false, Image.FORMAT_RGBA8)
	_dot = dot
	_round = endless


## A rectangle in metres: its left edge, how high its foot is, width and height.
func _fill(x: float, y: float, wide: float, tall: float, colour := Color(0, 0, 0, 1), shift := Vector2i.ZERO) -> void:
	var from := roundi(x / _dot)
	var low := roundi(y / _dot)
	var box := Rect2i(from + shift.x, 0, maxi(roundi((x + wide) / _dot) - from, 1), maxi(roundi((y + tall) / _dot) - low, 1))
	box.position.y = (_image.get_height() if shift.y == 0 else shift.y) - low - box.size.y
	_image.fill_rect(box, colour)
	if _round and box.end.x > _image.get_width():
		box.position.x -= _image.get_width()
		_image.fill_rect(box, colour)


## Lit windows on a wall. `pitch` is their distance, `size` their size, `share` how many are lit.
func _windows(x: float, y: float, wide: float, tall: float, pitch: Vector2, size: Vector2, share: float, colours: Array, shift := Vector2i.ZERO) -> void:
	var across := int((wide - pitch.x * 0.6) / pitch.x)
	var up := int((tall - pitch.y * 0.6) / pitch.y)
	var left := x + (wide - across * pitch.x) * 0.5
	for v in up:
		for u in across:
			if _rng.randf() < share:
				var colour: Color = colours[_rng.randi() % colours.size()] * _rng.randf_range(0.25, 1.0)
				colour.a = 1.0
				_fill(left + (u + 0.5) * pitch.x - size.x * 0.5, y + (v + 0.45) * pitch.y, size.x, size.y, colour, shift)


func _lamp(x: float, y: float, size := 2.0, shift := Vector2i.ZERO) -> void:
	_fill(x - size * 0.5, y, size, size, RED, shift)


## A house with windows, and what stands on its roof.
func _house(x: float, wide: float, tall: float, share: float, colours := [WARM, HOME, HOME, COOL], pitch := Vector2(3.4, 3.0)) -> void:
	_fill(x, 0.0, wide, tall)
	_windows(x, 3.0, wide, tall - 4.0, pitch, Vector2(1.7, 1.6), share, colours)


## A prefab block: flat roof, lift huts, and stairs that are lit all night.
func _panel(x: float, wide: float, tall: float, share: float) -> void:
	_house(x, wide, tall, share)
	var part := 24.0
	for k in maxi(int(wide / part), 1):
		var at := x + (k + 0.5) * part - 2.0
		_fill(at, tall, 5.0, 2.8)
		if _rng.randf() < 0.6 and _dot < 1.3:
			for floor_no in int(tall / 3.0) - 1:
				if _rng.randf() < 0.85:
					_fill(at + 1.0, 3.4 + floor_no * 3.0, 1.0, 0.9, Color(0.34, 0.36, 0.30))
	if _rng.randf() < 0.3:
		_fill(x + wide * _rng.randf_range(0.2, 0.8), tall, 0.8, 9.0)


## Stone, a cornice, a steep roof with chimneys.
func _old(x: float, wide: float, tall: float, share: float) -> void:
	_house(x, wide, tall, share, [WARM, WARM, HOME], Vector2(3.8, 3.7))
	_fill(x - 1.0, tall, wide + 2.0, 1.2)
	for step in 4:
		_fill(x + step * 1.6, tall + 1.0 + step * 1.0, wide - step * 3.2, 1.0)
	for k in int(wide / 14.0):
		_fill(x + 6.0 + k * 14.0, tall + 4.0, 2.0, 3.4)
	if _rng.randf() < 0.22: # a corner tower
		_fill(x, tall, 11.0, 10.0)
		_windows(x, tall, 11.0, 10.0, Vector2(3.6, 3.6), Vector2(1.7, 2.0), 0.4, [WARM])
		for step in 5:
			_fill(x + 1.5 + step * 0.9, tall + 10.0 + step * 2.2, 8.0 - step * 1.8, 2.2)


## Glass, with whole floors lit.
func _office(x: float, wide: float, tall: float) -> void:
	_fill(x, 0.0, wide, tall)
	for floor_no in int(tall / 4.0) - 1:
		if _rng.randf() < 0.22:
			var from := _rng.randf_range(0.0, 0.6) * wide
			var c := COOL * _rng.randf_range(0.10, 0.42)
			c.a = 1.0
			_fill(x + from, 4.0 + floor_no * 4.0, _rng.randf_range(0.2, 0.9) * (wide - from), 1.7, c)
	if tall > 60.0:
		_fill(x + wide * 0.4, tall, wide * 0.2, 5.0)
		_lamp(x + wide * 0.5, tall + 5.0, 2.0)


## A chimney of a power station with lamps in rings and a cloud that the city lights.
func _chimney(x: float, tall: float, blown := 1.0) -> void:
	for k in 12:
		var t := k / 12.0
		var half := lerpf(5.0, 2.8, t)
		_fill(x - half, t * tall, half * 2.0, tall / 12.0 + 1.0)
	for share: float in [0.62, 0.98]:
		_lamp(x - 3.0, tall * share, 2.2)
		_lamp(x + 3.0, tall * share, 2.2)
	for k in 60: # steam: many faint puffs
		var t := k / 60.0
		var size := lerpf(7.0, 34.0, t) * _rng.randf_range(0.7, 1.2)
		var at := Vector2(x + blown * (t * 130.0) + _rng.randf_range(-6, 6) * t, tall + 3.0 + sqrt(t) * 42.0 + _rng.randf_range(-7, 7) * t)
		_puff(at, size, 1.0 - t)


## `much` is 0 to 1.
func _puff(at: Vector2, size: float, much: float) -> void:
	if _puffs.is_empty():
		for k in 8:
			var made := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			for y in 32:
				for x in 32:
					var r := Vector2(x - 15.5, y - 15.5).length() / 16.0
					made.set_pixel(x, y, Color(0.26, 0.20, 0.16, pow(clampf(1.0 - r * r, 0.0, 1.0), 1.5) * (k + 1) / 8.0 * 0.22))
			_puffs.append(made)
	var stamp: Image = _puffs[clampi(int(much * 8.0), 0, 7)].duplicate()
	var wide := maxi(int(size / _dot), 2)
	stamp.resize(wide, wide, Image.INTERPOLATE_BILINEAR)
	_image.blend_rect(stamp, Rect2i(0, 0, wide, wide), Vector2i(int(at.x / _dot) - wide / 2, _image.get_height() - int(at.y / _dot) - wide / 2))


## A tower crane: a mast, a long arm and a short one with its weight.
func _crane(x: float, tall: float, arm: float) -> void:
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	_fill(x - 0.9, 0.0, 1.8, tall + 6.0)
	_fill(minf(x, x + arm * way), tall, arm, 1.5)
	_fill(minf(x, x - arm * 0.3 * way), tall, arm * 0.3, 1.5)
	_fill(x - arm * 0.3 * way - 2.0, tall - 3.0, 4.0, 3.5)
	_lamp(x, tall + 6.0, 1.8)
	_lamp(x + arm * way, tall + 1.0, 1.8)


## Trees and low roofs, so nothing stands alone.
func _low(tall: float) -> void:
	var x := 0.0
	var h := tall
	while x < WIDE * _dot:
		h = clampf(h + _rng.randf_range(-3.0, 3.0), tall * 0.5, tall * 1.4)
		_fill(x, 0.0, 5.0, h)
		x += 5.0
	for k in int(WIDE * _dot / 60.0): # street lamps between them
		_fill(_rng.randf() * WIDE * _dot, _rng.randf_range(5.0, 10.0), 1.2, 1.2, (Color(1.0, 0.55, 0.2) if _rng.randf() < 0.6 else COOL))


## Between the third ring and the boulevards: stone houses, prefab towers, offices.
func _centre(wall: int) -> void:
	_low([9.0, 14.0, 20.0, 30.0][wall])
	var long := WIDE * _dot
	var lit: float = [0.24, 0.20, 0.15, 0.10][wall]
	var x := 20.0
	while x < long - 70.0:
		var luck := _rng.randf()
		var wide := _rng.randf_range(28.0, 80.0)
		var up: float = [1.0, 1.15, 1.4, 1.75][wall] # only tall ones show from further away
		if luck < 0.34:
			_old(x, wide, _rng.randf_range(20.0, 33.0) * up, lit)
		elif luck < 0.62:
			_panel(x, wide, _rng.randf_range(26.0, 50.0) * up, lit)
		elif luck < 0.80:
			wide = _rng.randf_range(20.0, 32.0)
			_panel(x, wide, _rng.randf_range(52.0, 80.0) * up, lit)
		elif luck < 0.92:
			wide = _rng.randf_range(24.0, 48.0)
			_office(x, wide, _rng.randf_range(35.0, 85.0) * up)
		x += wide + _rng.randf_range(-6.0, 34.0) + (90.0 if _rng.randf() < 0.08 else 0.0)
	if wall in [1, 2]:
		for k in 2 + wall:
			_crane(_rng.randf_range(60.0, long - 90.0), _rng.randf_range(70.0, 105.0), _rng.randf_range(40.0, 55.0))
		for k in 2:
			_chimney(long * (0.22 + 0.5 * k), _rng.randf_range(110.0, 140.0) + 40.0 * (wall - 1))


## Long prefab blocks, sixteen-storey towers, a power station and woods.
func _suburb(wall: int) -> void:
	_low([11.0, 17.0, 24.0, 34.0][wall])
	var long := WIDE * _dot
	var lit: float = [0.26, 0.20, 0.13, 0.08][wall]
	var x := 40.0
	while x < long - 210.0:
		var luck := _rng.randf()
		var wide := _rng.randf_range(70.0, 190.0)
		if luck < 0.42:
			_panel(x, wide, 27.0, lit)
		elif luck < 0.60:
			_panel(x, wide, 48.0, lit)
		elif luck < 0.86:
			for k in _rng.randi_range(1, 4):
				_panel(x + k * 52.0, 24.0, 50.0 + 20.0 * float(wall > 1), lit)
			wide = 230.0
		else:
			wide = 160.0 # woods
		x += wide + _rng.randf_range(10.0, 60.0)
	if wall in [1, 3]:
		for k in 3:
			_chimney(long * 0.3 + k * 60.0, [0.0, 120.0, 0.0, 210.0][wall] - k * 12.0)
			_fill(long * 0.3 - 40.0, 0.0, 190.0, 42.0)
	if wall == 2:
		_crane(long * 0.62, 85.0, 50.0)


## Hills with forest, behind each other, a few lights of villages, and far away the towers of the suburbs.
func _woods(wall: int) -> void:
	var long := WIDE * _dot
	var tall: float = [15.0, 27.0, 44.0, 62.0][wall] # farther ones have to stand higher to show
	if wall == 3:
		var x := long * 0.08
		while x < long * 0.42: # only on one side, a town beyond the woods
			var wide := _rng.randf_range(24.0, 90.0)
			_panel(x, wide, tall + _rng.randf_range(14.0, 60.0), 0.09)
			x += wide + _rng.randf_range(15.0, 170.0)
		_chimney(long * 0.47, 190.0)
	var waves := [_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU]
	var step := maxf(_dot, 0.9)
	var x := 0.0
	var tip := 0.0 # height of the tree that stands here above the wood's edge
	var half := 2.0
	var middle := 0.0
	while x < long:
		if x > middle + half: # the next tree: a pointed spruce or a round pine
			half = _rng.randf_range(1.6, 3.6) * (1.0 + wall * 0.5)
			middle = x + half
			tip = _rng.randf_range(0.5, 5.5) * (1.0 + wall * 0.4)
		var turn := x / long * TAU
		var hill := 1.0 + 0.26 * sin(turn * 3.0 + waves[0]) + 0.16 * sin(turn * 7.0 + waves[1]) + 0.07 * sin(turn * 17.0 + waves[2])
		_fill(x, 0.0, step, tall * hill + tip * (1.0 - absf(x - middle) / half))
		x += step
	for k in [5, 9, 12, 14][wall]: # houses at the wood's edge, and their lamps
		var at := _rng.randf() * long
		for n in _rng.randi_range(2, 7):
			_fill(at + n * _rng.randf_range(9.0, 22.0), _rng.randf_range(3.0, 11.0) + wall * 5.0, 1.3 + wall * 0.4, 1.2 + wall * 0.4, [WARM, HOME, Color(1.0, 0.55, 0.2)][_rng.randi() % 3] * _rng.randf_range(0.4, 1.0))
	if wall == 2:
		for k in 2:
			var mast := long * (0.3 + 0.5 * k)
			_fill(mast, 0.0, 1.6, 104.0)
			_lamp(mast, 104.0, 2.4)
			_lamp(mast, 78.0, 2.0)


## Moscow-City as you see it from the north, sides true, 425 m high at the most.
func _city(cell: Rect2i) -> void:
	var shift := Vector2i(cell.size.x / 2 + cell.position.x, cell.end.y)
	var tower := func(x: float, levels: Array, share: float, colours: Array, faint: Color) -> void: # levels: [height, left, right]
		var i := 0
		var y := 0.0
		var tall: float = levels[-1][0]
		while y < tall:
			while i < levels.size() - 2 and y > levels[i + 1][0]:
				i += 1
			var t := clampf(inverse_lerp(levels[i][0], levels[i + 1][0], y), 0.0, 1.0)
			var a := lerpf(levels[i][1], levels[i + 1][1], t)
			var b := lerpf(levels[i][2], levels[i + 1][2], t)
			_fill(x + a, y, b - a, _dot * 1.1, faint, shift)
			y += _dot
		var floor_no := 4.0
		while floor_no < tall - 5.0:
			var k := 0
			while k < levels.size() - 2 and floor_no > levels[k + 1][0]:
				k += 1
			var t := clampf(inverse_lerp(levels[k][0], levels[k + 1][0], floor_no), 0.0, 1.0)
			var a := lerpf(levels[k][1], levels[k + 1][1], t) + 2.0
			var b := lerpf(levels[k][2], levels[k + 1][2], t) - 4.0
			while a < b:
				if _rng.randf() < share:
					var c: Color = colours[_rng.randi() % colours.size()] * _rng.randf_range(0.12, 0.75)
					c.a = 1.0
					_fill(x + a, floor_no, 3.6, 2.4, c, shift)
				a += 5.0
			floor_no += 5.0
	var night := Color(0.004, 0.005, 0.008)
	var office := [HOME, COOL, COOL]
	tower.call(-330.0, [[0.0, -20.0, 20.0], [309.0, -19.0, 19.0]], 0.16, office, night)
	for stack: Array in [[-250.0, 302.0, 5], [-196.0, 257.0, 4]]: # boxes laid on each other, shifted
		var step: float = stack[1] / stack[2]
		for k: int in stack[2]:
			var aside := 4.0 if k % 2 else -4.0
			var levels := [[k * step, aside - 18.0, aside + 18.0], [(k + 1) * step - 3.0, aside - 18.0, aside + 18.0]]
			if k == 0:
				tower.call(stack[0], levels, 0.2, [HOME, WARM], night)
			else:
				var y: float = k * step
				while y < levels[1][0]:
					_fill(stack[0] + aside - 18.0, y, 36.0, _dot * 1.1, night, shift)
					y += _dot
				_windows(stack[0] + aside - 18.0, k * step, 36.0, step - 3.0, Vector2(5.0, 5.0), Vector2(3.6, 2.4), 0.2, [HOME * 0.7, WARM * 0.7], shift)
	tower.call(-112.0, [[0.0, -33.0, 33.0], [80.0, -31.0, 31.0], [160.0, -25.0, 27.0], [242.0, -15.0, 19.0]], 0.15, office, night)
	tower.call(-40.0, [[0.0, -33.0, 33.0], [120.0, -32.0, 31.0], [240.0, -28.0, 25.0], [374.0, -20.0, 13.0]], 0.15, office, night)
	tower.call(40.0, [[0.0, -24.0, 24.0], [150.0, -24.0, 24.0], [151.0, -21.0, 21.0], [240.0, -20.0, 20.0], [241.0, -16.0, 16.0], [310.0, -15.5, 15.5], [339.0, -15.0, -5.0]], 0.13, [WARM], Color(0.020, 0.009, 0.004))
	tower.call(112.0, [[0.0, -22.0, 22.0], [300.0, -16.0, 22.0], [354.0, 8.0, 21.0]], 0.15, office, night)
	tower.call(166.0, [[0.0, -20.0, 20.0], [200.0, -20.0, 15.0], [245.0, -20.0, -8.0]], 0.15, office, night)
	var twist := []
	for k in 24:
		var half := 15.5 * (absf(cos(k * 0.1)) + absf(sin(k * 0.1)))
		twist.append([k * 11.0, -half, half])
	tower.call(262.0, twist, 0.16, [COOL, HOME], Color(0.008, 0.009, 0.011))
	for crown: Array in [[-250.0, 299.0, 37.0, WARM], [-196.0, 254.0, 37.0, WARM], [-330.0, 306.0, 38.0, Color(0.45, 0.65, 1.0)], [262.0, 252.0, 40.0, COOL], [40.0, 240.0, 40.0, Color(1.0, 0.5, 0.2)], [40.0, 150.0, 48.0, Color(1.0, 0.5, 0.2)], [-40.0, 371.0, 33.0, COOL]]:
		_fill(crown[0] - crown[2] * 0.5, crown[1], crown[2], 2.6, Color(crown[3] * 0.55, 1.0), shift)
	_fill(-41.0, 374.0, 1.6, 38.0, Color(0, 0, 0, 0.7), shift)
	for top: Vector2 in [Vector2(-40, 412), Vector2(-112, 246), Vector2(-250, 306), Vector2(-196, 261), Vector2(31, 342), Vector2(126, 357), Vector2(152, 248), Vector2(262, 258), Vector2(-330, 313)]:
		_lamp(top.x, top.y, 4.0, shift)


## One of the seven: a tower with shoulders and a needle, warm floodlight on its steps.
func _stalin(cell: Rect2i) -> void:
	var shift := Vector2i(cell.size.x / 2 + cell.position.x, cell.end.y)
	for step: Array in [[82.0, 0.0, 34.0], [50.0, 0.0, 62.0], [27.0, 0.0, 98.0], [20.0, 98.0, 14.0], [12.0, 112.0, 12.0], [7.0, 124.0, 9.0]]: # half width, foot, height
		_fill(-step[0], step[1], step[0] * 2.0, step[2], Color(0.010, 0.007, 0.005), shift)
		_windows(-step[0], step[1] + 2.0, step[0] * 2.0, step[2] - 2.0, Vector2(4.0, 3.8), Vector2(1.8, 1.8), 0.2, [WARM, HOME], shift)
		_fill(-step[0], step[1] + step[2] - 3.0, step[0] * 2.0, 2.0, Color(0.16, 0.10, 0.055), shift)
	for k in 14:
		_fill(-2.6 + k * 0.17, 133.0 + k * 2.4, 5.2 - k * 0.34, 2.6, Color(0.10, 0.065, 0.035), shift)
	_lamp(0.0, 167.0, 2.4, shift)
