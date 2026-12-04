@tool
class_name SeCommands
extends RefCounted
## Every action the workspace offers, by id. Buttons are made from these and
## keys run the same ones.

## Something that decides whether commands are enabled may have changed.
signal changed

var _commands: Dictionary[StringName, SeCommand] = {}
var _order: Array[StringName] = []


## Adds [param command], replacing one with the same id.
func add(command: SeCommand) -> SeCommand:
	if not _commands.has(command.id):
		_order.append(command.id)
	_commands[command.id] = command
	return command


## The command [param id], or null.
func find(id: StringName) -> SeCommand:
	return _commands[id] if _commands.has(id) else null


## Every command, in the order added.
func all() -> Array[SeCommand]:
	var found: Array[SeCommand] = []
	for id: StringName in _order:
		found.append(_commands[id])
	return found


## Runs [param id] if it exists and is enabled. Returns whether it ran.
func run(id: StringName) -> bool:
	var command: SeCommand = find(id)
	if command == null or not command.is_enabled():
		return false
	command.run()
	return true


## Runs the command whose key [param event] is. Returns whether one ran, so the
## event can be marked as handled.
func handle_key(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	var pressed: int = key.get_keycode_with_modifiers()
	for command: SeCommand in all():
		if command.keys != KEY_NONE and command.keys == pressed:
			return run(command.id)
	return false


## Tells the buttons to check again whether they're enabled.
func refresh() -> void:
	changed.emit()
