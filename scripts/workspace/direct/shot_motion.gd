@tool
class_name ShotMotion
extends RefCounted
## Where a shot is while a move plays: the move's tracks on the shot, sampled at
## a time, without playing anything or touching the scene. The monitor uses it
## to scrub a push-in and to follow a move the game is playing.


## A move that moves one shot.
class Moving extends RefCounted:
	var player: AnimationPlayer
	var animation: StringName
	var length: float


## Every move of [param root]'s clips players that moves [param shot].
static func moves_of(root: Node, shot: Node3D) -> Array[Moving]:
	var found: Array[Moving] = []
	for node: Node in root.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = node as AnimationPlayer
		if not player.is_in_group(WorkspaceThing.CLIPS_GROUP):
			continue
		for name: String in player.get_animation_list():
			if name.get_file() == "RESET":
				continue
			if not _tracks_on(player, player.get_animation(name), shot).is_empty():
				var each: Moving = Moving.new()
				each.player = player
				each.animation = StringName(name)
				each.length = player.get_animation(name).length
				found.append(each)
	return found


## The pose of [param shot] with [param animation] of [param player] at
## [param time] seconds. The shot's own pose if the move doesn't touch it.
static func pose_at(shot: Node3D, player: AnimationPlayer, animation: StringName,
		time: float) -> ShotPose:
	var pose: ShotPose = ShotPose.of(shot)
	if pose == null or not player.has_animation(animation):
		return pose
	var clip: Animation = player.get_animation(animation)
	var position: Vector3 = shot.position
	var rotation: Vector3 = shot.rotation
	var fov: float = pose.fov
	var changed: bool = false
	for track: int in _tracks_on(player, clip, shot):
		var at: float = clampf(time, 0.0, clip.length)
		match clip.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				position = clip.position_track_interpolate(track, at)
				changed = true
			Animation.TYPE_ROTATION_3D:
				rotation = clip.rotation_track_interpolate(track, at).get_euler(shot.rotation_order)
				changed = true
			Animation.TYPE_VALUE:
				var parts: PackedStringArray = _property_of(clip.track_get_path(track))
				var value: Variant = clip.value_track_interpolate(track, at)
				if value == null:
					continue
				match parts[0]:
					"position":
						position = _with_axis(position, parts, value)
						changed = true
					"rotation":
						rotation = _with_axis(rotation, parts, value)
						changed = true
					"rotation_degrees":
						var degrees: Vector3 = _with_axis(_degrees(rotation), parts, value)
						rotation = Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y),
								deg_to_rad(degrees.z))
						changed = true
					"transform":
						var whole: Transform3D = value
						position = whole.origin
						rotation = whole.basis.get_euler(shot.rotation_order)
						changed = true
					"fov":
						# Only a camera has a lens, keyed the way it keeps its shape.
						var lens: Camera3D = shot as Camera3D
						if lens != null:
							var keyed: float = value
							fov = CameraRig.upright_fov(keyed, lens.keep_aspect, GameFrame.ASPECT)
	var parent: Node3D = shot.get_parent() as Node3D
	var above: Transform3D = parent.global_transform if parent != null else Transform3D.IDENTITY
	var local: Transform3D = Transform3D(Basis.from_euler(rotation, shot.rotation_order), position)
	return ShotPose.new((above * local).orthonormalized() if changed else pose.transform, fov)


# The tracks of [param clip] whose path is [param shot], but for any switched
# off: the game doesn't play those.
static func _tracks_on(player: AnimationPlayer, clip: Animation, shot: Node3D) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	var base: Node = player.get_node_or_null(player.root_node)
	if base == null:
		return found
	for track: int in clip.get_track_count():
		var type: int = clip.track_get_type(track)
		if type != Animation.TYPE_VALUE and type != Animation.TYPE_POSITION_3D \
				and type != Animation.TYPE_ROTATION_3D:
			continue
		if not clip.track_is_enabled(track):
			continue
		var path: NodePath = clip.track_get_path(track)
		var target: Node = base.get_node_or_null(NodePath(String(path.get_concatenated_names())))
		if target == shot:
			found.append(track)
	return found


# ["position", "y"] of "Shots/Low:position:y".
static func _property_of(path: NodePath) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	for index: int in path.get_subname_count():
		parts.append(String(path.get_subname(index)))
	if parts.is_empty():
		parts.append("")
	return parts


static func _with_axis(vector: Vector3, parts: PackedStringArray, value: Variant) -> Vector3:
	if parts.size() < 2:
		return value
	var axis: int = "xyz".find(parts[1])
	if axis >= 0:
		vector[axis] = value
	return vector


static func _degrees(radians: Vector3) -> Vector3:
	return Vector3(rad_to_deg(radians.x), rad_to_deg(radians.y), rad_to_deg(radians.z))
