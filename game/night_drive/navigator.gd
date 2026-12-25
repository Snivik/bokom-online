class_name Navigator
extends TownMap
## The phone on the dashboard: a map that turns with the car, the way to go in
## an event, the street you are on, and the speed.

const PIXELS := Vector2i(360, 700)

var speed := 0.0
var street := ""
var _due := 0.0


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0 or not plan:
		return
	_due = 1.0 / 20.0
	var best := INF
	if Engine.get_process_frames() % 4 == 0:
		for item: Array in _roads():
			var line: PackedVector2Array = item[1]
			for i in range(1, line.size()):
				var away: float = Geometry2D.get_closest_point_to_segment(at, line[i - 1], line[i]).distance_to(at) - item[0].half
				if away < best:
					best = away
					street = item[0].name
	queue_redraw()


func _draw() -> void:
	if not plan:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.030, 0.036, 0.048))
	var zoom := lerpf(1.45, 0.95, clampf(speed / 26.0, 0.0, 1.0))
	# Heading up, with the car in the lower part of the screen.
	draw_set_transform(Vector2(180, 440) - (at * zoom).rotated(-facing.angle() - PI / 2), -facing.angle() - PI / 2, Vector2.ONE * zoom)
	paint_roads(1.15)
	paint_route(8.0, Look.LAMP)
	for other: Vector2 in others:
		draw_circle(other, 7.0, Look.RED)
	paint_car(at, facing, 15.0, Color(0.75, 0.92, 1.0))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 360, 44), Color(0, 0, 0, 0.75))
	var font := Look.face()
	draw_string(font, Vector2(18, 32), "03:47", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.PALE)
	draw_string(font, Vector2(236, 32), "−14°  17%", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.PALE)
	draw_rect(Rect2(0, 566, 360, 134), Color(0.055, 0.066, 0.086))
	draw_string(font, Vector2(18, 604), street, HORIZONTAL_ALIGNMENT_LEFT, 330, 27, Look.PALE)
	draw_string(Look.face(true), Vector2(18, 680), "%d" % roundi(speed * 3.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 74, Look.RED if speed > 22.5 else Look.PALE)
	draw_string(font, Vector2(128, 678), "км/ч", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.DIM)
	draw_arc(Vector2(306, 652), 29, 0, TAU, 40, Color(0.9, 0.1, 0.08), 7.0, true) # the limit nobody keeps
	draw_string(Look.face(true), Vector2(276, 667), "60", HORIZONTAL_ALIGNMENT_CENTER, 60, 40, Look.PALE)
