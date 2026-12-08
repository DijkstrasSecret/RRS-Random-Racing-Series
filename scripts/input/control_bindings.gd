class_name ControlBindings
extends RefCounted
## The remappable driving controls: for each action, player 1's keys, player
## 2's keys and one gamepad button. Builds the input actions from these
## defaults plus the player's changes, which are saved to user://controls.cfg.
##
## Each binding feeds three actions, one per input slot (see MF-7):
## - "<id>": single player. Player 1's keys (plus player 2's where
##   `solo_p2` is set, e.g. the arrow keys), and the button on any gamepad.
## - "p1_<id>": split-screen player 1. Player 1's keys, gamepad 0.
## - "p2_<id>": split-screen player 2. Player 2's keys, gamepad 1.
## Analog inputs (triggers, sticks) and the D-pad steering are fixed: they
## are added to every slot and shown, not edited.

const PATH := "user://controls.cfg"

## Column ids, also the keys in controls.cfg.
const P1 := "p1"
const P2 := "p2"
const PAD := "pad"

## Remappable actions in the order the CONTROLS page lists them.
## p1 / p2: default keys (a Key, or [Key, KeyLocation] for one side only).
## pad: default gamepad button, -1 = none (then `fixed` names the analog input).
## solo_p2: single player also listens to player 2's keys.
## deadzone: for the analog inputs, 0..1.
const BINDINGS := [
	{"id": "throttle", "label": "Throttle", P1: [KEY_W], P2: [KEY_UP], PAD: -1, "fixed": "RT", "solo_p2": true, "deadzone": InputActions.TRIGGER_DEADZONE},
	{"id": "brake", "label": "Brake / reverse", P1: [KEY_S], P2: [KEY_DOWN], PAD: -1, "fixed": "LT", "solo_p2": true, "deadzone": InputActions.TRIGGER_DEADZONE},
	{"id": "steer_left", "label": "Steer left", P1: [KEY_A], P2: [KEY_LEFT], PAD: -1, "fixed": "Stick / D-pad", "solo_p2": true, "deadzone": InputActions.STICK_DEADZONE},
	{"id": "steer_right", "label": "Steer right", P1: [KEY_D], P2: [KEY_RIGHT], PAD: -1, "fixed": "Stick / D-pad", "solo_p2": true, "deadzone": InputActions.STICK_DEADZONE},
	{"id": "handbrake", "label": "Handbrake", P1: [KEY_SPACE], P2: [KEY_SLASH, KEY_KP_0], PAD: JOY_BUTTON_A},
	{"id": "shift_up", "label": "Shift up", P1: [KEY_E], P2: [KEY_PERIOD], PAD: JOY_BUTTON_RIGHT_SHOULDER},
	{"id": "shift_down", "label": "Shift down", P1: [KEY_Q], P2: [KEY_COMMA], PAD: JOY_BUTTON_LEFT_SHOULDER},
	{"id": "recover", "label": "Recover car", P1: [KEY_R], P2: [KEY_ENTER, KEY_KP_ENTER], PAD: JOY_BUTTON_Y},
	{"id": "nitro", "label": "Nitro (tournament)", P1: [[KEY_SHIFT, KEY_LOCATION_LEFT]], P2: [[KEY_SHIFT, KEY_LOCATION_RIGHT]],
		PAD: JOY_BUTTON_X, "solo_p2": true},
	{"id": "tactical", "label": "Item (tournament)", P1: [KEY_R], P2: [[KEY_CTRL, KEY_LOCATION_RIGHT]], PAD: JOY_BUTTON_Y},
	{"id": "cycle_camera", "label": "Camera", P1: [KEY_C], P2: [KEY_APOSTROPHE], PAD: JOY_BUTTON_RIGHT_STICK},
	{"id": "camera_left", "label": "Camera angle left", P1: [KEY_Z], P2: [KEY_KP_4], PAD: -1, "fixed": "Right stick"},
	{"id": "camera_right", "label": "Camera angle right", P1: [KEY_X], P2: [KEY_KP_6], PAD: -1, "fixed": "Right stick"},
	{"id": "look_back", "label": "Look back", P1: [KEY_B], P2: [KEY_KP_8], PAD: -1, "fixed": "Right stick"},
]

