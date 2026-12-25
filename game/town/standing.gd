class_name Standing
## A parked car, a piece of wall, a post. It can be run into like the others, but it is frozen to the ground.

const MASS := 9000.0
const INERTIA := 16000.0
const CELL := 8.0

var half: Vector2 # long, wide
var _at: Vector2
var _forward: Vector2


func _init(where: Vector2, along: Vector2, size: Vector2) -> void:
	_at = where
	_forward = along
	half = size


func at() -> Vector2:
	return _at


func forward() -> Vector2:
	return _forward


func right() -> Vector2:
	return Vector2(-_forward.y, _forward.x)


func velocity_at(_arm: Vector2) -> Vector2:
	return Vector2.ZERO


func shift(_by: Vector2) -> void:
	pass


func shove(_impulse: Vector2, _arm: Vector2) -> void:
	pass


func struck(_speed: float) -> void:
	pass
