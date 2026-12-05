@tool
class_name SeScriptDock
extends VBoxContainer
## What sits in Godot's bottom panel for the Script panel. It registers the
## panel's commands, and makes the panel ([code]SeScriptPanel[/code]) the first
## time it's wanted: shown, needed by a command, or sent a conversation.
## Compiling the panel takes a third of a second, which editor start-up
## shouldn't pay. So nothing here may name its class, or anything only it uses.

## A command asked for the panel to be on screen.
signal show_requested

const COMMAND_SHOW: StringName = &"script.show"
const COMMAND_OPEN: StringName = &"script.open"
const COMMAND_CHOOSE: StringName = &"script.choose"
const COMMAND_SAVE: StringName = &"script.save"
const COMMAND_UNDO: StringName = &"script.undo"
const COMMAND_REDO: StringName = &"script.redo"
const COMMAND_REDO_TOO: StringName = &"script.redo_too"
const COMMAND_PLAY: StringName = &"script.play"
const COMMAND_REPLAY: StringName = &"script.replay"
const COMMAND_LINE: StringName = &"script.add_line"
const COMMAND_CHOICE: StringName = &"script.add_choice"
const COMMAND_PAUSE: StringName = &"script.add_pause"
const COMMAND_CAMERA: StringName = &"script.add_camera"
const COMMAND_MOVE: StringName = &"script.add_move"
const COMMAND_SOUND: StringName = &"script.add_sound"
const COMMAND_MORE: StringName = &"script.more"

## The commands that add something to the open section, and their labels.
const ADDS: Array[Array] = [
	[COMMAND_LINE, "Add a line"], [COMMAND_CHOICE, "Add a choice"], [COMMAND_PAUSE, "Add a pause"],
	[COMMAND_CAMERA, "Add a camera cut"], [COMMAND_MOVE, "Add a move"],
	[COMMAND_SOUND, "Add a sound"], [COMMAND_MORE, "More things to add"],
]

## The panel's least height, in design pixels.
const MIN_HEIGHT: int = 260
const PANEL: String = "res://addons/salt_ember/script_panel/script_panel.gd"

var services: SeServices
## The panel, or null until it is wanted.
var panel: Control = null


