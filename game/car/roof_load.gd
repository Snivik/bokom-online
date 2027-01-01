class_name RoofLoad
extends RefCounted
## What is tied to the roof of a car: how it is thrown about, how it trembles, and how its snow goes and comes back. It knows one
## spring for all of it; which twig or glass ball swings how far and when stands in the model, and shaders/fir_load.gdshaderinc does it.
## Everybody's computer works this out from how the car moves, so nothing of it goes over the network.

const BEAT := 10.0 # radians a second
const FADES := 3.0
const WIND := 0.00070 # how far it lies back for every (m/s)², where 1 is as far as a twig goes
const SLIPS := 5.0 # m/s²: what pulls harder than this takes snow along
const KNOCK := 2.0 # metres per second: and so does a knock that is harder than this
const SNOWS := 300.0 # seconds until a bare load is white again
const MOST := 1.3

var swing := Vector2.ZERO # to the right and to the back
var going := Vector2.ZERO
var shiver := 0.0
var kept := 1.0 # of its snow
var fell := 0.0 # how much of it came down since somebody last asked, see `take`
var ahead := 0.0 # and which way that flew: 1 over the bonnet, -1 over the boot
var _kick := 0.0
var _parts: Array[MeshInstance3D] = []


func _init(parts: Array[MeshInstance3D]) -> void:
	_parts = parts


## `push` is the pull felt in the car, to the right and to the back, in m/s², as for Whip. `drop` is a wheel falling into a hole,
## `knock` a hit, in metres per second.
func tick(delta: float, push: Vector2, speed: float, drop := 0.0, knock := 0.0) -> void:
	if knock > 1.0:
		going += push.limit_length(1.0) * minf(knock, 8.0) * 0.8
	_kick = minf(_kick + drop * 0.9 + maxf(knock - 1.0, 0.0) * 0.20, 1.4)
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 0.02)
		left -= dt
		var rests := push * 0.085 + Vector2(0.0, WIND * speed * absf(speed))
		going += ((rests - swing) * BEAT * BEAT - going * FADES) * dt
		swing += going * dt
	swing = swing.limit_length(MOST)
	_kick *= exp(-delta * 3.5)
	shiver = 0.9 * pow(clampf(absf(speed) / 32.0, 0.0, 1.0), 1.4) + _kick
	var loses := maxf(push.length() - SLIPS, 0.0) * 0.16 * delta + maxf(knock - KNOCK, 0.0) * 0.08
	loses = minf(loses, kept)
	if loses > 0.0:
		fell += loses
		ahead = -signf(push.y) if absf(push.y) > absf(push.x) * 0.5 else 0.0
	kept = minf(kept - loses + delta / SNOWS, 1.0)


## How much snow came down since the last time, once it is enough to be seen, and 0 before.
func take() -> float:
	if fell < 0.06:
		return 0.0
	var much := fell
	fell = 0.0
	return much


func show() -> void:
	for part in _parts:
		part.set_instance_shader_parameter("own_swing", Vector3(swing.x, swing.y, shiver))
		part.set_instance_shader_parameter("own_kept", kept)