## Gamepad buttons that can't be bound: START pauses (and cancels a remap),
## BACK restarts, the guide button belongs to the system.
const RESERVED_BUTTONS: Array[JoyButton] = [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]

const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L-stick click", JOY_BUTTON_RIGHT_STICK: "R-stick click",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "Paddle 1", JOY_BUTTON_PADDLE2: "Paddle 2",
	JOY_BUTTON_PADDLE3: "Paddle 3", JOY_BUTTON_PADDLE4: "Paddle 4", JOY_BUTTON_TOUCHPAD: "Touchpad",
}

## The player's changes: id -> {P1: InputEventKey, P2: InputEventKey, PAD: int}.
static var _changes: Dictionary = {}
static var _loaded := false
## False in tests: changes stay in memory and controls.cfg is never written.
static var _persist := true


## Reads user://controls.cfg once and (re)builds every remappable action.
static func apply() -> void:
	if not _loaded:
		_loaded = true
		_load()
	for b: Dictionary in BINDINGS:
		_build(b)


## Puts every control back to its default, saves, and rebuilds the actions.
static func reset() -> void:
	_changes.clear()
	save()
	apply()


## Tests call this so a player's saved controls don't change their results
## (and their own changes are never saved over the player's file).
static func use_defaults() -> void:
	_changes.clear()
	_loaded = true
	_persist = false


## The keys (column P1 / P2) or gamepad button (column PAD, an int, -1 =
## fixed) bound to `id` right now.
static func current(id: String, column: String) -> Variant:
	var changed: Dictionary = _changes.get(id, {})
	if changed.has(column):
		return [changed[column]] if column != PAD else changed[column]
	var b := binding(id)
	if column == PAD:
		return b[PAD]
	var keys: Array[InputEventKey] = []
	for k: Variant in b[column]:
		keys.append(_key_event(k))
	return keys


## Binds a key (column P1 / P2, an InputEventKey) or a gamepad button (column
## PAD, a JoyButton) to `id`. If another action in that column already uses
## it, that action takes the old one instead (a swap), so nothing is lost.
## Saves and rebuilds the actions.
static func bind(id: String, column: String, value: Variant) -> void:
	var old: Variant = current(id, column)
	for b: Dictionary in BINDINGS:
		var other: String = b.id
		if other == id or (column == PAD and int(b[PAD]) < 0):
			continue
		if _same(current(other, column), value, column):
			_store(other, column, old[0] if column != PAD else old)
	_store(id, column, value)
	save()
	apply()


## Text for a control cell: key names joined with " / ", a button name, or
## the fixed analog input.
static func label(id: String, column: String) -> String:
	var value: Variant = current(id, column)
	if column == PAD:
		return binding(id).get("fixed", "") if int(value) < 0 else button_name(int(value))
	var names := PackedStringArray()
	for k: InputEventKey in value:
		names.append(key_name(k))
	return " / ".join(names)


## Readable name of a keyboard key, e.g. "W", "L-Shift", "Kp 0".
static func key_name(k: InputEventKey) -> String:
	# The physical key's name in the player's keyboard layout (AZERTY shows
	# "Z" where QWERTY has W); without a real display, the US name.
	# Keypad keys keep their own names ("Kp 4", not "Left" with Num Lock off).
	var code := k.physical_keycode
	var keypad := code >= KEY_KP_MULTIPLY and code <= KEY_KP_9
	if not keypad and DisplayServer.get_name() not in ["headless", "Web"]:
		code = DisplayServer.keyboard_get_keycode_from_physical(code)
	var text := OS.get_keycode_string(code)
	if text.length() == 1:
		text = text.to_upper()
	match k.location:
		KEY_LOCATION_LEFT:
			return "L-" + text
		KEY_LOCATION_RIGHT:
			return "R-" + text
	return text


## Readable name of a gamepad button (Xbox layout), e.g. "RB".
static func button_name(button: int) -> String:
	return BUTTON_NAMES.get(button, "Button %d" % button)


