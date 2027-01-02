extends Node3D
## The hook stays in its Blender socket until release. A cast can end on
## stone or on a moving player, so its free end lives in world space.

const MODEL: PackedScene = preload("res://assets/placeholder/chainkeeper/chainkeeper.glb")
const HD: String = "res://assets/third_party/tripo/chainkeeper/hunt.glb"
## Its spin, its turns and its jump, with its feet on the ground (#1180).
const FOOTWORK: String = "res://assets/third_party/tripo/chainkeeper/footwork.glb"
const Line = preload("res://scripts/combat/chain_line.gd")

var moves: AnimationPlayer
var hook: Node3D
var _drop: float
var _release: ShaderMaterial
var _links: MultiMeshInstance3D
var _chain: MultiMesh
var _line: Line = Line.new()
var _slack: float
var _normal: Vector3 = Vector3.FORWARD
var _grip: Transform3D
var _end: Vector3
var _share: float = 0.0
var _bones: Skeleton3D
var _socket: int
var _model: Node3D
var _paint: StandardMaterial3D
var _glow: Color = Color.BLACK


func _ready() -> void:
	var source: PackedScene = load(HD) as PackedScene if ResourceLoader.exists(HD) else MODEL
	_model = source.instantiate() as Node3D
	add_child(_model)
	moves = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if source != MODEL:
		ClipUpdate.over(moves, FOOTWORK)
	moves.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	hook = _model.find_child("Hook", true, false) as Node3D
	_grip = hook.transform
	_bones = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	_socket = _bones.find_bone(&"Socket")
	_bones.skeleton_updated.connect(_pose_chain)
	hook.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var metal: MeshInstance3D = hook as MeshInstance3D
	var oxide: StandardMaterial3D = metal.get_active_material(0).duplicate() as StandardMaterial3D
	oxide.vertex_color_use_as_albedo = true
	oxide.metallic = 0.28
	oxide.roughness = 0.53
	metal.material_override = oxide
	var link: TorusMesh = TorusMesh.new()
	link.inner_radius = 0.045
	link.outer_radius = 0.087
	link.rings = 12
	link.ring_segments = 6
	var steel: StandardMaterial3D = StandardMaterial3D.new()
	steel.albedo_color = Color("975437")
	steel.metallic = 0.43
	steel.roughness = 0.55
	link.material = steel
	_chain = MultiMesh.new()
	_chain.transform_format = MultiMesh.TRANSFORM_3D
	_chain.mesh = link
	_chain.instance_count = Line.CAPACITY
	_chain.visible_instance_count = 0
	_links = MultiMeshInstance3D.new()
	_links.multimesh = _chain
	_links.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_links)
	var body: MeshInstance3D = _model.find_child("Keeper", true, false) as MeshInstance3D
	_paint = body.get_active_material(0).duplicate() as StandardMaterial3D
	_paint.vertex_color_use_as_albedo = true
	_paint.roughness = 0.84
	_paint.emission_enabled = true
	body.material_override = _paint
	act(&"idle")


func release(progress: float, drop: float, fade: float) -> void:
	var body: MeshInstance3D = _model.find_child("Keeper", true, false) as MeshInstance3D
	if _release == null:
		_release = ShaderMaterial.new()
		_release.shader = preload("res://shaders/chainkeeper/keeper_release.gdshader")
		if _paint.albedo_texture != null:
			_release.set_shader_parameter(&"paint", _paint.albedo_texture)
		body.material_override = _release
	_release.set_shader_parameter(&"release_amount", progress)
	body.visible = progress < 1.0
	_drop = drop
	_links.transparency = fade
	(hook as MeshInstance3D).transparency = fade


func _grip_point(at: Vector3) -> Vector3:
	at.y = lerpf(at.y, global_position.y + 0.08, _drop)
	return at


func act(clip: StringName, blend: float = 0.13) -> void:
	moves.play(clip, blend)


func cue(tint: Color) -> void:
	_glow = tint


func _process(delta: float) -> void:
	_paint.emission = _paint.emission.lerp(_glow, 1.0 - exp(-16.0 * delta))


func is_extended() -> bool:
	return _share > 0.0


func tip() -> Vector3:
	return hand().lerp(_end, _share)


# The base of the middle finger follows the striking surface even as the
# wrist turns. The shin origin is the knee, not the centre of the leg.
func contact(joint: StringName) -> Vector3:
	var point: Vector3 = _bones.get_bone_global_pose(_bones.find_bone(joint)).origin
	# The placeholder has round hands. Its striking pad lies between the
	# finger joint and wrist, while the HD knuckle is on the pad itself.
	if joint == &"Digit1.L" and _model.scene_file_path == MODEL.resource_path:
		point = point.lerp(_bones.get_bone_global_pose(_bones.find_bone(&"Hand.L")).origin, 0.45)
	return _bones.to_global(point)


func elbow() -> Vector3:
	return _bones.to_global(_bones.get_bone_global_pose(_bones.find_bone(&"Forearm.R")).origin)


func hand() -> Vector3:
	return _socket_pose().origin


func _socket_pose() -> Transform3D:
	return _bones.global_transform * _bones.get_bone_global_pose(_socket) * _grip


func hold() -> void:
	_share = 0.0
	_normal = global_basis.z
	_line.clear()
	hook.top_level = false
	hook.transform = _grip
	_chain.visible_instance_count = 0


func stretch(end: Vector3, share: float = 1.0, slack: float = 0.0) -> void:
	if share <= 0.001:
		hold()
		return
	_end = end
	_slack = slack * share
	if _share <= 0.0:
		_normal = _socket_pose().basis.z.normalized()
	_share = share
	hook.top_level = true
	_pose_chain()


# Re-evaluate after animation and hit reactions, including on hit-stop frames.
# A free hook must not inherit the next hand transform a second time.
func _pose_chain() -> void:
	if _share <= 0.0:
		return
	var share: float = _share
	var socket: Transform3D = _socket_pose()
	var start: Vector3 = _grip_point(socket.origin)
	var tip: Vector3 = start.lerp(_end, share)
	var line: Vector3 = tip - start
	if line.length() < 0.01:
		hold()
		return
	var axis: Vector3 = line.normalized()
	# Transport the hook plane through the top of each circle without flipping.
	_normal = _normal.slide(axis)
	if _normal.length_squared() < 0.001:
		_normal = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT)
	_normal = _normal.normalized()
	var cast: Basis = Basis(_normal.cross(axis), -axis, _normal)
	# Haul from the eye. The curve meets the near face of the target.
	tip -= axis * clampf(line.length() - 0.4, 0.0, 0.55) * share
	var size: Vector3 = socket.basis.get_scale()
	hook.global_transform = Transform3D(socket.basis.orthonormalized().slerp(cast, share)
			* Basis.from_scale(size), tip)
	var eye: Vector3 = hook.to_global(Vector3.UP * 0.21)
	if start.distance_to(eye) < 0.065:
		_chain.visible_instance_count = 0
		_line.clear()
		return
	_line.draw(_chain, global_transform.affine_inverse(), start, eye)


func land(velocity: Vector3) -> void:
	_line.land(velocity)


func _physics_process(delta: float) -> void:
	# Verlet displacement is per tick. Preserve it through combat hit-stop.
	if _share <= 0.0 or delta < 0.001:
		return
	var eye: Vector3 = hook.to_global(Vector3.UP * 0.21)
	var start: Vector3 = _grip_point(hand())
	if start.distance_to(eye) < 0.065:
		return
	_line.advance(start, eye, _slack, minf(global_position.y + 0.077, eye.y), delta)
	_line.draw(_chain, global_transform.affine_inverse(), start, eye)
