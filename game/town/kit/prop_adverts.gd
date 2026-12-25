class_name PropAdverts
extends RefCounted
## Things that shine: screens, posters, clocks, bus stops, kiosks and petrol stations.
## Every function makes one shape; KitProps puts it in its places. All adverts are invented.

const ZINC := Color(0.47, 0.48, 0.49, 0.24)
const GRAPHITE := Color(0.20, 0.205, 0.215, 0.20)
const CASE := Color(0.11, 0.11, 0.12, 0.25)
const CREAM := Color(0.80, 0.75, 0.62, 0.42)
const WOOD := Color(0.45, 0.29, 0.17, 0.32)
const CONCRETE := Color(0.52, 0.51, 0.49, 0.45)
const WARM := Color(1.0, 0.76, 0.46)
const COLD := Color(0.80, 0.90, 1.0)

## Paper, its shade below, letters, second letters, words, small line.
const ADS := {
	"cat": [Color(0.74, 0.05, 0.04), Color(0.42, 0.01, 0.03), Color(1.0, 0.97, 0.90), Color(1.0, 0.80, 0.15), ["КОТ ЖДЁТ", "УЖИНА"], "корм «Усы и хвост»"],
	"soup": [Color(0.86, 0.22, 0.04), Color(0.55, 0.06, 0.03), Color(1.0, 0.96, 0.88), Color(1.0, 0.84, 0.35), ["ГОРЯЧИЙ", "БОРЩ"], "столовая «Половник»"],
	"home": [Color(0.03, 0.10, 0.34), Color(0.01, 0.03, 0.14), Color(1.0, 0.86, 0.50), Color(0.85, 0.92, 1.0), ["ТЁПЛЫЕ", "ОКНА"], "не дует. совсем"],
	"phone": [Color(0.02, 0.36, 0.78), Color(0.02, 0.14, 0.48), Color(1.0, 1.0, 1.0), Color(0.55, 0.90, 1.0), ["АЛЛЁ!", "Я РЯДОМ"], "связь «Аллё»"],
	"coffee": [Color(0.90, 0.52, 0.10), Color(0.52, 0.20, 0.03), Color(1.0, 0.97, 0.90), Color(0.22, 0.08, 0.02), ["КОФЕ", "НА ДОРОГУ"], "круглые сутки"],
	"year": [Color(0.72, 0.42, 0.06), Color(0.40, 0.12, 0.02), Color(1.0, 0.97, 0.86), Color(1.0, 0.90, 0.45), ["С НОВЫМ", "ГОДОМ!"], "ваш любимый город"],
	"sofa": [Color(0.40, 0.10, 0.58), Color(0.16, 0.03, 0.32), Color(1.0, 1.0, 1.0), Color(1.0, 0.62, 0.85), ["ДИВАН", "«БОКОМ»"], "лёг — и дома"],
	"rink": [Color(0.46, 0.34, 0.86), Color(0.14, 0.10, 0.50), Color(1.0, 1.0, 1.0), Color(0.72, 0.95, 1.0), ["КАТОК", "ДО ДВУХ НОЧИ"], "коньки на месте"],
	"tyres": [Color(0.90, 0.92, 0.94), Color(0.62, 0.68, 0.76), Color(0.08, 0.09, 0.11), Color(0.80, 0.05, 0.04), ["ЗИМА", "ЕДЕТ БОКОМ"], "шины «Шип»"],
	"milk": [Color(0.86, 0.94, 1.0), Color(0.45, 0.66, 0.90), Color(0.03, 0.16, 0.50), Color(0.80, 0.08, 0.08), ["МОЛОКО", "КАК ДОМА"], "из-под Коломны"],
}
const THEMES := {"red": ["cat", "soup"], "blue": ["home", "phone"], "warm": ["coffee", "year"], "violet": ["rink", "sofa"], "white": ["tyres", "milk"]}
const BRIGHT := {"red": 1.9, "blue": 2.1, "warm": 1.4, "violet": 1.9, "white": 0.85}
const GLOWS := {"red": Color(1.0, 0.16, 0.08), "blue": Color(0.16, 0.42, 1.0), "warm": Color(1.0, 0.56, 0.18), "violet": Color(0.60, 0.36, 1.0), "white": Color(0.78, 0.88, 1.0)}

var picture: PropPrint


func _init(on: PropPrint) -> void:
	picture = on


func kinds() -> Dictionary:
	return {"billboard": billboard, "totem": totem, "advert_column": advert_column, "street_clock": street_clock, "bus_stop": bus_stop,
		"kiosk": kiosk, "metro_m": metro_m, "petrol": petrol}


## A theme by name, or one picked by number.
func _theme(o: Dictionary) -> String:
	return o.get("theme", THEMES.keys()[o.get("pick", 0) % THEMES.size()])


func _advert(name: String, pixels: Vector2) -> Rect2:
	return picture.cell("advert %s %s" % [name, pixels], pixels, _draw_advert.bind(name))


# --- Pictures ----------------------------------------------------------------------

