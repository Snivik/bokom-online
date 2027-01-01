extends SceneTree
## Plays through the life of a winter windscreen: frozen, clear, fogged, refrozen.
##   godot --headless --path game -s res://tests/glass_test.gd

const STEP := 1.0 / 30.0
var failed := 0
var _clock := 0.0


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
	if state == "ready":
		glass.get_ready()
	glass.engine_heat = 1.0
	glass.heater = heater
	return glass


func _init() -> void:
	_heater()
	_tiles()
	_states()
	_washer()
	_blades()
	_slush()
	_coins()
	_coffee()
	print("%d failed" % failed)
	quit(1 if failed else 0)


## Drive for some seconds; the blades run at `mode`.
func drive(glass: GlassWeather, speed: float, seconds: float, mode := Wipers.OFF, blades: Wipers = null) -> Wipers:
	if not blades:
		blades = Wipers.new()
	blades.mode = mode
	for i in int(seconds / STEP):
		_clock += STEP
		glass.tick(STEP, speed)
		blades.tick(STEP, _clock, 0.0)
		glass.wipe(blades)
	return blades


func warmth(glass: GlassWeather, at_x: float, at_y: float) -> float:
	return glass.front.air[glass.front.tile_at(Vector2(at_x, at_y)) * 4]


func under(glass: GlassWeather, which: int) -> float:
	return glass.front.mean(glass.front.swept, which, true)


## Off freezes, low holds in town and loses on the motorway, high clears everything and then fogs up.
func _heater() -> void:
	const TOWN := 12.0
	const FAST := 25.0
	var cold := GlassWeather.new()
	check(cold.ice_wiped > 0.6 and cold.ice_side > 0.6, "a cold car starts frozen over")
	var first := until(cold, TOWN, func() -> bool: return cold.ice_wiped < 0.05)
	check(first > 20.0 and first < 60.0 and cold.fog < 0.25, "from cold, high clears the windscreen in %.0f s, not yet fogged" % first)

	var off := at("foggy", GlassWeather.OFF)
	var dry := until(off, TOWN, func() -> bool: return off.fog < 0.1)
	check(dry < 25.0 and off.ice_wiped < 0.2, "off: the fog is gone in %.0f s" % dry)
	off = at("ready", GlassWeather.OFF)
	var frozen := until(off, TOWN, func() -> bool: return off.ice_wiped > 0.4)
	var parked := at("ready", GlassWeather.OFF)
	var slower := until(parked, 0.0, func() -> bool: return parked.ice_wiped > 0.4)
	check(frozen > 20.0 and frozen < 60.0 and slower > frozen * 1.5, "off: it freezes over in %.0f s driving, %.0f s standing" % [frozen, slower])

	var low := at("ready", GlassWeather.LOW)
	drive(low, TOWN, 60.0, Wipers.SLOW)
	var before := warmth(low, -0.33, 0.2)
	drive(low, TOWN, 120.0, Wipers.SLOW)
	check(absf(warmth(low, -0.33, 0.2) - before) < 3.0 and low.ice_wiped < 0.1 and low.fog < 0.05, "low holds in town: %.0f and two minutes later %.0f degrees, clear" % [before, warmth(low, -0.33, 0.2)])
	var inside := low.cabin
	drive(low, 33.0, 60.0, Wipers.SLOW)
	check(low.cabin < inside - 5.0 and warmth(low, -0.33, 0.40) < low.settings.value.slush_from, "at 120 km/h even low loses: the cabin falls from %.0f to %.0f degrees and the top of the glass freezes" % [inside, low.cabin])

	var high := at("frozen", GlassWeather.HIGH)
	low = at("frozen", GlassWeather.LOW)
	var quick := until(high, TOWN, func() -> bool: return high.ice_wiped < 0.08)
	var slow := until(low, TOWN, func() -> bool: return low.ice_wiped < 0.08)
	check(quick < 40.0 and slow > quick * 1.8, "the windscreen thaws in %.0f s on high, %.0f s on low" % [quick, slow])
	var sides := until(high, TOWN, func() -> bool: return high.ice_side < 0.15)
	check(sides < 60.0, "and the side windows %.0f s later" % sides)
	high = at("ready", GlassWeather.HIGH)
	var steamy := until(high, 0.0, func() -> bool: return high.fog > 0.4)
	high = at("ready", GlassWeather.HIGH)
	check(steamy > 8.0 and steamy < 30.0, "standing on high it fogs up in %.0f s" % steamy)
	drive(high, FAST, 90.0, Wipers.SLOW)
	check(high.fog < 0.1 and high.ice_wiped < 0.1, "at 90 km/h high keeps it clear")


