class_name Charm
extends Node3D
## The toy on the mirror of somebody else's car, swinging on its thread. Your own is in Trinkets.

const SEEN := 35.0 # metres: further away it is a dot
const BEAT := 9.0 # radians a second, as a thread of twelve centimetres swings

var toy := ""
var _lies := Vector2.ZERO # radians, to the right and to the back
var _going := Vector2.ZERO


## None if there is no such toy.
func hang(which: Variant) -> void:
	which = Trinkets.known(which)
	if which == toy:
		return
	toy = which
	Trinkets.empty(self)
	if toy.is_empty():
		return
	var it := Trinkets.thing("toy_" + toy, self)
	it.layers = 1
	it.visibility_range_end = SEEN
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `push` as in Whip.
func tick(delta: float, push: Vector2) -> void:
	delta = minf(delta, 0.05)
	_going += ((push / 9.81 - _lies) * BEAT * BEAT - _going * 1.3) * delta
	_lies = (_lies + _going * delta).limit_length(0.9)
	rotation = Vector3(-_lies.y, 0.0, _lies.x)
