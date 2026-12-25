class_name TownMap
extends Control
## The town drawn from above, for the map on the M key and the phone in the car.

const BIG := Color(0.46, 0.44, 0.40)
const SMALL := Color(0.30, 0.33, 0.38)
const COLOURS := {"lane": Color(0.24, 0.31, 0.27), "yard": Color(0.23, 0.25, 0.28), "forest": Color(0.21, 0.29, 0.34), "alley": Color(0.31, 0.26, 0.31)}

var plan: TownPlan
var at := Vector2.ZERO
var facing := Vector2.UP
var others: Array = []
var named: Array = [] # [place, name] of other players
var route: Track
var _lines := []
var _bounds := Rect2()


func _roads() -> Array:
	if _lines.is_empty() and plan:
		for road in plan.roads:
			var line := PackedVector2Array()
			for i in range(0, road.track.points.size(), 4):
				line.append(road.track.points[i])
			line.append(road.track.points[-1])
			var box := Rect2(line[0], Vector2.ZERO)
			for p in line:
				box = box.expand(p)
			_lines.append([road, line, box.grow(road.half + 40.0)])
	return _lines


## Draws in metres; set the transform first.
func paint_roads(thicker := 1.0) -> void:
	for lot: Array in plan.lots:
		draw_rect(Rect2(lot[0] - lot[1], lot[1] * 2.0), SMALL * Color(0.8, 0.8, 0.8))
	for pass_by in 2:
		for item: Array in _roads():
			var road: TownPlan.Road = item[0]
			var big := road.half > 5.0
			if big == (pass_by == 1):
				draw_polyline(item[1], BIG if big else COLOURS.get(road.kind.name, SMALL), road.half * 2.0 * thicker)
	for island: Array in plan.islands:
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
	var shown := _shown()
	var fit := minf(size.x / shown.size.x, size.y / shown.size.y) * 0.94
	var middle := size * 0.5 - shown.get_center() * fit
	draw_set_transform(middle, 0.0, Vector2.ONE * fit)
	paint_roads(1.7)
	paint_route(16.0)
	for other: Vector2 in others:
		draw_circle(other, 13.0, Look.RED)
	paint_car(at, facing, 34.0, Look.PALE)
	draw_set_transform(Vector2.ZERO)
	for label: Dictionary in plan.map.data.get("labels", []):
		Look.write(self, middle + GameMap.spot(label.at) * fit, label.text, int(clampf(24.0 * fit * 1.7, 11.0, 24.0)), Look.DIM, 0.5)
	for one: Array in named:
		Look.write(self, middle + (one[0] as Vector2) * fit + Vector2(0, -12), one[1], 20, Look.LAMP, 0.5)
	if plan.map.data.get("credit", ""):
		Look.write(self, Vector2(size.x - 14.0, size.y - 12.0), plan.map.data.credit, 13, Look.DIM, 1.0)


## The part of the map that has roads.
func _shown() -> Rect2:
	if not _bounds.has_area():
		_bounds = Rect2(_roads()[0][1][0], Vector2.ZERO)
		for item: Array in _roads():
			for p: Vector2 in item[1]:
				_bounds = _bounds.expand(p)
		_bounds = _bounds.grow(40.0)
	return _bounds
