@tool
class_name SeTextField
extends LineEdit
## One line of the user's own words, such as a checkpoint's message. It can
## offer a suggestion, which it goes on replacing until the user types over it.

var _suggested: String = ""


func _init(hint: String = "") -> void:
	placeholder_text = hint
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Puts [param words] in the field, unless the user has written their own.
func suggest(words: String) -> void:
	var untouched: bool = text.is_empty() or text == _suggested
	_suggested = words
	if untouched and text != words:
		text = words


## Empties it, so the next suggestion goes in.
func forget() -> void:
	_suggested = ""
	text = ""


func se_report() -> Dictionary:
	return {"kind": "field", "text": text, "hint": placeholder_text}
