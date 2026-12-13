extends SkeletonModifier3D
## Fit each leg to the support beneath its boot after the authored stride.
## Only the skeleton moves. The player's collision capsule stays upright.

const MAX_STEP: float = 0.28

var player: Player3D
var body: Node3D
var hips: int
var legs: Array[int] = []
var toes: Array[int] = []
var enabled: bool = false
var sole_height: float = 0.0
var stride_scale: float = 1.0
var steering: Vector3 = Vector3.ZERO
## Outside boot during a pivot, left 0, right 1, free -1.
var plant: int = -1
var pressure: float = 0.0

var _planted: int = -1
var _anchor: Vector3 = Vector3.ZERO

var _offsets: Array[float] = [0.0, 0.0]
var _normals: Array[Vector3] = [Vector3.UP, Vector3.UP]
var _contacts: Array[float] = [0.0, 0.0]
var _ease: float = 0.0
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	_ray.exclude = [player.get_rid()]
	_ray.collision_mask = player.collision_mask
	if hips < 0 or legs.has(-1) or toes.has(-1):
		active = false
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or not enabled or not player.is_on_floor() or player.jumping:
		_planted = -1
		_ease = 0.0
		return
	var support: int = -1
	if plant < 0:
		_planted = -1
	elif _planted < 0:
		support = support_foot(plant, _contacts)
	else:
		_anchor += player.get_platform_velocity() * delta
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var step: float = 1.0 - exp(-24.0 * delta)
	for side: int in 2:
		var toe: Vector3 = rig.global_transform * rig.get_bone_global_pose(toes[side]).origin
		var ankle: int = legs[side * 3 + 2]
		var boot: Vector3 = rig.global_transform * rig.get_bone_global_pose(ankle).origin
		if side == support:
			_planted = side
			_anchor = boot
		var at: Vector3 = boot + _reach(side, boot)
		at.y = player.global_position.y
		_ray.from = at + Vector3.UP * (MAX_STEP + 0.06)
		_ray.to = at - Vector3.UP * (MAX_STEP + 0.06)
		var hit: Dictionary = space.intersect_ray(_ray)
		var height: float = 0.0
		var normal: Vector3 = Vector3.UP
		if not hit.is_empty():
			var surface: Vector3 = hit.normal
			var point: Vector3 = hit.position
			if surface.y >= cos(player.floor_max_angle) and absf(point.y - at.y) <= MAX_STEP:
				height = point.y - at.y + 0.1 * (1.0 / surface.y - 1.0)
				normal = surface
		# Leave the swinging foot free unless it would go through a higher tread.
		var clearance: float = toe.y - at.y - sole_height
		var planted: float = 1.0 - smoothstep(0.035, 0.16, clearance - maxf(height, 0.0))
		_contacts[side] = lerpf(_contacts[side], planted, step)
		_offsets[side] = lerpf(_offsets[side], height, step)
		# Walkable normals always point up. Nearly parallel ones have no
		# reliable rotation axis, so blend the directions and restore unit length.
		_normals[side] = _normals[side].lerp(normal, step).normalized()
	_ease = lerpf(_ease, 1.0, step)


func _process_modification() -> void:
	if not enabled or _ease < 0.001:
		return
	var rig: Skeleton3D = get_skeleton()
	var up: Vector3 = rig.global_basis.inverse() * Vector3.UP
	var lower: float = minf(_offsets[0] * _contacts[0], _offsets[1] * _contacts[1])
	var settle: float = clampf(lower, -0.16, 0.0) * _ease
	if absf(settle) > 0.001:
		var pelvis: Transform3D = rig.get_bone_global_pose(hips)
		pelvis.origin += up * settle
		rig.set_bone_global_pose(hips, pelvis)
	for side: int in 2:
		var weight: float = _contacts[side] * _ease
		var shift: float = (_offsets[side] * _ease - settle) * _contacts[side]
		var ankle: int = legs[side * 3 + 2]
		var boot: Vector3 = rig.global_transform * rig.get_bone_global_pose(ankle).origin
		var reach: Vector3 = _reach(side, boot)
		if not reach.is_zero_approx() or absf(shift) > 0.001 or _normals[side].y < 0.9999:
			_fit(rig, side, up * shift + rig.global_basis.inverse() * reach, weight)