## Every tile has its own temperature; heat comes from the vents and leaks out at the rim.
func _tiles() -> void:
	var glass := at("frozen", GlassWeather.HIGH)
	drive(glass, 0.0, 12.0)
	check(warmth(glass, -0.3, 0.05) > warmth(glass, -0.3, 0.44) + 2.0, "the windscreen warms from the vents up: %.0f and %.0f degrees" % [warmth(glass, -0.3, 0.05), warmth(glass, -0.3, 0.44)])
	var side := glass.left
	check(side.air[(side.across * 1) * 4] > side.air[(side.across * side.up - 1) * 4] + 3.0, "a side window from the corner at the mirror")
	glass = at("ready", GlassWeather.HIGH)
	drive(glass, 0.0, 60.0)
	var least := INF
	for i in glass.front.across * glass.front.up:
		least = minf(least, glass.front.air[i * 4])
	check(least > glass.settings.value.warm_from, "standing still the air reaches every tile (coldest %.0f degrees)" % least)
	glass = at("ready", GlassWeather.HIGH)
	drive(glass, 30.0, 60.0)
	check(warmth(glass, -0.3, 0.05) > warmth(glass, -0.3, 0.44) + 8.0, "at 108 km/h it does not get far up")

	var pane := GlassPane.new(Vector2i(9, 9), Vector2(0.5, 1.0), [])
	pane.fill(0.0, 0.0, 0.0)
	pane.air[40 * 4] = 80.0
	var s := GlassSettings.new().value
	for name: String in ["inside", "still_air", "wind", "rim"]:
		s[name] = 0.0
	s.outside = -14.0
	var sum := pane.mean(pane.air, 0)
	for i in 300:
		pane.step(STEP, 0, 81, s, 0.0, 0.0, 0.1, 0.0, 0.0, 0.0)
	check(pane.air[41 * 4] > 1.0 and pane.air[40 * 4] < 40.0 and absf(pane.mean(pane.air, 0) - sum) < 0.02, "a hot tile warms its neighbours, and nothing is lost on the way")
	s.rim = 0.2
	for i in 300:
		pane.step(STEP, 0, 81, s, 0.0, 0.0, 0.1, 0.0, 0.0, 0.0)
	check(pane.mean(pane.air, 0) < sum - 0.5 and pane.air[0] < pane.air[40 * 4], "until it gets to the rim, where it is gone")


## What the wipers can do at six temperatures.
func _states() -> void:
	var settings := GlassSettings.new()
	for pair: Array in [["inside", 0.0], ["still_air", 0.0], ["wind", 0.0], ["spread", 0.0], ["rim", 0.0], ["snowfall", 0.0], ["rub", 0.0], ["melt_chill", 0.0], ["dirt_matters", 0.0]]:
		settings.value[pair[0]] = pair[1]
	var left := []
	var ice := []
	var water := []
	var fog := []
	for warm: float in [-9.0, -2.2, 2.0, 9.0, 24.0, 42.0]:
		var glass := GlassWeather.new()
		glass.settings = settings
		glass.heater = GlassWeather.OFF
		glass.front.fill(warm, 0.0, 0.8)
		check(GlassPane.state_of(warm, settings.value) == left.size(), "%.0f degrees is state %d" % [warm, left.size() + 1])
		drive(glass, 20.0, 4.0, Wipers.FAST)
		left.append(under(glass, 1))
		ice.append(under(glass, 0))
		fog.append(glass.fog)
		glass.front.fill(warm, 0.0, 0.0, 0.8)
		drive(glass, 20.0, 1.0)
		water.append(under(glass, 2))
	check(ice[0] > 0.15 and left[0] + ice[0] > 0.6, "1 freezing: four seconds of wiping leave %.0f%% of it, %.0f%% as ice" % [(left[0] + ice[0]) * 125.0, ice[0] * 125.0])
	check(left[1] > 0.2 and ice[1] < 0.1, "2 slushy: they only smear it, %.0f%% is still there" % (left[1] * 125.0))
	check(left[2] < left[1] * 0.4, "3 softer: %.0f%%" % (left[2] * 125.0))
	check(left[3] < 0.02, "4 warm: nothing is left")
	check(water[4] < water[3] * 0.6, "5 very warm: water runs off by itself (%.2f, against %.2f)" % [water[4], water[3]])
	check(fog[5] > 0.15 and fog[4] == 0.0, "6 hot: it starts to fog up")


