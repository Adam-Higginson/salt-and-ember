@tool
class_name SeToggle
extends CheckBox
## A tick box for a choice that is a [SeCommand]: pressing it runs the command,
## and it shows what [code]is_on[/code] says is true, whatever was clicked.

var _commands: SeCommands
var _id: StringName
var _is_on: Callable


func _init(commands: SeCommands, id: StringName, is_on: Callable) -> void:
	_commands = commands
	_id = id
	_is_on = is_on
	theme_type_variation = &"SeToggle"
	focus_mode = Control.FOCUS_ALL
	var command: SeCommand = commands.find(id)
	text = command.label if command != null else String(id)
	tooltip_text = command.hint() if command != null else ""
	pressed.connect(_on_pressed)
	commands.changed.connect(refresh)
	refresh()


## Checks again whether it can be changed, and whether it is on.
func refresh() -> void:
	var command: SeCommand = _commands.find(_id)
	disabled = command == null or not command.is_enabled()
	var on: bool = _is_on.call() == true
	set_pressed_no_signal(on)


func _on_pressed() -> void:
	_commands.run(_id)
	refresh()
