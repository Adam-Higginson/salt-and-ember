@tool
class_name SeSegmented
extends HBoxContainer
## A switch between a few ways of showing the same thing, side by side:
## "Line's shot | Live". One is on at a time.

## The user chose [param id].
signal chosen(id: StringName)

var _buttons: Dictionary[StringName, Button] = {}
var _group: ButtonGroup = ButtonGroup.new()
var _selected: StringName = &""


func _init() -> void:
	add_theme_constant_override(&"separation", 0)


## Adds a choice. The first added is on.
func add_choice(id: StringName, label: String, hint: String = "") -> Button:
	var button: Button = Button.new()
	button.text = label
	button.tooltip_text = hint
	button.toggle_mode = true
	button.button_group = _group
	button.theme_type_variation = &"SeSegment"
	button.pressed.connect(_on_pressed.bind(id))
	add_child(button)
	_buttons[id] = button
	if _selected == &"":
		select(id)
	return button


## Turns [param id] on without saying it was chosen.
func select(id: StringName) -> void:
	if not _buttons.has(id):
		return
	_selected = id
	_buttons[id].set_pressed_no_signal(true)
	for other: StringName in _buttons:
		if other != id:
			_buttons[other].set_pressed_no_signal(false)


func selected() -> StringName:
	return _selected


func se_report() -> Dictionary:
	var labels: PackedStringArray = PackedStringArray()
	for id: StringName in _buttons:
		labels.append(_buttons[id].text)
	return {"kind": "segmented", "choices": labels,
			"selected": _buttons[_selected].text if _buttons.has(_selected) else ""}


func _on_pressed(id: StringName) -> void:
	if id == _selected:
		return
	select(id)
	chosen.emit(id)
