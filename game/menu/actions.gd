class_name Actions
## Everything the player can do with a key or a gamepad button, and which one does it. Only this
## file names them: the rest of the game asks Godot's Input for the action by its name.
##
## A new action is one line in LIST. The settings, the page of all controls and the file with the
## player's own choices follow from it. Words before a colon are shared: "Heater: warmer" and
## "Heater: cooler" stand together on that page.

enum { PRESSED, HELD, PULLED } # once, as long as it is down, as far as it is pulled

## Sticks and triggers are numbered after the buttons: 100 + axis * 2, and 1 more for the plus side.
enum {
	LEFT_STICK_LEFT = 100, LEFT_STICK_RIGHT, LEFT_STICK_UP, LEFT_STICK_DOWN,
	RIGHT_STICK_LEFT, RIGHT_STICK_RIGHT, RIGHT_STICK_UP, RIGHT_STICK_DOWN,
	LEFT_TRIGGER = 109, RIGHT_TRIGGER = 111,
}
const STICKS := 100
const TRIGGERS := 108

const KEYS := "keys"
const PAD := "pad"
const MENU := "menu"
const FIXED := {KEYS: KEY_ESCAPE, PAD: JOY_BUTTON_START} # these always open the menu, so nobody can lock themselves out
const IN_MENUS := {"ui_accept": JOY_BUTTON_A, "take_away": JOY_BUTTON_X, "ui_cancel": JOY_BUTTON_B} # never change; Godot's own menu actions know keys only
const SLOTS := 2 # so many keys, and so many buttons, can do the same

## Group, name, words for the player, usual keys, usual gamepad inputs, and how it is used.
const LIST := [
	["Driving", "gas", "Drive: gas", [KEY_W, KEY_UP], [RIGHT_TRIGGER], PULLED],
	["Driving", "brake", "Drive: brake and reverse", [KEY_S, KEY_DOWN], [LEFT_TRIGGER], PULLED],
	["Driving", "left", "Steer: left", [KEY_A, KEY_LEFT], [LEFT_STICK_LEFT], PULLED],
	["Driving", "right", "Steer: right", [KEY_D, KEY_RIGHT], [LEFT_STICK_RIGHT], PULLED],
	["Driving", "handbrake", "Handbrake", [KEY_SPACE], [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER], HELD],
	["Driving", "rescue", "Back on the road", [KEY_R], [JOY_BUTTON_Y], PRESSED],
	["Driving", "cruise_slow", "The car drives itself: slow", [KEY_1], [], PRESSED],
	["Driving", "cruise", "The car drives itself: medium", [KEY_2], [], PRESSED],
	["Driving", "cruise_fast", "The car drives itself: fast", [KEY_3], [], PRESSED],
	["In the car", "warmer", "Heater: warmer", [KEY_U], [JOY_BUTTON_DPAD_RIGHT], PRESSED],
	["In the car", "cooler", "Heater: cooler", [KEY_H], [JOY_BUTTON_DPAD_LEFT], PRESSED],
	["In the car", "wipers_faster", "Wipers: faster", [KEY_E], [JOY_BUTTON_DPAD_UP], PRESSED],
	["In the car", "wipers_slower", "Wipers: slower", [KEY_Q], [JOY_BUTTON_DPAD_DOWN], PRESSED],
	["In the car", "washer", "Washer fluid", [KEY_F], [JOY_BUTTON_LEFT_SHOULDER], HELD],
	["In the car", "horn", "Horn, also for a race", [KEY_G], [JOY_BUTTON_LEFT_STICK], HELD],
	["In the car", "cup", "Something else in the cup holder", [KEY_V], [], PRESSED],
	["In the car", "toy", "Another toy on the mirror", [KEY_Y], [], PRESSED],
	["The stereo", "music_next", "Stereo: next", [KEY_N], [JOY_BUTTON_X], PRESSED],
	["The stereo", "music_back", "Stereo: back", [KEY_B], [], PRESSED],
	["The stereo", "music_on", "Stereo: on and off", [KEY_O], [JOY_BUTTON_B], PRESSED],
	["The stereo", "music_source", "Radio, cassette or my own music", [KEY_C], [], PRESSED],
	["The stereo", "music_louder", "Music: louder", [KEY_EQUAL], [], PRESSED],
	["The stereo", "music_quieter", "Music: quieter", [KEY_MINUS], [], PRESSED],
	["Looking around, besides the mouse", "look_left", "Look: left", [], [RIGHT_STICK_LEFT], PULLED],
	["Looking around, besides the mouse", "look_right", "Look: right", [], [RIGHT_STICK_RIGHT], PULLED],
	["Looking around, besides the mouse", "look_up", "Look: up", [], [RIGHT_STICK_UP], PULLED],
	["Looking around, besides the mouse", "look_down", "Look: down", [], [RIGHT_STICK_DOWN], PULLED],
	["The game", "map", "Map", [KEY_M], [JOY_BUTTON_BACK], PRESSED],
	["The game", "windows", "Sliders for the windows", [KEY_TAB], [], PRESSED],
	["The game", "controls", "All controls", [KEY_T], [], PRESSED],
	["The game", "recorder", "Recorder, for flicker and stutter", [KEY_L], [], PRESSED],
	["The game", MENU, "Menu", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], PRESSED],
]

