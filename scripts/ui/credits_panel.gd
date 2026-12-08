class_name CreditsPanel
extends VBoxContainer
## Credits page: who made what, the music and asset licences, and the Godot
## Engine licence with its third-party notices (read from the engine itself, so
## they always match the engine version the game was exported with).
## Up / down (keys, D-pad or left stick) or the mouse wheel scroll it.

## Emitted when the player leaves the page (BACK or Esc / B).
signal closed

## Scroll speed for keys, D-pad and stick, in pixels per second.
const SCROLL_SPEED := 700.0

## Music in soundtrack/: [title, artist, Pixabay id]. Pixabay Content License,
## credit optional but given.
const MUSIC := [
	["Racing Racing Music", "gr0za", "630137"],
	["Racing Speed Brass Music", "gr0za", "610347"],
	["Racing", "kulakovka", "281126"],
	["Extreme Racing", "StudioKolomna", "636589"],
]

## The circuit outlines in TrackList are based on this MIT-licensed data set.
const CIRCUIT_DATA_LICENSE := "MIT License

Copyright (c) 2019-2025 Tomislav Bacinger

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."

var _text: RichTextLabel


func _ready() -> void:
	add_child(MenuStyle.label("CREDITS", 40, MenuStyle.ACCENT))
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = true
	_text.selection_enabled = false
	_text.focus_mode = Control.FOCUS_NONE
	_text.custom_minimum_size = Vector2(980, 600)
	_text.add_theme_font_size_override("normal_font_size", 18)
	_text.add_theme_font_size_override("bold_font_size", 22)
	_text.add_theme_color_override("default_color", MenuStyle.SOFT)
	_text.text = credits_bbcode()
	add_child(_text)
	add_child(MenuStyle.label("Up / down: scroll      Esc / B: back", 17, MenuStyle.DIM))
	add_child(MenuStyle.button("BACK", func() -> void: closed.emit()))


## Gives focus to BACK and scrolls back to the top.
func focus_first() -> void:
	_text.scroll_to_line(0)
	MenuStyle.focus_first(self)


## The whole credits page as BBCode: game, music, assets, then every licence.
static func credits_bbcode() -> String:
	var t := PackedStringArray()
	t.append(_head("RRS – RANDOM RACING SERIES"))
	t.append("Game design, code, cars, tracks and sound effects: the RRS team.")
	t.append("All cars and teams are fictional. Any likeness to real vehicles, brands or circuits is for parody and does not imply endorsement.")
	t.append(_head("MUSIC"))
	t.append("From Pixabay (pixabay.com), used under the Pixabay Content License:")
	for m: Array in MUSIC:
		t.append("  \"%s\" by %s (pixabay.com/music/%s)" % [m[0], m[1], m[2]])
	t.append(_head("ASSETS"))
	t.append("Retro hatch model: \"PSX Style Cars\" by GGBot (ggbot.itch.io), CC0 1.0 (public domain).")
	t.append("Circuit outlines based on \"f1-circuits\" by Tomislav Bacinger (github.com/bacinger/f1-circuits), MIT License:")
	t.append("[font_size=14]%s[/font_size]" % _escape(CIRCUIT_DATA_LICENSE))
	t.append(_head("GODOT ENGINE"))
	t.append("This game uses Godot Engine, available under the following license:")
	t.append("[font_size=14]%s[/font_size]" % _escape(Engine.get_license_text()))
	t.append(_head("THIRD-PARTY COMPONENTS IN GODOT ENGINE"))
	for c: Dictionary in Engine.get_copyright_info():
		t.append("[b]%s[/b]" % _escape(str(c.name)))
		for part: Dictionary in c.parts:
			var lines := PackedStringArray()
			for who: String in part.copyright:
				lines.append("  © " + who)
			lines.append("  License: " + str(part.license))
			t.append("[font_size=14]%s[/font_size]" % _escape("\n".join(lines)))
	t.append(_head("LICENSE TEXTS"))
	var licenses := Engine.get_license_info()
	for license_name: String in licenses:
		t.append("[b]%s[/b]" % _escape(license_name))
		t.append("[font_size=14]%s[/font_size]" % _escape(str(licenses[license_name])))
	return "\n\n".join(t)


static func _head(title: String) -> String:
	return "[color=#ffc733][b]%s[/b][/color]" % title


## Stops "[" in licence texts being read as BBCode tags.
static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dir := Input.get_axis("ui_up", "ui_down")
	if absf(dir) > 0.2:
		var bar := _text.get_v_scroll_bar()
		bar.value = clampf(bar.value + dir * SCROLL_SPEED * delta, 0.0, bar.max_value)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