## The BINDINGS entry for `id`.
static func binding(id: String) -> Dictionary:
	for b: Dictionary in BINDINGS:
		if b.id == id:
			return b
	push_error("ControlBindings: no binding %s" % id)
	return {}


## Writes the player's changes to user://controls.cfg (an empty file = all defaults).
static func save() -> void:
	if not _persist:
		return
	var cfg := ConfigFile.new()
	for id: String in _changes:
		var c: Dictionary = _changes[id]
		for column: String in [P1, P2]:
			if c.has(column):
				var k: InputEventKey = c[column]
				cfg.set_value(id, column, [int(k.physical_keycode), int(k.location)])
		if c.has(PAD):
			cfg.set_value(id, PAD, int(c[PAD]))
	cfg.save(PATH)


static func _load() -> void:
	_changes.clear()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for id: String in cfg.get_sections():
		if binding(id).is_empty():
			continue
		for column: String in [P1, P2]:
			var v: Variant = cfg.get_value(id, column, null)
			if v is Array and (v as Array).size() == 2:
				_store(id, column, _key_event([int(v[0]), int(v[1])]))
		var pad: Variant = cfg.get_value(id, PAD, null)
		if pad != null and int(binding(id)[PAD]) >= 0:
			_store(id, PAD, int(pad))


static func _store(id: String, column: String, value: Variant) -> void:
	if not _changes.has(id):
		_changes[id] = {}
	_changes[id][column] = value


static func _same(current_value: Variant, value: Variant, column: String) -> bool:
	if column == PAD:
		return int(current_value) == int(value)
	var k: InputEventKey = value
	for c: InputEventKey in current_value:
		if c.physical_keycode == k.physical_keycode and (c.location == k.location
				or c.location == KEY_LOCATION_UNSPECIFIED or k.location == KEY_LOCATION_UNSPECIFIED):
			return true
	return false


## Rebuilds "<id>", "p1_<id>" and "p2_<id>" from the current binding.
static func _build(b: Dictionary) -> void:
	var id: String = b.id
	var p1: Array = current(id, P1)
	var p2: Array = current(id, P2)
	var pad: int = current(id, PAD)
	var solo_keys := p1.duplicate()
	if b.get("solo_p2", false):
		solo_keys.append_array(p2)
	for slot: Array in [["", solo_keys, -1], ["p1_", p1, 0], ["p2_", p2, 1]]:
		var events: Array = []
		for k: InputEventKey in slot[1]:
			events.append(k.duplicate())
		var device: int = slot[2]
		if pad >= 0:
			events.append(_button(pad, device))
		events.append_array(_fixed_pad(id, device))
		_replace(StringName(slot[0] + id), events, b.get("deadzone", 0.5))


## The analog inputs and D-pad steering that every slot keeps.
static func _fixed_pad(id: String, device: int) -> Array:
	match id:
		"throttle":
			return [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0, device)]
		"brake":
			return [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0, device)]
		"steer_left":
			return [_axis(JOY_AXIS_LEFT_X, -1.0, device), _button(JOY_BUTTON_DPAD_LEFT, device)]
		"steer_right":
			return [_axis(JOY_AXIS_LEFT_X, 1.0, device), _button(JOY_BUTTON_DPAD_RIGHT, device)]
	return []


static func _replace(action: StringName, events: Array, deadzone: float) -> void:
	if InputMap.has_action(action):
		InputMap.action_erase_events(action)
		InputMap.action_set_deadzone(action, deadzone)
	else:
		InputMap.add_action(action, deadzone)
	for e: InputEvent in events:
		InputMap.action_add_event(action, e)


## A default key from BINDINGS (Key, or [Key, KeyLocation]) as an event.
static func _key_event(k: Variant) -> InputEventKey:
	var e := InputEventKey.new()
	if k is Array:
		e.physical_keycode = k[0]
		e.location = k[1]
	else:
		e.physical_keycode = k
	return e


static func _axis(axis: JoyAxis, value: float, device: int) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = axis
	e.axis_value = value
	return e


static func _button(button: int, device: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = button as JoyButton
	return e
