@tool
class_name SeTimelineCue
extends RefCounted
## Puts music, a stop or a third-party sound on a timeline: a key that calls the
## location's [TimelineAudio] node (made if need be), as one undo step. The same
## key can be made by hand in Godot's Animation panel with Insert Key.
##
## The game's own sounds go on as audio keys instead ([SeTimelineSound]), which
## can be heard while scrubbing; a key made here can't, as Godot makes no calls
## in the editor.

## What the node is called when this makes it.
const NODE_NAME: String = "TimelineAudio"


## A call a key makes: one of TimelineAudio's, with its arguments.
class Call extends RefCounted:
	var method: StringName
	var args: Array

	func _init(call_method: StringName, call_args: Array) -> void:
		method = call_method
		args = call_args


## Starts [param track] this [param way].
static func music(track: StringName, way: WorkspaceAudioCues.Way) -> Call:
	return Call.new(&"crossfade_music" if way.crossfade else &"play_music",
			[track, way.seconds])


## Ends the music this [param way].
static func stop(way: WorkspaceAudioCues.Way) -> Call:
	return Call.new(&"stop_music", [way.seconds])


## Plays the library's [param sound] once.
static func sound(sound_id: StringName) -> Call:
	return Call.new(&"play_sound", [sound_id])


## The location's own TimelineAudio node, or null if it has none yet.
static func node_in(root: Node) -> Node:
	if root == null:
		return null
	for node: Node in root.find_children("*", "Node", true, false):
		# Not one inside a scene placed here: its keys would not be saved with it.
		if node.owner == root and _is_timeline_audio(node):
			return node
	return null


## Adds [param key] at [param time] to the clip [param animation] of
## [param player] in the location [param root]. A music call takes the place of
## a music call already at that moment. [param note] is told when it goes in and
## is undone. Returns why not in words, or "".
static func add(undo: SeAudioUndo, root: Node, player: AnimationPlayer, animation: StringName,
		time: float, key: Call, note: SeTimelineNote = null) -> String:
	if root == null or player == null or not player.has_animation(animation):
		return "There's no timeline to add it to."
	var clip: Animation = player.get_animation(animation)
	if time < 0.0 or time > clip.length + 0.0005:
		return "That's past the end of the timeline (it's %s s long)." \
				% String.num(clip.length, 2)
	var sounder: Node = node_in(root)
	var made: Node = null
	if sounder == null:
		made = _new_node(_free_name(root))
	var node_name: String = String(made.name) if made != null else ""
	var path: NodePath = SeTimelineSound.path_to(player, root, sounder, node_name)
	if path.is_empty():
		if made != null:
			made.free()
		return "That timeline's player has no root to find the node from."
	var value: Dictionary = {"method": key.method, "args": key.args}
	time = minf(time, clip.length)
	var track: int = _track_for(clip, path, time, key)
	var old: int = -1 if track < 0 \
			else clip.track_find_key(track, time, Animation.FIND_MODE_APPROX)
	if old >= 0 and _same_call(clip, track, old, key):
		if made != null:
			made.free()
		return "That's already there."
	if note != null:
		note.replaced = old >= 0
	undo.create_action("Add to %s" % animation, root)
	if made != null:
		undo.do_method(root, &"add_child", [made, true])
		undo.do_method(made, &"set_owner", [root])
		undo.do_reference(made)
	if track < 0:
		track = clip.get_track_count()
		undo.do_method(clip, &"add_track", [Animation.TYPE_METHOD])
		undo.do_method(clip, &"track_set_path", [track, path])
		undo.do_method(clip, &"track_insert_key", [track, time, value])
		undo.undo_method(clip, &"remove_track", [track])
	else:
		var old_time: float = clip.track_get_key_time(track, old) if old >= 0 else time
		if old >= 0:
			undo.do_method(clip, &"track_remove_key", [track, old])
		undo.do_method(clip, &"track_insert_key", [track, time, value])
		undo.undo_method(clip, &"track_remove_key_at_time", [track, time])
		if old >= 0:
			var old_value: Dictionary = {"method": clip.method_track_get_name(track, old),
					"args": clip.method_track_get_params(track, old)}
			undo.undo_method(clip, &"track_insert_key",
					[track, old_time, old_value, clip.track_get_key_transition(track, old)])
	if made != null:
		# Last, so the track that points at it is already gone.
		undo.undo_method(root, &"remove_child", [made])
	if note != null:
		undo.do_method(note, &"set_applied", [true])
		undo.undo_method(note, &"set_applied", [false])
	undo.commit_action()
	return ""


# The script, not [code]is TimelineAudio[/code]: in the editor the node holds a
# stand-in, as the script doesn't run there.
static func _is_timeline_audio(node: Node) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path == SceneText.TIMELINE_AUDIO_SCRIPT


# As Godot's Create Node makes one: a Node with the script on it.
static func _new_node(node_name: String) -> Node:
	var node: Node = Node.new()
	node.set_script(load(SceneText.TIMELINE_AUDIO_SCRIPT))
	node.name = node_name
	return node


static func _free_name(root: Node) -> String:
	var name: String = NODE_NAME
	var number: int = 2
	while root.get_node_or_null(NodePath(name)) != null:
		name = "%s%d" % [NODE_NAME, number]
		number += 1
	return name


# The method track on [param path] that [param wanted] at [param time] goes on,
# or -1 for a new one. Godot keeps one key per moment on a track, so a sound and
# the music at one moment (or two sounds) need a track each.
static func _track_for(clip: Animation, path: NodePath, time: float, wanted: Call) -> int:
	var music_call: bool = TimelineAudio.MUSIC_CALLS.has(wanted.method)
	var free: int = -1
	for track: int in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_METHOD \
				or clip.track_get_path(track) != path or not clip.track_is_enabled(track):
			continue
		var key: int = clip.track_find_key(track, time, Animation.FIND_MODE_APPROX)
		if key < 0:
			if free < 0:
				free = track
			continue
		# The music call there is the one to replace; the same sound there is
		# the one already added.
		var replaceable: bool = (TimelineAudio.MUSIC_CALLS.has(
				clip.method_track_get_name(track, key)) if music_call
				else _same_call(clip, track, key, wanted))
		if replaceable:
			return track
	return free


static func _same_call(clip: Animation, track: int, key: int, wanted: Call) -> bool:
	return clip.method_track_get_name(track, key) == wanted.method \
			and clip.method_track_get_params(track, key) == wanted.args
