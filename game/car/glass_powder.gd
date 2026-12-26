class_name GlassPowder
extends RefCounted
## Fine dry snow on the windows, from driving in somebody's wake. Unlike slush it
## builds up evenly, and one pass of a blade takes nearly all of it. The wind
## blows it off as well, so it never stays for long. Only numbers, no pictures.

const LANDS := 0.80 # how fast it covers the glass, a second in the thickest cloud
const LEFT := 0.10 # share that stays behind a blade
const SIDES := 0.15 # share that reaches the side windows
const BLOWN := 0.010 # share the wind takes off a second, for each metre per second
const MELTS := 0.10 # share a second on hot glass

## For each angle of the wipers: how thick it is, from 0 to 1 for solid white,
## and the stroke that wiped it last, so no two strokes let the same grains land.
var wiped := PackedVector2Array()
var edge := 0.0 # where no blade reaches
var sides := [0.0, 0.0] # left and right windows


func _init() -> void:
	wiped.resize(Wipers.ANGLES)


## `arriving` and `side` come from Wake, `now` is the clock the blades were given.
func tick(dt: float, now: float, blades: Wipers, arriving: float, side: float, speed: float, heat: float) -> void:
	var lands := LANDS * arriving * dt
	var keeps := exp(-(0.04 + BLOWN * speed + MELTS * heat) * dt)
	edge = _settle(edge, lands, keeps)
	for i in 2:
		var facing := maxf(1.0 + side * (1.0 if i == 1 else -1.0), 0.2)
		sides[i] = _settle(sides[i], lands * SIDES * facing, keeps)
	var stroke := float(blades.strokes % 64)
	for i in wiped.size():
		var here := wiped[i]
		here.x = _settle(here.x, lands, keeps)
		if blades.crossed[i].x >= now - dt - 0.0005 and here.y != stroke:
			here = Vector2(here.x * LEFT, stroke)
		wiped[i] = here


## A whole load of snow comes over the bonnet at once, 0 to 1. The next stroke of the blades takes it.
func bury(much: float) -> void:
	for i in wiped.size():
		wiped[i] = Vector2(maxf(wiped[i].x, much * randf_range(0.8, 1.0)), -1.0)
	edge = maxf(edge, much)


## The more there is, the less room for more.
func _settle(thick: float, lands: float, keeps: float) -> float:
	return (thick + (1.0 - thick) * minf(lands, 1.0)) * keeps


## Average over what the driver looks through.
func in_view() -> float:
	var sum := 0.0
	for here in wiped:
		sum += here.x
	return sum / wiped.size()
