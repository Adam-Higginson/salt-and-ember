class_name ArmReach
extends SkeletonModifier3D
## Lifts one arm of a character towards a point, leaving the rest of the
## body exactly as its animation has it. It's a [SkeletonModifier3D]: a
## node under a [Skeleton3D] that gets a turn to change bones after the
## animation has posed them, every frame.
##
## It turns the upper arm so it points at the target, then the forearm so
## it carries on in the same line, then the hand: a straight arm and wrist,
## reaching. [member amount] blends from the animation's own arm (0) to the
## full reach (1), so a clip can raise the arm slowly. [member grip] curls
## the fingers and thumb, to hold something.

## The fingers, by the start of their bones' names: each has three joints,
## [code]<name>_01[/code] to [code]_03[/code], then the side
## ([code]_l[/code]).
const FINGERS: PackedStringArray = ["index", "middle", "ring", "pinky"]

## The bones of the arm, from the shoulder out: upper arm, forearm, hand.
@export var upper_bone: StringName = &"upperarm_l"
@export var lower_bone: StringName = &"lowerarm_l"
@export var hand_bone: StringName = &"hand_l"
## The collarbone, which lifts a share of the way too when the arm reaches
## high ([member shoulder_share]): a real shoulder rises with a raised arm,
## and without it the arm looks short and bunched at the top. Empty leaves
## the shoulder as the animation has it.
@export var shoulder_bone: StringName = &""
@export_range(0.0, 1.0) var shoulder_share: float = 0.35
## The side the bones are on, as their names end.
@export var side: String = "_l"
## How far the arm has gone from where the animation has it (0) to
## reaching for the target (1).
@export_range(0.0, 1.0) var amount: float = 0.0
## How far the fingers have closed: 0 as the animation has them, 1 holding.
@export_range(0.0, 1.0) var grip: float = 0.0
## How far each finger joint bends at a full grip, in radians, and each of
## the thumb's.
@export var finger_curl: float = 0.62
@export var thumb_curl: float = 0.45
## Which way a finger joint bends to close the hand, about its own axis, and
## which way the thumb's do (the thumb lies across the others).
@export var curl_axis: Vector3 = Vector3(0, 0, 1)
@export var thumb_axis: Vector3 = Vector3(1, 0, 0)
## Which way the elbow bends, in the world, to put the hand right on the
## target when it's nearer than the arm is long (holding an oar's handle,
## #278): the elbow goes that way and outwards from the body. Zero reaches
## with a straight arm, the hand on the line to the target, instead.
@export var elbow_pole: Vector3 = Vector3.ZERO
## Where the hand holds, past the wrist along the forearm's line, as a share
## of the forearm's length: the middle of the palm.
@export var palm_share: float = 0.3
## Where it's reaching, in the world.
var target: Vector3 = Vector3.ZERO


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if amount > 0.0:
		var aim_at: Vector3 = skeleton.global_transform.affine_inverse() * target
		if shoulder_bone != &"":
			aim(skeleton, shoulder_bone, upper_bone, aim_at, amount * shoulder_share)
		if elbow_pole.is_zero_approx():
			aim(skeleton, upper_bone, lower_bone, aim_at, amount)
		else:
			var pole: Vector3 = skeleton.global_basis.inverse() * elbow_pole
			aim(skeleton, upper_bone, lower_bone, elbow_for(skeleton, aim_at, pole), amount)
		aim(skeleton, lower_bone, hand_bone, aim_at, amount)
		# The wrist straight too, so the hand doesn't hang off the end.
		aim(skeleton, hand_bone, StringName("middle_01" + side), aim_at, amount)
	if grip > 0.0:
		close_hand(skeleton, side, grip * finger_curl, grip * thumb_curl, curl_axis, thumb_axis)


## Bends every joint of the fingers on [param hand_side] by
## [param finger_angle] radians, and the thumb's by [param thumb_angle],
## about [param axis] (each bone's own; the thumb's about [param thumb]):
## closing the hand. Missing bones are left alone.
static func close_hand(skeleton: Skeleton3D, hand_side: String, finger_angle: float,
		thumb_angle: float, axis: Vector3 = Vector3(0, 0, 1),
		thumb: Vector3 = Vector3(1, 0, 0)) -> void:
	for finger: String in FINGERS:
		for joint: int in [1, 2, 3]:
			bend(skeleton, StringName("%s_0%d%s" % [finger, joint, hand_side]), finger_angle, axis)
	for joint: int in [1, 2, 3]:
		bend(skeleton, StringName("thumb_0%d%s" % [joint, hand_side]), thumb_angle, thumb)


