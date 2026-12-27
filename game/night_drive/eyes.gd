class_name Eyes
extends RefCounted
## The driver's eyes when headlights shine into them: they shut down, and open up again slowly. That makes
## the whole picture darker, so it has to come and go gently and seldom, or everything seems to flicker.

const SHUT := 0.4 # share of the light that a car right before you takes away
const SHUTS := 4.0 # how fast, per second
const OPENS := 1.2
const FORGETS := 0.5 # per second. The next car of a line comes before this is over, so that a line is one long dazzle.

var dazzled := 0.0 # 0 to 1
var _glare := 0.0


## `blinded` is how strongly lamps shine into them just now, 0 to 1.
func look(blinded: float, dt: float) -> void:
	_glare = maxf(blinded, _glare - FORGETS * dt)
	dazzled = lerpf(dazzled, _glare, 1.0 - exp(-dt * (SHUTS if _glare > dazzled else OPENS)))


## Which share of the light they let in.
func open() -> float:
	return 1.0 - SHUT * dazzled
