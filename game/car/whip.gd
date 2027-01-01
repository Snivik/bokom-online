class_name Whip
extends RefCounted
## The long thin aerial on a wing: a rod that stands fast at its foot and swings at its tip. The wind bends it back and
## plucks at it, bends in the road throw it to the outside, and a hole in the road makes it nod for a while.
## Only the tip is worked out here, in the car's own axes: X to the right, Y to the back. car_skin.gdshader bends the rod.

const BEAT := 20.0 # radians a second: a metre of thin steel swings three times a second
const FADES := 2.2 # and takes a good two seconds to come to rest
const WIND := 0.00013 # metres that the tip is bent back for every (m/s)²
const GUSTS := 0.55 # share of that by which it is plucked about
const MOST := 0.34 # metres: past that the rod is stiffer than anything that pulls at it

var tip := Vector2.ZERO
var going := Vector2.ZERO
var _was := Vector2.ZERO
var _time := randf() * 100.0


## `push` is the pull felt in the car, to the right and to the back, in m/s². `drop` is a wheel falling into a hole.
func tick(delta: float, push: Vector2, speed: float, drop := 0.0) -> void:
	var left := minf(delta, 0.1)
	going += Vector2(randf_range(-0.5, 0.5), 1.0) * drop * 1.6
	while left > 0.0:
		var dt := minf(left, 0.012) # it swings too fast for the steps of a slow picture
		left -= dt
		_time += dt
		var wind := WIND * speed * absf(speed)
		var pluck := Vector2(sin(_time * 21.3) + sin(_time * 13.1 + 1.0), sin(_time * 18.7 + 2.0) + 0.7 * sin(_time * 7.9)) * 0.5
		pluck *= 0.5 + 0.5 * sin(_time * 0.83) * sin(_time * 1.9 + 0.6) # gusts come and go
		var rests := Vector2(0.0, wind) + pluck * GUSTS * absf(wind) * Vector2(0.45, 0.35) + push * 1.5 / (BEAT * BEAT)
		going += ((rests - tip) * BEAT * BEAT - going * FADES) * dt
		tip += going * dt
	if tip.length() > MOST:
		tip = tip.limit_length(MOST)
		going *= 0.5


## Show it on the part of the car that the rod belongs to.
func bend(body: GeometryInstance3D) -> void:
	if tip.distance_squared_to(_was) > 1e-7:
		_was = tip
		body.set_instance_shader_parameter("own_whip", tip)
