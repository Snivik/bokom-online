class_name Hud
extends CanvasLayer
## Words over the picture: event times, what turn comes next, the map, the keys.
## Free roam shows nothing for long; the night is the point.

const SONG := 5.0 # seconds

var map := TownMap.new()
var rows: Array = [] # [label, value, colour], top left
var note := {} # the next turn: way (-1 left, 1 right), grade (1 tight to 6 fast), far
var big := ""
var tags: Array = [] # names over the cars of others: [place on the window, name, strength, colour, a few small words]
var chase := {} # after a street racer: name, gap in metres (below 0 they are behind), state of Pursuit, progress
var meet := {} # beside the lads at the roadside: name, line, hint
var table := {} # how a race went: title, line, rows of [place, name, time, mine, finished]
var controls_shown := false
var map_shown := false

var _panel := Control.new()
var _controls := [] # lines of keys, words and gamepad buttons
var _title := ""
var _words := ""
var _left := 0.0
var _shown := 0.0 # seconds that this message has been on
var _song := ["", ""] # where the music comes from, and what it is
var _song_left := 0.0


func _ready() -> void:
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_paint)
	add_child(_panel)
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.visible = false
	add_child(map)


func say(title: String, words := "", seconds := 3.0) -> void:
	if _left <= 0.0 or title != _title: # said again every frame it stays, and does not fade in anew
		_shown = 0.0
	_title = title
	_words = words
	_left = seconds


## A small line about the music, for a few seconds.
func hear(place: String, title: String) -> void:
	_song = [place, title]
	_song_left = SONG


func clear() -> void:
	rows = []
	note = {}
	chase = {}
	meet = {}
	table = {}
	big = ""
	_left = 0.0
	show_map(false)


func show_map(on: bool) -> void:
	map_shown = on
	map.visible = on


func show_controls(on: bool) -> void:
	controls_shown = on
	_controls = Actions.page()


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
	_shown += delta
	_song_left = maxf(_song_left - delta, 0.0)
	_panel.queue_redraw()


func _paint() -> void:
	var scale_by := _panel.size.y / 1080.0
	_panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_by)
	var wide := _panel.size.x / scale_by
	for tag: Array in tags:
		var over: Vector2 = tag[0] / scale_by
		Look.write(_panel, over, tag[1], 22, Color(Look.PALE, tag[2]), 0.5)
		if tag[4]:
			Look.write(_panel, over + Vector2(0, -26), tag[4], 18, Color(Look.LAMP, tag[2]), 0.5)
	var y := 92.0
	for row: Array in rows:
		Look.write(_panel, Vector2(56, y - 34), row[0], 21, Look.DIM)
		Look.write(_panel, Vector2(56, y + 14), row[1], 50, row[2] if row.size() > 2 else Look.PALE, 0.0, true)
		y += 92.0
	if chase:
		_paint_chase(Vector2(wide * 0.5, 74))
	elif meet:
		_paint_meet(Vector2(wide * 0.5, 84))
	if table:
		_paint_table(Vector2(56, 120))
	if note:
		_paint_note(Vector2(wide * 0.5, 128))
	if big:
		Look.write(_panel, Vector2(wide * 0.5, 470), big, 190, Look.PALE, 0.5, true)
	if _left > 0.0:
		var fade := clampf(_left / 0.5, 0.0, 1.0) * clampf(_shown / 0.2, 0.0, 1.0)
		if _title:
			Look.write(_panel, Vector2(wide * 0.5, 300), _title, 82, Color(Look.PALE, fade), 0.5, true)
		Look.write(_panel, Vector2(wide * 0.5, 350), _words, 33, Color(Look.PALE, fade), 0.5)
	if _song_left > 0.0 and not controls_shown:
		var fade := clampf(_song_left / 0.8, 0.0, 1.0) * clampf((SONG - _song_left) / 0.3, 0.0, 1.0)
		Look.write(_panel, Vector2(56, 1000), _song[0], 21, Color(Look.DIM, Look.DIM.a * fade))
		Look.write(_panel, Vector2(56, 1036), _song[1], 27, Color(Look.PALE, 0.85 * fade))
	if controls_shown:
		var top := 1080.0 - 40.0 - _controls.size() * 41.0 - 24.0
		_panel.draw_rect(Rect2(40, top, 860, _controls.size() * 41.0 + 24.0), Color(Look.NIGHT, 0.82))
		for i in _controls.size():
			var at := Vector2(68, top + 42 + i * 41)
			Look.write(_panel, at, _controls[i][0], 23, Look.LAMP)
			Look.write(_panel, at + Vector2(270, 0), _controls[i][1], 25, Look.PALE)
			Look.write(_panel, at + Vector2(804, 0), _controls[i][2], 21, Look.DIM, 1.0)


