class_name Navigator
extends TownMap
## The phone on the dashboard: a map that turns with the car, the way to go in
## an event, the street you are on, and the speed.

const PIXELS := Vector2i(360, 700)

var speed := 0.0
var street := ""
var outside := -14.0 # °C
var level := 0 # of the car, where roads run above each other
var _due := 0.0
var _look_up := 0.0


func _process(delta: float) -> void:
	_due -= delta
	_look_up -= delta
	if _due > 0.0 or not plan:
		return
	_due = 1.0 / 20.0
	if _look_up <= 0.0:
		_look_up = 0.25
		street = street_at(at, facing, level, street)
	queue_redraw()


## The street you are on: the nearest one that runs your way, on your level.
func street_at(p: Vector2, forward: Vector2, on_level: int, otherwise := "") -> String:
	var best := 30.0
	var found := otherwise
	for item: Array in _roads():
		var road: TownPlan.Road = item[0]
		var line: PackedVector2Array = item[1]
		if not road.name and not road.called or not (item[2] as Rect2).has_point(p):
			continue
		for i in range(1, line.size()):
			var away := maxf(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i]).distance_to(p) - road.half, -2.0)
			if away >= best:
				continue
			away += (1.0 - absf(line[i - 1].direction_to(line[i]).dot(forward))) * 8.0
			if away < best:
				var u := road.track.locate(p).x
				if road.is_low(u) == (on_level > 0) and road.name_at(u):
					best = away
					found = road.name_at(u)
	return found


func _draw() -> void:
	if not plan:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.030, 0.036, 0.048))
	var zoom := lerpf(1.45, 0.95, clampf(speed / 26.0, 0.0, 1.0))
	# Heading up, with the car in the lower part of the screen.
	_as_it_was = Transform2D(-facing.angle() - PI / 2, Vector2.ONE * zoom, 0.0, Vector2(180, 440) - (at * zoom).rotated(-facing.angle() - PI / 2))
	draw_set_transform_matrix(_as_it_was)
	paint_roads(1.15)
	paint_route(8.0, Look.LAMP)
	paint_meets(16.0)
	for other: Vector2 in others:
		draw_circle(other, 7.0, Look.RED)
	paint_car(at, facing, 15.0, Color(0.75, 0.92, 1.0))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 360, 44), Color(0, 0, 0, 0.75))
	var font := Look.face()
	draw_string(font, Vector2(18, 32), "03:47", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.PALE)
	draw_string(font, Vector2(236, 32), ("%d°  17%%" % roundi(outside)).replace("-", "−"), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.PALE)
	draw_rect(Rect2(0, 566, 360, 134), Color(0.055, 0.066, 0.086))
	draw_string(font, Vector2(18, 604), street, HORIZONTAL_ALIGNMENT_LEFT, 330, 27, Look.PALE)
	draw_string(Look.face(true), Vector2(18, 680), "%d" % roundi(speed * 3.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 74, Look.RED if speed > 22.5 else Look.PALE)
	draw_string(font, Vector2(128, 678), "км/ч", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Look.DIM)
	draw_arc(Vector2(306, 652), 29, 0, TAU, 40, Color(0.9, 0.1, 0.08), 7.0, true) # the limit nobody keeps
	draw_string(Look.face(true), Vector2(276, 667), "60", HORIZONTAL_ALIGNMENT_CENTER, 60, 40, Look.PALE)
