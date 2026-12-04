@tool
class_name SeScriptNamePrompt
extends PopupPanel
## A small box asking for a name ("What should the new section be called?"). Enter
## or the button takes it; Esc closes.

## The user gave [param text] (never empty).
signal named(text: String)

const WIDTH: int = 280

var _question: Label
var _field: LineEdit
var _button: Button


func _init() -> void:
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(lines)
	_question = Label.new()
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_question)
	_field = LineEdit.new()
	_field.custom_minimum_size.x = SeStyle.px(WIDTH)
	_field.text_submitted.connect(func(_text: String) -> void: _accept())
	lines.add_child(_field)
	_button = Button.new()
	_button.theme_type_variation = &"SePrimary"
	_button.pressed.connect(_accept)
	lines.add_child(_button)


## Asks [param question] at [param at] (on screen), with [param text] in the field.
func ask(question: String, button: String, at: Vector2, text: String = "") -> void:
	_question.text = question
	_button.text = button
	_field.text = text
	popup(Rect2i(Vector2i(at), Vector2i.ZERO))
	_field.grab_focus.call_deferred()
	_field.select_all.call_deferred()


## Types [param text] and takes it, as the user would.
func answer(text: String) -> void:
	_field.text = text
	_accept()


func se_report() -> Dictionary:
	return {"kind": "prompt", "open": visible, "question": _question.text,
			"text": _field.text}


func _accept() -> void:
	var text: String = _field.text.strip_edges()
	if text.is_empty():
		return
	hide()
	named.emit(text)
