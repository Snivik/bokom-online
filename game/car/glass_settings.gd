class_name GlassSettings
extends RefCounted
## Every number behind the windows: how heat moves, when snow turns to slush, how
## good the wipers are. The sliders in the game change these while you drive.

signal changed

## Group, name, usual value, lowest, highest, and what it does in plain words.
const LIST := [
	["Air", "outside", -14.0, -35.0, 5.0, "Outside temperature, °C"],
	["Air", "vent_low", 40.0, 10.0, 80.0, "Air from the vents on low, °C"],
	["Air", "vent_high", 58.0, 20.0, 100.0, "Air from the vents on high, °C"],
	["Air", "engine_warm_up", 40.0, 5.0, 240.0, "Seconds for a cold engine to get warm"],
	["Air", "cabin_low", 0.012, 0.0, 0.08, "How fast low warms the cabin"],
	["Air", "cabin_high", 0.026, 0.0, 0.12, "How fast high warms the cabin"],
	["Air", "cabin_leak", 0.005, 0.0, 0.05, "How fast the cabin cools, standing"],
	["Air", "cabin_wind", 0.0007, 0.0, 0.005, "How much faster it cools per m/s"],
	["Blowers", "blow_low", 0.070, 0.0, 0.40, "Heat of the blowers on low"],
	["Blowers", "blow_high", 0.170, 0.0, 0.60, "Heat of the blowers on high"],
	["Blowers", "reach_low", 0.42, 0.05, 1.20, "How far low blows up the glass, m"],
	["Blowers", "reach_high", 0.62, 0.05, 1.50, "How far high blows up the glass, m"],
	["Blowers", "reach_fast", 0.45, 0.05, 1.0, "Share of that reach left at 100 km/h"],
	["Blowers", "side_share", 0.80, 0.0, 1.5, "Strength of the side vents"],
	["Blowers", "side_low", 0.55, 0.0, 1.0, "Share of that on low"],
	["Tiles", "inside", 0.028, 0.0, 0.15, "How much the cabin air heats the glass"],
	["Tiles", "still_air", 0.010, 0.0, 0.10, "How fast the glass cools, standing"],
	["Tiles", "wind", 0.0034, 0.0, 0.02, "How much faster it cools per m/s"],
	["Tiles", "spread", 0.10, 0.0, 0.60, "Heat passing between tiles"],
	["Tiles", "rim", 0.010, 0.0, 0.10, "Heat lost at the rim of the glass"],
	["States", "ice_below", -3.0, -15.0, 2.0, "Ice below this, °C"],
	["States", "slush_from", 0.0, -8.0, 8.0, "Easier slush from, °C"],
	["States", "warm_from", 5.0, 0.0, 20.0, "Snow melts at once from, °C"],
	["States", "very_warm_from", 16.0, 5.0, 40.0, "Water runs off by itself from, °C"],
	["States", "hot_from", 30.0, 10.0, 60.0, "Fog starts to form from, °C"],
	["Snow", "snowfall", 0.020, 0.0, 0.10, "Snow landing on the glass"],
	["Snow", "snow_speed", 1.0, 0.0, 4.0, "How much speed adds to it"],
	["Snow", "snow_side", 0.30, 0.0, 1.0, "Share landing on the side windows"],
	["Snow", "snow_chill", 9.0, 0.0, 60.0, "How much landing snow cools it"],
	["Snow", "freezing", 0.012, 0.0, 0.10, "How fast snow freezes into ice"],
	["Snow", "melting", 0.045, 0.0, 0.30, "How fast snow melts"],
	["Snow", "ice_melting", 0.016, 0.0, 0.10, "How fast ice melts"],
	["Snow", "melt_chill", 14.0, 0.0, 60.0, "How much melting cools it"],
	["Snow", "running", 0.9, 0.0, 4.0, "How fast hot water runs off"],
	["Fog", "fogging", 0.050, 0.0, 0.30, "How fast hot glass fogs up"],
	["Fog", "drying", 0.080, 0.0, 0.50, "How fast cooler glass dries"],
	["Fog", "steams", 0.55, 0.0, 1.0, "How thick hot coffee fogs cold glass"],
	["Wipers", "wipe_ice", 0.03, 0.0, 1.0, "Snow one stroke takes off ice"],
	["Wipers", "wipe_slush", 0.14, 0.0, 1.0, "… off cold slush"],
	["Wipers", "wipe_soft", 0.60, 0.0, 1.0, "… off soft slush"],
	["Wipers", "wipe_warm", 0.96, 0.0, 1.0, "… off warm glass"],
	["Wipers", "press", 0.25, 0.0, 1.0, "Snow a cold stroke presses into ice"],
	["Wipers", "rub", 0.35, 0.0, 3.0, "Warmth from one stroke, °C"],
	["Wipers", "clogging", 0.10, 0.0, 1.0, "How fast snow packs onto them"],
	["Wipers", "dirtying", 0.0015, 0.0, 0.05, "Dirt each stroke leaves on them"],
	["Wipers", "dirt_matters", 0.75, 0.0, 1.0, "How much a dirty blade can miss"],
	["Washer", "washer_flow", 0.90, 0.0, 3.0, "How fast the fluid sprays"],
	["Washer", "antifreeze", 24.0, 0.0, 40.0, "How much the alcohol helps, °C"],
	["Washer", "alcohol_dries", 0.16, 0.01, 1.0, "How fast the alcohol evaporates"],
	["Washer", "washer_chill", 6.0, 0.0, 30.0, "How much that cools the glass"],
	["Washer", "washer_cleans", 0.35, 0.0, 1.0, "Dirt one wet stroke takes off"],
]
const FILE := "user://glass_settings.cfg"

var value := {}
var always_clear := false # no ice, snow or fog on any window, for looking at the town


func _init() -> void:
	reset()


func reset() -> void:
	for row: Array in LIST:
		value[row[1]] = row[2]
	changed.emit()


func put(name: String, to: float) -> void:
	value[name] = to
	changed.emit()


## Only what differs from the usual values is written down.
func save(file := FILE) -> void:
	var out := ConfigFile.new()
	for row: Array in LIST:
		if not is_equal_approx(value[row[1]], row[2]):
			out.set_value("glass", row[1], value[row[1]])
	if always_clear:
		out.set_value("view", "always_clear", true)
	out.save(file)


func load_saved(file := FILE) -> void:
	var from := ConfigFile.new()
	if from.load(file) != OK:
		return
	always_clear = from.get_value("view", "always_clear", false) == true
	for row: Array in LIST:
		var found: Variant = from.get_value("glass", row[1], row[2])
		if found is float or found is int:
			value[row[1]] = clampf(found, row[3], row[4])
	changed.emit()
