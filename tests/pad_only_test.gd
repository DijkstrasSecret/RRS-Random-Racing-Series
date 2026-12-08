extends SceneTree
## Plays through the menus with gamepad buttons only (pad 1: D-pad, A, B,
## START), as on a Steam Deck with no keyboard or mouse:
## first-start welcome -> settings (scrolls to the bottom) -> controls (a remap
## cancelled with START) -> credits -> garage -> tournament menu -> race (car,
## track, race settings) -> pause -> main menu.
## Restores the saved settings afterwards; never writes the controls file.
## Run: Godot_console.exe --headless --fixed-fps 120 --path . -s res://tests/pad_only_test.gd

var _ok := true
var _backup: PackedByteArray
var _had_settings := false


func _init() -> void:
	_had_settings = FileAccess.file_exists(GameSettings.PATH)
	if _had_settings:
		_backup = FileAccess.get_file_as_bytes(GameSettings.PATH)
	_run.call_deferred()


func _run() -> void:
	GameSettings.ensure_loaded()
	ControlBindings.use_defaults()
	GameSettings.welcome_seen = false
	GameSettings.ai_count = 3
	GameSettings.ai_tiers = 15
	change_scene_to_file(GameSettings.MAIN_MENU)
	await _frames(30)
	var menu := current_scene

	# Welcome: D-pad down to LET'S RACE, A.
	_check("welcome page first", _visible(menu, "WelcomePanel"))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_check("A on LET'S RACE -> main menu, RACE selected", _focus() == "RACE" and not _visible(menu, "WelcomePanel"))

	# Settings: open, change a value, scroll to the bottom, B back.
	await _down(5)
	await _pad(JOY_BUTTON_A)
	var settings := _find(menu, "SettingsPanel") as SettingsPanel
	var laps := GameSettings.laps
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check("D-pad right changes LAPS", GameSettings.laps != laps)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _down(30)
	var scroll := _find(settings, "ScrollContainer") as ScrollContainer
	_check("D-pad down scrolls the settings to BACK (%s, scroll %d)" % [_focus(), scroll.scroll_vertical],
			_focus() == "BACK" and scroll.scroll_vertical > 0)
	await _pad(JOY_BUTTON_B)
	_check("B leaves the settings", _focus() == "RACE")

	# Controls: A on a key cell starts a remap; START cancels it; B leaves.
	await _down(6)
	await _pad(JOY_BUTTON_A)
	await _frames(3)
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_START)
	_check("START cancels a remap (throttle still %s)" % ControlBindings.label("throttle", ControlBindings.P1),
			ControlBindings.label("throttle", ControlBindings.P1) == "W" and _focus() == "W")
	await _pad(JOY_BUTTON_B)
	_check("B leaves the controls", _focus() == "RACE")

	# Credits and garage open and close.
	await _down(7)
	await _pad(JOY_BUTTON_A)
	_check("credits open", _visible(menu, "CreditsPanel"))
	await _pad(JOY_BUTTON_B)
	await _down(3)
	await _pad(JOY_BUTTON_A)
	_check("garage opens", _visible(menu, "GaragePanel"))
	await _pad(JOY_BUTTON_B)
	_check("B leaves the garage", _focus() == "RACE")

	# Tournament menu opens and B comes back.
	await _down(2)
	await _pad(JOY_BUTTON_A)
	_check("tournament menu: 1 PLAYER selected (%s)" % _focus(), _focus() == "1 PLAYER")
	await _pad(JOY_BUTTON_B)
	_check("B leaves the tournament menu (%s)" % _focus(), _focus() == "RACE")

	# Race: A through car select, track select and race settings.
	await _pad(JOY_BUTTON_A)
	await _frames(5)
	await _pad(JOY_BUTTON_A)
	await _frames(20)
	_check("A picks a car -> track select", _visible(menu, "TrackSelect"))
	await _pad(JOY_BUTTON_A)
	_check("A picks the track -> race settings, START RACE selected",
			_visible(menu, "RaceSettingsPanel") and _focus() == "START RACE")
	await _pad(JOY_BUTTON_A)
	await _frames(40)
	_check("race loaded", current_scene != null and current_scene.name == "CircuitRace")
	await _pad(JOY_BUTTON_START)
	_check("START pauses", paused)
	await _down(4)
	_check("D-pad reaches MAIN MENU (%s)" % _focus(), _focus() == "MAIN MENU")
	await _pad(JOY_BUTTON_A)
	await _frames(30)
	_check("A -> back at the main menu", current_scene != null and current_scene.name == "MainMenu" and not paused)

	if _had_settings:
		var f := FileAccess.open(GameSettings.PATH, FileAccess.WRITE)
		f.store_buffer(_backup)
		f.close()
	elif FileAccess.file_exists(GameSettings.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	print("pad_only_test %s" % ("PASSED" if _ok else "FAILED"))
	quit()


func _check(what: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_ok = false


func _focus() -> String:
	var b := root.gui_get_focus_owner() as Button
	return b.text if b else ""


func _visible(from: Node, cls: String) -> bool:
	var n := _find(from, cls) as Control
	return n != null and n.is_visible_in_tree()


func _find(from: Node, cls: String) -> Node:
	for n in from.find_children("*", cls, true, false):
		return n
	return null


func _down(n: int) -> void:
	for i in n:
		await _pad(JOY_BUTTON_DPAD_DOWN)


func _pad(button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = button
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)
	var up := InputEventJoypadButton.new()
	up.device = 0
	up.button_index = button
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
