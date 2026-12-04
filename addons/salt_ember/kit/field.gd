@tool
class_name SeField
extends VBoxContainer
## A named input in a small form: what it is, over its control.

var control: Control
var _title: Label


func _init(title: String, input: Control) -> void:
	add_theme_constant_override(&"separation", SeStyle.px(2))
	_title = Label.new()
	_title.theme_type_variation = &"SeSmall"
	_title.text = title
	add_child(_title)
	control = input
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(control)


func se_report() -> Dictionary:
	var value: Variant = ""
	if control is LineEdit:
		value = (control as LineEdit).text
	elif control is SeChoice:
		value = (control as SeChoice).chosen_words()
	elif control is CheckBox:
		value = (control as CheckBox).button_pressed
	elif control is Button:
		value = (control as Button).text
	return {"kind": "field", "title": _title.text, "value": value}
