class_name SneakBend
extends SkeletonModifier3D
## Crouches the character over whatever they're doing (#873): hips down, knees
## bent, feet where they were, leaning in a little.

const BEND: float = 0.75
const LEAN: float = 0.35

## 0 standing, 1 crouched.
var amount: float = 0.0

var _body: Node3D = null
var _legs: Array[int] = []
var _hips: int = -1
var _spine: int = -1


## Adds one to [param character]'s skeleton, or null while it has no legs yet.
static func fit(character: CharacterModel) -> SneakBend:
	for found: Node in character.find_children("*", "SkeletonModifier3D", true, false):
		var knees: CharacterModel.LandingBend = found as CharacterModel.LandingBend
		if knees == null or knees.bones.size() < 6 or knees.bones.has(-1):
			continue
		var rig: Skeleton3D = knees.get_skeleton()
		var bend: SneakBend = SneakBend.new()
		bend._body = character
		bend._legs = knees.bones
		bend._hips = rig.get_bone_parent(knees.bones[0])
		bend._spine = rig.find_bone("Spine")
		rig.add_child(bend)
		return bend
	return null


func _process_modification() -> void:
	if amount <= 0.001 or _hips < 0:
		return
	var rig: Skeleton3D = get_skeleton()
	var to_rig: Basis = rig.global_basis.inverse()
	var axis: Vector3 = (to_rig * _body.global_basis.x).normalized()
	var up: Vector3 = (to_rig * Vector3.UP).normalized()
	var angle: float = BEND * smoothstep(0.0, 1.0, amount)
	var leg: float = rig.get_bone_rest(_legs[1]).origin.length() \
			+ rig.get_bone_rest(_legs[2]).origin.length()
	var hips: Transform3D = rig.get_bone_global_pose(_hips)
	hips.origin -= up * leg * (1.0 - cos(angle))
	rig.set_bone_global_pose(_hips, hips)
	for i: int in _legs.size():
		_turn(rig, _legs[i], axis, angle if i % 3 != 1 else -2.0 * angle)
	if _spine >= 0:
		_turn(rig, _spine, axis, -LEAN * angle)


func _turn(rig: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	var pose: Transform3D = rig.get_bone_global_pose(bone)
	pose.basis = pose.basis.rotated(axis, angle)
	rig.set_bone_global_pose(bone, pose)
