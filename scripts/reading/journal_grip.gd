extends RefCounted
## Bake only the reader's forearm triangles into a fixed grip. Use the skin's
## bind transforms so an idle or carrying animation can't move the pages.

const SCALE: float = 7.1


static func make(player: Player3D, side: int) -> MeshInstance3D:
	var model: CharacterModel = player.get_node_or_null(^"Model/Character") as CharacterModel
	if model == null or model.skeleton == null or model.character == null:
		return null
	var arm: String = "Left" if side < 0 else "Right"
	var sk: Skeleton3D = model.skeleton
	for joint: String in ["LowerArm", "Hand", "ThumbDistal"]:
		if sk.find_bone(arm + joint) < 0:
			return null
	for node: Node in model.character.find_children("*", "MeshInstance3D", true, false):
		var source: MeshInstance3D = node as MeshInstance3D
		if source.skin == null or source.mesh == null or source.mesh.get_surface_count() == 0:
			continue
		var cached: StringName = &"journal_left" if side < 0 else &"journal_right"
		if not source.has_meta(cached):
			if not _bake(source, sk, arm, cached):
				continue
		var grip: MeshInstance3D = MeshInstance3D.new()
		var baked: Resource = source.get_meta(cached)
		grip.mesh = baked as ArrayMesh
		var paint: ShaderMaterial = source.get_active_material(0) as ShaderMaterial
		if paint != null:
			# The close-up has no hair or cloth wind mask. Keep its vertices still.
			var still: ShaderMaterial = paint.duplicate() as ShaderMaterial
			still.set_shader_parameter(&"twin_body", false)
			grip.material_override = still
		else:
			grip.material_override = source.get_active_material(0)
		grip.set_instance_shader_parameter(&"surface", Vector4(0.12, 0.0, 0.0, 0.0))
		# Wrist offsets account for the unequal lengths of the two thumb chains.
		grip.position = Vector3(-0.22, -0.46, 0.025) if side < 0 else Vector3(0.22, -0.29, 0.0)
		var tilt: float = 0.46
		if Game.look == PlayerLook.Body.GIRL:
			grip.position = Vector3(0.22 * side, -0.37, 0.02)
			tilt = 0.29
		var across: Vector3 = Vector3(0.42, -0.78 * side, tilt * side).normalized()
		var up: Vector3 = Vector3(-0.24 * side, 0.0, 1.0).cross(across).normalized()
		grip.basis = Basis(across, up, across.cross(up)).scaled(Vector3.ONE * SCALE)
		return grip
	return null


static func _bake(source: MeshInstance3D, sk: Skeleton3D, arm: String, key: StringName) -> bool:
	var skin: Skin = source.skin
	var wrist: int = sk.find_bone(arm + "Hand")
	var elbow: int = sk.find_bone(arm + "LowerArm")
	var origin: Vector3 = sk.get_bone_global_rest(wrist).origin

	var poses: Array[Transform3D] = []
	var included: Array[bool] = []
	for i: int in skin.get_bind_count():
		var index: int = sk.find_bone(skin.get_bind_name(i))
		if index < 0:
			return false
		var ancestor: int = index
		while ancestor >= 0 and ancestor != elbow:
			ancestor = sk.get_bone_parent(ancestor)
		included.append(ancestor >= 0)
		var pose: Transform3D = sk.get_bone_global_rest(index) * skin.get_bind_pose(i)
		pose.origin -= origin
		# Curl the four fingers behind the cover, leaving the thumb on the paper.
		if ancestor == elbow and index != wrist and index != elbow \
				and not String(sk.get_bone_name(index)).contains("Thumb"):
			var pivot: Vector3 = sk.get_bone_global_rest(index).origin - origin
			pivot.x = clampf(pivot.x, -0.058, 0.074)
			var curl: Basis = Basis(Vector3.UP, 0.42 if arm == "Left" else -0.42)
			pose = Transform3D(curl, pivot - curl * pivot) * pose
		poses.append(pose)
	var arrays: Array = source.mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_INDEX] == null \
			or arrays[Mesh.ARRAY_NORMAL] == null:
		return false
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if bones.size() != points.size() * 4 or normals.size() != points.size():
		return false
	var keep: PackedByteArray = PackedByteArray()
	keep.resize(points.size())
	for i: int in points.size():
		var influence: float = 0.0
		for j: int in range(i * 4, i * 4 + 4):
			if included[bones[j]]:
				influence += weights[j]
		if influence < 0.5:
			continue
		keep[i] = 1
		var p: Vector3 = Vector3.ZERO
		var n: Vector3 = Vector3.ZERO
		for j: int in range(i * 4, i * 4 + 4):
			var t: Transform3D = poses[bones[j]]
			p += (t * points[i]) * weights[j]
			n += (t.basis * normals[i]) * weights[j]
		points[i] = p
		normals[i] = n.normalized()
	var triangles: PackedInt32Array = PackedInt32Array()
	for i: int in range(0, indices.size(), 3):
		if keep[indices[i]] and keep[indices[i + 1]] and keep[indices[i + 2]]:
			triangles.append(indices[i])
			triangles.append(indices[i + 1])
			triangles.append(indices[i + 2])
	if triangles.is_empty():
		return false
	var output: Array = []
	output.resize(Mesh.ARRAY_MAX)
	output[Mesh.ARRAY_VERTEX] = points
	output[Mesh.ARRAY_NORMAL] = normals
	output[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	output[Mesh.ARRAY_INDEX] = triangles
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, output)
	source.set_meta(key, mesh)
	return true
