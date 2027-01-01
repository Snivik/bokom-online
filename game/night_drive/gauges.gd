extends Control
## Instrument cluster, drawn live and shown on the dashboard: rev counter on the
## left, speed on the right, fuel, temperature and warning lights in between.

const SIZE := Vector2i(1200, 384)
const AMBER := Color(1.0, 0.50, 0.16)
const PALE := Color(1.0, 0.80, 0.58)
const NEEDLE := Color(1.0, 0.16, 0.05)
const RED := Color(1.0, 0.07, 0.03)
const GREEN := Color(0.10, 1.0, 0.28)
const BLUE := Color(0.12, 0.34, 1.0)
const ORANGE := Color(1.0, 0.46, 0.03)
## Warning lights: symbol, place on the panel, colour when lit.
const TELLTALES := [
	["left", Vector2(428, 58), GREEN], ["right", Vector2(772, 58), GREEN],
	["oil", Vector2(468, 166), RED], ["battery", Vector2(556, 166), RED], ["parking", Vector2(644, 166), RED], ["belt", Vector2(732, 166), RED],
	["engine", Vector2(468, 234), ORANGE], ["high_beam", Vector2(556, 234), BLUE], ["fuel", Vector2(644, 234), ORANGE], ["brakes", Vector2(732, 234), RED],
	["lamps", Vector2(436, 302), GREEN], ["low_beam", Vector2(510, 302), GREEN], ["wiper", Vector2(592, 302), GREEN], ["fan", Vector2(716, 302), ORANGE]]
const BULB_CHECK := 2.2 # everything lights up for a moment when the car starts

var speed := 0.0
var rpm := 900.0
var clock := 0.0
var heat := 0.0 # of the engine, 0 cold to 1 warm
var fan := 0 # heater: 0 off, 1 low, 2 high
var wipers := 0 # 0 off, 1 now and then, 2 slow, 3 fast
var mileage := 84519.0 # kilometres on the clock
var lit := {"lamps": true, "low_beam": true}
var face := SystemFont.new()


func _init() -> void:
	face.font_names = PackedStringArray(["DIN Alternate", "Bahnschrift", "Helvetica Neue", "Arial", "DejaVu Sans"])
	face.font_weight = 600


func _process(_delta: float) -> void:
	queue_redraw()


func _text(at: Vector2, text: String, size_px: int, colour: Color) -> void:
	var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(face, at + Vector2(-wide * 0.5, size_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, colour)


func _dial(centre: Vector2, radius: float, from: float, to: float, steps: int, minor: int, labels: Array, value: float, red_from := 2.0) -> void:
	draw_circle(centre, radius, Color(0.075, 0.070, 0.064), true, -1.0, true)
	draw_circle(centre, radius - 4.0, Color(0.010, 0.0095, 0.009), true, -1.0, true)
	var small := radius < 100.0
	if red_from < 1.0:
		draw_arc(centre, radius - 13.0, lerpf(from, to, red_from), to, 40, NEEDLE * Color(0.8, 0.8, 0.8), 7.0, true)
	for i in steps * minor + 1:
		var t := float(i) / (steps * minor)
		var a := lerpf(from, to, t)
		var dir := Vector2(cos(a), sin(a))
		var major := i % minor == 0
		var colour := NEEDLE if t >= red_from else (PALE if major else AMBER * 0.75)
		var long := (14.0 if major else 8.0) if small else (28.0 if major else 15.0)
		draw_line(centre + dir * (radius - 9), centre + dir * (radius - 9 - long), colour, (3.0 if small else 5.0) if major else 2.0, true)
		if major and i / minor < labels.size():
			_text(centre + dir * (radius - 57), labels[i / minor], int(radius * 0.165), PALE)
	var angle := lerpf(from, to, clampf(value, 0.0, 1.03))
	var tip := Vector2(cos(angle), sin(angle))
	var side := tip.orthogonal()
	var fat := 0.55 if small else 1.0
	draw_colored_polygon(PackedVector2Array([centre + tip * (radius - 18) + side * 1.4 * fat, centre + tip * (radius - 18) - side * 1.4 * fat, centre - tip * 30 * fat - side * 5.5 * fat, centre - tip * 30 * fat + side * 5.5 * fat]), NEEDLE)
	draw_circle(centre, radius * 0.15, Color(0.030, 0.028, 0.026), true, -1.0, true)
	draw_arc(centre, radius * 0.15, 0, TAU, 40, Color(0.10, 0.09, 0.08), 2.0, true)


func is_lit(what: String) -> bool:
	return clock < BULB_CHECK or lit.get(what, false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.007, 0.007, 0.007))
	var start := deg_to_rad(140)
	var stop := deg_to_rad(400)
	_dial(Vector2(192, 192), 184, start, stop, 8, 5, ["0", "1", "2", "3", "4", "5", "6", "7", "8"], rpm / 8000.0, 0.75)
	_text(Vector2(192, 264), "x1000", 22, AMBER)
	_text(Vector2(192, 290), "об/мин", 19, AMBER)
	_dial(Vector2(1008, 192), 184, start, stop, 9, 4, ["0", "20", "40", "60", "80", "100", "120", "140", "160", "180"], speed / 180.0)
	_text(Vector2(1008, 258), "км/ч", 26, AMBER)
	draw_rect(Rect2(948, 284, 120, 32), Color(0.030, 0.028, 0.026))
	_text(Vector2(1008, 300), ("%05d" % int(fmod(mileage, 100000.0))).insert(2, " "), 25, PALE)
	_dial(Vector2(532, 80), 64, deg_to_rad(200), deg_to_rad(340), 2, 2, [], 0.34, 2.0)
	Symbols.mark(self, "fuel", Vector2(532, 116), 13, AMBER)
	_dial(Vector2(668, 80), 64, deg_to_rad(200), deg_to_rad(340), 2, 2, [], lerpf(0.04, 0.52, heat), 0.9)
	Symbols.mark(self, "heat", Vector2(668, 116), 13, AMBER)
	for light: Array in TELLTALES:
		var at: Vector2 = light[1]
		if is_lit(light[0]):
			for i in 4: # a soft halo behind the symbol
				draw_circle(at, 40.0 - i * 6.0, Color(light[2], 0.045), true, -1.0, true)
			Symbols.mark(self, light[0], at, 29.0, light[2])
		else:
			Symbols.mark(self, light[0], at, 29.0, Color(0.040, 0.038, 0.036))
	_bars(630.0, 3, wipers, GREEN)
	_bars(754.0, 2, fan, ORANGE)


## Small bars beside a light: how many are lit tells the setting.
func _bars(x: float, count: int, level: int, colour: Color) -> void:
	for i in count:
		var tall := 38.0 * (i + 1) / count
		draw_rect(Rect2(x + i * 13.0, 324.0 - tall, 8.0, tall), colour if clock < BULB_CHECK or level > i else Color(0.040, 0.038, 0.036))
