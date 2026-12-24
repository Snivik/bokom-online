extends SceneTree
## Plays through the life of a winter windscreen: frozen, clear, fogged, refrozen.
##   godot --headless --path game -s res://tests/glass_test.gd

const STEP := 1.0 / 30.0
var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


## Seconds until `done` holds, at a steady speed. INF if it takes over ten minutes.
func until(glass: GlassWeather, speed: float, done: Callable) -> float:
	var t := 0.0
	while not done.call():
		glass.tick(STEP, speed)
		t += STEP
		if t > 600.0:
			return INF
	return t


func at(state: String, heater: int) -> GlassWeather:
	var glass := GlassWeather.new()
	glass.set_state(state)
	glass.engine_heat = 1.0
	glass.heater = heater
	return glass


func _init() -> void:
	_heater()
	_blades()
	_slush()
	_coins()
	print("%d failed" % failed)
	quit(1 if failed else 0)


## The owner's rules: no setting is right for long.
func _heater() -> void:
	const TOWN := 12.0
	const FAST := 25.0
	var cold := GlassWeather.new()
	check(cold.ice_wiped > 0.6 and cold.ice_side > 0.6, "a cold car starts frozen over")
	var first := until(cold, TOWN, func() -> bool: return cold.ice_wiped < 0.05)
	check(first > 30.0 and first < 90.0 and cold.fog < 0.25, "from cold, high clears the windscreen in %.0f s, not yet fogged" % first)

	var off := at("foggy", GlassWeather.OFF)
	var dry := until(off, TOWN, func() -> bool: return off.fog < 0.1)
	check(dry < 12.0 and off.ice_wiped < 0.2, "off: the fog is gone in %.0f s" % dry)
	off = at("clear", GlassWeather.OFF)
	var frozen := until(off, TOWN, func() -> bool: return off.ice_wiped > 0.4)
	check(frozen > 8.0 and frozen < 25.0, "off: it freezes over in %.0f s" % frozen)

	var low := at("frozen", GlassWeather.LOW)
	var slow := until(low, TOWN, func() -> bool: return low.ice_wiped < 0.08)
	var high := at("frozen", GlassWeather.HIGH)
	var quick := until(high, TOWN, func() -> bool: return high.ice_wiped < 0.08)
	check(quick < 40.0 and slow > quick * 2.0 and slow < 120.0, "the windscreen thaws in %.0f s on low, %.0f s on high" % [slow, quick])
	low = at("clear", GlassWeather.LOW)
	var hazy := until(low, TOWN, func() -> bool: return low.fog > 0.4)
	high = at("clear", GlassWeather.HIGH)
	var steamy := until(high, TOWN, func() -> bool: return high.fog > 0.4)
	check(steamy < 30.0 and hazy > steamy * 2.5 and hazy < 120.0, "it fogs up in %.0f s on low, %.0f s on high" % [hazy, steamy])

	for speed: float in [0.0, TOWN, FAST]:
		low = at("frozen", GlassWeather.LOW)
		check(is_inf(until(low, speed, func() -> bool: return low.ice_side < 0.6)), "low never thaws the side windows at %.0f km/h" % (speed * 3.6))
	high = at("frozen", GlassWeather.HIGH)
	var sides := until(high, TOWN, func() -> bool: return high.ice_side < 0.15)
	check(sides < 70.0, "high thaws them in %.0f s" % sides)
	low = at("clear", GlassWeather.LOW)
	var lost := until(low, FAST, func() -> bool: return low.ice_wiped > 0.4)
	check(lost < 60.0, "at 90 km/h low stops helping: iced up in %.0f s" % lost)
	low = at("frozen", GlassWeather.LOW)
	check(is_inf(until(low, FAST, func() -> bool: return low.ice_wiped < 0.6)), "and it cannot thaw the windscreen there")

	high = at("clear", GlassWeather.HIGH)
	for i in int(60.0 / STEP):
		high.tick(STEP, FAST)
	check(high.ice_edge > 0.6 and high.ice_wiped < 0.05, "a minute at 90 km/h on high ices up only what the wipers miss (%.2f)" % high.ice_edge)
	var parked := until(high, 0.0, func() -> bool: return high.ice_edge < 0.2)
	check(parked < 45.0, "standing still with the heater on clears it in %.0f s" % parked)

	var worst := 0.0
	for heater in 3:
		for speed: float in [0.0, 6.0, TOWN, 18.0, FAST, 33.0]:
			var glass := at("clear", heater)
			worst = maxf(worst, until(glass, speed, func() -> bool: return maxf(glass.fog, glass.ice_wiped) > 0.4))
	check(worst < 100.0, "no setting keeps the view clear for longer than %.0f s at any speed" % worst)


