@tool
class_name SeSegments
extends HBoxContainer
## A row of words to switch between the parts of an area, or a few ways of
## showing the same thing ("Line's shot | Live"), one pressed at a time.

## The user chose the part [param id].
signal chosen(id: StringName)

var current: StringName = &""

var _buttons: Dictionary[StringName, Button] = {}
var _group: ButtonGroup = ButtonGroup.new()


func _init() -> void:
	add_theme_constant_override(&"separation", SeStyle.px(2))


func add_part(id: StringName, title: String, icon: Texture2D = null, hint: String = "") -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"SeButton"
	button.toggle_mode = true
	button.button_group = _group
	button.text = title
	button.icon = icon
	button.tooltip_text = hint
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.pressed.connect(choose.bind(id))
	add_child(button)
	_buttons[id] = button


## Shows [param id] as chosen, and says so.
func choose(id: StringName) -> void:
	if not _buttons.has(id):
		return
	select(id)
	chosen.emit(id)


## Shows [param id] as chosen without saying so.
func select(id: StringName) -> void:
	if not _buttons.has(id):
		return
	current = id
	# Setting a button without its signal leaves the group's others pressed.
	for other: StringName in _buttons:
		_buttons[other].set_pressed_no_signal(other == id)


func se_report() -> Dictionary:
	var titles: PackedStringArray = PackedStringArray()
	for button: Button in _buttons.values():
		titles.append(button.text)
	var now: String = _buttons[current].text if _buttons.has(current) else ""
	return {"kind": "segments", "current": now, "titles": titles}
