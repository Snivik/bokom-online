class_name Cover
extends RefCounted
## Which places houses hide from each other, seen from the street. Flat and
## coarse: a grid of cells that are inside a house of two storeys or more.

const CELL := 4.0

var _corner := Vector2.ZERO
var _wide := 0
var _tall := 0
var _full := PackedByteArray()


func _init(size: Vector2, centre := Vector2.ZERO) -> void:
	_corner = centre - size * 0.5
	_wide = ceili(size.x / CELL)
	_tall = ceili(size.y / CELL)
	_full.resize(_wide * _tall)


func add(ring: PackedVector2Array) -> void:
	if ring.size() < 3:
		return
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var from := Vector2i(((box.position - _corner) / CELL).floor()).clampi(0, 1 << 20)
	var to := Vector2i(((box.end - _corner) / CELL).floor()).min(Vector2i(_wide - 1, _tall - 1))
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			if Geometry2D.is_point_in_polygon(_corner + (Vector2(x, y) + Vector2.ONE * 0.5) * CELL, ring):
				_full[y * _wide + x] = 1


func _is_cut(a: Vector2, b: Vector2) -> bool:
	var far := a.distance_to(b)
	var by := (b - a) / far * CELL * 0.8
	var p := a - _corner
	var inside := 0
	for i in int(far / (CELL * 0.8)):
		p += by
		var x := int(p.x / CELL)
		var y := int(p.y / CELL)
		if x < 0 or y < 0 or x >= _wide or y >= _tall or not _full[y * _wide + x]:
			inside = 0
			continue
		inside += 1
		if inside > 1: # a corner that is only touched hides nothing
			return true
	return false


## Is a car at `there` out of sight from `eye`, its lamps too?
func hides(there: Vector2, eye: Vector2) -> bool:
	if there.distance_squared_to(eye) < 100.0:
		return false
	var aside := (there - eye).normalized().orthogonal() * 3.0
	return _is_cut(eye, there + aside) and _is_cut(eye, there - aside)