static var file := "user://controls.cfg"
static var keeps := false # write changes down; tests and pictures do not
static var pad_last := false # the player used a gamepad last, so name its buttons

static var _now := {KEYS: {}, PAD: {}} # by action: what does it, SLOTS at most


static func _static_init() -> void:
	_hand_out(ConfigFile.new())
	InputMap.add_action("take_away")
	for input: int in [KEY_DELETE, KEY_BACKSPACE]:
		InputMap.action_add_event("take_away", _event(KEYS, input))
	for id: String in IN_MENUS:
		InputMap.action_add_event(id, _event(PAD, IN_MENUS[id]))


# --- For the game -------------------------------------------------------------------

## Which action an event has just pressed, empty if none.
static func pressed_by(event: InputEvent) -> String:
	for row: Array in LIST:
		if Input.is_action_just_pressed_by_event(row[1], event) if event is InputEventJoypadMotion else event.is_action_pressed(row[1]):
			return row[1]
	return ""


## A stick or trigger does it, so its strength says how far and needs no smoothing.
static func is_pulled(id: String) -> bool:
	for input: int in _now[PAD][id]:
		if input >= STICKS:
			for pad in 16: # as many as Godot knows; an empty place says 0
				if Input.get_joy_axis(pad, (input - STICKS) / 2) * (1.0 if input % 2 else -1.0) > _rest(input):
					return true
	return false


## Notice whether keys or a gamepad are in use.
static func notice(event: InputEvent) -> void:
	var said := heard(event)
	if said and said[2]:
		pad_last = said[0] == PAD


## The key for an action, or the button if a gamepad was used last.
static func called(id: String) -> String:
	for on: String in [PAD, KEYS] if pad_last else [KEYS]:
		if _now[on][id]:
			return KeyNames.of(on, _now[on][id][0])
	return "nothing"


## "M: map     T: all controls", without what the device in use cannot do.
static func hint(ids: Array) -> String:
	return "     ".join(ids.filter(func(id: String) -> bool: return not pad_last or _now[PAD][id]).map(func(id: String) -> String: return "%s: %s" % [called(id), words(id).to_lower()]))


## The page of all controls, line by line: keys, words, gamepad buttons.
static func page() -> Array:
	var lines := []
	var before := ""
	for row: Array in LIST:
		var head: String = row[2].get_slice(": ", 0)
		if head == before:
			lines[-1][0].append(row[1])
			lines[-1][1] += ", " + row[2].get_slice(": ", 1)
		else:
			lines.append([[row[1]], row[2]])
		before = head
	return lines.map(func(line: Array) -> Array:
		var keys := _names(KEYS, line[0])
		if "look_left" in line[0]:
			keys.push_front("Mouse")
		return [KeyNames.together(keys), line[1], KeyNames.together(_names(PAD, line[0]))])


## All the first keys of some actions, then their second ones.
static func _names(on: String, ids: Array) -> Array:
	var found := []
	for slot in SLOTS:
		for id: String in ids:
			if slot < _now[on][id].size():
				found.append(KeyNames.of(on, _now[on][id][slot]))
	return found


# --- For the settings ----------------------------------------------------------------

static func words(id: String) -> String:
	return _row(id)[2]


static func usual(on: String, id: String) -> Array:
	return _row(id)[3 if on == KEYS else 4]


static func now(on: String, id: String) -> Array:
	return _now[on][id]


## What an event is about: keys or pad, which one, and whether it is down. Empty for anything else.
static func heard(event: InputEvent) -> Array:
	var on := PAD
	var input := -1
	var down := event.is_pressed()
	if event is InputEventKey:
		on = KEYS
		input = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventJoypadButton:
		input = event.button_index
	elif event is InputEventJoypadMotion:
		input = STICKS + event.axis * 2 + int(event.axis_value > 0.0)
		down = absf(event.axis_value) > 0.6
	return [on, input, down] if KeyNames.known(on, input) else []


