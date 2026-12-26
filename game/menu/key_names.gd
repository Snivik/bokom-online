class_name KeyNames
## What stands on the player's own keyboard and gamepad.

const KEYS := {
	KEY_ESCAPE: "Esc", KEY_UP: "Arrow up", KEY_DOWN: "Arrow down", KEY_LEFT: "Arrow left", KEY_RIGHT: "Arrow right",
	KEY_PAGEUP: "Page up", KEY_PAGEDOWN: "Page down", KEY_CAPSLOCK: "Caps lock",
	KEY_COMMA: "Comma", KEY_PERIOD: "Full stop", KEY_APOSTROPHE: "Apostrophe", KEY_QUOTELEFT: "Backtick", KEY_MINUS: "Minus", KEY_EQUAL: "Equals",
}
const BUTTONS := {
	JOY_BUTTON_X: "X", JOY_BUTTON_B: "B", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_A: "A", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_MISC1: "Extra",
	JOY_BUTTON_PADDLE1: "Paddle 1", JOY_BUTTON_PADDLE2: "Paddle 2", JOY_BUTTON_PADDLE3: "Paddle 3", JOY_BUTTON_PADDLE4: "Paddle 4", JOY_BUTTON_TOUCHPAD: "Touchpad",
}
const SONY := {JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle"}
const STICKS := {
	Actions.LEFT_STICK_LEFT: "Left stick left", Actions.LEFT_STICK_RIGHT: "Left stick right", Actions.LEFT_STICK_UP: "Left stick up", Actions.LEFT_STICK_DOWN: "Left stick down",
	Actions.RIGHT_STICK_LEFT: "Right stick left", Actions.RIGHT_STICK_RIGHT: "Right stick right", Actions.RIGHT_STICK_UP: "Right stick up", Actions.RIGHT_STICK_DOWN: "Right stick down",
	Actions.LEFT_TRIGGER: "L2", Actions.RIGHT_TRIGGER: "R2",
}


## Whether something can be used at all; files and odd keyboards may say anything.
static func known(on: String, input: int) -> bool:
	if on == Actions.PAD:
		return BUTTONS.has(input) or STICKS.has(input)
	return (input >= KEY_SPACE and input < 256) or (input > KEY_SPECIAL and input < KEY_SPECIAL + 256)


static func of(on: String, input: int) -> String:
	if on == Actions.PAD:
		return SONY[input] if SONY.has(input) and _is_sony() else BUTTONS.get(input, STICKS.get(input, "?"))
	# Another layout has other letters in the same places. With a Russian one this says the Latin
	# letters, which such a keyboard also shows.
	if DisplayServer.get_name() != "headless":
		input = DisplayServer.keyboard_get_keycode_from_physical(input)
	if KEYS.has(input):
		return KEYS[input]
	return char(input) if input > KEY_SPACE and input < 256 else OS.get_keycode_string(input).replace("Kp ", "Numpad ")


static func _is_sony() -> bool:
	return Input.get_connected_joypads().any(func(pad: int) -> bool:
		var name := Input.get_joy_name(pad)
		return ["PS3", "PS4", "PS5", "DualS", "Sony"].any(func(part: String) -> bool: return part in name))


## "D-pad up, down" instead of "D-pad up, D-pad down", and "Right stick" for all four ways of it.
static func together(names: Array) -> String:
	var parts := []
	for name: String in names:
		var cut := name.rfind(" ")
		if cut > 0 and parts and parts[-1][0] == name.left(cut):
			parts[-1].append(name.substr(cut + 1))
		else:
			parts.append([name.left(cut), name.substr(cut + 1)] if cut > 0 else [name])
	return ", ".join(parts.map(func(part: Array) -> String:
		return part[0] if part.size() in [1, 5] else part[0] + " " + ", ".join(part.slice(1))))
