@tool
class_name HeadLook
extends SkeletonModifier3D
## Turns a character's head to look at a point, leaving the rest of the
## body as its animation has it. Like [ArmReach], it's a
## [SkeletonModifier3D]: it changes one bone after the animation has posed
## them all. [member amount] blends from the animation's own head (0) to
## looking straight at the target (1), so a clip can raise the head slowly.
## A neck only turns so far: past [member most] it stops.

## The bone to turn.
@export var head_bone: StringName = &"Head"
## Which way the face points when the skeleton is at rest, in the
## skeleton's own space. The characters' packs face +Z.
@export var face_forward: Vector3 = Vector3.BACK
## How far the head has turned from where the animation has it (0) to
## looking at the target (1).
@export_range(0.0, 1.0) var amount: float = 0.0
## The furthest the head may turn, in radians: from where the animation has it,
## and to either side of straight ahead of the body.
@export var most: float = 1.2
## Where it's looking, in the world.
var target: Vector3 = Vector3.ZERO
## Start of a directed eyeline change. Interpolate angles, never metres:
## a distant horizon and a nearby face need equal weight at mid-turn.
var previous_target: Vector3 = Vector3.ZERO
var progress: float = 1.0
var upright: bool = false

## The furthest a face tips up or down, in radians.
const TIP: float = 0.9
## Past this far round, in radians, what's watched is at your back and the head
## lets it go, so it never swings from one shoulder to the other.
const BEHIND: float = 2.75


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or amount <= 0.0:
		return
	var local: Vector3 = skeleton.to_local(target)
	if progress < 1.0:
		var index: int = skeleton.find_bone(head_bone)
		if index >= 0:
			var pivot: Vector3 = skeleton.get_bone_global_pose(index).origin
			var start: Vector3 = pivot.direction_to(skeleton.to_local(previous_target))
			local = pivot + start.slerp(pivot.direction_to(local), progress)
	var index_now: int = skeleton.find_bone(head_bone)
	if index_now < 0:
		return
	var from: Vector3 = skeleton.get_bone_global_pose(index_now).origin
	var toward: Vector3 = local - from
	var share: float = amount * (1.0 - smoothstep(BEHIND, PI, absf(_round_to(toward))))
	look(skeleton, head_bone, from + within_neck(toward), share, face_forward, most, upright)


## [param toward], a direction from the head in the skeleton's space, brought
## to the nearest a neck can face: no further round than [member most], nor
## tipped further than [constant TIP].
func within_neck(toward: Vector3) -> Vector3:
	var flat: float = Vector2(toward.x, toward.z).length()
	var round_to: float = _round_to(toward)
	var tip: float = atan2(toward.y, flat)
	var turned: Vector3 = face_forward.rotated(Vector3.UP, clampf(round_to, -most, most))
	var held: float = clampf(tip, -TIP, TIP)
	return (turned * cos(held) + Vector3.UP * sin(held)) * toward.length()


# How far round from straight ahead [param toward] lies.
func _round_to(toward: Vector3) -> float:
	var flat: Vector3 = Vector3(toward.x, 0.0, toward.z)
	if flat.is_zero_approx():
		return 0.0
	return face_forward.signed_angle_to(flat, Vector3.UP)


## Turns [param bone] so its face points at [param aim], a point in
## [param skeleton]'s space. [param forward] is which way the face points
## at rest. With [param how_far] below 1 it turns only that share of the
## way, and never more than [param limit] radians. Does nothing if the bone
## is missing.
static func look(skeleton: Skeleton3D, bone: StringName, aim: Vector3, how_far: float,
		forward: Vector3 = Vector3.BACK, limit: float = PI, level: bool = false) -> void:
	var bone_index: int = skeleton.find_bone(bone)
	if bone_index < 0:
		return
	var here: Transform3D = skeleton.get_bone_global_pose(bone_index)
	# Which way the face points now: its rest direction, carried along by
	# however far the bone has turned from rest.
	var rest: Basis = skeleton.get_bone_global_rest(bone_index).basis
	var facing: Vector3 = (here.basis * rest.inverse() * forward).normalized()
	var wanted: Vector3 = aim - here.origin
	if facing.is_zero_approx() or wanted.is_zero_approx():
		return
	var turn: Quaternion = Quaternion(facing, wanted.normalized())
	var angle: float = turn.get_angle()
	var share: float = clampf(how_far, 0.0, 1.0)
	if angle > limit and angle > 0.0:
		share *= limit / angle
	turn = Quaternion.IDENTITY.slerp(turn, share)
	var turned: Basis = Basis(turn) * here.basis
	# A sideways swing from a bowed pose rolls the face into the shoulder.
	# For a directed look use the rig's upright frame and bound yaw and pitch
	# separately. Preserve some of the performance via the amount blend.
	if level and forward == Vector3.BACK:
		var yaw: float = clampf(atan2(wanted.x, wanted.z), -limit, limit)
		var pitch: float = clampf(-wanted.normalized().y, -0.60, 0.60)
		var goal: Basis = Basis.from_euler(Vector3(asin(pitch), yaw, 0.0)) * rest
		turned = here.basis.orthonormalized().slerp(goal.orthonormalized(),
				clampf(how_far, 0.0, 1.0))
	var parent_index: int = skeleton.get_bone_parent(bone_index)
	var above: Basis = Basis.IDENTITY
	if parent_index >= 0:
		above = skeleton.get_bone_global_pose(parent_index).basis
	skeleton.set_bone_pose_rotation(bone_index,
			(above.inverse() * turned).orthonormalized().get_rotation_quaternion())