## Put an action on another key or button. If that one was taken, the two change places. Says what
## happened, in words for the player.
static func give(on: String, id: String, slot: int, input: int) -> String:
	var mine: Array = _now[on][id]
	var name := KeyNames.of(on, input)
	var before: int = mine[slot] if slot < mine.size() else -1
	if input == before:
		return "It is on %s already." % name
	if FIXED[on] in [input, before]:
		return "%s always opens the menu." % KeyNames.of(on, FIXED[on])
	var said := "“%s” is on %s now." % [words(id), name]
	var other := _whose(on, input)
	if other:
		var theirs: Array = _now[on][other]
		if before >= 0:
			theirs[theirs.find(input)] = before
		elif other != id and _needs(on, other) and theirs.size() == 1:
			return "%s is all that “%s” has. Put that somewhere else first." % [name, words(other)]
		else:
			theirs.erase(input)
		if other != id:
			said += " “%s” %s." % [words(other), "got %s for it" % KeyNames.of(on, before) if before >= 0 else "is still on %s" % KeyNames.of(on, theirs[0]) if theirs else "is on nothing any more"]
	if slot < mine.size():
		mine[slot] = input
	else:
		mine.append(input)
	_changed()
	return said


## Take a key or button away from an action, unless it is the last one it has.
static func take_away(on: String, id: String, slot: int) -> String:
	var mine: Array = _now[on][id]
	if slot >= mine.size():
		return ""
	var name := KeyNames.of(on, mine[slot])
	if mine[slot] == FIXED[on]:
		return "%s always opens the menu." % name
	if mine.size() == 1 and _needs(on, id):
		return "%s is all that “%s” has." % [name, words(id)]
	mine.remove_at(slot)
	_changed()
	return "“%s” is not on %s any more." % [words(id), name]


static func all_usual() -> void:
	_hand_out(ConfigFile.new())
	_save()


static func load_saved() -> void:
	var from := ConfigFile.new()
	_hand_out(from if from.load(file) == OK else ConfigFile.new())


# --- Inside -----------------------------------------------------------------------------

static func _row(id: String) -> Array:
	for row: Array in LIST:
		if row[1] == id:
			return row
	return []


## Actions that can be done on a device from the start stay on it. Those without a button may lose theirs.
static func _needs(on: String, id: String) -> bool:
	return id != MENU and not usual(on, id).is_empty()


static func _whose(on: String, input: int) -> String:
	for id: String in _now[on]:
		if input in _now[on][id]:
			return id
	return ""


## Give every action its inputs: first what the player chose, then the usual ones that are still
## free. If a later version brings an action whose key the player uses for something else, the
## player keeps the key and the new action gets any free one.
static func _hand_out(chosen: ConfigFile) -> void:
	for on: String in [KEYS, PAD]:
		var got := {}
		var taken := [FIXED[on]]
		var pick := func(from: Array, most: int) -> Array:
			var found := []
			for input: Variant in from:
				if input is int and found.size() < most and input not in taken and KeyNames.known(on, input):
					found.append(input)
					taken.append(input)
			return found
		for row: Array in LIST:
			var own: Variant = chosen.get_value(on, row[1], false)
			if own is Array:
				got[row[1]] = pick.call(own, SLOTS - int(row[1] == MENU))
		for row: Array in LIST:
			var id: String = row[1]
			if not got.has(id) or (got[id].is_empty() and _needs(on, id)):
				got[id] = pick.call(usual(on, id), SLOTS)
			if got[id].is_empty() and _needs(on, id):
				got[id] = pick.call(range(KEY_A, KEY_Z + 1) if on == KEYS else KeyNames.BUTTONS.keys(), 1)
		got[MENU].push_front(FIXED[on])
		_now[on] = got
	_tell_godot()


static func _changed() -> void:
	_tell_godot()
	_save()


static func _tell_godot() -> void:
	for row: Array in LIST:
		var id: String = row[1]
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		InputMap.action_set_deadzone(id, _now[PAD][id].map(_rest).max() if row[5] == PULLED and _now[PAD][id] else 0.5)
		for on: String in [KEYS, PAD]:
			for input: int in _now[on][id]:
				InputMap.action_add_event(id, _event(on, input))


## How far a stick or trigger may stand off when nobody touches it.
static func _rest(input: int) -> float:
	return 0.06 if input >= TRIGGERS else 0.12


static func _event(on: String, input: int) -> InputEvent:
	var event: InputEvent
	if on == KEYS:
		event = InputEventKey.new()
		event.physical_keycode = input # the place on the keyboard, so it works in every language
	elif input < STICKS:
		event = InputEventJoypadButton.new()
		event.button_index = input
	else:
		event = InputEventJoypadMotion.new()
		event.axis = (input - STICKS) / 2
		event.axis_value = 1.0 if input % 2 else -1.0
	event.device = -1 # any
	return event


## Only what differs from the usual, so later changes to that still reach the player.
static func _save() -> void:
	if not keeps:
		return
	var out := ConfigFile.new()
	for on: String in [KEYS, PAD]:
		for id: String in _now[on]:
			if _now[on][id] != usual(on, id):
				out.set_value(on, id, _now[on][id])
	out.save(file)
