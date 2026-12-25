class_name MotionSampler
extends Node
## Writes down every bone of a character on every frame of its clips, for
## `tools/anim/motion.py` (#1006) to judge how the movement flows. The clips are read as
## [CharacterModel] has fitted them (seat, sleeves, proportions), so this is what the player
## sees, not what the file says. Headless:
## [br][code]godot_console.exe --headless --path . res://scenes/tools/motion_sample.tscn
## -- res://data/characters/cast/ada.tres OUT_FOLDER [Clip,Clip][/code]
## [br]Writes motion.json (the bones, and each clip's length, frames and place in the data)
## and motion.bin: 32-bit floats, seven a bone (its place in the character's space, in metres,
## then its own turn against its parent as x, y, z, w), bone by bone, frame by frame; and
## hands.json, the skin of the hands ([HandSkin]).

## Frames a second. The clips made in Blender have a key on each of these.
const FPS: float = 30.0

var _pose: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("motion_sampler: needs PARTS OUT_FOLDER")
		get_tree().quit(2)
		return
	var parts: CharacterParts = load(args[0]) as CharacterParts
	if parts == null or not parts.is_whole():
		push_error("motion_sampler: %s is not a whole character with its art" % args[0])
		get_tree().quit(2)
		return
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = parts
	add_child(person)
	for frame: int in 3:
		await get_tree().process_frame
	person.set_process(false)
	person.set_physics_process(false)
	var wanted: PackedStringArray = PackedStringArray()
	if args.size() > 2 and not args[2].begins_with("--"):
		wanted = args[2].split(",", false)
	else:
		for each: StringName in parts.whole_clips:
			wanted.append(String(each))
	var rig: Skeleton3D = person.skeleton
	var raw: bool = args.has("--raw")
	var skin: FileAccess = FileAccess.open(args[1].path_join("hands.json"), FileAccess.WRITE)
	if skin != null:
		skin.store_string(JSON.stringify(HandSkin.of(rig)))
		skin.close()
	if not raw:
		# The bones are put back once the modifiers have been drawn, so they are read in between.
		rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		rig.skeleton_updated.connect(func() -> void: _pose = pose_of(rig))
	var numbers: PackedFloat32Array = PackedFloat32Array()
	var clips: Array[Dictionary] = []
	for clip: String in wanted:
		var length: float = person.clip_length(StringName(clip))
		var file: String = parts.whole_clips.get(StringName(clip), "")
		if length <= 0.0 or not is_for(rig, file):
			clips.append({"clip": clip, "found": false})
			continue
		var frames: int = roundi(length * FPS) + 1
		clips.append({"clip": clip, "found": true, "length": length, "frames": frames,
				"start": numbers.size(), "loops": not CharacterModel.plays_once(StringName(clip)),
				"file": file})
		for frame: int in frames:
			# A hair short of the end, or a clip that loops would show its start again.
			person.hold(StringName(clip), minf(frame / FPS, length - 0.0001))
			if raw:
				_pose = pose_of(rig)
			else:
				_pose.clear()
				finish(rig, 1.0 / FPS)
				if _pose.is_empty():
					push_error("motion_sampler: %s at frame %d was never finished" % [clip, frame])
					get_tree().quit(2)
					return
			numbers.append_array(_pose)
	var said: Dictionary = {"fps": FPS, "bones": bones_of(rig), "clips": clips}
	var words: FileAccess = FileAccess.open(args[1].path_join("motion.json"), FileAccess.WRITE)
	var data: FileAccess = FileAccess.open(args[1].path_join("motion.bin"), FileAccess.WRITE)
	if words == null or data == null:
		push_error("motion_sampler: can't write in %s" % args[1])
		get_tree().quit(2)
		return
	words.store_string(JSON.stringify(said))
	data.store_buffer(numbers.to_byte_array())
	get_tree().quit()


## Runs [param rig]'s modifiers over the pose it is in, now, and tells [signal
## Skeleton3D.skeleton_updated]. Its callback mode must be manual. Advancing alone only asks for
## it: the skeleton does the work, and says so, when the frame ends, long after a loop like
## the one here has gone on to the next pose. What was read then was the clip, not the person:
## no resting curl in the fingers, no arm held off the coat (#1006).
static func finish(rig: Skeleton3D, step: float) -> void:
	rig.advance(step)
	rig.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


## Whether the clip in [param file] moves any bone of [param rig]. One brought in without its
## bone map plays and moves nothing, and the body under it would be judged in its place.
static func is_for(rig: Skeleton3D, file: String) -> bool:
	if file.is_empty() or not ResourceLoader.exists(file):
		return true
	var scene: PackedScene = load(file) as PackedScene
	if scene == null:
		return true
	var held: Node = scene.instantiate()
	var found: bool = false
	for node: Node in held.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = node as AnimationPlayer
		for clip: StringName in player.get_animation_list():
			var animation: Animation = player.get_animation(clip)
			for track: int in animation.get_track_count():
				var bone: String = animation.track_get_path(track).get_concatenated_subnames()
				found = found or rig.find_bone(bone) >= 0
	held.free()
	return found


## Each bone's name and its parent's place in the list, in the order they are written.
static func bones_of(rig: Skeleton3D) -> Array[Dictionary]:
	var bones: Array[Dictionary] = []
	for bone: int in rig.get_bone_count():
		bones.append({"name": rig.get_bone_name(bone), "parent": rig.get_bone_parent(bone)})
	return bones


## Where every bone is now, seven numbers each: see the class's own words.
## [param in_world] gives the places in the world instead, so a foot that skates shows.
static func pose_of(rig: Skeleton3D, in_world: bool = false) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var size: float = rig.global_basis.get_scale().x
	for bone: int in rig.get_bone_count():
		var at: Vector3 = rig.get_bone_global_pose(bone).origin
		at = rig.global_transform * at if in_world else at * size
		var turn: Quaternion = rig.get_bone_pose_rotation(bone)
		out.append_array(PackedFloat32Array([at.x, at.y, at.z, turn.x, turn.y, turn.z, turn.w]))
	return out
