@tool
class_name SeStudioArea
extends SeLazyArea
## Studio (#350): checkpoints, the backup and updates. This registers the
## commands. What is shown, and the work behind most of them, is
## [code]SeStudioPanel[/code]'s, loaded the first time it is wanted (see
## [SeLazyArea]).

const ORDER: int = 70
const TITLE: String = "Studio"
const ICON: String = "Save"

const SAVE_COMMAND: StringName = &"studio.save_checkpoint"
const UPDATE_COMMAND: StringName = &"studio.update"
const UPDATE_NOW_COMMAND: StringName = &"studio.update_now"
const NOT_NOW_COMMAND: StringName = &"studio.not_now"
const LOOK_COMMAND: StringName = &"studio.look"
const GUIDE_COMMAND: StringName = &"studio.guide"
const GUIDE: String = "res://docs/working-in-the-editor.md"
const PANEL: String = "res://addons/salt_ember/areas/studio/studio_panel.gd"
## The most changed names in a suggested message, written out.
const NAMES_SUGGESTED: int = 2


## A checkpoint message from what has changed: [param names] in plain words.
static func suggested_message(names: PackedStringArray) -> String:
	if names.is_empty():
		return "A mark to come back to"
	var shown: PackedStringArray = names.slice(0, NAMES_SUGGESTED)
	var more: int = names.size() - shown.size()
	if more > 0:
		return "Changed %s and %d more" % [", ".join(shown), more]
	return "Changed %s" % " and ".join(shown)


func panel_path() -> String:
	return PANEL


func register_commands(commands: SeCommands) -> void:
	var studio: SeStudio = services.studio
	commands.add(SeCommand.new(SeStudio.CHECKPOINT_COMMAND, "Checkpoint…",
			ask.bind(&"go_to_checkpoint")).with_icon(&"Save")
			.with_tooltip("save everything you've made so far, to come back to")
			.when(studio.can_checkpoint))
	commands.add(SeCommand.new(SAVE_COMMAND, "Save checkpoint", ask.bind(&"save_checkpoint"))
			.with_icon(&"Save").with_tooltip("save all, then make a checkpoint with this message")
			.when(studio.can_checkpoint))
	commands.add(SeCommand.new(UPDATE_COMMAND, "Get updates…", ask.bind(&"ask_to_update"))
			.with_icon(&"Reload").with_tooltip("bring in the game as it is now")
			.when(studio.can_update))
	commands.add(SeCommand.new(UPDATE_NOW_COMMAND, "Update and reopen", ask.bind(&"update"))
			.with_tooltip("save everything, close Godot, update and open it again")
			.when(_can_update_now))
	commands.add(SeCommand.new(NOT_NOW_COMMAND, "Not now", ask.bind(&"not_now")))
	commands.add(SeCommand.new(LOOK_COMMAND, "Look again", _look)
			.with_icon(&"Search").with_tooltip("ask what has changed and what is waiting")
			.when(_can_look))
	commands.add(SeCommand.new(GUIDE_COMMAND, "Open the guide", _open_guide)
			.with_icon(&"Help").with_tooltip("how your Studio workspace works"))


# Only once the panel has asked.
func _can_update_now() -> bool:
	if panel == null:
		return false
	var asking: bool = panel.call(&"is_confirming")
	return asking and services.studio.can_update()


func _can_look() -> bool:
	return services.studio.available() and not services.studio.is_looking()


func _look() -> void:
	services.studio.refresh()
	services.studio.look_for_updates()


func _open_guide() -> void:
	if services.editor.open_text_file(GUIDE):
		services.say("Opened the guide in Notepad. Look for “Your workspace”.")
