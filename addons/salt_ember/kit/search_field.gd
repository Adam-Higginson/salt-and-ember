@tool
class_name SeSearchField
extends LineEdit
## The field that narrows a list, with its own clear button.


func _init(placeholder: String = "Search…") -> void:
	placeholder_text = placeholder
	clear_button_enabled = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func se_report() -> Dictionary:
	return {"kind": "search", "text": text, "placeholder": placeholder_text}
