class_name TitleDropCues
extends CueHandler
## Drops the game's title over the picture: [code]@title_drop[/code] shows
## SALT AND EMBER in one flash (see [TitleDrop]) and holds the script until
## it has faded. Put a [code]@lightning[/code] just before it, so the flash
## that lights the ship's stern is the one the name comes in on (#231).
##
## It happens once: asked again, it's skipped. A skipped cutscene never
## shows it, and skipping while it's up takes it away at once.

## The title it drops.
@export var title: TitleDrop
## How long the title stays before it fades, and how long the fade takes, in
## seconds.
@export var hold_seconds: float = 3.4
@export var fade_seconds: float = 1.6


func cues() -> Array[StringName]:
	return [&"title_drop"]


func _perform(_cue: StringName, _args: PackedStringArray) -> void:
	if not is_instance_valid(title) or title.has_dropped or is_skipping():
		return
	var held: int = hold()
	await title.drop(hold_seconds, fade_seconds)
	release(held)


func _on_skip_started() -> void:
	if is_instance_valid(title):
		title.clear()


func _on_ended(_tree_id: StringName) -> void:
	if is_instance_valid(title):
		title.clear()
