class_name InputActions
extends RefCounted
## Registers the game's input actions (keyboard + gamepad) at startup.
## Actions already defined in Project Settings are left alone.


## Stick drift is usually below 0.1; triggers rest at 0.
const STICK_DEADZONE := 0.12
const TRIGGER_DEADZONE := 0.04


## Registers every input action and its default keys and gamepad buttons.
## The driving controls (throttle, brake, steering, gears, camera...) come
## from ControlBindings, including the player's remapped keys. Safe to call
## more than once.
static func ensure() -> void:
	ControlBindings.apply()
	_add("toggle_transmission", [_key(KEY_M)])
	_add("restart", [_key(KEY_BACKSPACE), _button(JOY_BUTTON_BACK)])
	_add("cycle_profile", [_key(KEY_P)])
	_add("toggle_telemetry", [_key(KEY_F1), _key(KEY_T)])
	_add("toggle_help", [_key(KEY_H)])
	_add("cycle_look", [_key(KEY_V)])
	_add("switch_track", [_key(KEY_F2)])
	_add("versus_mode", [_key(KEY_F3)])
	_add("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	# Right stick: look at the car from the side it points to.
	for prefix_device: Array in [["", -1], ["p1_", 0], ["p2_", 1]]:
		var pre: String = prefix_device[0]
		var dev: int = prefix_device[1]
		_add(StringName(pre + "look_left"), [_axis(JOY_AXIS_RIGHT_X, -1.0, dev)], 0.2)
		_add(StringName(pre + "look_right"), [_axis(JOY_AXIS_RIGHT_X, 1.0, dev)], 0.2)
		_add(StringName(pre + "look_up"), [_axis(JOY_AXIS_RIGHT_Y, -1.0, dev)], 0.2)
		_add(StringName(pre + "look_down"), [_axis(JOY_AXIS_RIGHT_Y, 1.0, dev)], 0.2)

	# Godot's built-in menu actions only listen to the keyboard for select /
	# back: add every gamepad's A and B so pads can pick menu items.
	_add_event_if_missing("ui_accept", _button(JOY_BUTTON_A))
	_add_event_if_missing("ui_cancel", _button(JOY_BUTTON_B))
	# Menus where both players choose at once (car select).
	_add_menu(1, 0, {"up": [KEY_W], "down": [KEY_S], "left": [KEY_A], "right": [KEY_D],
		"accept": [KEY_SPACE, KEY_E], "back": [KEY_Q], "alt": [KEY_R]})
	_add_menu(2, 1, {"up": [KEY_UP], "down": [KEY_DOWN], "left": [KEY_LEFT], "right": [KEY_RIGHT],
		"accept": [KEY_ENTER, KEY_KP_ENTER], "back": [KEY_BACKSPACE], "alt": [KEY_L]})
	# Extra menu button (livery on / off): Y on any pad, R or L.
	_add("menu_alt", [_key(KEY_R), _key(KEY_L), _button(JOY_BUTTON_Y)])
	# "I'm done" from anywhere on a screen (tournament shop READY): START on
	# that player's pad, Tab (P1) or right Shift (P2).
	_add("p1_menu_ready", [_key(KEY_TAB), _button(JOY_BUTTON_START, 0)])
	_add("p2_menu_ready", [_key_at(KEY_SHIFT, KEY_LOCATION_RIGHT), _button(JOY_BUTTON_START, 1)])


## Adds "p<player>_menu_<up/down/left/right/accept/back>": keys plus that player's gamepad.
static func _add_menu(player: int, device: int, keys: Dictionary) -> void:
	var pad := {
		"up": [_axis(JOY_AXIS_LEFT_Y, -1.0, device), _button(JOY_BUTTON_DPAD_UP, device)],
		"down": [_axis(JOY_AXIS_LEFT_Y, 1.0, device), _button(JOY_BUTTON_DPAD_DOWN, device)],
		"left": [_axis(JOY_AXIS_LEFT_X, -1.0, device), _button(JOY_BUTTON_DPAD_LEFT, device)],
		"right": [_axis(JOY_AXIS_LEFT_X, 1.0, device), _button(JOY_BUTTON_DPAD_RIGHT, device)],
		"accept": [_button(JOY_BUTTON_A, device)],
		"back": [_button(JOY_BUTTON_B, device)],
		"alt": [_button(JOY_BUTTON_Y, device)],
	}
	for action: String in keys:
		var events: Array = []
		for code: Key in keys[action]:
			events.append(_key(code))
		events.append_array(pad[action])
		_add(StringName("p%d_menu_%s" % [player, action]), events, 0.5)


## `deadzone` applies to analog sticks/triggers; Godot rescales what is left
## to 0..1, so partial stick and trigger movement comes through smoothly.
static func _add(action: StringName, events: Array, deadzone: float = 0.5) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, deadzone)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


static func _add_event_if_missing(action: StringName, event: InputEvent) -> void:
	if InputMap.has_action(action) and not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


## A key on one side of the keyboard only (left / right Shift, Ctrl...).
static func _key_at(code: Key, location: KeyLocation) -> InputEventKey:
	var e := _key(code)
	e.location = location
	return e


static func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


static func _axis(axis: JoyAxis, value: float, device: int = -1) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = axis
	e.axis_value = value
	return e


static func _button(button: JoyButton, device: int = -1) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = button
	return e
