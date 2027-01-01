class_name GlassWeather
extends RefCounted
## What the weather, the heater and the wipers do to the windows. Only numbers, no
## pictures, so it can be tested and later run on a server.
##
## Every window is cut into tiles with a temperature of their own (see GlassPane).
## Six states follow from it: ice that no blade moves, slush they only smear, soft
## slush, snow that melts at once, water that runs off by itself, and hot glass
## that fogs up from the inside.
##
## The blowers under the windscreen fan out over the whole glass; the ones at the
## sides blow at the mirrors. Standing still their air gets everywhere. The faster
## you go, the shorter it reaches, and the wind takes its heat.

enum { OFF, LOW, HIGH }
const FRONT := Vector2(0.625, 0.469) # half the width of the windscreen, and its height, in metres
const BESIDE := Vector2(0.365, 0.385)
const HUBS := [Vector2(-0.46, -0.015), Vector2(0.04, -0.015)] # where the wipers turn
const BLADE := 0.445 # and how far they reach
const FAST := 28.0 # m/s: 100 km/h
const SPRAY := [Vector2(-0.38, 0.27), Vector2(-0.22, 0.31), Vector2(0.12, 0.31), Vector2(0.28, 0.27)] # where the washer hits
const STEP_MOST := 0.25

## The windows of the car. Other cars bring their own numbers: half the width and the height of the
## windscreen and of the side windows, where the wipers turn, how far they reach and swing.
var shape := {"front": FRONT, "beside": BESIDE, "hubs": HUBS, "blade": BLADE, "to": Wipers.TO}

var settings := GlassSettings.new()
var heater := HIGH
var engine_heat := 0.0 # 0 is as cold as outside, 1 is up to temperature
var cabin := -14.0 # the air inside, °C
var front: GlassPane
var left: GlassPane
var right: GlassPane
var squirting := 0.0 # the washer: 1 while it sprays

## Averages for the sounds, the gauges and the tests.
var fog: float:
	get: return front.mean(front.air, 1)
var glass_heat: float: # 0 frozen to 1 hot
	get: return heat_of(front)
var ice_wiped: float: # ice and slush the blades have to fight
	get: return clampf(front.mean(front.swept, 0, true) + 0.6 * front.mean(front.swept, 1, true) * float(front.mean(front.air, 0, true) < settings.value.warm_from), 0.0, 1.0)
var ice_edge: float: # what lies where no blade reaches
	get: return clampf(front.mean(front.still, 0) + front.mean(front.still, 1), 0.0, 1.0)
var ice_side: float:
	get: return clampf(left.mean(left.still, 0) + left.mean(left.still, 1), 0.0, 1.0)

var _parts := [] # [pane, first tile, last tile]: one of them is stepped each time
var _owed := PackedFloat32Array()
var _turn := 0


func _init(windows := {}) -> void:
	shape.merge(windows, true)
	var fans := []
	for way: float in [-1.0, 1.0]: # the driver's vent, and the passenger's mirrored
		for jet: Array in [[-0.44, -0.66, 0.24, 0.80], [-0.37, -0.50, 0.42, 0.85], [-0.28, -0.28, 0.42, 0.90], [-0.19, -0.05, 0.42, 0.85], [-0.10, 0.20, 0.36, 0.75]]:
			var from := Vector2(jet[0] * -way, 0.0)
			fans.append([from, Vector2(jet[1] * -way, jet[2]) - from, 0.26, jet[3]])
	front = GlassPane.new(Vector2i(26, 10), shape.front, fans)
	# From the corner at the mirror: along the sill, and up and back.
	var beside := [[Vector2(-0.38, 0.03), Vector2(1.0, 0.03), 0.20, 0.80], [Vector2(-0.38, 0.05), Vector2(1.0, 0.40), 0.24, 0.90], [Vector2(-0.38, 0.06), Vector2(1.0, 1.0), 0.26, 0.90]]
	front.meet_blades(shape.hubs, shape.blade, shape.to)
	left = GlassPane.new(Vector2i(10, 6), shape.beside, beside, 1.0, true)
	right = GlassPane.new(Vector2i(10, 6), shape.beside, beside, 1.0, true)
	var middle := front.across * front.up / 2
	_parts = [[front, 0, middle], [left, 0, 60], [front, middle, middle * 2], [right, 0, 60]]
	_owed.resize(_parts.size())
	set_state("frozen")
	heater = HIGH


func pane(which: int) -> GlassPane:
	return [front, left, right][which]


## How warm a window is, 0 to 1, for whatever melts on it.
func heat_of(window: GlassPane) -> float:
	return clampf((window.mean(window.air, 0) + 2.0) / 22.0, 0.0, 1.0)