func _blades() -> void:
	var counts := []
	for mode in 4:
		var blades := Wipers.new()
		blades.mode = mode
		for i in 3600:
			blades.tick(1.0 / 60.0, i / 60.0)
		counts.append(blades.strokes / 2)
	check(counts[0] == 0 and counts[1] >= 11 and counts[2] >= counts[1] * 2 and counts[3] >= counts[2] * 2 - 2, "wipers sweep %d, %d, %d and %d times a minute" % counts)
	var wiper := Wipers.new()
	for i in 45:
		wiper.tick(1.0 / 60.0, i / 60.0)
	wiper.mode = Wipers.OFF
	for i in 120:
		wiper.tick(1.0 / 60.0, 0.75 + i / 60.0)
	check(absf(wiper.angle - Wipers.FROM) < 0.001, "switched off in the middle, they finish the sweep and lie down")
	var missed := 0
	for when: Vector2 in wiper.crossed:
		missed += int(when.x < -1.0)
	check(missed == 0, "one sweep crosses every part of the glass they reach")
	var iced := {}
	for mode: int in [Wipers.OFF, Wipers.FAST]:
		var glass := at("clear", GlassWeather.OFF)
		var blades := Wipers.new()
		blades.mode = mode
		iced[mode] = 0.0
		while glass.ice_wiped < 0.4:
			glass.tick(STEP, 12.0, blades.keeps_off())
			iced[mode] += STEP
	check(iced[Wipers.FAST] > iced[Wipers.OFF] + 3.0, "fast wipers put off the ice, %.0f s against %.0f s without" % [iced[Wipers.FAST], iced[Wipers.OFF]])


func _slush() -> void:
	seed(7)
	var masses := []
	var places := []
	var clear_glass := 0
	for i in 200:
		var window := ThrownSlush.new()
		masses.append(window.throw(0.0, 0.6, -1.0, Vector2(0.60, 0.46)))
		places.append(window.at[0].x)
		var covered := 0.0
		for k in window.at.size():
			covered += PI * window.at[k].z ** 2 * float(window.how[k].w > 0.0)
		clear_glass += int(covered < 0.4 * 1.2 * 0.46)
	masses.sort()
	places.sort()
	check(masses[180] > masses[20] * 1.8 and places[180] - places[20] > 0.3, "no two splashes are alike: %.2f to %.2f strong, spread over %.0f cm" % [masses[20], masses[180], (places[180] - places[20]) * 100.0])
	check(clear_glass > 180, "and an ordinary one leaves most of the glass clear")
	var pane := ThrownSlush.new()
	for i in 60:
		pane.throw(0.0, 1.0, 0.0, Vector2(0.60, 0.46))
	check(pane.at.size() <= ThrownSlush.MOST, "a storm of it stays within what the glass can show")
	var melting := 0.0
	while not pane.at.is_empty() and melting < 100.0:
		pane.tick(STEP, 0.9)
		melting += STEP
	check(melting < 15.0, "warm glass melts it in %.0f s" % melting)


func _coins() -> void:
	var change := LooseChange.new()
	change.build(null, 1)
	for i in 1200:
		change.tick(1.0 / 60.0, Vector2(sin(i * 0.05), cos(i * 0.031)) * 7.0, float(i % 90 == 0))
	var inside := true
	for i in change.spots.size():
		inside = inside and absf(change.spots[i].x) < LooseChange.TRAY.x * 0.5 and absf(change.spots[i].y) < LooseChange.TRAY.y * 0.5
	check(inside and change.clink > 0.0, "coins slide and clink but stay in the tray")
	for i in 120:
		change.tick(1.0 / 60.0, Vector2.ZERO) # let them settle
	var before := change.spots.duplicate()
	for i in 120:
		change.tick(1.0 / 60.0, Vector2(1.0, 0.8))
	var moved := 0.0
	for i in before.size():
		moved = maxf(moved, before[i].distance_to(change.spots[i]))
	check(moved < 0.001, "gentle driving does not move them")
	change.free()
