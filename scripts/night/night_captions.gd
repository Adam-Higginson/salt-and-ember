extends CanvasLayer
## Timed dialogue for the night shots. A newer line may interrupt an old one.

var _words: Label = Label.new()
var _sequence: int = 0


func _ready() -> void:
	layer = 7
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_words.anchor_left = 0.08
	_words.anchor_right = 0.92
	_words.anchor_top = 0.72
	_words.anchor_bottom = 0.92
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.theme_type_variation = &"HudLabel"
	_words.add_theme_color_override(&"font_color", Color("fff2d3"))
	_words.add_theme_color_override(&"font_outline_color", Color("0a1019ee"))
	_words.add_theme_constant_override(&"outline_size", 7)
	_words.add_theme_font_size_override(&"font_size", 21)


func say(speaker: String, line: String, seconds: float) -> void:
	_sequence += 1
	var cue: int = _sequence
	_words.text = line if speaker.is_empty() else "%s   —   %s" % [speaker, line]
	await get_tree().create_timer(seconds, false).timeout
	if cue == _sequence:
		clear()


func clear() -> void:
	_sequence += 1
	_words.text = ""