## Prefer the outside foot, but the other boot may be carrying the whole stride.
static func support_foot(outside: int, contacts: Array[float]) -> int:
	if contacts[outside] > 0.35:
		return outside
	return 1 - outside if contacts[1 - outside] > 0.35 else -1


func _reach(side: int, boot: Vector3) -> Vector3:
	if side == _planted and plant >= 0:
		# Let the boot roll off as the new stride takes over.
		var offset: Vector3 = (_anchor - boot).slide(Vector3.UP)
		return offset.limit_length(0.16) * pressure * _contacts[side]
	var along: Vector3 = -body.global_basis.z.slide(Vector3.UP).normalized()
	var extension: float = (boot - body.global_position).dot(along)
	if not steering.is_zero_approx():
		# Redirect the ankle sweep while the upper body faces the target.
		return (steering - along) * clampf(extension, -0.30, 0.30) * _ease
	return along * clampf(extension * (stride_scale - 1.0), -0.06, 0.06) * _ease


func _fit(rig: Skeleton3D, side: int, lift: Vector3, weight: float) -> void:
	var thigh: int = legs[side * 3]
	var shin: int = legs[side * 3 + 1]
	var foot: int = legs[side * 3 + 2]
	var hip: Vector3 = rig.get_bone_global_pose(thigh).origin
	var knee: Vector3 = rig.get_bone_global_pose(shin).origin
	var ankle: Transform3D = rig.get_bone_global_pose(foot)
	var along: Vector3 = ankle.origin + lift - hip
	var upper: float = hip.distance_to(knee)
	var lower: float = knee.distance_to(ankle.origin)
	if minf(upper, lower) < 0.0001 or along.is_zero_approx():
		return
	# Solve the triangle in the leg's current bend plane, keeping both bone lengths.
	var length: float = clampf(along.length(), absf(upper - lower) + 0.0001,
			upper + lower - 0.0001)
	var axis: Vector3 = along.normalized()
	var forward: Vector3 = (rig.global_basis.inverse() * -body.global_basis.z).normalized()
	var bend: Vector3 = (knee - hip).slide(axis)
	if bend.length() < upper * 0.12 or bend.dot(forward) < 0.0:
		bend = forward.slide(axis)
	var reach: float = (upper * upper + length * length - lower * lower) / (2.0 * length)
	var out: float = sqrt(maxf(0.0, upper * upper - reach * reach))
	var target: Vector3 = hip + axis * reach + bend.normalized() * out
	_aim(rig, thigh, shin, target)
	_aim(rig, shin, foot, hip + axis * length)
	var planted: Transform3D = rig.get_bone_global_pose(foot)
	var local_up: Vector3 = (rig.global_basis.inverse() * Vector3.UP).normalized()
	var surface: Vector3 = (rig.global_basis.inverse() * _normals[side]).normalized()
	var turn: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(local_up, surface), weight)
	planted.basis = Basis(turn) * ankle.basis
	rig.set_bone_global_pose(foot, planted)


func _aim(rig: Skeleton3D, bone: int, child: int, target: Vector3) -> void:
	var pose: Transform3D = rig.get_bone_global_pose(bone)
	var current: Vector3 = rig.get_bone_global_pose(child).origin - pose.origin
	var wanted: Vector3 = target - pose.origin
	if not current.is_zero_approx() and not wanted.is_zero_approx():
		pose.basis = Basis(Quaternion(current.normalized(), wanted.normalized())) * pose.basis
		rig.set_bone_global_pose(bone, pose)
