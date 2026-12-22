extends SkeletonModifier3D
## A turn of the shoulders on still hips, and a jump backwards, shared along the
## spine so no one joint does it all (#834). It goes before everything else that
## moves the body, so the arms and head follow the chest.

const SPINE: Array[String] = ["spine_01", "spine_02", "spine_03"]
## How far back a full flinch throws them, in radians.
const BACK: float = 0.2

## How far the shoulders are round, in radians, to the left of the body.
var twist: float = 0.0
## From 0 to 1.
var flinch: float = 0.0
var _bones: PackedInt32Array = PackedInt32Array()


func join(model: CharacterModel) -> void:
	for called: String in SPINE:
		var bone: int = model.skeleton.find_bone(model.bone_name(called))
		if bone >= 0:
			_bones.append(bone)
	# From the hips up.
	_bones.sort()
	model.skeleton.add_child(self)
	model.skeleton.move_child(self, 0)


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or _bones.is_empty():
		return
	var share: float = 1.0 / _bones.size()
	var turn: Basis = Basis(Vector3.UP, twist * share) \
			* Basis(Vector3.RIGHT, -BACK * flinch * share)
	for bone: int in _bones:
		var pose: Transform3D = rig.get_bone_global_pose(bone)
		pose.basis = turn * pose.basis
		rig.set_bone_global_pose(bone, pose)
