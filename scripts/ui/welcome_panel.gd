class_name WelcomePanel
extends VBoxContainer
## First-start page shown once before the main menu: what the game is, the
## basic controls, and a choice of handling (Arcade / Sport / Sim). After
## LET'S RACE it never shows again (GameSettings.welcome_seen).

## Emitted when the player leaves the page (LET'S RACE, or Esc / B).
signal closed

## One line per handling profile, in HandlingAssists profile order.
const HANDLING_TEXT: PackedStringArray = [
	"Strong assists and forgiving grip. Best for a gamepad.",
	"Some help with braking and slides. For confident drivers.",
	"No assists: you control every slide. For a wheel or experts.",
]


var _handling: OptionRow
var _handling_text: Label


func _ready() -> void:
	GameSettings.ensure_loaded()
	add_theme_constant_override("separation", 8)
	add_child(MenuStyle.label("WELCOME TO RRS", 40, MenuStyle.ACCENT))
	for line in lines():
		var l := MenuStyle.label(line, 20, MenuStyle.SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(880, 0)
		add_child(l)
	add_child(MenuStyle.section("PICK YOUR HANDLING  (you can change it in SETTINGS)"))
	var names := PackedStringArray()
	for n in HandlingAssists.PROFILE_NAMES:
		names.append(n.to_upper())
	_handling = OptionRow.create("HANDLING", names, GameSettings.handling_profile)
	_handling.custom_minimum_size = Vector2(640, 0)
	_handling.add_theme_font_size_override("font_size", 26)
	_handling.value_changed.connect(func(i: int) -> void:
		GameSettings.handling_profile = i
		_handling_text.text = HANDLING_TEXT[i])
	add_child(_handling)
	_handling_text = MenuStyle.label(HANDLING_TEXT[_handling.index], 18, MenuStyle.DIM)
	add_child(_handling_text)
	add_child(MenuStyle.button("LET'S RACE", _done))


## The page text. The controls named are the player's current ones (ControlBindings).
static func lines() -> PackedStringArray:
	var p1 := ControlBindings.P1
	var pad := ControlBindings.PAD
	return PackedStringArray([
		"Race fictional cars on circuits and rallycross tracks against AI rivals, or a friend in split screen.",
		"Throttle: RT / %s.   Brake and reverse: LT / %s.   Steer: left stick / %s %s.   Handbrake: %s / %s." % [
			ControlBindings.label("throttle", p1), ControlBindings.label("brake", p1),
			ControlBindings.label("steer_left", p1), ControlBindings.label("steer_right", p1),
			ControlBindings.label("handbrake", pad), ControlBindings.label("handbrake", p1)],
		"Off the track or upside down? Recover puts you back on the road: %s / %s." % [
			ControlBindings.label("recover", pad), ControlBindings.label("recover", p1)],
		"Tournament: a series of races. Earn money, buy upgrades between rounds, win the title.",
		"Keys, buttons, screen and sound can be changed any time in CONTROLS and SETTINGS.",
	])


## Gives keyboard and gamepad focus to the handling choice.
func focus_first() -> void:
	_handling.grab_focus.call_deferred()


func _done() -> void:
	GameSettings.welcome_seen = true
	GameSettings.save()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_done()
