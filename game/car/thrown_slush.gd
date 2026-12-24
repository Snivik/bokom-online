class_name ThrownSlush
extends RefCounted
## Slush on one window: lumps and sprays of specks, never the same twice. It
## stays until a blade passes, melts on warm glass, and slides down slowly.
## Places are in metres on the glass, as the windscreen shader counts them.

const MOST := 32 # the shader has the same number

var at := PackedVector4Array() # where (x, y), how big, when it landed
var how := PackedVector4Array() # which way it was flung (length is the stretch), how much is left, shape: above 0 a lump, below 0 specks


## `half` is half the width and the full height of the window. `side` is -1 if it
## came from the left, 1 from the right, 0 from straight ahead. Returns how much
## really hit, because most of it misses.
func throw(now: float, size: float, side: float, half: Vector2) -> float:
	var luck := randf()
	var mass := size * lerpf(0.45, 1.5, luck * luck)
	var middle := Vector2(half.x * (side * randf_range(0.05, 1.0) if side else randf_range(-0.8, 0.8)), half.y * randf_range(0.20, 0.80))
	var heading := Vector2(-side * randf_range(0.4, 1.4) + randf_range(-0.4, 0.4), randf_range(0.1, 1.1)).normalized()
	for i in 1 + int(mass * randf_range(1.0, 3.5)):
		_land(now, middle + _scatter(half * Vector2(0.28, 0.25)), heading, randf_range(0.05, 0.11) + 0.12 * mass * randf(), randf_range(1.0, 1.9), -randf_range(0.1, 9.0))
	for i in int(2.0 + mass * randf_range(4.0, 15.0)):
		var big := randf()
		_land(now, middle + heading * randf_range(-0.06, 0.22) + _scatter(half * Vector2(0.20, 0.16)), heading, 0.016 + 0.085 * sqrt(mass) * pow(big, 1.7), randf_range(1.0, 2.2), randf_range(0.1, 9.0))
	return mass


func _scatter(wide: Vector2) -> Vector2:
	return Vector2(randfn(0.0, wide.x), randfn(0.0, wide.y))


func _land(now: float, place: Vector2, heading: Vector2, radius: float, stretch: float, shape: float) -> void:
	var fling := heading.rotated(randfn(0.0, 0.35)) * stretch
	var place_is := Vector4(place.x, place.y, radius, now)
	var how_is := Vector4(fling.x, fling.y, randf_range(0.7, 1.0), shape)
	if at.size() < MOST:
		at.append(place_is)
		how.append(how_is)
		return
	var least := 0 # full: the most melted one makes room
	for i in MOST:
		if how[i].z * at[i].z < how[least].z * at[least].z:
			least = i
	at[least] = place_is
	how[least] = how_is


## `heat` is how warm the glass is, 0 to 1.
func tick(dt: float, heat: float) -> void:
	for i in range(at.size() - 1, -1, -1):
		var h := how[i]
		h.z -= dt * lerpf(0.030, 0.17, heat) * (1.0 if h.w > 0.0 else 1.6)
		if h.z < 0.04:
			at.remove_at(i)
			how.remove_at(i)
			continue
		how[i] = h
		if h.w > 0.0: # lumps are heavy enough to slide
			var a := at[i]
			a.y -= dt * (0.002 + 0.016 * heat) * (0.5 + fmod(h.w, 1.0)) * clampf(a.z / 0.03, 0.3, 1.5)
			at[i] = a
