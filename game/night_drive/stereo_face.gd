class_name StereoFace
extends Control
## The lit front of the car's stereo: a green display that says what plays, running through if it is
## long, over bars that follow the music, and a ring of lamps round the knob for how loud it is.
## The night drive fills it in from the Stereo; pictures show what is here.

const PIXELS := Vector2i(832, 224)
const DISPLAY := Rect2(172, 24, 640, 176)
const KNOB := Vector2(88, 112) # its middle
const LAMPS := 11 # round the knob
const GLOW := Color(0.25, 1.0, 0.72)
const EDGE := 18.0
const PACE := 105.0 # pixels a second
const REST := 2.2 # seconds before a long title starts to move
const GAP := 90.0 # between its end and its next beginning
const STEPS := 7 # little lamps in a bar

var clock := 0.0
var on := true
var volume := Volumes.USUAL
var place := "СТУДИЯ 21" # small, at the top
var number := "1/10"
var title := "Ночь, снег, Ленинградка"
var bars := PackedFloat32Array([0.9, 0.8, 0.95, 0.6, 0.7, 0.5, 0.65, 0.4, 0.5, 0.3, 0.35, 0.2])

var _face := SystemFont.new()
var _glass := Control.new() # cuts off what runs over its edge
var _loud_until := 0.0 # the knob was just turned, so say how loud the music is
var _shown := ""
var _since := 0.0
var _falling := PackedFloat32Array() # bars go up at once and come down slowly


func _init() -> void:
	_face.font_names = PackedStringArray(["Menlo", "Consolas", "DejaVu Sans Mono", "Courier New"])
	_face.font_weight = 700
	_glass.position = DISPLAY.position
	_glass.size = DISPLAY.size
	_glass.clip_contents = true
	_glass.draw.connect(_draw_display)
	add_child(_glass)


func turn_to(loud: int) -> void:
	volume = loud
	_loud_until = clock + 1.6


func _process(delta: float) -> void:
	_falling.resize(bars.size())
	for i in bars.size():
		_falling[i] = maxf(bars[i] if on else 0.0, _falling[i] - delta * 2.2)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.005, 0.005))
	for i in LAMPS:
		var turn := deg_to_rad(lerpf(-225.0, 45.0, i / (LAMPS - 1.0)))
		var lit := on and volume > 0 and i <= roundi(volume / float(Volumes.MOST) * (LAMPS - 1))
		draw_circle(KNOB + Vector2.from_angle(turn) * 74.0, 5.0, Color(Look.LAMP, 0.8 if lit else 0.12))
	_glass.queue_redraw()


func _draw_display() -> void:
	var glass := DISPLAY.size
	_glass.draw_rect(Rect2(Vector2.ZERO, glass), Color(0.006, 0.020, 0.016))
	if not on:
		_say(Vector2(EDGE, 40), Time.get_time_string_from_system().left(5), 34, 0.35)
		return
	var words := "ГРОМКОСТЬ %d" % volume if clock < _loud_until else title
	if words != _shown:
		_shown = words
		_since = clock
	var wide := glass.x - EDGE * 2.0
	_say(Vector2(EDGE, 38), _cut(place, wide - 120.0, 32), 32, 0.75)
	_say(Vector2(glass.x - EDGE - _long(number, 32), 38), number, 32, 0.5)
	var long := _long(words, 60)
	if long <= wide:
		_say(Vector2(EDGE, 104), words, 60, 1.0)
	else:
		var run := long + GAP
		var moved := fmod(clock - _since, REST + run / PACE)
		var at := EDGE - maxf(moved - REST, 0.0) * PACE
		_say(Vector2(at, 104), words, 60, 1.0)
		_say(Vector2(at + run, 104), words, 60, 1.0)
	var step := wide / _falling.size()
	for i in _falling.size():
		for k in STEPS:
			var lit := k < ceili(_falling[i] * STEPS)
			_glass.draw_rect(Rect2(EDGE + i * step, glass.y - 18.0 - k * 6.0, step - 7.0, 4.0), Color(GLOW, 0.9 if lit else 0.08))


func _say(at: Vector2, text: String, letters: int, light: float) -> void:
	_glass.draw_string(_face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(GLOW, light))


func _long(text: String, letters: int) -> float:
	return _face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


func _cut(text: String, room: float, letters: int) -> String:
	while text.length() > 1 and _long(text, letters) > room:
		text = text.left(-1)
	return text