## Turns [param bone] by [param angle] radians about [param axis], in its own
## space, on top of its pose. Does nothing if it's missing.
static func bend(skeleton: Skeleton3D, bone: StringName, angle: float, axis: Vector3) -> void:
	var index: int = skeleton.find_bone(bone)
	if index < 0 or is_zero_approx(angle):
		return
	skeleton.set_bone_pose_rotation(index,
			skeleton.get_bone_pose_rotation(index) * Quaternion(axis.normalized(), angle))


## How long the arm is from shoulder to wrist in [param skeleton]'s own
## space, in metres: the furthest it can reach. 0 if a bone is missing.
func arm_length(skeleton: Skeleton3D) -> float:
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if lower < 0 or hand < 0:
		return 0.0
	return skeleton.get_bone_rest(lower).origin.length() + skeleton.get_bone_rest(hand).origin.length()


## Where the hand holds (the middle of the palm, [member palm_share] along
## past the wrist), in [param skeleton]'s own space.
func palm(skeleton: Skeleton3D) -> Vector3:
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if lower < 0 or hand < 0:
		return Vector3.ZERO
	var elbow: Vector3 = skeleton.get_bone_global_pose(lower).origin
	var wrist: Vector3 = skeleton.get_bone_global_pose(hand).origin
	return wrist + (wrist - elbow) * palm_share


## Where the elbow goes for the palm to be right on [param aim_at] (both in
## [param skeleton]'s space), bending towards [param pole] and outwards from
## the body: the two sides of the arm and the reach make a triangle. Past the
## arm's length it's straight, towards the target.
func elbow_for(skeleton: Skeleton3D, aim_at: Vector3, pole: Vector3) -> Vector3:
	var upper: int = skeleton.find_bone(upper_bone)
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if upper < 0 or lower < 0 or hand < 0:
		return aim_at
	var shoulder: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var upper_length: float = skeleton.get_bone_rest(lower).origin.length()
	var fore_length: float = skeleton.get_bone_rest(hand).origin.length() * (1.0 + palm_share)
	var towards: Vector3 = aim_at - shoulder
	var reach_length: float = clampf(towards.length(), absf(upper_length - fore_length) + 0.001,
			upper_length + fore_length - 0.0001)
	var along: Vector3 = towards.normalized() if not towards.is_zero_approx() else Vector3.DOWN
	# Outwards: from the bone the shoulder hangs off, out to the shoulder.
	var outwards: Vector3 = Vector3.ZERO
	var above: int = skeleton.get_bone_parent(upper)
	if above >= 0:
		outwards = (shoulder - skeleton.get_bone_global_pose(above).origin).normalized()
	var bend_to: Vector3 = pole.normalized() + outwards * 0.5
	bend_to -= along * bend_to.dot(along)
	if bend_to.is_zero_approx():
		bend_to = Vector3.DOWN - along * along.y
	var out: float = (upper_length * upper_length - fore_length * fore_length
			+ reach_length * reach_length) / (2.0 * reach_length)
	var up_from_line: float = sqrt(maxf(upper_length * upper_length - out * out, 0.0))
	return shoulder + along * out + bend_to.normalized() * up_from_line


## Turns [param bone] so that the joint of [param tip] (a child of it) lies
## on the line from [param bone]'s own joint to [param aim_at], a point in
## [param skeleton]'s space. With [param how_far] below 1 it turns only that
## share of the way. Does nothing if a bone is missing or already there.
static func aim(skeleton: Skeleton3D, bone: StringName, tip: StringName, aim_at: Vector3,
		how_far: float) -> void:
	var bone_index: int = skeleton.find_bone(bone)
	var tip_index: int = skeleton.find_bone(tip)
	if bone_index < 0 or tip_index < 0:
		return
	var here: Transform3D = skeleton.get_bone_global_pose(bone_index)
	var points: Vector3 = skeleton.get_bone_global_pose(tip_index).origin - here.origin
	var wanted: Vector3 = aim_at - here.origin
	if points.is_zero_approx() or wanted.is_zero_approx():
		return
	var turn: Quaternion = Quaternion(points.normalized(), wanted.normalized())
	turn = Quaternion.IDENTITY.slerp(turn, clampf(how_far, 0.0, 1.0))
	var turned: Basis = Basis(turn) * here.basis
	# Poses are kept relative to the bone above, so work back to that.
	var parent_index: int = skeleton.get_bone_parent(bone_index)
	var above: Basis = Basis.IDENTITY
	if parent_index >= 0:
		above = skeleton.get_bone_global_pose(parent_index).basis
	skeleton.set_bone_pose_rotation(bone_index,
			(above.inverse() * turned).orthonormalized().get_rotation_quaternion())