func _init(shared: SeServices) -> void:
	services = shared
	name = "ScriptDock"
	custom_minimum_size.y = SeStyle.px(MIN_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_commands(services, self)
	services.conversation_wanted.connect(_on_conversation_wanted)
	visibility_changed.connect(_on_visibility_changed)


func _ready() -> void:
	_on_visibility_changed()


## The panel, made now if this is the first time it's wanted.
func loaded() -> Control:
	if panel == null:
		var started: int = SePerf.start()
		var script: GDScript = load(PANEL) as GDScript
		panel = script.new(services, false)
		panel.connect(&"show_requested", show_requested.emit)
		add_child(panel)
		SePerf.report("script panel load", started)
		services.commands.refresh()
	return panel


## The panel if it has been made, else null.
func made() -> Control:
	return panel


## Takes the editor's look. A panel not yet shown takes it when it builds.
func apply_theme() -> void:
	if panel != null and panel.theme != null:
		panel.call(&"apply_theme")


## For the [code]Driver[/code], which asks on every request: so this doesn't
## make the panel.
func se_report() -> Dictionary:
	if panel == null:
		return {"built": false, "conversation": "", "section": "", "location": "",
				"selected": 0, "focused": false, "popups": {}}
	var report: Dictionary = panel.call(&"se_report")
	return report


func se_popup() -> Window:
	if panel == null:
		return null
	var popup: Window = panel.call(&"se_popup")
	return popup


func se_drive(request: Dictionary) -> String:
	var said: String = await loaded().call(&"se_drive", request)
	return said


## Registers the panel's commands. [param from] leads to the panel: its
## [code]loaded()[/code] makes it if need be, its [code]made()[/code] doesn't.
## So an action may call the first, but a condition or a key's scope only the
## second: Ctrl+S anywhere else must not make the panel.
static func add_commands(shared: SeServices, from: Control) -> void:
	var commands: SeCommands = shared.commands
	commands.add(SeCommand.new(COMMAND_SHOW, "Show the Script panel",
			_do.bind(from, &"show_self")))
	commands.add(SeCommand.new(COMMAND_OPEN, "Open this conversation in the Script panel",
			_do.bind(from, &"open_current")))
	commands.add(SeCommand.new(COMMAND_CHOOSE, "Choose a conversation",
			_do.bind(from, &"choose")).with_icon(&"Load"))
	commands.add(SeCommand.new(COMMAND_SAVE, "Save the conversation", _do.bind(from, &"save"))
			.with_keys(KEY_MASK_CTRL | KEY_S)
			.with_tooltip("write this conversation to its file")
			.keys_only_when(_says.bind(from, &"has_focus_inside"))
			.when(_says.bind(from, &"can_save")))
	commands.add(SeCommand.new(COMMAND_UNDO, "Undo in the conversation", _do.bind(from, &"undo"))
			.with_keys(KEY_MASK_CTRL | KEY_Z)
			.keys_only_when(_says.bind(from, &"has_focus_inside"))
			.when(_says.bind(from, &"can_undo")))
	commands.add(SeCommand.new(COMMAND_REDO, "Redo in the conversation", _do.bind(from, &"redo"))
			.with_keys(KEY_MASK_CTRL | KEY_Y)
			.keys_only_when(_says.bind(from, &"has_focus_inside"))
			.when(_says.bind(from, &"can_redo")))
	commands.add(SeCommand.new(COMMAND_REDO_TOO, "Redo in the conversation",
			_do.bind(from, &"redo"))
			.with_keys(KEY_MASK_CTRL | KEY_MASK_SHIFT | KEY_Z)
			.keys_only_when(_says.bind(from, &"has_focus_inside"))
			.when(_says.bind(from, &"can_redo")))
	commands.add(SeCommand.new(COMMAND_PLAY, "Play this section", _do.bind(from, &"play"))
			.with_icon(&"Play")
			.with_tooltip("start the game at this section; asks before saving")
			.when(_says.bind(from, &"writable")))
	commands.add(SeCommand.new(COMMAND_REPLAY, "Replay", _do.bind(from, &"replay"))
			.with_icon(&"Reload")
			.with_tooltip("in the running game, play the last conversation again")
			.when(_is_game_listening.bind(shared.link)))
	for entry: Array in ADDS:
		var id: StringName = entry[0]
		var label: String = entry[1]
		commands.add(SeCommand.new(id, label, _add.bind(from, id)).when(_takes.bind(from, id)))


static func _do(from: Control, method: StringName) -> void:
	var made_now: Object = from.call(&"loaded")
	made_now.call(method)


static func _add(from: Control, command: StringName) -> void:
	var made_now: Object = from.call(&"loaded")
	made_now.call(&"add_thing", command)


# No, while there is no panel: nothing is open in one that doesn't exist.
static func _says(from: Control, method: StringName) -> bool:
	var there: Object = from.call(&"made")
	if there == null:
		return false
	var yes: bool = there.call(method)
	return yes


static func _takes(from: Control, command: StringName) -> bool:
	var there: Object = from.call(&"made")
	if there == null:
		return false
	var yes: bool = there.call(&"takes", command)
	return yes


static func _is_game_listening(link: SeLink) -> bool:
	return link.running and not link.broken


# A panel already made hears this itself. One made now has missed it, and the
# line with it, before the command that shows the panel runs.
func _on_conversation_wanted(id: StringName, section: StringName, line: int) -> void:
	if panel == null:
		loaded().call(&"open_at", id, section, line)


func _on_visibility_changed() -> void:
	if is_inside_tree() and is_visible_in_tree():
		loaded()
