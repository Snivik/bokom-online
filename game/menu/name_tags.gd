class_name NameTags
extends RefCounted
## Names above the cars of friends and street racers. They fade with the distance, when a house comes between, and
## while it counts down to a start: there everybody stands close together, right behind the numbers.

const FAR := 180.0
const FADES := 4.0 # of the full strength in a second

var _clear := {} # car -> how clearly its name stands there now, 0 to 1


## `all`: [car, node, name, colour, a few small words under it] of everybody who has a name.
func show(all: Array, hud: Hud, cover: Cover, camera: Camera3D, delta: float) -> void:
	hud.tags.clear()
	hud.map.named.clear()
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var was := _clear
	_clear = {}
	for one: Array in all:
		var there: Vector2 = one[0].at()
		hud.map.named.append([there, one[2]])
		var far := there.distance_to(eye)
		if far > FAR or far < 3.0:
			continue
		var clear := move_toward(was.get(one[0], 0.0), 0.0 if hud.big or cover.hides(there, eye) else 1.0, delta * FADES)
		_clear[one[0]] = clear
		var over: Vector3 = one[1].global_position + Vector3(0, 1.95, 0)
		if clear > 0.0 and not camera.is_position_behind(over):
			hud.tags.append([camera.unproject_position(over), one[2], clear * clampf(1.6 - far / 120.0, 0.1, 0.9), one[3], one[4]])
