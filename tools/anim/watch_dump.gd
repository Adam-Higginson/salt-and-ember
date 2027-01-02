extends Node
## Writes down how far each bone of a character has carried its skin from the pose the model was
## made in, for tools/anim/watch_rig.py: the game renames and re-rests the bones on import, so a
## turn read off one means nothing in Blender, but what it does to the skin is the same in both.
##
##     py tools/quiet/godot.py --headless --path . res://tools/anim/watch_dump.tscn --
##         res://data/characters/cast/watch_bram.tres OUT.json Idle Sleep_Down ...
##
## Each clip is a list of frames, thirty a second, each bone's twelve numbers by row: a turn and a
## move, in metres, the model facing +Z and Y up. The hands' bones are written too, as they stand.


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = load(args[0]) as CharacterParts
	add_child(person)
	for frame: int in 3:
		await get_tree().process_frame
	person.set_process(false)
	person.set_physics_process(false)
	var rig: Skeleton3D = person.skeleton
	var binds: Dictionary[StringName, Transform3D] = {}
	for child: Node in rig.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = (child as MeshInstance3D).skin
		for i: int in skin.get_bind_count() if skin != null else 0:
			var bone: StringName = skin.get_bind_name(i)
			if bone == &"":
				bone = rig.get_bone_name(skin.get_bind_bone(i))
			binds[bone] = skin.get_bind_pose(i)
	var size: float = rig.global_basis.get_scale().x
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var said: Dictionary = {}
	var hands: Dictionary = {}
	var pose: Dictionary = {}
	rig.skeleton_updated.connect(func() -> void:
		pose.clear()
		hands.clear()
		for bone: StringName in binds:
			pose[bone] = _numbers(rig.get_bone_global_pose(rig.find_bone(bone)) * binds[bone], size)
		for bone: String in ["LeftHand", "RightHand", "Head", "Hips"]:
			var at: Transform3D = rig.get_bone_global_pose(rig.find_bone(bone))
			pose["@" + bone] = _numbers(at.orthonormalized(), size))
	for clip: String in args.slice(2):
		var length: float = person.clip_length(StringName(clip))
		if length <= 0.0:
			push_error("watch_dump: no clip %s" % clip)
			continue
		var frames: Array[Dictionary] = []
		for frame: int in roundi(length * 30.0) + 1:
			person.hold(StringName(clip), minf(frame / 30.0, length - 0.0001))
			MotionSampler.finish(rig, 1.0 / 30.0)
			frames.append(pose.duplicate())
		said[clip] = frames
		print("DUMPED ", clip, " ", frames.size())
	var file: FileAccess = FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify(said))
	file.close()
	get_tree().quit()


func _numbers(at: Transform3D, size: float) -> Array[float]:
	var b: Basis = at.basis
	return [b.x.x, b.y.x, b.z.x, at.origin.x * size, b.x.y, b.y.y, b.z.y, at.origin.y * size,
			b.x.z, b.y.z, b.z.z, at.origin.z * size]
