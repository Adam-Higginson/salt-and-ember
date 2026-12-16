class_name ClipCues
extends CueHandler
## Plays movements shaped on Godot's animation timeline. A clip is an
## animation in any [AnimationPlayer] that's in the group [constant GROUP]:
## open its scene, select the AnimationPlayer, and the timeline at the
## bottom of the editor shows the clip, to scrub and reshape.
##
## [code]@play lantern_descends[/code] plays the clip of that name and holds
## the script until it ends. [code]@start drifting[/code] starts one and
## carries straight on, for a clip that loops under whatever comes next.
## [code]@queue offered[/code] lines one up to follow whatever its
## AnimationPlayer is playing now, and carries straight on too: a clip that
## plays once, then a loop that takes over from it.
## Skipping a cutscene jumps each clip to its last frame, so everything it
## moves ends up where it should be.

## The group the AnimationPlayers with clips are in.
const GROUP: StringName = &"clips"
## The properties whose keys move a node.
const _MOVES: PackedStringArray = [
	"transform", "position", "rotation", "rotation_degrees", "basis", "quaternion", "scale",
	"global_transform", "global_position", "global_rotation", "global_basis",
]


func cues() -> Array[StringName]:
	return [&"play", &"start", &"queue"]


## The AnimationPlayer that has a clip called [param clip], or null.
func find_player(clip: StringName) -> AnimationPlayer:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var player: AnimationPlayer = node as AnimationPlayer
		if player != null and player.has_animation(clip):
			return player
	return null


## Whether a clip of [param player]'s moves a camera that Godot smooths between
## physics ticks, the camera itself or something carrying it.
static func moves_a_smoothed_camera(player: AnimationPlayer) -> bool:
	var base: Node = player.get_node_or_null(player.root_node)
	if base == null:
		return false
	for clip: StringName in player.get_animation_list():
		var animation: Animation = player.get_animation(clip)
		for track: int in animation.get_track_count():
			if not _moves_a_node(animation, track):
				continue
			var path: NodePath = animation.track_get_path(track)
			var moved: Node = base.get_node_or_null(NodePath(path.get_concatenated_names()))
			if moved != null and _carries_a_smoothed_camera(moved):
				return true
	return false


## Puts [param clip] where it is [param elapsed] seconds after it started, if it
## would still be running then: a fast-forward finishes every clip it passes
## (#602). Returns whether it is running.
static func place(player: AnimationPlayer, clip: StringName, elapsed: float) -> bool:
	var animation: Animation = player.get_animation(clip)
	if animation.loop_mode == Animation.LOOP_NONE:
		if elapsed >= animation.length:
			return false
	else:
		elapsed = fposmod(elapsed, animation.length)
	if moves_a_smoothed_camera(player):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	player.play(clip)
	player.seek(elapsed, true)
	for moved: Node3D in nodes_moved_by(player, clip):
		moved.reset_physics_interpolation()
	return true


func _perform(cue: StringName, args: PackedStringArray) -> void:
	var clip: StringName = StringName(args[0])
	var player: AnimationPlayer = find_player(clip)
	if player == null:
		warn("no clip called '%s' (an animation in an AnimationPlayer in group '%s')"
				% [clip, GROUP])
		return
	if is_skipping():
		_jump_to_end(player, clip)
		return
	# Keys are normally applied each drawn frame. A smoothed camera has to be
	# moved on the physics ticks instead, for Godot to smooth it between them.
	if moves_a_smoothed_camera(player):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	if cue == &"queue":
		# With nothing playing there's nothing to follow: it just starts.
		if player.is_playing():
			player.queue(clip)
		else:
			_play_from_its_first_key(player, clip)
		return
	_play_from_its_first_key(player, clip)
	if cue == &"start":
		return
	var held: int = hold()
	while is_holding(held) and is_inside_tree() and is_instance_valid(player) \
			and player.is_playing() and player.current_animation == clip:
		await get_tree().physics_frame
	release(held)


## Starts [param clip] and puts the nodes it moves where its first key says,
## in this same frame.
##
## [method AnimationPlayer.play] on its own only applies keys on the next step,
## so for one frame a camera the clip moves is still wherever it was authored.
## At a cut that is one drawn frame of the wrong shot: the island reveal, whose
## clip starts thirty metres from where the camera node sits, flashed its last
## framing before its first.
func _play_from_its_first_key(player: AnimationPlayer, clip: StringName) -> void:
	player.play(clip)
	player.seek(0.0, true)
	for moved: Node3D in nodes_moved_by(player, clip):
		moved.reset_physics_interpolation()


## Every [Node3D] that [param clip] on [param player] moves.
##
## A shot is drawn from its interpolated transform, so a camera this clip has
## just put somewhere else would be drawn gliding there from where it used to
## be. These are the nodes whose interpolation has to be forgotten for the
## first key to be the first thing seen.
static func nodes_moved_by(player: AnimationPlayer, clip: StringName) -> Array[Node3D]:
	var moved: Array[Node3D] = []
	var base: Node = player.get_node_or_null(player.root_node)
	if base == null or not player.has_animation(clip):
		return moved
	var animation: Animation = player.get_animation(clip)
	for track: int in animation.get_track_count():
		if not _moves_a_node(animation, track):
			continue
		var path: NodePath = animation.track_get_path(track)
		var node: Node3D = base.get_node_or_null(
				NodePath(path.get_concatenated_names())) as Node3D
		if node != null and not moved.has(node):
			moved.append(node)
	return moved


func _on_skip_started() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var player: AnimationPlayer = node as AnimationPlayer
		if player != null and player.is_playing():
			_jump_to_end(player, StringName(player.current_animation))


static func _moves_a_node(animation: Animation, track: int) -> bool:
	match animation.track_get_type(track):
		Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D:
			return true
		Animation.TYPE_VALUE, Animation.TYPE_BEZIER:
			var path: NodePath = animation.track_get_path(track)
			return path.get_subname_count() > 0 and _MOVES.has(String(path.get_subname(0)))
	return false


static func _carries_a_smoothed_camera(node: Node) -> bool:
	var cameras: Array[Node] = node.find_children("*", "Camera3D", true, false)
	cameras.append(node)
	for found: Node in cameras:
		var camera: Camera3D = found as Camera3D
		if camera != null and camera.is_physics_interpolated_and_enabled():
			return true
	return false


# Puts everything [param clip] moves where it leaves it, without playing it.
# Its music keys are left as they'd end; its sounds aren't heard.
func _jump_to_end(player: AnimationPlayer, clip: StringName) -> void:
	var animation: Animation = player.get_animation(clip)
	TimelineAudio.jump_over(player, clip, func() -> void:
		player.play(clip)
		# A looping clip has no end to jump to: it just stops where it starts.
		if animation.loop_mode == Animation.LOOP_NONE:
			player.seek(animation.length, true)
		else:
			player.seek(0.0, true)
		player.stop(true))
