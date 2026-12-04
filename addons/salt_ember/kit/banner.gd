@tool
class_name SeBanner
extends PanelContainer
## A decision that can't wait ("This conversation changed on disk while you had
## unsaved edits"), with its choices as buttons.

var _text: Label
var _buttons: HFlowContainer


func _init(text: String = "", choices: Array[Button] = []) -> void:
	theme_type_variation = &"SeBanner"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(lines)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_text)
	_buttons = HFlowContainer.new()
	_buttons.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	lines.add_child(_buttons)
	set_content(text, choices)


func set_content(text: String, choices: Array[Button]) -> void:
	_text.text = text
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	for choice: Button in choices:
		if choice.theme_type_variation == &"":
			choice.theme_type_variation = &"SeButton"
		_buttons.add_child(choice)


func se_report() -> Dictionary:
	var choices: PackedStringArray = PackedStringArray()
	for button: Button in _buttons.get_children():
		choices.append(button.text)
	return {"kind": "banner", "text": _text.text, "actions": choices}
