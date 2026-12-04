class_name SoundCues
extends CueHandler
## One-off sounds for a cutscene. [code]@sound splash[/code] plays the child
## of this node named for the cue ([code]Splash[/code], an
## [AudioStreamPlayer]) and carries straight on. To add a sound, add a
## player as a child and give it a recording. One whose recording isn't
## there yet (an [OptionalSound] with no file) is simply silent.
##
## A name this node hasn't got is left to the library of sounds
## ([constant AudioLibrary.SOUND_FOLDER]), which [AudioService] plays, so a
## scene with no node like this still has [code]@sound[/code].
##
## Nothing is played while a cutscene is being skipped.

## The group every node of this kind joins, so [AudioService] can ask whether
## the scene has a sound of its own.
const GROUP: StringName = &"sound_cues"


func _enter_tree() -> void:
	add_to_group(GROUP)


func cues() -> Array[StringName]:
	return [&"sound"]


## The player for the sound called [param sound_name], or null.
func find_sound(sound_name: String) -> AudioStreamPlayer:
	for child: Node in get_children():
		if String(child.name).to_snake_case() == sound_name:
			return child as AudioStreamPlayer
	return null


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	var player: AudioStreamPlayer = find_sound(args[0])
	if player == null:
		if not AudioLibrary.has_sound(StringName(args[0])):
			warn("no sound called '%s' (an AudioStreamPlayer under %s, or a file in %s)"
					% [args[0], name, AudioLibrary.SOUND_FOLDER])
		return
	if not is_skipping() and player.stream != null:
		player.play()
