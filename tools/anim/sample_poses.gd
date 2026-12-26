extends Node
## Writes down the poses a character really plays, for tools/anim/opening_clips.py to start and
## end its clips on: every bone, in the skeleton's own space, thirty times a second.
##
##     godot_console.exe --headless --path . res://tools/anim/sample_poses.tscn --
##         res://data/characters/cast/twin_boy.tres OUT.json Walk Bench_Nudge:1.0 ...
##
## A clip can say how many seconds of it are wanted. They are read after CharacterModel has
## fitted them (seat, resting hands), so they are what the player sees. `rest` is the T-pose.


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = load(args[0]) as CharacterParts
	if person.parts_override == null:
		_refuse("%s is not a cast file that loads" % args[0])
		person.free()
		return
	add_child(person)
	for frame: int in 3:
		await get_tree().process_frame
	person.set_process(false)
	var rig: Skeleton3D = person.skeleton
	var out: Dictionary = {"bones": {}, "motion_scale": rig.motion_scale, "clips": {},
			"scale": rig.global_basis.get_scale().x}
	for bone: int in rig.get_bone_count():
		out["bones"][rig.get_bone_name(bone)] = {"parent": rig.get_bone_name(rig.get_bone_parent(bone))
				if rig.get_bone_parent(bone) >= 0 else "", "rest": _said(rig.get_bone_global_rest(bone))}
	for wanted: String in args.slice(2):
		var clip: StringName = StringName(wanted.get_slice(":", 0))
		var length: float = person.clip_length(clip)
		# Asked to hold a clip it hasn't got, a body goes on standing, and that would pass for it.
		if length <= 0.0:
			_refuse("%s has no clip called %s" % [args[0], clip])
			return
		if ":" in wanted:
			length = minf(length, wanted.get_slice(":", 1).to_float())
		var frames: Array[Dictionary] = []
		for frame: int in roundi(length * 30.0) + 1:
			person.hold(clip, minf(frame / 30.0, person.clip_length(clip) - 0.0001))
			var pose: Dictionary = {}
			for bone: int in rig.get_bone_count():
				pose[rig.get_bone_name(bone)] = _said(rig.get_bone_global_pose(bone))
			frames.append(pose)
		out["clips"][clip] = frames
		print("SAMPLED ", clip, " ", frames.size())
	var file: FileAccess = FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	get_tree().quit()


func _refuse(why: String) -> void:
	push_error("sample_poses: " + why)
	get_tree().quit(1)


func _said(at: Transform3D) -> Array[float]:
	var turn: Quaternion = at.basis.get_rotation_quaternion()
	return [at.origin.x, at.origin.y, at.origin.z, turn.w, turn.x, turn.y, turn.z]
