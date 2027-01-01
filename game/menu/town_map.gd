class_name TownMap
extends Control
## The town drawn from above, for the big map and the phone in the car.

const BIG := Color(0.46, 0.44, 0.40)
const SMALL := Color(0.30, 0.33, 0.38)
const SIGN := Color(0.25, 0.48, 0.86) # the blue of a road sign
const COLOURS := {"lane": Color(0.24, 0.31, 0.27), "yard": Color(0.23, 0.25, 0.28), "forest": Color(0.21, 0.29, 0.34), "alley": Color(0.31, 0.26, 0.31)}

var plan: TownPlan
var at := Vector2.ZERO
var facing := Vector2.UP
var others: Array = []
var named: Array = [] # [place, name] of other players
var meets: Array = [] # where there is something to drive: [place, name, a few words, whether somebody waits or races there, its kind]
var highways: Highways # that lead out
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


## A sign for each kind: a fire for a race, a watch for a stage, the tracks of a slide, and a bubble where somebody asks for something.
func paint_meets(size_: float) -> void:
	for one: Array in meets:
		var p: Vector2 = one[0]
		draw_set_transform_matrix(_upright(p))
		draw_circle(Vector2.ZERO, size_ * 1.25, Color(Look.NIGHT, 0.85))
		var colour := Look.LAMP if one[3] else Color(0.86, 0.36, 0.10)
		match one[4]:
			"rally":
				draw_arc(Vector2(0, size_ * 0.12), size_ * 0.66, 0.0, TAU, 28, colour, size_ * 0.20, true)
				draw_line(Vector2(0, size_ * 0.12), Vector2(size_ * 0.26, -size_ * 0.20), colour, size_ * 0.16)
				draw_line(Vector2(0, -size_ * 0.60), Vector2(0, -size_ * 0.95), colour, size_ * 0.26)
				continue
			"drift":
				for side: float in [-0.24, 0.24]:
					var track := PackedVector2Array()
					for k in 15:
						var t := k / 14.0 * 2.0 - 1.0
						track.append(Vector2(sin(t * 2.6) * 0.42 + side, t * 0.82) * size_)
					draw_polyline(track, colour, size_ * 0.20, true)
				continue
			"errand":
				draw_circle(Vector2(0, -size_ * 0.12), size_ * 0.72, colour)
				draw_colored_polygon(PackedVector2Array([Vector2(-0.50, 0.28) * size_, Vector2(0.05, 0.52) * size_, Vector2(-0.58, 0.92) * size_]), colour)
				for x: float in [-0.32, 0.0, 0.32]:
					draw_circle(Vector2(x, -0.12) * size_, size_ * 0.11, Look.NIGHT)
				continue
		var flame := PackedVector2Array()
		for k in 17: # a drop, wide below and pointed above
			var a := k / 16.0 * TAU
			flame.append(Vector2(sin(a) * size_ * 0.62 * (1.0 - 0.45 * maxf(cos(a), 0.0)), -cos(a) * size_ * (1.0 if cos(a) > 0.0 else 0.72)))
		draw_colored_polygon(flame, colour)
	draw_set_transform_matrix(_as_it_was)


## An arrow where a road leads out.
func paint_exits(size_: float) -> void:
	for way in highways.all if highways else []:
		draw_set_transform_matrix(_as_it_was)
		var r := Track.right_of(way.out)
		draw_colored_polygon(PackedVector2Array([way.at + way.out * size_ * 2.2, way.at + r * size_ - way.out * size_ * 0.2, way.at - r * size_ - way.out * size_ * 0.2]), SIGN)


var _as_it_was := Transform2D.IDENTITY # how the map is turned and scaled now


## The same scale around a place, but never upside down.
func _upright(p: Vector2) -> Transform2D:
	return Transform2D(0.0, _as_it_was.get_scale(), 0.0, _as_it_was * p)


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
	_as_it_was = Transform2D(0.0, Vector2.ONE * fit, 0.0, middle)
	paint_roads(1.7)
	paint_route(16.0)
	paint_exits(maxf(22.0, 7.0 / fit))
	paint_meets(maxf(17.0, 8.0 / fit)) # seen on a map of many kilometres as well
	for other: Vector2 in others:
		draw_circle(other, 13.0, Look.RED)
	paint_car(at, facing, 34.0, Look.PALE)
	draw_set_transform(Vector2.ZERO)
	for label: Dictionary in plan.map.data.get("labels", []):
		Look.write(self, middle + GameMap.spot(label.at) * fit, label.text, int(clampf(24.0 * fit * 1.7, 11.0, 24.0)), Look.DIM, 0.5)
	for way in highways.all if highways else []:
		if way.board:
			var to: Vector2 = middle + way.at * fit + way.out * (22.0 + 44.0 * absf(way.out.x) + maxf(48.0 * fit, 15.0))
			Look.write(self, Vector2(clampf(to.x, 90.0, size.x - 90.0), clampf(to.y + 5.0, 22.0, size.y - 30.0)), str(way.board[-1]).trim_prefix("↑ "), 17, SIGN.lightened(0.35), 0.5)
	for one: Array in meets:
		var spot: Vector2 = middle + (one[0] as Vector2) * fit
		Look.write(self, spot + Vector2(0, 32), one[1], 22, Look.LAMP, 0.5)
		if one[2]:
			Look.write(self, spot + Vector2(0, 54), one[2], 18, Look.PALE, 0.5)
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
