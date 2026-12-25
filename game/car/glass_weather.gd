class_name GlassWeather
extends RefCounted
## What the weather and the heater do to the windows. Only numbers, no pictures,
## so it can be tested and later run on a server.
##
## No setting is right for long, so the driver keeps switching:
## - Off dries the fog in seconds, but the glass freezes over quickly.
## - Low slowly thaws the windscreen and slowly fogs it. It never thaws the side
##   windows, and at speed the wind takes its heat and it stops helping.
## - High thaws everything, and soon fogs everything.
## At speed, ice grows where no blade reaches even on high. Only standing still
## with the heater on clears it.

const HOT := 0.80 # a "perfect moment" is glass about this warm
enum { OFF, LOW, HIGH }
const WARMTH := [0.0, 0.55, 1.0] # how warm each setting can make the glass
const FOGGING := [-0.085, 0.0060, 0.0210] # a second, once the glass is warm
const PACE := 1.7 # speeds up everything on the glass alike, so the balance between settings stays
const MELTS := 0.37 # warmer glass thaws, colder glass freezes
const SIDE_SHARE := 0.66 # how much of the heat reaches the side windows; too little on low

var heater := HIGH
var engine_heat := 0.0 # 0 is -14 degrees, 1 is up to temperature
var glass_heat := 0.0
var ice_wiped := 0.80 # under the wipers
var ice_edge := 1.0 # around them
var ice_side := 0.95 # side windows
var fog := 0.0 # on the inside


## Some fixed states, for pictures and tests.
func set_state(state: String) -> void:
	engine_heat = 0.0 if state == "frozen" else 1.0
	glass_heat = 0.0 if state == "frozen" else HOT
	heater = OFF if state == "refreezing" else HIGH
	ice_wiped = {"frozen": 0.80, "melting": 0.40, "refreezing": 0.45}.get(state, 0.0)
	ice_edge = {"frozen": 1.0, "melting": 0.75, "highway": 0.85, "refreezing": 0.70, "foggy": 0.25}.get(state, 0.12)
	ice_side = {"frozen": 0.95, "melting": 0.65, "highway": 0.45, "refreezing": 0.55, "foggy": 0.15}.get(state, 0.08)
	fog = {"foggy": 0.85, "highway": 0.15}.get(state, 0.0)


## The start of an event: the engine is up to temperature and the glass scraped clean.
func get_warm() -> void:
	engine_heat = 1.0
	glass_heat = maxf(glass_heat, 0.5)
	ice_wiped = minf(ice_wiped, 0.0)
	ice_edge = minf(ice_edge, 0.45)
	ice_side = minf(ice_side, 0.25)
	fog = minf(fog, 0.1)


## The switch goes off, low, high and round again.
func next_heater() -> void:
	heater = (heater + 1) % WARMTH.size()


## `wiping` is how well the blades keep falling snow off, 0 to 1.
func tick(dt: float, speed: float, wiping := 0.75) -> void:
	dt *= PACE
	engine_heat = move_toward(engine_heat, 1.0, dt / 50.0)
	var warm: float = engine_heat * WARMTH[heater]
	glass_heat += (warm - glass_heat) * (1.0 - exp(-dt / (8.0 if warm > glass_heat else 5.0)))
	var fast := clampf(speed / 14.0, 0.0, 1.7)
	var landing := 0.014 * fast * fast
	# Wind over the glass carries the heat away.
	var front := glass_heat * (1.0 - 0.45 * clampf(speed / 28.0, 0.0, 1.0))
	var side := front * SIDE_SHARE
	ice_wiped += (0.8 * _freezing(front) * (1.0 - 0.3 * wiping) + landing * (1.0 - 0.85 * wiping) - 0.073 * _thawing(front)) * dt
	ice_edge += (0.8 * _freezing(front) + landing + 0.003 - 0.055 * _thawing(front)) * dt
	ice_side += (_freezing(side) + landing * 0.3 - 0.075 * _thawing(side)) * dt
	ice_wiped = clampf(ice_wiped, 0.0, lerpf(1.0, 0.85, wiping))
	ice_edge = clampf(ice_edge, 0.0, 1.0)
	ice_side = clampf(ice_side, 0.0, 0.95)
	# Breath and wet boots: melted snow ends up on the inside of the glass.
	var steam: float = FOGGING[heater]
	if steam > 0.0:
		steam *= smoothstep(0.25, 0.50, glass_heat) * (1.0 - smoothstep(0.10, 0.45, ice_wiped))
	fog = clampf(fog + steam * dt, 0.0, 1.0)


func _freezing(heat: float) -> float:
	return 0.13 * maxf(MELTS - heat, 0.0)


func _thawing(heat: float) -> float:
	return sqrt(maxf(heat - MELTS, 0.0))


## Slush thrown over the car. Some of it freezes on where no blade reaches.
func splash(size: float, side: float) -> void:
	ice_edge = minf(ice_edge + size * 0.06, 1.0)
	if side < 0.0:
		ice_side = minf(ice_side + size * 0.06, 0.95)
