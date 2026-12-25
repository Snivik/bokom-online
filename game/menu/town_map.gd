class_name TownMap
extends Control
## The town drawn from above, for the map on the M key and the phone in the car.

const COLOURS := [Color(0.46, 0.44, 0.40), Color(0.30, 0.33, 0.38), Color(0.24, 0.31, 0.27), Color(0.21, 0.29, 0.34), Color(0.31, 0.26, 0.31)]

var plan: TownPlan
var at := Vector2.ZERO
var facing := Vector2.UP
var others: Array = []
var route: Track
var _lines := []


func _roads() -> Array:
	if _lines.is_empty() and plan:
		for road in plan.roads:
			var line := PackedVector2Array()
			for i in range(0, road.track.points.size(), 4):
				line.append(road.track.points[i])
			line.append(road.track.points[-1])
			_lines.append([road, line])
	return _lines


## Draws in metres; set the transform first.
func paint_roads(thicker := 1.0) -> void:
	for lot: Array in TownPlan.LOTS:
		draw_rect(Rect2(lot[0] - lot[1], lot[1] * 2.0), COLOURS[1] * Color(0.8, 0.8, 0.8))
	for pass_by in 2:
		for item: Array in _roads():
			var road: TownPlan.Road = item[0]
			if (road.kind == TownPlan.AVENUE) == (pass_by == 1):
				draw_polyline(item[1], COLOURS[road.kind], road.half * 2.0 * thicker)
	for island: Array in TownPlan.ISLANDS:
		draw_circle(island[0], island[1], Look.NIGHT)


func paint_route(width: float, colour := Look.LAMP) -> void:
	if route:
		var line := PackedVector2Array()
		for i in range(0, route.points.size(), 3):
			line.append(route.points[i])
		line.append(route.points[-1])
		draw_polyline(line, colour, width)


func paint_car(where: Vector2, forward: Vector2, size: float, colour: Color) -> void:
	var r := Track.right_of(forward)
	draw_colored_polygon(PackedVector2Array([where + forward * size, where + r * size * 0.65 - forward * size * 0.7, where - forward * size * 0.35, where - r * size * 0.65 - forward * size * 0.7]), colour)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not plan:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.NIGHT, 0.93))
	var fit := minf(size.x, size.y) / 1960.0
	var middle := size * 0.5 - Vector2(0, 20) * fit
	draw_set_transform(middle, 0.0, Vector2.ONE * fit)
	paint_roads(1.7)
	paint_route(16.0)
	for other: Vector2 in others:
		draw_circle(other, 13.0, Look.RED)
	paint_car(at, facing, 34.0, Look.PALE)
	draw_set_transform(Vector2.ZERO)
	for place: Array in [["Ёлка · New Year tree", Vector2(140, -80)], ["Универсам · drift contest", Vector2(-200, 45)], ["Гаражи · garages", Vector2(265, 300)], ["СНТ «Берёзка» · dachas", Vector2(-640, 330)],
			["Котельная · boiler house", Vector2(170, 690)], ["Объездная дорога", Vector2(-250, -800)], ["пр. Космонавтов", Vector2(610, -30)], ["ул. Победы", Vector2(80, -390)], ["Молодёжная ул.", Vector2(-230, -290)], ["Школьная ул.", Vector2(520, -390)], ["ул. Гагарина", Vector2(-520, -400)]]:
		Look.write(self, middle + place[1] * fit, place[0], int(clampf(24.0 * fit * 1.7, 11.0, 24.0)), Look.DIM, 0.5)
