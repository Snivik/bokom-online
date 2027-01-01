class_name WorldSection
extends Node2D
## One map on the world map, drawn in its own metres: its roads, and a light for every lamp.

const WARM := Color(1.0, 0.56, 0.20)
const COLD := Color(0.62, 0.80, 1.0)
const ROAD := Color(0.34, 0.29, 0.24)

var id := ""
var about := {} # what map.json says
var at := Vector2.ZERO # the middle of it on the world map
var wide := 0.1 # of the world map's units to a metre
var middle := Vector2.ZERO # in metres
var box := Rect2() # in metres
var players := 0
var open := true # can one go there?
var start := Vector2.ZERO
var fires := PackedVector2Array() # where races gather
var bright := 0.0 # 0 to 1, as chosen
var _roads: Array = [] # [half width, points]
var _lamps: Array[MultiMeshInstance2D] = []
var _drawn_at := 0.0 # pixels to a metre, when the roads were last drawn


func _init(map_id: String) -> void:
	id = map_id
	about = GameMap.about(id)
	start = GameMap.spot(about.start.at)
	for one: Dictionary in about.meets:
		fires.append(GameMap.spot(one.at))
	for line: Array in about.overview.get("roads", []):
		_roads.append([float(line[0]), GameMap.line(line.slice(1))])
	var first := true
	for road: Array in _roads:
		for p: Vector2 in road[1]:
			box = Rect2(p, Vector2.ZERO) if first else box.expand(p)
			first = false
	middle = box.get_center()
	_light("warm", WARM)
	_light("cold", COLD)


func _light(which: String, colour: Color) -> void:
	var places := GameMap.line(about.overview.get("lamps", {}).get(which, []))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.mesh = quad
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform_2d(i, Transform2D(0.0, places[i]))
	var node := MultiMeshInstance2D.new()
	node.multimesh = many
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/city_lamp.gdshader")
	look.set_shader_parameter("colour", colour)
	node.material = look
	add_child(node)
	_lamps.append(node)


## Where a place of this map lies on the world map.
func on_world(metres: Vector2) -> Vector2:
	return at + (metres - middle) * wide


func world_box() -> Rect2:
	return Rect2(on_world(box.position), box.size * wide)


## Show it under `view`, which turns places on the world map into pixels.
func put(view: Transform2D) -> void:
	var metre := view.get_scale().x * wide
	transform = Transform2D(0.0, Vector2.ONE * metre, 0.0, view * on_world(Vector2.ZERO))
	for one in _lamps:
		var look: ShaderMaterial = one.material
		look.set_shader_parameter("metre", metre)
		look.set_shader_parameter("bright", (0.5 + 0.8 * bright) * (1.0 if open else 0.3))
	if absf(metre / maxf(_drawn_at, 1e-6) - 1.0) > 0.02:
		_drawn_at = metre
		queue_redraw()
	modulate = Color.WHITE if open else Color(1, 1, 1, 0.4)


func _draw() -> void:
	var near := smoothstep(0.15, 1.2, _drawn_at)
	for road: Array in _roads:
		var big: bool = road[0] > 5.0
		draw_polyline(road[1], Color(ROAD * (1.0 if big else 0.75) * lerpf(1.0, 0.42, near), 1.0), maxf(road[0] * 2.0, (2.2 if big else 1.3) / _drawn_at))
