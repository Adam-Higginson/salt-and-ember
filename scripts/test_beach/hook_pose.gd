class_name HookPose
extends SkeletonModifier3D
## Raises the hook arm over whatever the legs are doing, sighted where you look
## (#873), and lies the body along the line in flight. The poses are the clips
## that tools/anim/hook_clips.py makes.

const CLIP: StringName = &"Hook_Aim"
## The clip runs from this far below level to as far above, in degrees.
const SWEEP: float = 60.0
const UPPER: Array[String] = ["spine_01", "spine_02", "spine_03", "neck_01", "Head",
		"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
		"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
const LEFT: Array[String] = ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
const LOWER: Array[String] = ["thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

## How far the arm is up, 0 to 1, and how far the legs are braced under it.
var amount: float = 0.0
var braced: float = 0.0
## Where it points, in degrees above level.
var up: float = 0.0
## Holding on with the left hand, so only the right one aims.
var one_handed: bool = false
## The kick of firing, 1 fading to 0.
var kick: float = 0.0
## How far the whole body is tipped back about the hips, in radians.
var tilt: float = 0.0

var _clip: Animation = null
var _hips: int = -1
# Each bone's track in the clip.
var _upper: Dictionary[int, int] = {}
var _left: Array[int] = []
var _lower: Dictionary[int, int] = {}


## Adds one to [param character]'s skeleton, or null if they don't know the clip.
static func fit(character: CharacterModel) -> HookPose:
	var clip: Animation = character.clip_of(CLIP)
	if clip == null:
		return null
	var pose: HookPose = HookPose.new()
	pose._clip = clip
	pose._hips = _find(character, "pelvis")
	for bone: String in UPPER:
		pose._add(character, bone, pose._upper)
	for bone: String in LOWER:
		pose._add(character, bone, pose._lower)
	for bone: String in LEFT:
		pose._left.append(_find(character, bone))
	character.skeleton.add_child(pose)
	return pose


static func _find(character: CharacterModel, bone: String) -> int:
	return character.skeleton.find_bone(character.bone_name(bone))


func _add(character: CharacterModel, bone: String, to: Dictionary[int, int]) -> void:
	var index: int = _find(character, bone)
	var wanted: String = character.bone_name(bone)
	for track: int in _clip.get_track_count():
		if index >= 0 and _clip.track_get_type(track) == Animation.TYPE_ROTATION_3D \
				and String(_clip.track_get_path(track).get_concatenated_subnames()) == wanted:
			to[index] = track


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if amount > 0.001:
		var at: float = (clampf(up + kick * 14.0, -SWEEP, SWEEP) + SWEEP) / (2.0 * SWEEP) \
				* _clip.length
		for bone: int in _upper:
			if not one_handed or not bone in _left:
				_blend(rig, bone, _upper[bone], at, amount)
		for bone: int in _lower:
			_blend(rig, bone, _lower[bone], at, amount * braced)
	if absf(tilt) > 0.001 and _hips >= 0:
		var pose: Transform3D = rig.get_bone_global_pose(_hips)
		pose.basis = pose.basis.rotated(Vector3.RIGHT, -tilt)
		rig.set_bone_global_pose(_hips, pose)


func _blend(rig: Skeleton3D, bone: int, track: int, at: float, share: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(
			_clip.rotation_track_interpolate(track, at), share))
