extends SkeletonModifier3D
## Nell has one bone for the whole left hand. Bend the fingers in wrist
## space with a local blend shape and roll the palm around the spoon shaft.
signal dining_contact(end: Vector3, palm: Vector3)

const GRIP: Vector3 = Vector3(0.012, 0.088, 0.04)
## How far each finger joint closes round the shaft, in degrees, from the palm out,
## on a hand that has finger bones.
const JOINTS: Dictionary[String, float] = {"Proximal": 62.0, "Intermediate": 78.0, "Distal": 48.0}
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
var dining: bool = false
var table_axes: Basis
var lift: float
var amount: float = 0.0
var tip: Vector3
var contact: Vector3
var _hand: int
var _body: MeshInstance3D
var _shape: int
# Each finger bone, how it rests, and its closed turn.
var _bones: Array[int] = []
var _open: Array[Quaternion] = []
var _shut: Array[Quaternion] = []


func _ready() -> void:
	var rig: Skeleton3D = get_skeleton()
	_hand = rig.find_bone("LeftHand")
	if _hand < 0 or _find_fingers(rig):
		return
	for node: Node in rig.find_children("*", "MeshInstance3D", true, false):
		var body: MeshInstance3D = node as MeshInstance3D
		if body.skin == null or not body.mesh is ArrayMesh:
			continue
		for bind: int in body.skin.get_bind_count():
			if body.skin.get_bind_name(bind) == &"LeftHand" or body.skin.get_bind_bone(bind) == _hand:
				_body = body
				_shape = body.find_blend_shape_by_name("SpoonGrip")
				if _shape < 0:
					_make_grip(body.mesh as ArrayMesh, bind)
				return


# Whether this hand has finger bones of its own, noting how each one closes.
func _find_fingers(rig: Skeleton3D) -> bool:
	var wrist: Basis = rig.get_bone_global_rest(_hand).basis.orthonormalized()
	for finger: String in FINGERS:
		for joint: String in JOINTS:
			var bone: int = rig.find_bone("Left" + finger + joint)
			if bone < 0:
				continue
			var across: Vector3 = (rig.get_bone_global_rest(bone).basis.orthonormalized().inverse()
					* wrist * Vector3.RIGHT).normalized()
			var rest: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			_bones.append(bone)
			_open.append(rest)
			_shut.append(rest * Quaternion(across, deg_to_rad(JOINTS[joint])))
	return not _bones.is_empty()


func _close_fingers(rig: Skeleton3D, much: float) -> void:
	for i: int in _bones.size():
		rig.set_bone_pose_rotation(_bones[i], _open[i].slerp(_shut[i], much))


func _make_grip(source: ArrayMesh, bind: int) -> void:
	var wrist: Transform3D = _body.skin.get_bind_pose(bind)
	var copy: ArrayMesh = ArrayMesh.new()
	_shape = source.get_blend_shape_count()
	for i: int in _shape:
		copy.add_blend_shape(source.get_blend_shape_name(i))
	copy.add_blend_shape("SpoonGrip")
	copy.blend_shape_mode = source.blend_shape_mode
	for s: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(s)
		var shapes: Array = source.surface_get_blend_shape_arrays(s)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var relative: bool = source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
		var pose: Array = []
		pose.resize(Mesh.ARRAY_MAX)
		var moved: PackedVector3Array = points.duplicate()
		if relative:
			moved.fill(Vector3.ZERO)
		for k: int in bones.size():
			if bones[k] == bind and weights[k] > 0.15:
				@warning_ignore("integer_division")
				var v: int = k / (bones.size() / points.size())
				moved[v] = wrist.affine_inverse() * _curl(wrist * points[v])
				if relative:
					moved[v] -= points[v]
		pose[Mesh.ARRAY_VERTEX] = moved
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		if relative:
			normals = normals.duplicate()
			tangents = tangents.duplicate()
			normals.fill(Vector3.ZERO)
			tangents.fill(0.0)
		pose[Mesh.ARRAY_NORMAL] = normals
		pose[Mesh.ARRAY_TANGENT] = tangents
		shapes.append(pose)
		var flags: int = source.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		copy.add_surface_from_arrays(source.surface_get_primitive_type(s), arrays, shapes, {}, flags)
		copy.surface_set_material(s, source.surface_get_material(s))
		copy.surface_set_name(s, source.surface_get_name(s))
	_body.mesh = copy


func _curl(p: Vector3) -> Vector3:
	if p.x < -0.022:
		var thumb: float = smoothstep(0.046, 0.123, p.y)
		return p + Vector3(0.042, -0.021, 0.041) * thumb
	if p.y <= GRIP.y:
		return p
	var angle: float = (p.y - GRIP.y) * 38.0
	var radius: float = GRIP.z - p.z
	return Vector3(p.x, GRIP.y + sin(angle) * radius, GRIP.z - cos(angle) * radius)


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	var closed: float = amount * 0.88 if dining else amount
	if is_instance_valid(_body):
		_body.set_blend_shape_value(_shape, closed)
	elif _bones.is_empty():
		return
	if amount <= 0.0:
		return
	_close_fingers(rig, closed)
	var pose: Transform3D = rig.get_bone_global_pose(_hand)
	if dining:
		# Keep the thumb above the shaft as the forearm comes towards her face.
		# The stirring grip below would turn palm-up as the handle levels out.
		var knuckles: Vector3 = Vector3(-0.65, 0.12 + lift * 0.22, 0.75).normalized()
		var side: Vector3 = knuckles.cross(Vector3.DOWN).normalized().rotated(knuckles, -0.46)
		pose.basis = rig.global_basis.inverse() * table_axes * Basis(
				side, knuckles, side.cross(knuckles)).scaled_local(Vector3(0.94, 0.89, 0.94))
		rig.set_bone_global_pose(_hand, pose)
		contact = rig.to_global(pose * GRIP)
		dining_contact.emit(tip, contact)
		return
	var arm: Vector3 = pose.origin - rig.get_bone_global_pose(rig.get_bone_parent(_hand)).origin
	var down: Vector3 = pose.origin.direction_to(rig.to_local(tip))
	# When the spoon lines up with the forearm there is no stable twist axis.
	var across: Vector3 = down.cross(arm.normalized())
	if across.length_squared() >= 0.000001:
		var basis_goal: Basis = Basis(down, across.cross(down), across).orthonormalized()
		pose.basis = pose.basis.orthonormalized().slerp(basis_goal, amount)
		rig.set_bone_global_pose(_hand, pose)
	contact = rig.to_global(pose * GRIP)
