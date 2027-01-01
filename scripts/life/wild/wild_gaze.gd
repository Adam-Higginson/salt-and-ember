class_name WildGaze
extends SkeletonModifier3D
## Turns an animal's head to look at something, over whatever its clip has it doing (#1238).
## [WildAnimal.look_at_this] makes one and points it.

## How far it can turn from straight ahead, in degrees, sideways and up or down.
var reach: float = 80.0
var tip: float = 35.0
## How fast, in degrees a second. Birds turn in quick, certain steps.
var quick: float = 420.0
## Where it looks, in the world, and how much it wants to, 0 to 1.
var target: Vector3 = Vector3.ZERO
var wants: float = 0.0
var bone: StringName = &"Head"
## It cocks its head this far, in degrees, now one way and now the other, as it looks.
var cocks: float = 0.0

# The bone's place in the skeleton, once it has been looked for: -1 is none.
var _head: int = -2
var _yaw: float = 0.0
var _pitch: float = 0.0
var _amount: float = 0.0
var _roll: float = 0.0
var _rolls_to: float = 0.0
var _rolls_in: float = 1.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if _head == -2 and skeleton != null:
		_head = skeleton.find_bone(bone)
	var head: int = _head
	if head < 0:
		return
	_amount = move_toward(_amount, wants, delta * 5.0)
	if _amount <= 0.0:
		_yaw = 0.0
		_pitch = 0.0
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(head)
	# The animal faces +Z, and so does its skeleton.
	var way: Vector3 = skeleton.to_local(target) - pose.origin
	var yaw: float = clampf(rad_to_deg(atan2(way.x, way.z)), -reach, reach)
	var pitch: float = clampf(rad_to_deg(atan2(way.y, Vector2(way.x, way.z).length())), -tip, tip)
	_yaw = move_toward(_yaw, yaw, quick * delta)
	_pitch = move_toward(_pitch, pitch, quick * 0.5 * delta)
	_rolls_in -= delta
	if _rolls_in <= 0.0:
		_rolls_in = randf_range(2.0, 4.0)
		_rolls_to = cocks * randf_range(0.7, 1.0) * (-1.0 if _rolls_to > 0.0 else 1.0)
	_roll = move_toward(_roll, _rolls_to, quick * 0.35 * delta)
	# In place of the clip's own glancing about, not on top of it.
	var level: Basis = skeleton.get_bone_global_rest(head).basis
	var looking: Basis = Basis(Vector3.UP, deg_to_rad(_yaw)) \
			* Basis(Vector3.RIGHT, deg_to_rad(-_pitch)) \
			* Basis(Vector3.BACK, deg_to_rad(_roll)) * level.orthonormalized()
	pose.basis = Basis(pose.basis.orthonormalized().slerp(looking, _amount)) \
			.scaled_local(pose.basis.get_scale())
	skeleton.set_bone_global_pose(head, pose)