## Dirt, snow and washer fluid.
func _washer() -> void:
	seed(3)
	var glass := at("slush", GlassWeather.OFF)
	var blades := drive(glass, 12.0, 30.0, Wipers.FAST)
	var clogged := blades.dirtiness()
	check(clogged > 0.25, "wiping slush clogs the blades: %.0f%%" % (clogged * 100.0))
	var misses := {}
	for i in blades.missing.size():
		misses[snappedf(blades.missing[i], 0.01)] = true
	check(misses.size() > 8, "and every part of them misses its own share")
	glass.front.fill(9.0, 0.0, 0.0)
	glass.squirting = 1.0
	drive(glass, 0.0, 2.0, Wipers.FAST, blades)
	glass.squirting = 0.0
	drive(glass, 0.0, 3.0, Wipers.FAST, blades)
	check(blades.dirtiness() < clogged * 0.5, "two seconds of washer clean them: %.0f%%" % (blades.dirtiness() * 100.0))

	glass = at("frozen", GlassWeather.OFF)
	glass.cabin = -14.0
	glass.front.fill(-14.0, 0.0, 0.0)
	glass.squirting = 1.0
	drive(glass, 0.0, 2.0)
	glass.squirting = 0.0
	var spot := glass.front.tile_at(Vector2(-0.3, 0.27)) * 4
	var wet := glass.front.swept[spot + 2]
	var iced := glass.front.swept[spot]
	drive(glass, 0.0, 25.0)
	check(wet > 0.3 and iced < 0.1 and glass.front.swept[spot] > 0.3, "on frozen glass the fluid stays wet at first, then leaves a crust (%.2f)" % glass.front.swept[spot])

	glass = at("frozen", GlassWeather.OFF)
	glass.settings.always_clear = true
	drive(glass, 30.0, 30.0)
	glass.splash(1.0, -1.0)
	check(glass.ice_wiped + glass.ice_edge + glass.ice_side + glass.fog == 0.0, "always clear means always clear")

	var file := "user://glass_settings_test.cfg"
	var mine := GlassSettings.new()
	mine.put("wind", 0.006)
	mine.always_clear = true
	mine.save(file)
	var again := GlassSettings.new()
	again.load_saved(file)
	check(again.always_clear and is_equal_approx(again.value.wind, 0.006) and again.value.spread == GlassSettings.new().value.spread, "turned sliders are kept for the next time")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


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
	wiper.strokes = 0
	wiper.washing = 3
	for i in 360:
		wiper.tick(1.0 / 60.0, 3.0 + i / 60.0)
	check(wiper.strokes == 6 and wiper.angle < Wipers.FROM + 0.01, "after the washer they sweep three times by themselves")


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


## A hot cup fogs the glass above it, a little, and only while it is cold.
func _coffee() -> void:
	var cup := Vector2(0.1, 0.12)
	var near := func(glass: GlassWeather, at_x: float, at_y: float) -> float: return glass.front.air[glass.front.tile_at(Vector2(at_x, at_y)) * 4 + 1]
	var glass := at("ready", GlassWeather.OFF)
	drive(glass, 0.0, 30.0)
	check(glass.fog == 0.0, "without coffee cold glass stays clear")
	glass.hot_cup(cup)
	drive(glass, 0.0, 30.0)
	var much: float = near.call(glass, cup.x, cup.y + 0.03)
	check(much > 0.3 and much < 0.7, "coffee fogs the glass above it (%.2f)" % much)
	check(near.call(glass, -0.35, 0.2) < 0.02, "and not in front of the driver")
	glass.engine_heat = 1.0
	glass.heater = GlassWeather.LOW
	drive(glass, 0.0, 90.0)
	var blown: float = near.call(glass, cup.x, cup.y + 0.03)
	check(blown < much * 0.3, "warm glass clears it (%.2f)" % blown)
	glass.heater = GlassWeather.OFF
	drive(glass, 5.0, 60.0)
	glass.hot_cup()
	drive(glass, 5.0, 30.0)
	check(glass.fog < 0.01, "and without the cup it dries (%.3f)" % glass.fog)
