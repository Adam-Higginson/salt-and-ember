extends RefCounted
## The twins' shirts are partly stuck to their upper arms: raising an arm drags
## the ribs out into a wing. This makes a copy of a body whose shirt lets go of
## the arm below the armpit. A stopgap for the one scene that needs it, until
## the character build does it for good.

const SIDES: PackedStringArray = ["Left", "Right"]
const BODY: NodePath = ^"char1"


## The body of [param rig], or null for a character made another way.
static func body_of(rig: Skeleton3D) -> MeshInstance3D:
	return rig.get_node_or_null(BODY) as MeshInstance3D if rig != null else null


## The repaired mesh for [param body], or its own if there's nothing to repair
## or it has face shapes, which a copy would lose.
static func loosened(body: MeshInstance3D, rig: Skeleton3D) -> Mesh:
	var source: ArrayMesh = body.mesh as ArrayMesh
	if source == null or body.skin == null or source.get_blend_shape_count() > 0:
		return body.mesh
	var binds: Dictionary[String, int] = _binds(body.skin, rig)
	for joint: String in ["LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "Chest"]:
		if not binds.has(joint):
			return body.mesh
	var made: ArrayMesh = ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		for side: String in SIDES:
			_loosen(arrays, body.skin, binds, side)
		var wide: int = source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		made.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, wide)
		made.surface_set_material(surface, source.surface_get_material(surface))
	return made


static func _binds(skin: Skin, rig: Skeleton3D) -> Dictionary[String, int]:
	var found: Dictionary[String, int] = {}
	for i: int in skin.get_bind_count():
		var joint: String = skin.get_bind_name(i)
		found[joint if not joint.is_empty() else rig.get_bone_name(skin.get_bind_bone(i))] = i
	return found


# Every point of cloth on the body's side of the arm gives up the arm's share
# of it, the more the further it is from the arm.
static func _loosen(arrays: Array, skin: Skin, binds: Dictionary[String, int], side: String) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each: int = bones.size() / points.size()
	var upper: int = binds[side + "UpperArm"]
	var lower: int = binds[side + "LowerArm"]
	var shoulder: Vector3 = skin.get_bind_pose(upper).affine_inverse().origin
	var along: Vector3 = skin.get_bind_pose(lower).affine_inverse().origin - shoulder
	along = Vector3(along.x, along.y, 0.0).normalized()
	var inward: Vector3 = Vector3(-along.y, along.x, 0.0)
	if inward.x * shoulder.x > 0.0:
		inward = -inward
	for i: int in points.size():
		var from: Vector3 = points[i] - shoulder
		var share: float = smoothstep(0.055, 0.085, from.dot(inward)) \
				* smoothstep(-0.02, 0.05, from.dot(along))
		if share <= 0.0:
			continue
		var arm: float = 0.0
		var rest: float = 0.0
		for slot: int in range(i * each, (i + 1) * each):
			if bones[slot] == upper or bones[slot] == lower:
				arm += weights[slot]
			else:
				rest += weights[slot]
		if arm <= 0.0:
			continue
		for slot: int in range(i * each, (i + 1) * each):
			if bones[slot] == upper or bones[slot] == lower:
				if rest <= 0.01:
					bones[slot] = binds["Chest"]
				else:
					weights[slot] *= 1.0 - share
			elif rest > 0.01:
				weights[slot] += arm * share * weights[slot] / rest
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
