@tool
class_name SeTimelineSound
extends RefCounted
## Puts a sound on a timeline: an audio key in the clip Godot's Animation panel
## is showing, as one undo step on the open location. The sound plays through its
## own [AudioStreamPlayer] there (made if need be), so it's heard as the library
## has it.

## The group of players that hold a location's timelines.
const CLIPS: StringName = &"clips"


## The player and timeline the Animation panel is taken to be showing.
class Target extends RefCounted:
	var player: AnimationPlayer
	## The clip assigned to the player, or &"" if none is.
	var animation: StringName = &""
	## Where the playhead is, in seconds.
	var position: float = 0.0


## The location's own timeline players, those in [constant CLIPS] first.
static func players(root: Node) -> Array[AnimationPlayer]:
	var found: Array[AnimationPlayer] = []
	if root == null:
		return found
	var others: Array[AnimationPlayer] = []
	for node: Node in root.find_children("*", "AnimationPlayer", true, false):
		# Not the players inside a character or a prop placed here.
		if node.owner != root:
			continue
		var player: AnimationPlayer = node as AnimationPlayer
		if player.is_in_group(CLIPS):
			found.append(player)
		else:
			others.append(player)
	found.append_array(others)
	return found


## What to add to: [param selected] if it is one of the location's players, else
## [param last], else the first. Null if the location has none.
static func target(root: Node, selected: Node, last: AnimationPlayer) -> Target:
	var all: Array[AnimationPlayer] = players(root)
	if all.is_empty():
		return null
	var found: Target = Target.new()
	found.player = all[0]
	if last != null and is_instance_valid(last) and all.has(last):
		found.player = last
	var chosen: AnimationPlayer = selected as AnimationPlayer
	if chosen != null and all.has(chosen):
		found.player = chosen
	var assigned: StringName = found.player.assigned_animation
	if not assigned.is_empty() and found.player.has_animation(assigned):
		found.animation = assigned
		found.position = found.player.current_animation_position
	return found


## The timelines of [param player], without the editor's own RESET.
static func timelines(player: AnimationPlayer) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for each: StringName in player.get_animation_list():
		if each != &"RESET":
			found.append(String(each))
	return found


## The node name for the player of the sound called [param title].
static func node_name(title: String) -> String:
	var name: String = title.validate_node_name().to_pascal_case()
	if name.is_empty():
		name = "Timeline"
	return name + "Sound"


## Adds [param stream] at [param time] to the clip [param animation] of
## [param player] in the location [param root]. [param settings] may set the new
## player node's [code]volume_db[/code], [code]pitch_scale[/code] and
## [code]bus[/code]. [param note] is told when it goes in and is undone.
## Returns why not in words, or "".
static func add(undo: SeAudioUndo, root: Node, player: AnimationPlayer, animation: StringName,
		time: float, stream: AudioStream, title: String, settings: Dictionary = {},
		note: SeTimelineNote = null) -> String:
	if root == null or player == null or not player.has_animation(animation):
		return "There's no timeline to add it to."
	if stream == null:
		return "Its recording isn't on this machine."
	if stream.resource_path.begins_with(ExportList.THIRD_PARTY):
		return "A third-party recording can't be held by the location: it wouldn't load " \
				+ "where the file is missing. Press Make a sound first, then add that."
	var clip: Animation = player.get_animation(animation)
	if time < 0.0 or time >= clip.length:
		return "That's past the end of the timeline (it's %s s long)." \
				% String.num(clip.length, 2)
	var volume: float = settings.get("volume_db", 0.0)
	var pitch: float = settings.get("pitch_scale", 1.0)
	var bus: StringName = settings.get("bus", &"Master")
	if AudioServer.get_bus_index(bus) < 0:
		bus = &"Master"
	# A player already there is shared only if it plays a sound the same way: two
	# sounds with one title, or one edited since, get their own.
	var name: String = node_name(title)
	var number: int = 2
	var sounder: Node = root.get_node_or_null(NodePath(name))
	while sounder is AudioStreamPlayer \
			and not _plays_as(sounder as AudioStreamPlayer, volume, pitch, bus):
		name = "%s%d" % [node_name(title), number]
		number += 1
		sounder = root.get_node_or_null(NodePath(name))
	if sounder != null and not sounder is AudioStreamPlayer:
		return "Something else here is already called %s." % name
	var path: NodePath = path_to(player, root, null, name)
	if path.is_empty():
		return "That timeline's player has no root to find the sound from."
	var track: int = clip.find_track(path, Animation.TYPE_AUDIO)
	undo.create_action("Add sound to %s" % animation, root)
	var made: AudioStreamPlayer = null
	if sounder == null:
		made = AudioStreamPlayer.new()
		made.name = name
		made.volume_db = volume
		made.pitch_scale = pitch
		made.bus = bus
		undo.do_method(root, &"add_child", [made, true])
		undo.do_method(made, &"set_owner", [root])
		undo.do_reference(made)
	if track < 0:
		track = clip.get_track_count()
		undo.do_method(clip, &"add_track", [Animation.TYPE_AUDIO])
		undo.do_method(clip, &"track_set_path", [track, path])
		undo.do_method(clip, &"audio_track_insert_key", [track, time, stream])
		undo.undo_method(clip, &"remove_track", [track])
	else:
		var old: int = clip.track_find_key(track, time, Animation.FIND_MODE_APPROX)
		undo.do_method(clip, &"audio_track_insert_key", [track, time, stream])
		undo.undo_method(clip, &"track_remove_key_at_time", [track, time])
		if old >= 0:
			undo.undo_method(clip, &"audio_track_insert_key",
					[track, clip.track_get_key_time(track, old),
					clip.audio_track_get_key_stream(track, old),
					clip.audio_track_get_key_start_offset(track, old),
					clip.audio_track_get_key_end_offset(track, old)])
	if made != null:
		# Last, so the track that points at it is already gone.
		undo.undo_method(root, &"remove_child", [made])
	if note != null:
		undo.do_method(note, &"set_applied", [true])
		undo.undo_method(note, &"set_applied", [false])
	undo.commit_action()
	return ""


## The path a track of [param player] takes to [param node], or, with none yet,
## to the node about to be added to [param root] as [param node_name]. Empty if
## the player has no root to start from.
static func path_to(player: AnimationPlayer, root: Node, node: Node,
		node_name: String = "") -> NodePath:
	var anim_root: Node = player.get_node_or_null(player.root_node)
	if anim_root == null:
		return NodePath()
	if node != null:
		return anim_root.get_path_to(node)
	var to_root: String = String(anim_root.get_path_to(root))
	return NodePath(node_name if to_root == "." else "%s/%s" % [to_root, node_name])


static func _plays_as(player: AudioStreamPlayer, volume: float, pitch: float,
		bus: StringName) -> bool:
	return is_equal_approx(player.volume_db, volume) \
			and is_equal_approx(player.pitch_scale, pitch) and player.bus == bus
