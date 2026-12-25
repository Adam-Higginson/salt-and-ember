extends SceneTree
# Writes a person's whole skin, and where every bone is on every frame of their clips, for arm_room.py.
# Godot --headless -s res://tools/anim/arm_room.gd -- CAST.tres FOLDER [Clip,Clip]
const FPS: float = 30.0
var _pose: PackedFloat32Array


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var parts: Resource = load(args[0])
	var person: Node3D = (load("res://scripts/art/character_model.gd") as GDScript).new()
	person.set("parts_override", parts)
	root.add_child(person)
	for frame: int in 3:
		await process_frame
	person.set_process(false)
	person.set_physics_process(false)
	var rig: Skeleton3D = person.get("skeleton")
	if rig == null:
		printerr("No body to read: is this person's art here? (py tools/art/art.py check)")
		quit(1)
		return
	var names: PackedStringArray = []
	for bone: int in rig.get_bone_count():
		names.append(rig.get_bone_name(bone))
	var meshes: Array = []
	var raw: PackedFloat32Array = []
	for node: Node in rig.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = node as MeshInstance3D
		if body.skin == null or body.mesh == null or not body.visible:
			continue
		var binds: PackedInt32Array = []
		var holds: Array = []
		for bind: int in body.skin.get_bind_count():
			var bone: int = body.skin.get_bind_bone(bind)
			binds.append(bone if bone >= 0 else rig.find_bone(body.skin.get_bind_name(bind)))
			var t: Transform3D = body.skin.get_bind_pose(bind)
			holds.append([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
		for surface: int in body.mesh.get_surface_count():
			var a: Array = body.mesh.surface_get_arrays(surface)
			if a[Mesh.ARRAY_BONES] == null or a[Mesh.ARRAY_INDEX] == null:
				continue
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var file: String = "%s/skin_%d.bin" % [args[1], meshes.size()]
			var f: FileAccess = FileAccess.open(file, FileAccess.WRITE)
			f.store_buffer(points.to_byte_array())
			f.store_buffer(bones.to_byte_array())
			f.store_buffer(weights.to_byte_array())
			f.store_buffer(index.to_byte_array())
			f.close()
			var material: Material = body.get_active_material(surface)
			meshes.append({"name": String(body.name), "points": points.size(), "each": bones.size() / points.size(),
					"index": index.size(), "binds": binds, "holds": holds,
					"material": material.resource_name if material != null else ""})
	# By its path: this script is read before the autoloads the game's classes need.
	var sampler: GDScript = load("res://scripts/art/motion_sampler.gd") as GDScript
	rig.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	rig.skeleton_updated.connect(func() -> void: _pose = _read(rig))
	var clips: Array = []
	var wanted: PackedStringArray = []
	if args.size() > 2:
		wanted = args[2].split(",", false)
	else:
		var all: Dictionary = parts.get("whole_clips")
		for each: StringName in all:
			wanted.append(String(each))
	for clip: String in wanted:
		var length: float = person.call("clip_length", StringName(clip))
		if length <= 0.0:
			continue
		var frames: int = mini(roundi(length * FPS) + 1, 400)
		clips.append({"clip": clip, "frames": frames, "start": raw.size()})
		for frame: int in frames:
			person.call("hold", StringName(clip), minf(frame / FPS, length - 0.0001))
			_pose.clear()
			sampler.call("finish", rig, 1.0 / FPS)
			if _pose.is_empty():
				push_error("arm_room: %s at frame %d was never finished" % [clip, frame])
				quit(2)
				return
			raw.append_array(_pose)
	var out: FileAccess = FileAccess.open(args[1] + "/pose.bin", FileAccess.WRITE)
	out.store_buffer(raw.to_byte_array())
	out.close()
	out = FileAccess.open(args[1] + "/said.json", FileAccess.WRITE)
	var stands: Basis = rig.get_bone_global_rest(rig.find_bone("Chest")).basis.orthonormalized().inverse()
	var up: Vector3 = stands * Vector3.UP
	var ahead: Vector3 = stands * Vector3.BACK
	out.store_string(JSON.stringify({"up": [up.x, up.y, up.z], "ahead": [ahead.x, ahead.y, ahead.z], "names": names, "parents": Array(range(rig.get_bone_count())).map(func(b: int) -> int: return rig.get_bone_parent(b)), "meshes": meshes, "clips": clips, "size": rig.global_basis.get_scale().x}))
	out.close()
	quit()


func _read(rig: Skeleton3D) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	for bone: int in rig.get_bone_count():
		var t: Transform3D = rig.get_bone_global_pose(bone)
		out.append_array(PackedFloat32Array([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z]))
	return out
