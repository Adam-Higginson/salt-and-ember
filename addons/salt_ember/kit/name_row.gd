@tool
class_name SeNameRow
extends HBoxContainer
## A name to give something new: a field and a button. Enter does the same as
## the button.

## The user gave [param text].
signal named(text: String)

var _field: LineEdit
var _button: Button


func _init(placeholder: String, button_label: String) -> void:
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	_field = LineEdit.new()
	_field.placeholder_text = placeholder
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.text_submitted.connect(func(_text: String) -> void: submit())
	add_child(_field)
	_button = Button.new()
	_button.text = button_label
	_button.theme_type_variation = &"SeButton"
	_button.pressed.connect(submit)
	add_child(_button)


## Types [param text] into the field.
func type(text: String) -> void:
	_field.text = text


func focus() -> void:
	_field.grab_focus()


## What the empty field asks for.
func placeholder() -> String:
	return _field.placeholder_text


## Gives the name in the field, if there is one.
func submit() -> void:
	var text: String = _field.text.strip_edges()
	if text.is_empty():
		return
	_field.text = ""
	# So whatever shows the new thing isn't held back by a field being typed in.
	_field.release_focus()
	named.emit(text)


func se_report() -> Dictionary:
	return {"kind": "name", "placeholder": _field.placeholder_text, "text": _field.text,
			"button": _button.text}
