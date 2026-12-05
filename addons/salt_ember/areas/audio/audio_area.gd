@tool
class_name SeAudioArea
extends SeArea
## Audio: the music and sounds there are, listening to them, using them in a
## conversation or on a timeline, and making new ones from sound files.
##
## This registers the commands. The work is [code]SeAudioPanel[/code]'s, loaded
## the first time it is wanted: compiling it and the dialogue model takes
## several tenths of a second, which editor start-up shouldn't pay. So nothing
## here may name those classes.

const ORDER: int = 40
const TITLE: String = "Audio"
const ICON: String = "AudioStreamPlayer"
const ENTRIES: Array[Dictionary] = [{"label": "Add music", "icon": "AudioStreamPlayer"}]
const PANEL: String = "res://addons/salt_ember/areas/audio/audio_panel.gd"

const LISTEN: StringName = &"audio.listen"
const STOP_LISTENING: StringName = &"audio.stop_listening"
const NEW_TRACK: StringName = &"audio.new_track"
const NEW_SOUND: StringName = &"audio.new_sound"
const TRACK_FROM_FILE: StringName = &"audio.track_from_file"
const SOUND_FROM_FILE: StringName = &"audio.sound_from_file"
const ADD_MUSIC: StringName = &"audio.add_music"
const ADD_SOUND: StringName = &"audio.add_sound"
const STOP_HERE: StringName = &"audio.stop_here"
const PLAY_HERE: StringName = &"audio.play_here"
const ADD_TO_TIMELINE: StringName = &"audio.add_to_timeline"
const STOP_ON_TIMELINE: StringName = &"audio.stop_on_timeline"
## Shows the Audio area at "Or on a timeline" (Direct's timeline card runs it).
const SHOW_ON_TIMELINE: StringName = &"audio.show_on_timeline"
const UNDO: StringName = &"audio.undo_cue"
const DETAILS: StringName = &"audio.details"
const SHOW_FILE: StringName = &"audio.show_file"

## The [code]SeAudioPanel[/code], once it has been wanted.
var panel: VBoxContainer = null


func register_commands(commands: SeCommands) -> void:
	commands.add(_command(LISTEN, "Listen", &"Play", &"listen_chosen", &"has_choice")
			.with_tooltip("hear it in the editor"))
	commands.add(_command(STOP_LISTENING, "Stop listening", &"Stop", &"stop_listening",
			&"is_listening"))
	commands.add(SeCommand.new(NEW_TRACK, "New track…", _new.bind(true)).with_icon(&"Add")
			.with_tooltip("name a sound file as a piece of music"))
	commands.add(SeCommand.new(NEW_SOUND, "New sound…", _new.bind(false)).with_icon(&"Add")
			.with_tooltip("name a sound file so conversations can play it"))
	commands.add(SeCommand.new(TRACK_FROM_FILE, "Make music", _new.bind(true))
			.with_icon(&"Add").when(_can.bind(&"is_file")))
	commands.add(SeCommand.new(SOUND_FROM_FILE, "Make a sound", _new.bind(false))
			.with_icon(&"Add").when(_can.bind(&"is_file")))
	commands.add(_command(ADD_MUSIC, "Add music here", &"Add", &"add_music", &"can_add_music"))
	commands.add(_command(ADD_SOUND, "Add sound here", &"Add", &"add_sound", &"can_add_sound"))
	commands.add(_command(STOP_HERE, "Stop the music here", &"Stop", &"stop_here",
			&"can_stop_here"))
	commands.add(_command(PLAY_HERE, "Play this section", &"Play", &"play_here",
			&"can_play_here").with_tooltip("start the game at this part of the conversation"))
	commands.add(_command(ADD_TO_TIMELINE, "Add to the timeline", &"AnimationPlayer",
			&"add_to_timeline", &"can_add_to_timeline"))
	commands.add(_command(STOP_ON_TIMELINE, "Stop the music on the timeline", &"Stop",
			&"stop_on_timeline", &"can_stop_on_timeline"))
	commands.add(SeCommand.new(SHOW_ON_TIMELINE, "Add music or sound", _show_on_timeline)
			.with_icon(&"AudioStreamPlayer").with_tooltip("on this timeline, in the Audio tab"))
	commands.add(_command(UNDO, "Undo", &"UndoRedo", &"undo_cue", &"can_undo")
			.with_tooltip("take the last cue out again (Ctrl+Z does too)"))
	commands.add(_command(DETAILS, "Details", &"Edit", &"edit_details", &"can_edit_details")
			.with_tooltip("change it in the Inspector"))
	commands.add(_command(SHOW_FILE, "Show file", &"Folder", &"show_file", &"has_choice")
			.with_tooltip("in the FileSystem dock"))


func _build() -> void:
	_loaded()


func _refresh() -> void:
	panel.call(&"refresh")


# A command that is one of the panel's methods, possible when another says so.
func _command(id: StringName, label: String, icon: StringName, does: StringName,
		possible: StringName) -> SeCommand:
	var command: SeCommand = SeCommand.new(id, label, _do.bind(does))
	return command.with_icon(icon).when(_can.bind(possible))


func _do(method: StringName) -> void:
	_loaded().call(method)


# Until the panel exists nothing is chosen, so nothing that needs a choice can run.
func _can(method: StringName) -> bool:
	if panel == null:
		return false
	var possible: bool = panel.call(method)
	return possible


func _show_on_timeline() -> void:
	services.show_area(&"audio")
	_loaded().call(&"reveal_timeline")


func _new(music: bool) -> void:
	services.show_area(&"audio")
	_loaded().call(&"new_form", music)


func _loaded() -> VBoxContainer:
	if panel == null:
		var script: GDScript = load(PANEL) as GDScript
		panel = script.new()
		panel.call(&"setup", services)
		add_child(panel)
	return panel
