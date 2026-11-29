class_name RowingTwist
extends SkeletonModifier3D
## The little the rowing clip can't know (#291): the shoulders twisting
## towards the oar pulling harder in a turn, and a slow breath while resting
## at the oars. A [SkeletonModifier3D] after the animation and before the
## arms' IK ([RowingRig]), so the hands stay on the handles as the body
## moves. Everything else about the body is the clip's.

## How the twist and the breath are shared up the spine, from the hips.
const SPINE_SHARES: Dictionary[String, float] = {
	"spine_01": 0.5, "spine_02": 0.3, "spine_03": 0.2,
}

## How far the shoulders turn towards the character's right, in radians
## (into a turn); negative turns left.
var twist: float = 0.0
## How far the body leans forward with the breath, in radians: positive
## forward.
var breath: float = 0.0
## The skeleton's own name for each spine bone, by the packs' name.
var bones: Dictionary[String, String] = {}


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	for bone_name: String in SPINE_SHARES:
		var share: float = SPINE_SHARES[bone_name]
		var bone: StringName = StringName(bones[bone_name] if bones.has(bone_name) else bone_name)
		FloatingLegs.swing(skeleton, bone, breath * share)
		# Turning right faces -X in the skeleton's space: about -Y.
		turn(skeleton, bone, Vector3.UP, -twist * share)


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
