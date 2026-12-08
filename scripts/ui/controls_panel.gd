class_name ControlsPanel
extends VBoxContainer
## CONTROLS page: every driving control for player 1's keys, player 2's keys
## and the gamepad, and each one can be changed (ControlBindings). Select a
## cell, press Enter / A, then press the new key or button; Esc or START
## cancels. Analog inputs (triggers, sticks) are shown but fixed.

## Emitted when the player leaves the page (BACK or Esc / B).
signal closed

## Fixed controls listed under the table: [what, keys, gamepad].
const FIXED_ROWS := [
	["Pause menu", "Esc", "Start"],
	["Restart race", "Backspace", "Back"],
	["Visual style / telemetry", "V  /  F1", ""],
]

const COLUMNS := [ControlBindings.P1, ControlBindings.P2, ControlBindings.PAD]
const CELL_WIDTH := 250.0

## Cell buttons by "<id>/<column>".
var _cells: Dictionary = {}
## The cell waiting for a key or button: {"id", "column", "button"}; empty when not.
var _capture: Dictionary = {}
var _hint: Label


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	add_child(MenuStyle.label("CONTROLS", 40, MenuStyle.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	for text: String in ["", "PLAYER 1 KEYS", "PLAYER 2 KEYS", "GAMEPAD"]:
		grid.add_child(MenuStyle.label(text, 18, MenuStyle.ACCENT))
	for b: Dictionary in ControlBindings.BINDINGS:
		grid.add_child(MenuStyle.label(b.label, 20, MenuStyle.TEXT))
		for column: String in COLUMNS:
			if column == ControlBindings.PAD and int(b[ControlBindings.PAD]) < 0:
				# A disabled button, so the text lines up with the editable cells.
				var fixed := Button.new()
				fixed.text = b.get("fixed", "")
				fixed.alignment = HORIZONTAL_ALIGNMENT_LEFT
				fixed.custom_minimum_size = Vector2(CELL_WIDTH, 0)
				fixed.add_theme_font_size_override("font_size", 20)
				fixed.add_theme_color_override("font_disabled_color", MenuStyle.DIM)
				fixed.disabled = true
				fixed.focus_mode = Control.FOCUS_NONE
				grid.add_child(fixed)
				continue
			var cell := Button.new()
			cell.alignment = HORIZONTAL_ALIGNMENT_LEFT
			cell.custom_minimum_size = Vector2(CELL_WIDTH, 0)
			cell.add_theme_font_size_override("font_size", 20)
			cell.focus_mode = Control.FOCUS_ALL
			cell.clip_text = true
			cell.mouse_entered.connect(cell.grab_focus)
			var id: String = b.id
			cell.pressed.connect(func() -> void: _start_capture(id, column, cell))
			_cells["%s/%s" % [id, column]] = cell
			grid.add_child(cell)
	add_child(grid)
	var fixed_grid := GridContainer.new()
	fixed_grid.columns = 3
	fixed_grid.add_theme_constant_override("h_separation", 36)
	for row: Array in FIXED_ROWS:
		for c in 3:
			fixed_grid.add_child(MenuStyle.label(str(row[c]), 17, MenuStyle.DIM))
	add_child(fixed_grid)
	_hint = MenuStyle.label("", 17, MenuStyle.DIM)
	add_child(_hint)
	add_child(MenuStyle.button("RESET TO DEFAULTS", func() -> void:
		_capture = {}
		ControlBindings.reset()
		_refresh()))
	add_child(MenuStyle.button("BACK", func() -> void: closed.emit()))
	_refresh()


## Gives keyboard and gamepad focus to the first control cell.
func focus_first() -> void:
	_capture = {}
	_refresh()
	var first: Button = _cells["%s/%s" % [ControlBindings.BINDINGS[0].id, ControlBindings.P1]]
	first.grab_focus.call_deferred()


func _refresh() -> void:
	for key: String in _cells:
		var parts := key.split("/")
		(_cells[key] as Button).text = ControlBindings.label(parts[0], parts[1])
	_hint.text = ("Press the new key   (Esc / START: cancel)" if not _capture.is_empty()
			else "Select a control and press Enter / A to change it.  Split screen: player 1 = gamepad 1, player 2 = gamepad 2.")


func _start_capture(id: String, column: String, cell: Button) -> void:
	_capture = {"id": id, "column": column, "button": cell}
	cell.text = "press a button…" if column == ControlBindings.PAD else "press a key…"
	_hint.text = ("Press the new gamepad button   (Esc / START: cancel)" if column == ControlBindings.PAD
			else "Press the new key   (Esc / START: cancel)")


func _finish_capture() -> void:
	var cell: Button = _capture.button
	_capture = {}
	_refresh()
	cell.grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	var column: String = _capture.column
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ESCAPE:
			_finish_capture()
		elif column != ControlBindings.PAD:
			var bound := InputEventKey.new()
			bound.physical_keycode = k.physical_keycode
			# Shift / Ctrl / Alt keep their side, so P1 and P2 can share one.
			if k.physical_keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
				bound.location = k.location
			ControlBindings.bind(_capture.id, column, bound)
			_finish_capture()
	elif event is InputEventJoypadButton and event.pressed:
		var button := (event as InputEventJoypadButton).button_index
		if button == JOY_BUTTON_START:
			_finish_capture()
		elif column == ControlBindings.PAD and button not in ControlBindings.RESERVED_BUTTONS:
			ControlBindings.bind(_capture.id, column, button)
			_finish_capture()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