## Some fixed states, for pictures and tests.
func set_state(state: String) -> void:
	var s := settings.value
	engine_heat = 0.0 if state == "frozen" else 1.0
	heater = OFF if state in ["refreezing", "off"] else (LOW if state == "low" else HIGH)
	cabin = {"frozen": s.outside, "refreezing": 2.0, "slush": -2.0, "melting": 8.0, "foggy": 34.0}.get(state, 18.0)
	#           temperature, ice, snow, water: under the blades, then where they do not reach
	var under: Array = {"frozen": [s.outside, 0.85, 0.35, 0.0], "melting": [2.0, 0.25, 0.35, 0.2], "slush": [-1.5, 0.12, 0.42, 0.1], "refreezing": [-5.0, 0.35, 0.30, 0.0], "highway": [8.0, 0.0, 0.02, 0.1], "foggy": [36.0, 0.0, 0.0, 0.05], "running": [22.0, 0.0, 0.0, 0.75]}.get(state, [12.0, 0.0, 0.0, 0.06])
	var around: Array = {"frozen": [1.0, 0.8, 0.0], "melting": [0.65, 0.5, 0.2], "slush": [0.45, 0.6, 0.0], "refreezing": [0.55, 0.6, 0.0], "highway": [0.35, 0.65, 0.0], "foggy": [0.0, 0.05, 0.3], "running": [0.0, 0.05, 0.8]}.get(state, [0.0, 0.05, 0.10])
	for which in 3:
		var window := pane(which)
		window.fill(under[0], under[1], under[2], under[3])
		for i in window.across * window.up:
			for k in 3:
				window.still[i * 4 + k] = around[k] * (1.0 if which == 0 or state in ["frozen", "foggy", "clear", "running"] else 0.8)
	if state == "foggy":
		fill_fog(0.85)


## The start of a drive: somebody warmed the car up and scraped every window.
func get_ready() -> void:
	set_state("ready")
	for which in 3:
		pane(which).fill(12.0, 0.0, 0.0, 0.0)
	heater = LOW


func fill_fog(much: float) -> void:
	for which in 3:
		var window := pane(which)
		for i in window.across * window.up:
			window.air[i * 4 + 1] = clampf(much * 0.45 + much * window._blown[4][i], 0.0, 1.0)


## A hot cup below the windscreen, or none: where on the glass its steam arrives, in metres from the middle of the lower edge.
func hot_cup(at := Vector2.INF) -> void:
	if at == Vector2.INF:
		front.steam.clear()
	else:
		front.steam_at(at, 0.115)


## One step warmer or cooler: off, low, high.
func turn_heater(by: int) -> void:
	heater = clampi(heater + by, OFF, HIGH)


## Air from the vents, °C.
func vent() -> float:
	var s := settings.value
	return lerpf(s.outside, [cabin, s.vent_low, s.vent_high][heater], engine_heat if heater else 1.0)


## How far the blowers reach at a speed, in metres.
func reach(speed: float) -> float:
	var s := settings.value
	return [0.0, s.reach_low, s.reach_high][heater] * lerpf(1.0, s.reach_fast, clampf(speed / FAST, 0.0, 1.4))


## Snow that lands on the windscreen a second.
func landing(speed: float, sheltered := false) -> float:
	var s := settings.value
	return 0.0 if sheltered else s.snowfall * (0.35 + s.snow_speed * speed / 14.0)


func tick(dt: float, speed: float, sheltered := false) -> void:
	var s := settings.value
	if settings.always_clear: # nothing ever settles, to look at the town
		var was := heater
		get_ready()
		heater = was
		return
	engine_heat = move_toward(engine_heat, 1.0, dt / s.engine_warm_up)
	var warms: float = [0.0, s.cabin_low, s.cabin_high][heater]
	cabin += (warms * (vent() - cabin) - (s.cabin_leak + s.cabin_wind * speed) * (cabin - s.outside)) * minf(dt, 1.0)
	if squirting > 0.0:
		for p: Vector2 in SPRAY:
			# The wind presses the jet down onto the glass.
			front.throw(p * Vector2(1.0, 1.0 - 0.35 * clampf(speed / FAST, 0.0, 1.0)), 0.085, 0.0, s.washer_flow * 0.35 * dt, s.washer_flow * dt, s.washer_chill * 0.3 * dt)
	for i in _owed.size():
		_owed[i] += dt
	var part: Array = _parts[_turn]
	var window: GlassPane = part[0]
	var beside := window.side
	var blow: float = [0.0, s.blow_low, s.blow_high][heater]
	if beside:
		blow *= s.side_share * (s.side_low if heater == LOW else 1.0)
	var lands: float = landing(speed, sheltered) * (s.snow_side if beside else 1.0)
	while _owed[_turn] > 0.0:
		var now := minf(_owed[_turn], STEP_MOST)
		_owed[_turn] -= now
		window.step(now, part[1], part[2], s, blow, vent(), reach(speed), cabin, speed * (0.8 if beside else 1.0), lands)
	_turn = (_turn + 1) % _parts.size()


## What the blades did since the last call.
func wipe(blades: Wipers) -> void:
	front.wipe(blades, settings.value)


## Slush thrown over the car: cold, and some of it stays where no blade reaches.
func splash(size: float, side: float) -> void:
	if size <= 0.0 or settings.always_clear:
		return
	for i in front.across * front.up:
		front.still[i * 4 + 1] = minf(front.still[i * 4 + 1] + size * 0.06, 1.0)
		front.air[i * 4] -= size * 1.2
	if side != 0.0:
		var window := left if side < 0.0 else right
		for i in window.across * window.up:
			window.still[i * 4 + 1] = minf(window.still[i * 4 + 1] + size * 0.06, 1.0)
