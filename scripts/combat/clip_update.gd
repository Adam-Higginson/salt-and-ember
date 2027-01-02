class_name ClipUpdate
extends RefCounted
## Newer versions of some of a creature's clips, kept in a file of their own, so the model they
## were first made for stays as its artist left it (#1180).


## Plays the clips in [param path] in place of [param player]'s clips of the same names.
## Without the file (it's private art), the creature keeps the clips it has.
static func over(player: AnimationPlayer, path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var source: Node = (load(path) as PackedScene).instantiate()
	var found: Array[Node] = source.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty():
		var newer: AnimationPlayer = found[0] as AnimationPlayer
		# The model's own library is shared by everyone who loads it: change a copy.
		var library: AnimationLibrary = \
				player.get_animation_library(&"").duplicate() as AnimationLibrary
		for clip: StringName in newer.get_animation_list():
			if library.has_animation(clip):
				library.remove_animation(clip)
				library.add_animation(clip, newer.get_animation(clip))
		player.remove_animation_library(&"")
		player.add_animation_library(&"", library)
	source.free()
