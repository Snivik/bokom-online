class_name Volumes
## How loud each kind of sound is. Every kind has a bus of its own, made here; a player joins one
## with `player.bus = Volumes.bus("engine")`. A new kind is one line in LIST, and the page of
## settings follows from it.

const MOST := 100
const USUAL := 70 # where every slider starts; there is room above it
const STEP := 5
const EVERYTHING := "everything"
const MUSIC := "music"

## Name, words for the player, what belongs to it, and decibels at the usual place. Those keep the
## music (at Stereo.LOUD) well above everything else together, even at 120 km/h.
const LIST := [
	[EVERYTHING, "Everything", "All sounds together.", 0.0],
	[MUSIC, "Music", "The car's stereo.", 0.0],
	["engine", "Engine", "Your own.", -9.0],
	["road", "Tyres and road", "Rolling, wind, and tyres going sideways.", -6.0],
	["knocks", "Knocks and slush", "Walls, holes in the road, and slush against the car.", -7.0],
	["inside", "Inside the car", "Your horn, heater, wipers, coins, and the signals before a race.", -6.0],
	["others", "Other cars", "Engines, sirens, horns and snow ploughs.", -6.0],
]

static var file := "user://sound.cfg"
static var keeps := false # write changes down; tests and pictures do not

static var _now := {} # only what the player has changed
static var _heard := 1.0 # see `fade`


## The name of the bus for a kind of sound.
static func bus(id: String) -> StringName:
	if AudioServer.get_bus_index("Music") < 0:
		_make()
	return &"Master" if id == EVERYTHING else StringName(id.capitalize())


static func now(id: String) -> int:
	return _now.get(id, USUAL)


static func put(id: String, value: int) -> void:
	_now[id] = clampi(value, 0, MOST)
	if _now[id] == USUAL:
		_now.erase(id)
	_tell_godot()


## Everything but the music becomes quieter, down to nothing at 0: one leaves the car and the street, see WorldMap.
static func fade(heard: float) -> void:
	heard = clampf(heard, 0.0, 1.0)
	if absf(heard - _heard) > 0.004 or heard != _heard and (heard == 0.0 or heard == 1.0):
		_heard = heard
		_tell_godot()


static func all_usual() -> void:
	_now.clear()
	_tell_godot()


static func load_saved() -> void:
	_now.clear()
	var from := ConfigFile.new()
	if from.load(file) == OK:
		for row: Array in LIST:
			var value: Variant = from.get_value("volume", row[0], USUAL)
			if value is int and value != USUAL:
				_now[row[0]] = clampi(value, 0, MOST)
	_tell_godot()


## Only what differs from the usual, so later changes to that still reach the player.
static func save() -> void:
	if not keeps:
		return
	var out := ConfigFile.new()
	for id: String in _now:
		out.set_value("volume", id, _now[id])
	out.save(file)


## Decibels for a place on the slider: 0 at the usual one, 6 more at the top, nothing at the bottom.
static func decibels(value: int) -> float:
	return linear_to_db(pow(float(value) / USUAL, 2.0))


static func _make() -> void:
	for row: Array in LIST:
		if row[0] == EVERYTHING: # a crash on top of all the rest must not distort
			var limiter := AudioEffectHardLimiter.new()
			limiter.ceiling_db = -1.0
			AudioServer.add_bus_effect(0, limiter)
			continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, row[0].capitalize())
	_tell_godot()


static func _tell_godot() -> void:
	for row: Array in LIST:
		var at := AudioServer.get_bus_index(bus(row[0]))
		var fades: bool = not row[0] in [EVERYTHING, MUSIC]
		AudioServer.set_bus_volume_db(at, row[3] + maxf(decibels(now(row[0])) + (linear_to_db(maxf(_heard, 1e-4)) if fades else 0.0), -80.0))
		AudioServer.set_bus_mute(at, now(row[0]) == 0)
