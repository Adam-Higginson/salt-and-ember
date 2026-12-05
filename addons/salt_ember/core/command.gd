@tool
class_name SeCommand
extends RefCounted
## One thing the user can do. Its button ([SeCommandButton]), tooltip, key and
## enabled state all come from here, so they always agree.

## A stable id, such as [code]home.continue[/code].
var id: StringName
var label: String
## An editor icon's name (such as [code]Play[/code]), or &"".
var icon: StringName = &""
## What more to say in the tooltip, in a sentence.
var tooltip: String = ""
## A key with its modifiers, as in [code]KEY_MASK_ALT | KEY_MASK_SHIFT |
## KEY_E[/code]; 0 for none.
var keys: int = KEY_NONE
## Returns whether it can be done now. Not set means always.
var enabled: Callable
var action: Callable
## Set for a key that only means this in one place (Ctrl+Z in a panel): returns
## whether that is where the user is. Elsewhere the key is left alone.
var key_scope: Callable


func _init(command_id: StringName, command_label: String, command_action: Callable) -> void:
	id = command_id
	label = command_label
	action = command_action


func with_icon(icon_name: StringName) -> SeCommand:
	icon = icon_name
	return self


func with_keys(key_with_modifiers: int) -> SeCommand:
	keys = key_with_modifiers
	return self


func with_tooltip(text: String) -> SeCommand:
	tooltip = text
	return self


## The key only runs this while [param check] returns true.
func keys_only_when(check: Callable) -> SeCommand:
	key_scope = check
	return self


## Whether its key means this command at the moment.
func in_scope() -> bool:
	return not key_scope.is_valid() or key_scope.call() == true


## [param check] returns whether the command can be done now.
func when(check: Callable) -> SeCommand:
	enabled = check
	return self


func is_enabled() -> bool:
	return not enabled.is_valid() or enabled.call() == true


func run() -> void:
	if is_enabled():
		action.call()


## The key as the user reads it ("Alt+Shift+E"), or "".
func key_text() -> String:
	return OS.get_keycode_string(keys) if keys != KEY_NONE else ""


## What a button or row says on hover: what it does and its key.
func hint() -> String:
	var said: String = label if tooltip.is_empty() else "%s: %s" % [label, tooltip]
	return said if keys == KEY_NONE else "%s (%s)" % [said, key_text()]
