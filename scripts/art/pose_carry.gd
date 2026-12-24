class_name PoseCarry
extends SkeletonModifier3D
## Carries a character out of one clip and into the next when their body is
## turned or moved between the two: a clip that begins where a walk ended, say,
## on somebody a cutscene has just set down facing the other way. A plain blend
## mixes the two poses in the character's own space, so the turn shows as a
## snap; this one keeps the hips where they were in the world and lets go of
## them over a moment. [CharacterModel] puts one first under the skeleton.

## How long the last pose takes to let go, in seconds.
const LETS_GO: float = 0.22

## The hips' bone, whose place and turn are kept in the world.
var hips: int = -1

var _turns: Array[Quaternion] = []
var _hips_at: Transform3D = Transform3D.IDENTITY
var _from_turns: Array[Quaternion] = []
var _from_hips: Transform3D = Transform3D.IDENTITY
var _gone: float = INF


## From here the pose last drawn gives way to whatever plays now.
func start() -> void:
	if _turns.is_empty():
		return
	_from_turns = _turns.duplicate()
	_from_hips = _hips_at
	_gone = 0.0


## Forgets the pose before: for somebody put down somewhere new.
func forget() -> void:
	_gone = INF


## How much of the pose before is left after [param gone] seconds, 1 to 0.
static func left_after(gone: float) -> float:
	# Quickest at the start: an ease in would stand them still for a moment.
	return pow(clampf(1.0 - gone / LETS_GO, 0.0, 1.0), 2.0)


func _process_modification_with_delta(delta: float) -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or hips < 0:
		return
	var here: Transform3D = rig.get_global_transform_interpolated()
	if _gone < LETS_GO and _from_turns.size() == rig.get_bone_count():
		var left: float = left_after(_gone)
		_gone += delta
		for bone: int in rig.get_bone_count():
			if bone != hips:
				rig.set_bone_pose_rotation(bone,
						rig.get_bone_pose_rotation(bone).slerp(_from_turns[bone], left))
		var now: Transform3D = here * rig.get_bone_global_pose(hips)
		rig.set_bone_global_pose(hips, here.affine_inverse() * now.interpolate_with(_from_hips, left))
	_turns.resize(rig.get_bone_count())
	for bone: int in rig.get_bone_count():
		_turns[bone] = rig.get_bone_pose_rotation(bone)
	_hips_at = here * rig.get_bone_global_pose(hips)