func _draw_advert(pen: PropPrint, size: Vector2, name: String) -> void:
	var ad: Array = ADS[name]
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	pen.draw_polygon(corners, PackedColorArray([ad[0], ad[0], ad[1], ad[1]]))
	var flat := size.x > size.y * 1.2
	var c := Vector2(size.y * 0.52, size.y * 0.5) if flat else Vector2(size.x * 0.5, size.y * 0.37)
	var r := size.y * 0.40 if flat else size.x * 0.42
	_art(pen, name, c, r, ad)
	var room := size.x - size.y * 1.10 if flat else size.x * 0.88
	var middle := size.y * 1.03 + room * 0.5 if flat else size.x * 0.5
	var top := size.y * 0.42 if flat else size.y * 0.76
	var tall := size.y * 0.25 if flat else size.y * 0.115
	pen.write(ad[4][0], Vector2(middle, top), tall, ad[2], 0.5, room, true)
	pen.write(ad[4][1], Vector2(middle, top + tall * 1.08), tall, ad[3], 0.5, room, true)
	pen.write(ad[5], Vector2(middle, size.y * (0.90 if flat else 0.965)), tall * 0.45, ad[2], 0.5, room)


func _art(pen: PropPrint, name: String, c: Vector2, r: float, ad: Array) -> void:
	var ink: Color = ad[2]
	match name:
		"cat":
			for side: float in [-1.0, 1.0]:
				pen.shape([0.85 * side, -0.95, 0.88 * side, -0.05, 0.12 * side, -0.52], Color(0.10, 0.09, 0.10), c, r)
				pen.shape([0.76 * side, -0.72, 0.78 * side, -0.25, 0.40 * side, -0.46], Color(0.55, 0.28, 0.28), c, r)
			pen.draw_set_transform(pen.origin + c + Vector2(0, r * 0.12), 0.0, Vector2(1.0, 0.82))
			pen.draw_circle(Vector2.ZERO, r * 0.92, Color(0.10, 0.09, 0.10))
			pen.draw_set_transform(pen.origin)
			for side: float in [-1.0, 1.0]:
				pen.draw_circle(c + Vector2(0.38 * side, 0.0) * r, r * 0.24, Color(0.80, 0.95, 0.15))
				pen.draw_rect(Rect2(c + Vector2(0.38 * side - 0.045, -0.2) * r, Vector2(0.09, 0.4) * r), Color(0.02, 0.02, 0.02))
				for k in 3:
					pen.draw_line(c + Vector2(0.30 * side, 0.40 + k * 0.07) * r, c + Vector2(1.12 * side, 0.26 + k * 0.18) * r, ink, r * 0.022, true)
			pen.shape([-0.1, 0.27, 0.1, 0.27, 0, 0.4], Color(0.95, 0.50, 0.50), c, r)
		"soup":
			pen.draw_set_transform(pen.origin + c + Vector2(0, r * 0.1), 0.0, Vector2(1.0, 0.30))
			pen.draw_circle(Vector2.ZERO, r, ink)
			pen.draw_circle(Vector2.ZERO, r * 0.88, Color(0.62, 0.02, 0.10))
			pen.draw_circle(Vector2(r * 0.2, -r * 0.1), r * 0.26, Color(1, 1, 1))
			pen.draw_set_transform(pen.origin)
			pen.shape([-1, 0.12, -0.92, 0.45, -0.6, 0.80, -0.3, 0.92, 0.3, 0.92, 0.6, 0.80, 0.92, 0.45, 1, 0.12, 0.7, 0.32, 0.3, 0.41, -0.3, 0.41, -0.7, 0.32], ink, c, r)
			_steam(pen, c + Vector2(0, -r * 0.35), r, ink)
		"home":
			for y in 4:
				for x in 3:
					var warm := (x * 7 + y * 5) % 4 != 1
					pen.plate(Rect2(c + Vector2(-0.85 + x * 0.60, -0.95 + y * 0.49) * r, Vector2(0.48, 0.38) * r), Color(1.0, 0.72, 0.26) if warm else Color(0.05, 0.08, 0.20), 3)
					pen.draw_line(c + Vector2(-0.61 + x * 0.60, -0.95 + y * 0.49) * r, c + Vector2(-0.61 + x * 0.60, -0.57 + y * 0.49) * r, ad[1], r * 0.03)
		"phone":
			for k in 3:
				pen.draw_arc(c + Vector2(0.15, 0.1) * r, r * (0.55 + k * 0.22), -1.15, 0.35, 24, Color(ink, 0.9 - k * 0.25), r * 0.09, true)
			pen.plate(Rect2(c + Vector2(-0.62, -0.75) * r, Vector2(0.86, 1.6) * r), Color(0.03, 0.04, 0.08), r * 0.12, ink, int(r * 0.05))
			pen.plate(Rect2(c + Vector2(-0.52, -0.58) * r, Vector2(0.66, 1.18) * r), Color(0.35, 0.85, 1.0), r * 0.03)
			pen.draw_circle(c + Vector2(-0.19, -0.05) * r, r * 0.22, ink)
			pen.draw_arc(c + Vector2(-0.19, -0.07) * r, r * 0.12, 0.3, PI - 0.3, 12, Color(0.03, 0.04, 0.08), r * 0.04, true)
		"coffee":
			pen.shape([-0.58, -0.35, 0.58, -0.35, 0.42, 0.95, -0.42, 0.95], ink, c, r)
			pen.shape([-0.53, 0.02, 0.53, 0.02, 0.47, 0.55, -0.47, 0.55], Color(0.42, 0.16, 0.05), c, r)
			pen.plate(Rect2(c + Vector2(-0.66, -0.50) * r, Vector2(1.32, 0.18) * r), Color(0.16, 0.06, 0.02), r * 0.06)
			_steam(pen, c + Vector2(0, -r * 0.72), r * 0.8, ink)
		"year":
			for k in 3:
				pen.shape([0, -0.95 + k * 0.42, 0.42 + k * 0.18, -0.15 + k * 0.45, -0.42 - k * 0.18, -0.15 + k * 0.45], Color(0.02, 0.34 - k * 0.05, 0.16), c, r)
			for k in 9:
				var y := -0.42 + (k % 5) * 0.27
				pen.draw_circle(c + Vector2(sin(k * 2.4) * 0.55 * (y + 0.85) * 0.8, y) * r, r * 0.055, [Color(1, 0.2, 0.1), Color(1, 0.9, 0.4), Color(0.5, 0.8, 1)][k % 3])
			_star(pen, c + Vector2(0, -r * 0.95), r * 0.24, Color(1.0, 0.92, 0.5))
		"sofa":
			pen.plate(Rect2(c + Vector2(-0.95, -0.35) * r, Vector2(1.9, 0.8) * r), Color(0.98, 0.45, 0.10), r * 0.16)
			pen.plate(Rect2(c + Vector2(-0.80, 0.10) * r, Vector2(1.6, 0.36) * r), Color(1.0, 0.66, 0.25), r * 0.08)
			for x: float in [-1.08, 0.76]:
				pen.plate(Rect2(c + Vector2(x, -0.08) * r, Vector2(0.32, 0.66) * r), Color(0.88, 0.34, 0.06), r * 0.12)
			for x: float in [-0.9, 0.8]:
				pen.draw_rect(Rect2(c + Vector2(x, 0.56) * r, Vector2(0.1, 0.2) * r), Color(0.10, 0.04, 0.12))
		"rink":
			for k in 6:
				var f := Vector2.from_angle(k * PI / 3.0 + PI / 6.0) * r * 0.92
				pen.draw_line(c, c + f, ink, r * 0.07, true)
				for way: float in [-0.65, 0.65]:
					for far: float in [0.45, 0.70]:
						pen.draw_line(c + f * far, c + f * far + f.rotated(way) * 0.26, ink, r * 0.055, true)
		"tyres":
			pen.draw_circle(c, r, Color(0.06, 0.06, 0.07))
			for k in 28:
				var f := Vector2.from_angle(k * TAU / 28.0)
				pen.draw_line(c + f * r * 0.88, c + f.rotated(0.09) * r * 1.03, Color(0.06, 0.06, 0.07), r * 0.12)
				pen.draw_circle(c + f.rotated(0.11) * r * 0.93, r * 0.022, Color(0.85, 0.88, 0.92))
			pen.draw_circle(c, r * 0.62, Color(0.70, 0.73, 0.77))
			for k in 5:
				var f := Vector2.from_angle(k * TAU / 5.0 - PI * 0.5)
				pen.draw_line(c + f * r * 0.12, c + f * r * 0.58, Color(0.30, 0.32, 0.36), r * 0.14)
			pen.draw_circle(c, r * 0.16, Color(0.20, 0.21, 0.24))
		"milk":
			pen.shape([-0.5, -0.45, 0.5, -0.45, 0.5, 0.95, -0.5, 0.95], Color(1, 1, 1), c, r)
			pen.shape([-0.5, -0.45, -0.34, -0.82, 0.34, -0.82, 0.5, -0.45], Color(0.75, 0.84, 0.95), c, r)
			pen.draw_rect(Rect2(c + Vector2(-0.36, -0.95) * r, Vector2(0.72, 0.15) * r), Color(0.03, 0.16, 0.50))
			pen.shape([-0.5, 0.25, -0.2, 0.10, 0.1, 0.30, 0.5, 0.12, 0.5, 0.95, -0.5, 0.95], Color(0.10, 0.38, 0.80), c, r)


