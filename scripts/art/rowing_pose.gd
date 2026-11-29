class_name RowingPose
extends SkeletonModifier3D
## Bends a sitting character to a [RowingStance] (#278): the spine leans
## from the hips, the legs draw up and push long, the shoulders twist and
## roll, and the neck keeps the head steady. Like [FloatingLegs] it's a
## [SkeletonModifier3D], after the animation and before the arms reach for
## the oars ([ArmReach]), so the hands stay on the handles however the body
## moves.
##
## The characters face +Z in their skeleton's space, so a turn about its X
## carries what's above a joint forward (positive) and a hanging limb back.

## How the lean is shared up the spine, from the hips: the lower back bends
## most.
const SPINE_SHARES: Dictionary[String, float] = {
	"spine_01": 0.5, "spine_02": 0.3, "spine_03": 0.2,
}
## How much of the lean the neck takes back, so the head stays steadier
## than the body: eyes on the stern.
const NECK_STEADY: float = 0.7

## The stance to bend to. Shared with whoever works it out.
var stance: RowingStance = RowingStance.new()
## The skeleton's own names for the packs' bone names (see [FloatingLegs]).
var bones: Dictionary[String, String] = {}
## How far each joint turns at the catch (knees up) and at the finish (legs
## long), in radians, against the sitting animation: the thighs (negative
## lifts the knee), the shins (positive draws the foot back), the feet.
var thigh_catch: float = -0.3
var thigh_finish: float = 0.08
var shin_catch: float = 0.3
var shin_finish: float = -0.45
var foot_catch: float = 0.0
var foot_finish: float = -0.15


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or stance == null:
		return
	for bone_name: String in SPINE_SHARES:
		var share: float = SPINE_SHARES[bone_name]
		FloatingLegs.swing(skeleton, _named(bone_name), stance.lean * share)
		# Turning right faces -X in the skeleton's space: about -Y.
		turn(skeleton, _named(bone_name), Vector3.UP, -stance.twist * share)
	FloatingLegs.swing(skeleton, _named("neck_01"), -stance.lean * NECK_STEADY + stance.nod)
	# Each shoulder's tip comes forward: the left one (+X) about -Y, the right
	# about +Y.
	turn(skeleton, _named("clavicle_l"), Vector3.UP, -stance.shoulders)
	turn(skeleton, _named("clavicle_r"), Vector3.UP, stance.shoulders)
	# Each swing carries the joints below it, so each takes off the one above.
	var thigh: float = leg_angle(stance.legs, thigh_catch, thigh_finish)
	var shin: float = leg_angle(stance.legs, shin_catch, shin_finish)
	var foot: float = leg_angle(stance.legs, foot_catch, foot_finish)
	for side: String in ["_l", "_r"]:
		FloatingLegs.swing(skeleton, _named("thigh" + side), thigh)
		FloatingLegs.swing(skeleton, _named("calf" + side), shin - thigh)
		FloatingLegs.swing(skeleton, _named("foot" + side), foot - shin)


## A leg joint's turn for [param legs] (-1 at the catch, 1 at the finish, 0
## as the animation has it), towards [param at_catch] or [param at_finish].
static func leg_angle(legs: float, at_catch: float, at_finish: float) -> float:
	return -legs * at_catch if legs < 0.0 else legs * at_finish


## Turns [param bone], and everything below it, by [param angle] radians
## about [param axis] in [param skeleton]'s space. Does nothing if it's
## missing.
static func turn(skeleton: Skeleton3D, bone: StringName, axis: Vector3, angle: float) -> void:
	var bone_index: int = skeleton.find_bone(bone)
	if bone_index < 0 or is_zero_approx(angle):
		return
	var here: Basis = skeleton.get_bone_global_pose(bone_index).basis
	var turned: Basis = Basis(axis, angle) * here
	var parent_index: int = skeleton.get_bone_parent(bone_index)
	var above: Basis = Basis.IDENTITY
	if parent_index >= 0:
		above = skeleton.get_bone_global_pose(parent_index).basis
	skeleton.set_bone_pose_rotation(bone_index,
			(above.inverse() * turned).orthonormalized().get_rotation_quaternion())


func _named(pack_name: String) -> StringName:
	return StringName(bones[pack_name] if bones.has(pack_name) else pack_name)
