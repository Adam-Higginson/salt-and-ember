@tool
class_name SeCommandButton
extends Button
## A button for a [SeCommand]: its label, icon, tooltip (with its key) and
## enabled state always agree with the command, and pressing it runs it.

var _commands: SeCommands
var _id: StringName


## [param primary] is the one main action of a card or area (ember).
## [param short_label] replaces the command's label when the place already
## says what it's about.
func _init(commands: SeCommands, id: StringName, editor: SeEditor, primary: bool = false,
		short_label: String = "") -> void:
	_commands = commands
	_id = id
	var command: SeCommand = commands.find(id)
	if command == null:
		text = String(id)
		disabled = true
		return
	text = short_label if not short_label.is_empty() else command.label
	if command.icon != &"":
		icon = editor.icon(command.icon)
	tooltip_text = command.hint()
	theme_type_variation = &"SePrimary" if primary else &"SeButton"
	focus_mode = Control.FOCUS_ALL
	pressed.connect(_on_pressed)
	commands.changed.connect(refresh)
	refresh()


func command_id() -> StringName:
	return _id


## Checks again whether the command can be done.
func refresh() -> void:
	var command: SeCommand = _commands.find(_id)
	disabled = command == null or not command.is_enabled()


func _on_pressed() -> void:
	_commands.run(_id)
