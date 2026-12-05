@tool
class_name SeChoiceField
extends VBoxContainer
## A heading over what is chosen for it, as a button that opens the chooser
## (usually a [SePicker] under [method anchor]). Nothing is typed.

## The button was pressed: show what can be chosen.
signal asked

var _heading: Label
var _button: Button


func _init(heading: String, arrow: Texture2D = null) -> void:
	add_theme_constant_override(&"separation", SeStyle.px(2))
	_heading = Label.new()
	_heading.theme_type_variation = &"SeSmall"
	_heading.text = heading
	add_child(_heading)
	_button = Button.new()
	_button.theme_type_variation = &"SeButton"
	_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_button.icon = arrow
	_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button.focus_mode = Control.FOCUS_ALL
	_button.pressed.connect(asked.emit)
	add_child(_button)


## Shows [param value] as what is chosen.
func set_value(value: String) -> void:
	_button.text = value
	_button.tooltip_text = "%s: %s" % [_heading.text, value]


func value() -> String:
	return _button.text


## What a chooser opens under.
func anchor() -> Control:
	return _button


func se_report() -> Dictionary:
	return {"kind": "choice", "title": _heading.text, "value": _button.text}
