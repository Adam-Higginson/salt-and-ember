@tool
class_name SeNamePrompt
extends PopupPanel
## Asks for the name of a new thing ("Name the new shot"), in plain words. It
## says why a name won't do as it is typed, and Enter accepts it. For a popup
## under the button that asked ([method ask]) or at a spot on screen
## ([method ask_at]), never a window in the middle of the screen.

## A name that will do was accepted.
signal named(title: String)

const WIDTH: int = 280

var _heading: Label
var _field: LineEdit
var _problem: Label
var _accept: Button
## Why a name won't do, or "": takes the name.
var _check: Callable


func _init() -> void:
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	lines.custom_minimum_size.x = SeStyle.px(WIDTH)
	add_child(lines)
	_heading = Label.new()
	_heading.theme_type_variation = &"SeHeading"
	_heading.uppercase = true
	lines.add_child(_heading)
	_field = LineEdit.new()
	_field.text_changed.connect(_on_typed.unbind(1))
	_field.text_submitted.connect(accept.unbind(1))
	lines.add_child(_field)
	_problem = Label.new()
	_problem.theme_type_variation = &"SeBad"
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_problem)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	lines.add_child(buttons)
	_accept = Button.new()
	_accept.theme_type_variation = &"SePrimary"
	_accept.pressed.connect(accept)
	buttons.add_child(_accept)
	var cancel: Button = Button.new()
	cancel.theme_type_variation = &"SeButton"
	cancel.text = "Cancel"
	cancel.pressed.connect(hide)
	buttons.add_child(cancel)


## Opens under [param anchor] asking [param heading], with [param accept_label]
## on its button. [param check] takes a name and returns why it won't do, or "".
## [param text] is in the field to start with, selected so typing replaces it.
func ask(anchor: Control, heading: String, accept_label: String, check: Callable,
		placeholder: String = "", text: String = "") -> void:
	_set_up(heading, accept_label, check, placeholder, text)
	_heading.theme_type_variation = &"SeHeading"
	_heading.uppercase = true
	_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	if anchor != null and anchor.is_visible_in_tree():
		var at: Vector2 = anchor.get_screen_position() + Vector2(0, anchor.size.y)
		popup(Rect2i(Vector2i(at), Vector2i.ZERO))
		_field.grab_focus()
	else:
		popup_centered()
	_field.select_all()


## Asks [param question], a whole sentence, at [param at] on screen, with
## [param text] in the field. Any name but an empty one will do.
func ask_at(at: Vector2, question: String, accept_label: String, text: String = "") -> void:
	_set_up(question, accept_label, Callable(), "", text)
	_heading.theme_type_variation = &""
	_heading.uppercase = false
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup(Rect2i(Vector2i(at), Vector2i.ZERO))
	# Deferred: whatever was clicked to ask may still take the focus back.
	_field.grab_focus.call_deferred()
	_field.select_all.call_deferred()


## Types [param title] and takes it, as the user would.
func answer(title: String) -> void:
	write(title)
	accept()


## Puts [param title] in the field, as if typed.
func write(title: String) -> void:
	_field.text = title
	_on_typed()


## Takes the name typed if it will do. Returns whether it did.
func accept() -> bool:
	var title: String = _field.text.strip_edges()
	if title.is_empty() or not _why_not(title).is_empty():
		_on_typed()
		return false
	hide()
	named.emit(title)
	return true


func se_report() -> Dictionary:
	return {"kind": "name", "open": visible, "heading": _heading.text, "text": _field.text,
			"problem": _problem.text if _problem.visible else "", "accept": _accept.text,
			"enabled": not _accept.disabled}


func _set_up(heading: String, accept_label: String, check: Callable, placeholder: String,
		text: String) -> void:
	_heading.text = heading
	_accept.text = accept_label
	_check = check
	_field.placeholder_text = placeholder
	write(text)


func _why_not(title: String) -> String:
	if not _check.is_valid():
		return ""
	var said: String = _check.call(title)
	return said


func _on_typed() -> void:
	var title: String = _field.text.strip_edges()
	var problem: String = "" if title.is_empty() else _why_not(title)
	_problem.text = problem
	_problem.visible = not problem.is_empty()
	_accept.disabled = title.is_empty() or not problem.is_empty()
	# The popup grows and shrinks with what it says.
	reset_size.call_deferred()