func _steam(pen: PropPrint, c: Vector2, r: float, ink: Color) -> void:
	for x: float in [-0.35, 0.0, 0.35]:
		var line := PackedVector2Array()
		for k in 9:
			line.append(c + Vector2(x + 0.08 * sin(k * 0.9 + x * 5.0), 0.25 - k * 0.09) * r)
		pen.draw_polyline(line, Color(ink, 0.75), r * 0.07, true)


func _star(pen: PropPrint, c: Vector2, r: float, ink: Color) -> void:
	var points := []
	for k in 10:
		var f := Vector2.from_angle(k * TAU / 10.0 - PI * 0.5) * (1.0 if k % 2 == 0 else 0.42)
		points.append_array([f.x, f.y])
	pen.shape(points, ink, c, r)


# --- Screens and posters -------------------------------------------------------------

## A big screen on one leg (or two). It changes between the two adverts of its theme.
func billboard(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 450.0
	var size: Vector2 = o.get("size", Vector2(6, 3))
	var theme := _theme(o)
	var foot: float = o.get("height", 4.2)
	var middle := Vector3(0, foot + size.y * 0.5, 0)
	var pixels := (Vector2(size.x / size.y, 1.0) * 288.0).round()
	for turn: float in ([0.0, PI] if o.get("both", false) else [0.0]):
		s.turned(turn, func() -> void:
			s.face(_advert(THEMES[theme][0], pixels), size, middle + Vector3(0, 0, 0.29), BRIGHT[theme], _advert(THEMES[theme][1], pixels)))
	s.halo(middle, GLOWS[theme], size.y * 4.2, 0.24) # its bright core stays hidden in the case
	s.box(Vector3(size.x + 0.16, size.y + 0.16, 0.55), middle, CASE, 0.03)
	s.drift(Vector2(size.x + 0.1, 0.55), middle + Vector3(0, size.y * 0.5 + 0.08, 0), 0.16, 7)
	for k in 5:
		s.box(Vector3(0.05, size.y, 0.05), middle + Vector3((k - 2) * size.x * 0.23, 0, -0.29), GRAPHITE)
	for x: float in ([-size.x * 0.3, size.x * 0.3] if o.get("legs", 1) == 2 else [0.0]):
		s.lathe([0.42, 0.0, 0.42, 0.06, 0.24, 0.08, 0.21, foot + 0.1], GRAPHITE, 14, Vector3(x, 0, 0))
		s.box(Vector3(1.5, 0.35, 1.5), Vector3(x, 0.05, 0), CONCRETE, 0.04)
		s.drift(Vector2(1.45, 1.45), Vector3(x, 0.2, 0), 0.10)
	for x: float in [-0.7, -0.3, 0.9]:
		s.bar(middle + Vector3(x, size.y * 0.5, -0.1), middle + Vector3(x, size.y * 0.5 + 0.9 - absf(x) * 0.3, -0.1), 0.025, GRAPHITE)
	s.light(middle + Vector3(0, -size.y * 0.35, 3.2), GLOWS[theme], 34.0, 21.0)
	return s


## The usual lit poster of the city, 1.2 by 1.8 m, on a short leg.
func totem(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 160.0
	var names := ADS.keys()
	var first: int = o.get("pick", 0)
	s.box(Vector3(0.62, 0.62, 0.16), Vector3(0, 0.31, 0), GRAPHITE, 0.02)
	_poster(s, Vector3(0, 1.62, 0), [o.get("advert", names[first % names.size()]), names[(first + 3) % names.size()]])
	s.light(Vector3(0, 1.3, 1.2), COLD, 3.0, 7.0)
	return s


func _poster(s: PropShape, centre: Vector3, names: Array) -> void:
	s.box(Vector3(1.36, 2.02, 0.18), centre, GRAPHITE, 0.04)
	s.drift(Vector2(1.34, 0.2), centre + Vector3(0, 1.0, 0), 0.11)
	for i in 2:
		s.turned(PI * i, s.face.bind(_advert(names[i], Vector2(200, 300)), Vector2(1.2, 1.8), Vector3(0, 0, 0.094), 0.9 if names[i] in THEMES.white else 1.4), centre)


## A round Morris column with posters all around it, lit from inside.
func advert_column(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	const R := 0.68
	s.lathe([R + 0.10, 0.0, R + 0.10, 0.35, R + 0.03, 0.42, R + 0.03, 0.58, R - 0.03, 0.60, R - 0.03, 2.75, R + 0.06, 2.80, R + 0.14, 2.95, R + 0.14, 3.10, R - 0.05, 3.2, 0.001, 3.55], GRAPHITE, 20)
	s.lathe([0.05, 3.5, 0.10, 3.62, 0.03, 3.8, 0.001, 3.95], GRAPHITE, 8)
	s.lathe([R + 0.13, 3.09, R + 0.10, 3.20, R * 0.6, 3.48, 0.09, 3.66], PropShape.SNOW, 20, Vector3.ZERO, true)
	const SIDES := 12
	for k in SIDES:
		var name: String = ADS.keys()[(k / 4 * 3 + o.get("pick", 0)) % ADS.size()]
		var cell := _advert(name, Vector2(200, 300))
		cell = Rect2(cell.position + Vector2(cell.size.x * 0.25 * (k % 4), 0), Vector2(cell.size.x * 0.25, cell.size.y))
		s.turned(k * TAU / SIDES, s.face.bind(cell, Vector2(2.0 * R * tan(PI / SIDES) + 0.002, 2.1), Vector3(0, 1.67, R), 0.85))
	s.light(Vector3(0, 1.4, 1.6), COLD, 2.5, 6.0)
	return s


## Black square clock on a post, lit on both sides. Shows 2:40 unless told another hour.
func street_clock(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 180.0
	var hour: float = o.get("hour", 2.67)
	const BLACK := Color(0.10, 0.10, 0.105, 0.22)
	const Y := 3.45
	if o.get("post", true):
		s.lathe([0.14, 0.0, 0.14, 0.05, 0.09, 0.09, 0.09, 0.7, 0.055, 0.76, 0.05, 3.0], BLACK, 10)
	s.box(Vector3(0.92, 0.92, 0.24), Vector3(0, Y, 0), BLACK, 0.04)
	s.drift(Vector2(0.9, 0.24), Vector3(0, Y + 0.46, 0), 0.10, 5)
	for i in 2:
		s.turned(PI * i, func() -> void:
			s.box(Vector3(0.78, 0.78, 0.004), Vector3(0, Y, 0.122), PropShape.lit(Color(1.0, 0.95, 0.84), 0.95))
			for k in 12:
				var f := Vector3(sin(k * TAU / 12.0), cos(k * TAU / 12.0), 0)
				s.bar(Vector3(0, Y, 0.127) + f * (0.27 if k % 3 == 0 else 0.30), Vector3(0, Y, 0.127) + f * 0.345, 0.036 if k % 3 == 0 else 0.018, BLACK)
			for hand: Array in [[hour / 12.0, 0.20, 0.046], [fmod(hour, 1.0), 0.30, 0.032]]:
				var f := Vector3(sin(hand[0] * TAU), cos(hand[0] * TAU), 0)
				s.bar(Vector3(0, Y, 0.13) - f * 0.05, Vector3(0, Y, 0.13) + f * hand[1], hand[2], BLACK))
	s.halo(Vector3(0, Y, 0), Color(1.0, 0.93, 0.80), 2.4, 0.32)
	return s


# --- Shelters and kiosks ------------------------------------------------------------------

## Glass shelter with a lit poster at one end, a bench and the route sign beside it.
func bus_stop(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 220.0
	const HALF := 2.3
	const TOP := 2.45
	var names := ADS.keys()
	var first: int = o.get("pick", 0)
	for x: float in [-HALF, -HALF / 3.0, HALF / 3.0, HALF]:
		s.box(Vector3(0.08, TOP, 0.08), Vector3(x, TOP * 0.5, -0.75), GRAPHITE)
	s.box(Vector3(HALF * 2.0 + 0.3, 0.16, 1.9), Vector3(0, TOP + 0.06, 0.05), GRAPHITE, 0.03)
	s.drift(Vector2(HALF * 2.0 + 0.24, 1.84), Vector3(0, TOP + 0.13, 0.05), 0.20, 8)
	s.box(Vector3(HALF * 2.0 - 0.5, 0.02, 0.10), Vector3(0, TOP - 0.03, 0.55), PropShape.lit(COLD, 7.0))
	for y: float in [0.22, 2.2]:
		s.box(Vector3(HALF * 2.0, 0.05, 0.05), Vector3(0, y, -0.75), GRAPHITE)
	for k in 3:
		var x := (k - 1) * HALF * 2.0 / 3.0
		s.glass(Vector2(HALF * 2.0 / 3.0 - 0.1, 1.92), Vector3(x, 1.21, -0.75))
		s.face(picture.cell("stop dots", Vector2(160, 24), _draw_dots), Vector2(HALF * 2.0 / 3.0 - 0.1, 0.12), Vector3(x, 1.45, -0.74))
	# The end the bus comes from is glass, the other one is the poster.
	s.turned(PI * 0.5, s.glass.bind(Vector2(1.2, 1.92), Vector3.ZERO), Vector3(HALF, 1.21, -0.1))
	s.box(Vector3(0.06, TOP, 0.06), Vector3(HALF, TOP * 0.5, 0.52), GRAPHITE)
	s.turned(PI * 0.5, _poster.bind(s, Vector3(0, 1.28, 0), [o.get("advert", names[(first + 1) % names.size()]), names[(first + 5) % names.size()]]), Vector3(-HALF, 0, 0.02))
	for z: float in [-0.52, -0.38, -0.24]:
		s.box(Vector3(2.6, 0.035, 0.11), Vector3(0.5, 0.47, z), WOOD, 0.008)
	for x: float in [-0.6, 1.6]:
		s.box(Vector3(0.05, 0.46, 0.36), Vector3(x, 0.23, -0.38), GRAPHITE)
	s.lathe([0.17, 0.0, 0.19, 0.75, 0.15, 0.75, 0.14, 0.55, 0.001, 0.55], GRAPHITE, 10, Vector3(-1.45, 0, -0.35))
	s.box(Vector3(1.0, 0.62, 0.012), Vector3(1.52, 1.72, -0.70), Color(0.80, 0.81, 0.80, 0.2))
	s.box(Vector3(0.9, 0.12, 0.014), Vector3(1.52, 1.94, -0.70), Color(0.05, 0.25, 0.62, 0.2))
	# The sign with the routes, blue over white.
	s.tube([Vector3(HALF + 1.2, 0, 0.5), Vector3(HALF + 1.2, 3.1, 0.5)], [0.045], ZINC, 8)
	for i in 2:
		s.turned(PI * i, s.face.bind(picture.cell("routes", Vector2(130, 230), _draw_routes), Vector2(0.55, 0.97), Vector3(0, 2.55, 0.03)), Vector3(HALF + 1.52, 0, 0.5))
	s.box(Vector3(0.56, 0.98, 0.05), Vector3(HALF + 1.52, 2.55, 0.5), GRAPHITE)
	s.drift(Vector2(0.56, 0.07), Vector3(HALF + 1.52, 3.04, 0.5), 0.06, 4)
	s.light(Vector3(-0.4, 1.9, 0.5), COLD, 7.0, 10.0)
	s.halo(Vector3(0, TOP + 0.06, 0.05), COLD, 5.0, 0.2)
	return s


func _draw_dots(pen: PropPrint, size: Vector2) -> void:
	for k in 10:
		pen.draw_rect(Rect2(k * size.x / 10.0 + 4.0, 4, size.x / 10.0 - 8.0, size.y - 8.0), Color(0.75, 0.78, 0.80))


func _draw_routes(pen: PropPrint, size: Vector2) -> void:
	var blue := Color(0.03, 0.20, 0.60)
	pen.plate(Rect2(Vector2.ZERO, size), Color(0.88, 0.89, 0.88), 6)
	pen.plate(Rect2(0, 0, size.x, size.y * 0.42), blue, 6)
	pen.plate(Rect2(size.x * 0.26, size.y * 0.09, size.x * 0.48, size.y * 0.22), Color.WHITE, 8)
	pen.draw_rect(Rect2(size.x * 0.31, size.y * 0.12, size.x * 0.38, size.y * 0.09), blue)
	for x: float in [0.37, 0.63]:
		pen.draw_circle(Vector2(size.x * x, size.y * 0.27), size.x * 0.045, blue)
	var ink := Color(0.03, 0.03, 0.04)
	for i in 3:
		pen.write(["М6", "Н2", "101"][i], Vector2(size.x * 0.5, size.y * (0.59 + i * 0.17)), size.y * 0.16, ink, 0.5, 0.0, true)


## Small round cream pavilion under a snowy cone, warm inside.
func kiosk(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 260.0
	const R := 2.0
	const SIDES := 8
	s.turned(PI / SIDES, s.lathe.bind([R + 0.12, 0.0, R + 0.12, 0.35, R + 0.02, 0.38, R + 0.02, 0.95, R - 0.1, 0.96, R - 0.1, 2.45, R + 0.05, 2.46, R + 0.05, 2.85, R + 0.5, 2.86, R + 0.5, 3.02], CREAM, SIDES, Vector3.ZERO, false, true))
	s.snow = 1.0
	s.lathe([R + 0.5, 3.01, R + 0.46, 3.16, R * 0.62, 3.75, 0.32, 4.22, 0.001, 4.3], PropShape.SNOW, 20, Vector3.ZERO, true)
	s.snow = 0.4
	s.lathe([0.16, 4.2, 0.16, 4.5, 0.05, 4.55, 0.001, 4.8], Color(0.28, 0.36, 0.30, 0.3), 8)
	var flat := (R + 0.02) * cos(PI / SIDES)
	var wide := 2.0 * (R - 0.02) * sin(PI / SIDES)
	for k in SIDES:
		s.turned(k * TAU / SIDES, func() -> void:
			if k == SIDES / 2:
				s.box(Vector3(0.95, 2.05, 0.06), Vector3(0, 1.36, flat), Color(0.30, 0.20, 0.13, 0.25), 0.02)
				s.box(Vector3(0.6, 1.1, 0.02), Vector3(0, 1.7, flat + 0.03), PropShape.lit(WARM, 1.2))
			else:
				s.frosted(picture.cell("bakery", Vector2(220, 224), _draw_bakery), Vector2(wide - 0.22, 1.40), Vector3(0, 1.70, flat - 0.06), 1.3)
				for x: float in [-0.5, 0.0, 0.5]:
					s.box(Vector3(0.05 if x == 0.0 else 0.14, 1.5, 0.08), Vector3(x * (wide - 0.06), 1.70, flat - 0.03), CREAM, 0.01)
				s.box(Vector3(wide, 0.05, 0.2), Vector3(0, 0.98, flat + 0.05), CREAM, 0.01)
			s.box(Vector3(wide + 0.1, 0.05, 0.06), Vector3(0, 2.80, (R + 0.42) * cos(PI / SIDES)), PropShape.lit(WARM, 5.0)))
	var word: String = o.get("text", "ВЫПЕЧКА")
	var cell := picture.cell("kiosk " + word, Vector2(300, 64), func(pen: PropPrint, size: Vector2) -> void:
		pen.draw_rect(Rect2(Vector2.ZERO, size), Color(0.20, 0.05, 0.03))
		pen.write(word, Vector2(size.x * 0.5, size.y * 0.76), size.y * 0.70, Color(1.0, 0.86, 0.55), 0.5, size.x * 0.9, true))
	s.face(cell, Vector2(1.5, 0.32), Vector3(0, 2.62, (R + 0.07) * cos(PI / SIDES)), 2.0)
	s.light(Vector3(0.4, 2.2, 3.4), WARM, 6.5, 11.0)
	s.halo(Vector3(0, 1.9, 0), WARM, 8.0, 0.22)
	return s


## Loaves and buns on wire shelves.
func _draw_bakery(pen: PropPrint, size: Vector2) -> void:
	var back := PackedColorArray([Color(1.0, 0.86, 0.60), Color(1.0, 0.86, 0.60), Color(0.80, 0.52, 0.26), Color(0.80, 0.52, 0.26)])
	pen.draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], back)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for shelf in 4:
		var y := size.y * (0.25 + shelf * 0.235)
		pen.draw_rect(Rect2(0, y, size.x, 5), Color(0.34, 0.20, 0.10))
		pen.draw_rect(Rect2(0, y + 5, size.x, 12), Color(0.45, 0.25, 0.12, 0.45))
		var x := 8.0
		while x < size.x - 26.0:
			var wide := rng.randf_range(16.0, 34.0)
			var high := rng.randf_range(14.0, 30.0)
			if rng.randf() < 0.93:
				pen.plate(Rect2(x, y - high, wide, high), Color(0.66, 0.36, 0.13).lerp(Color(0.90, 0.68, 0.34), rng.randf()), minf(high, wide) * 0.42)
			x += wide + rng.randf_range(2.0, 7.0)


## Shelves, fridges and a till under white lamps.
func _draw_shop(pen: PropPrint, size: Vector2) -> void:
	var back := PackedColorArray([Color(0.92, 0.94, 0.96), Color(0.92, 0.94, 0.96), Color(0.50, 0.48, 0.45), Color(0.50, 0.48, 0.45)])
	pen.draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], back)
	for k in 7:
		pen.draw_rect(Rect2(20 + k * 142.0, 8, 100, 9), Color.WHITE)
	pen.draw_rect(Rect2(0, size.y * 0.84, size.x, size.y * 0.16), Color(0.40, 0.38, 0.36))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for block: Array in [[20, 190], [235, 150], [610, 180], [815, 165]]:
		pen.draw_rect(Rect2(block[0], size.y * 0.24, block[1], size.y * 0.62), Color(0.22, 0.23, 0.25))
		for shelf in 4:
			var y := size.y * (0.38 + shelf * 0.15)
			var x: float = block[0] + 5.0
			while x < block[0] + block[1] - 16.0:
				var hue := rng.randf_range(0.0, 0.62)
				var wide := rng.randf_range(12.0, 30.0)
				pen.draw_rect(Rect2(x, y - 20.0, minf(wide, block[0] + block[1] - 5.0 - x), 20), Color.from_hsv(hue, 0.65, rng.randf_range(0.45, 0.95)))
				x += wide + 1.0
	for x: float in [405.0, 500.0]:
		pen.draw_rect(Rect2(x, size.y * 0.20, 88, size.y * 0.66), Color(0.55, 0.80, 0.95))
		for shelf in 4:
			for k in 6:
				pen.draw_rect(Rect2(x + 6 + k * 13.5, size.y * (0.25 + shelf * 0.15), 9, 20), Color.from_hsv(rng.randf(), 0.7, 0.75))
	# The till and the one who sits up all night.
	pen.draw_rect(Rect2(700, size.y * 0.58, 130, size.y * 0.30), Color(0.62, 0.13, 0.10))
	pen.draw_circle(Vector2(752, size.y * 0.40), 11, Color(0.75, 0.55, 0.42))
	pen.plate(Rect2(734, size.y * 0.455, 36, size.y * 0.13), Color(0.72, 0.10, 0.08), 8)
	pen.draw_rect(Rect2(785, size.y * 0.47, 26, size.y * 0.11), Color(0.10, 0.10, 0.12))


## The red letter over the way down to the metro.
func metro_m(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 400.0
	var high: float = o.get("height", 4.6)
	var red := Color(1.0, 0.05, 0.03)
	s.lathe([0.2, 0.0, 0.2, 0.05, 0.10, 0.08, 0.075, high - 0.75], GRAPHITE, 10)
	s.box(Vector3(1.7, 0.07, 0.12), Vector3(0, high - 0.74, 0), GRAPHITE)
	s.halo(Vector3(0, high, 0.15), red, 6.5, 0.55)
	# Two leaning legs, thick at the foot, and a V between them.
	for i in 2:
		s.turned(PI * i, func() -> void:
			for side: float in [-1.0, 1.0]:
				for stroke: Array in [[0.36, 0.72, 0.52, 0.72, 0.84, -0.60, 0.58, -0.60], [0.0, -0.28, 0.0, 0.16, 0.36, 0.72, 0.44, 0.34], [0.46, -0.60, 0.46, -0.70, 0.94, -0.70, 0.94, -0.60]]:
					var corners := PackedVector3Array()
					for k in 4:
						corners.append(Vector3(stroke[k * 2] * side, high + stroke[k * 2 + 1], 0.07))
					s.skin([PackedVector3Array([corners[0], corners[1]]), PackedVector3Array([corners[3], corners[2]])], PropShape.lit(red, 4.0)))
	s.light(Vector3(0, high - 0.6, 1.2), red, 12.0, 13.0)
	return s


# --- Petrol station -----------------------------------------------------------------------

## Canopy 18 by 10 m over four pumps, a small lit shop behind it and the price post in front to the right.
func petrol(o: Dictionary) -> PropShape:
	var s := PropShape.new()
	s.seen = 500.0
	var green: bool = o.get("theme", "red") == "green"
	var tone := Color(0.05, 0.85, 0.30) if green else Color(1.0, 0.07, 0.04)
	var paint := Color(0.05, 0.34, 0.16, 0.25) if green else Color(0.66, 0.06, 0.05, 0.25)
	var name: String = o.get("name", "ЛИСТ ОЙЛ" if green else "БОКОМ ОЙЛ")
	const TOP := 5.2
	var white := Color(0.80, 0.81, 0.80, 0.25)
	s.box(Vector3(18, 0.75, 10), Vector3(0, TOP + 0.375, 0), white, 0.05)
	s.drift(Vector2(17.8, 9.8), Vector3(0, TOP + 0.74, 0), 0.28, 9)
	var words := picture.cell("petrol " + name, Vector2(560, 72), func(pen: PropPrint, size: Vector2) -> void:
		pen.draw_rect(Rect2(Vector2.ZERO, size), Color(paint, 1.0).darkened(0.25))
		pen.write(name, Vector2(size.x * 0.5, size.y * 0.80), size.y * 0.84, Color.WHITE, 0.5, size.x * 0.95, true))
	for side: Array in [[0.0, 18.0, 5.0], [PI, 18.0, 5.0], [PI * 0.5, 10.0, 9.0], [-PI * 0.5, 10.0, 9.0]]:
		s.turned(side[0], func() -> void:
			s.box(Vector3(side[1] + 0.08, 0.52, 0.04), Vector3(0, TOP + 0.40, side[2] + 0.02), paint)
			s.box(Vector3(side[1] + 0.12, 0.07, 0.06), Vector3(0, TOP + 0.10, side[2] + 0.04), PropShape.lit(tone, 9.0))
			if side[1] > 12.0:
				s.face(words, Vector2(4.0, 0.51), Vector3(-5.0, TOP + 0.40, side[2] + 0.05), 2.4))
	for x: float in [-6.4, -2.2, 2.2, 6.4]:
		for z: float in [-2.6, 2.6]:
			s.box(Vector3(1.0, 0.03, 0.5), Vector3(x, TOP - 0.005, z), PropShape.lit(COLD, 12.0))
	# The pumps stand in one row along the street, so that cars pass on either side.
	for x: float in [-4.5, 4.5]:
		s.snow = 0.3
		s.moved(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 0, 0)), func() -> void:
			s.box(Vector3(1.4, 0.2, 6.4), Vector3(0, 0.1, 0), CONCRETE, 0.04)
			for z: float in [-2.8, 2.8]:
				s.box(Vector3(0.42, TOP, 0.42), Vector3(0, TOP * 0.5, z), white, 0.03)
				s.box(Vector3(0.44, 0.9, 0.44), Vector3(0, 0.65, z), paint, 0.03)
			for z: float in [-1.35, 1.35]:
				_pump(s, Vector3(0, 0.2, z), paint, white))
	# The board with the prices faces the street, or whoever comes along it.
	var spot: Variant = o.get("prices", 12.0)
	s.moved(Transform3D(Basis(Vector3.UP, PI * 0.5 if o.get("along", false) else 0.0), Vector3(spot[0], 0, spot[1]) if spot is Array else Vector3(spot, 0, 0)), func() -> void:
		_prices(s, Vector3.ZERO, tone, paint, words))
	s.light(Vector3(0, 3.0, 2.0), COLD, 46.0, 21.0)
	s.halo(Vector3(0, TOP + 0.4, 0), COLD, 24.0, 0.16)
	if not o.get("shop", true):
		return s
	# The shop, with a wide window along its front.
	var inside := picture.cell("petrol shop", Vector2(1000, 200), _draw_shop)
	s.snow = 0.45
	s.moved(Transform3D(Basis.IDENTITY, Vector3(0, 0, -11.0)), func() -> void:
		s.box(Vector3(12, 3.6, 5.5), Vector3(0, 1.8, 0), white, 0.04)
		s.drift(Vector2(11.9, 5.4), Vector3(0, 3.58, 0), 0.25, 8)
		s.box(Vector3(12.06, 0.6, 0.1), Vector3(0, 3.2, 2.77), paint)
		s.box(Vector3(12.1, 0.06, 0.12), Vector3(0, 2.87, 2.80), PropShape.lit(tone, 6.0))
		for k in 5:
			s.frosted(Rect2(inside.position + Vector2(inside.size.x * k / 5.0, 0), Vector2(inside.size.x / 5.0, inside.size.y)), Vector2(2.13, 2.2), Vector3((k - 2) * 2.25, 1.5, 2.77), 1.7)
			s.box(Vector3(0.12, 2.5, 0.08), Vector3((k - 2) * 2.25 + 1.12, 1.45, 2.79), GRAPHITE)
		s.face(words, Vector2(3.4, 0.44), Vector3(0, 3.2, 2.83), 2.0))
	return s


func _pump(s: PropShape, foot: Vector3, paint: Color, white: Color) -> void:
	s.box(Vector3(0.62, 1.75, 0.95), foot + Vector3(0, 0.88, 0), white, 0.05)
	s.box(Vector3(0.66, 0.34, 0.99), foot + Vector3(0, 1.88, 0), paint, 0.05)
	for side: float in [-1.0, 1.0]:
		s.turned(side * PI * 0.5, func() -> void:
			s.box(Vector3(0.6, 0.34, 0.02), Vector3(0, 1.42, 0.315), CASE)
			s.digits("52.40", 0.10, Vector3(0, 1.46, 0.327), PropShape.lit(Color(0.55, 0.85, 1.0), 2.5))
			for k in 3:
				s.box(Vector3(0.10, 0.36, 0.09), Vector3(-0.25 + k * 0.25, 0.95, 0.34), [Color(0.08, 0.09, 0.10, 0.2), Color(0.05, 0.35, 0.15, 0.2), Color(0.55, 0.08, 0.05, 0.2)][k], 0.02), foot)


func _prices(s: PropShape, foot: Vector3, tone: Color, paint: Color, words: Rect2) -> void:
	s.moved(Transform3D(Basis.IDENTITY, foot), func() -> void:
		s.box(Vector3(2.3, 8.0, 0.45), Vector3(0, 4.0, 0), PropShape.lit(Color(0.75, 0.80, 0.86), 0.10), 0.06)
		s.drift(Vector2(2.2, 0.45), Vector3(0, 7.98, 0), 0.14, 5)
		for i in 2:
			s.turned(PI * i, func() -> void:
				s.box(Vector3(2.32, 1.5, 0.02), Vector3(0, 7.1, 0.23), PropShape.lit(paint, 1.4))
				s.face(words, Vector2(2.1, 0.27), Vector3(0, 7.1, 0.25), 2.6)
				s.box(Vector3(2.34, 0.05, 0.05), Vector3(0, 6.33, 0.24), PropShape.lit(tone, 8.0))
				for k in 4:
					var y := 5.7 - k * 0.95
					s.box(Vector3(2.0, 0.78, 0.02), Vector3(0, y, 0.23), CASE)
					s.digits(["92", "95", "98", "50"][k], 0.34, Vector3(-0.62, y, 0.245), PropShape.lit(COLD, 2.5))
					s.digits(["59.80", "64.35", "81.20", "71.90"][k], 0.42, Vector3(0.38, y, 0.245), PropShape.lit(tone, 3.6))))