## Who, how far, and once they are behind a line that fills up while the gap is wide enough.
func _paint_chase(at: Vector2) -> void:
	var hunted: bool = chase.state == Pursuit.SHAKES
	Look.write(_panel, at, chase.name, 24, Look.DIM, 0.5)
	var words := "%d m" % roundi(absf(chase.gap))
	Look.write(_panel, at + Vector2(0, 42), words, 42, Look.LAMP if chase.progress > 0.0 else Look.PALE, 0.5, true)
	if not hunted:
		return
	Look.write(_panel, at + Vector2(0, 68), "behind you" if chase.progress > 0.0 else "behind you · get %d m away" % int(Pursuit.GAP), 20, Look.DIM, 0.5)
	_panel.draw_rect(Rect2(at.x - 80.0, at.y + 80.0, 160.0, 4.0), Color(Look.PALE, 0.18))
	_panel.draw_rect(Rect2(at.x - 80.0, at.y + 80.0, 160.0 * chase.progress, 4.0), Look.LAMP)


## What race can be had here, and how.
func _paint_meet(at: Vector2) -> void:
	Look.write(_panel, at, meet.name, 52, Look.PALE, 0.5, true)
	Look.write(_panel, at + Vector2(0, 36), meet.line, 25, Look.PALE, 0.5)
	Look.write(_panel, at + Vector2(0, 74), meet.hint, 27, Look.LAMP, 0.5)


func _paint_table(at: Vector2) -> void:
	_panel.draw_rect(Rect2(at + Vector2(-20, -74), Vector2(620, 126 + table.rows.size() * 42)), Color(Look.NIGHT, 0.72))
	Look.write(_panel, at, table.title, 72, Look.PALE, 0.0, true)
	Look.write(_panel, at + Vector2(3, 34), table.line, 23, Look.LAMP)
	for i: int in table.rows.size():
		var row: Array = table.rows[i]
		var colour: Color = Look.LAMP if row[3] else Look.PALE if row[4] else Look.DIM
		var y := 84.0 + i * 42.0
		Look.write(_panel, at + Vector2(3, y), str(row[0]), 30, Look.DIM, 0.0, true)
		Look.write(_panel, at + Vector2(52, y), row[1], 30, colour, 0.0, true)
		Look.write(_panel, at + Vector2(580, y), row[2], 30, colour, 1.0, true)


## A bent arrow like the ones a co-driver would draw, with how tight it is.
func _paint_note(at: Vector2) -> void:
	var grade: int = note.grade
	var way: float = note.way
	var colour: Color = Look.RED if grade <= 2 else (Look.LAMP if grade <= 4 else Look.PALE)
	var near := clampf(1.0 - (note.far - 20.0) / 160.0, 0.35, 1.0)
	colour.a = near
	var sweep := deg_to_rad([0, 175, 125, 95, 68, 45, 30][grade])
	var line := PackedVector2Array([at + Vector2(-way * 26, 52), at + Vector2(-way * 26, 14)])
	var radius := 30.0
	var hub := line[1] + Vector2(way * radius, 0)
	for k in 17:
		var a := sweep * k / 16.0
		line.append(hub + Vector2(-way * cos(a), -sin(a)) * radius)
	var going := Vector2(way * sin(sweep), -cos(sweep))
	line.append(line[-1] + going * 26.0)
	var tip := line[-1] + going * 20.0
	_panel.draw_polyline(line, Color(0, 0, 0, 0.5 * near), 20.0, true)
	_panel.draw_polyline(line, colour, 12.0, true)
	var side := Vector2(-going.y, going.x)
	_panel.draw_colored_polygon(PackedVector2Array([tip, line[-1] + side * 20.0, line[-1] - side * 20.0]), colour)
	Look.write(_panel, at + Vector2(way * 96, 46), str(grade), 66, colour, 0.5, true)
	Look.write(_panel, at + Vector2(0, 92), "%d m" % (roundi(note.far / 10.0) * 10), 25, Color(Look.PALE, near), 0.5)
