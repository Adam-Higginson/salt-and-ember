class_name SkinDump
extends Node
## Writes down a character's own skin and where every bone of it is on every frame of its clips,
## for tools/anim/lap_solve.py and lap_room.py to measure hands against (#1068). The clips are
## read as [CharacterModel] has fitted them, modifiers and all, so this is what the player sees.
##
##     godot_console.exe --headless --path . res://tools/anim/skin_dump.tscn --
##         res://data/characters/cast/twin_boy.tres OUT_FOLDER Bench_Sit_Lap,Sitting_Exit_Lap
##
## Writes meta.json (bones, each skinned mesh once, and each clip's frames and place in the data)
## and frames.bin: 32-bit floats, twelve a bone (the three rows of its place in the world), bone
## by bone, frame by frame.

const FPS: float = 30.0

var _pose: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var parts: CharacterParts = load(args[0]) as CharacterParts if args.size() > 2 else null
	if parts == null or not parts.is_whole():
		push_error("skin_dump: needs CAST OUT_FOLDER Clip,Clip, and the cast's art")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = parts
	add_child(person)
	for frame: int in 3:
		await get_tree().process_frame
	person.set_process(false)
	person.set_physics_process(false)
	var rig: Skeleton3D = person.skeleton
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	rig.skeleton_updated.connect(func() -> void: _pose = pose_of(rig))
	var meta: Dictionary = mesh_of(rig, person)
	var numbers: PackedFloat32Array = PackedFloat32Array()
	var clips: Array[Dictionary] = []
	for clip: String in args[2].split(",", false):
		var length: float = person.clip_length(StringName(clip))
		if length <= 0.0:
			push_error("skin_dump: %s has no clip called %s" % [args[0], clip])
			get_tree().quit(2)
			return
		var frames: int = roundi(length * FPS) + 1
		clips.append({"clip": clip, "frames": frames, "start": numbers.size(), "length": length})
		for frame: int in frames:
			person.hold(StringName(clip), minf(frame / FPS, length - 0.0001))
			MotionSampler.finish(rig, 1.0 / FPS)
			numbers.append_array(_pose)
		print("DUMPED ", clip, " ", frames)
	meta["clips"] = clips
	write(args[1], meta, numbers)
	get_tree().quit()


static func write(folder: String, meta: Dictionary, numbers: PackedFloat32Array) -> void:
	var words: FileAccess = FileAccess.open(folder.path_join("meta.json"), FileAccess.WRITE)
	words.store_string(JSON.stringify(meta))
	words.close()
	var data: FileAccess = FileAccess.open(folder.path_join("frames.bin"), FileAccess.WRITE)
	data.store_buffer(numbers.to_byte_array())
	data.close()


## The bones of [param rig] and every skinned mesh shown under [param root]. Whether [param root]
## itself is on show yet doesn't matter.
static func mesh_of(rig: Skeleton3D, root: Node) -> Dictionary:
	var bones: Array[Dictionary] = []
	for bone: int in rig.get_bone_count():
		bones.append({"name": rig.get_bone_name(bone), "parent": rig.get_bone_parent(bone)})
	var meshes: Array[Dictionary] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var shown: MeshInstance3D = node as MeshInstance3D
		if shown.skin == null or shown.mesh == null or not _shown_under(shown, root):
			continue
		var binds: Array[Dictionary] = []
		for bind: int in shown.skin.get_bind_count():
			var bone: int = shown.skin.get_bind_bone(bind)
			if bone < 0:
				bone = rig.find_bone(shown.skin.get_bind_name(bind))
			binds.append({"bone": bone, "pose": rows_of(shown.skin.get_bind_pose(bind))})
		var surfaces: Array[Dictionary] = []
		for surface: int in shown.mesh.get_surface_count():
			var arrays: Array = shown.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var corners: PackedFloat32Array = PackedFloat32Array()
			for point: Vector3 in points:
				corners.append_array(PackedFloat32Array([point.x, point.y, point.z]))
			surfaces.append({"v": corners, "bones": arrays[Mesh.ARRAY_BONES],
					"weights": arrays[Mesh.ARRAY_WEIGHTS], "tri": arrays[Mesh.ARRAY_INDEX]})
		meshes.append({"name": String(shown.name), "binds": binds, "surfaces": surfaces})
	return {"bones": bones, "meshes": meshes}


static func _shown_under(shown: Node, root: Node) -> bool:
	var at: Node = shown
	while at != null and at != root:
		if at is Node3D and not (at as Node3D).visible:
			return false
		at = at.get_parent()
	return true


## Every bone's place in the world, one after another.
static func pose_of(rig: Skeleton3D) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for bone: int in rig.get_bone_count():
		out.append_array(rows_of(rig.global_transform * rig.get_bone_global_pose(bone)))
	return out


static func rows_of(at: Transform3D) -> PackedFloat32Array:
	var b: Basis = at.basis
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.origin.x, b.x.y, b.y.y, b.z.y, at.origin.y,
			b.x.z, b.y.z, b.z.z, at.origin.z])
