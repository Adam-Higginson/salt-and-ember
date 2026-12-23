class_name HookPose
extends SkeletonModifier3D
## Raises the hook arm over whatever the legs are doing, sighted where you look
## (#873), and lies the body along the line in flight. The poses are the clips
## that tools/anim/hook_clips.py makes.

const CLIP: StringName = &"Hook_Aim"
const CLIP_LEFT: StringName = &"Hook_Aim_L"
## The clip runs from this far below level to as far above, in degrees.
const SWEEP: float = 60.0
const UPPER: Array[String] = ["spine_01", "spine_02", "spine_03", "neck_01", "Head",
		"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
		"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
const LEFT: Array[String] = ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
const RIGHT: Array[String] = ["clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
const LOWER: Array[String] = ["thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

## How far the arm is up, 0 to 1, and how far the legs are braced under it.
var amount: float = 0.0
var braced: float = 0.0
## Where it points, in degrees above level.
var up: float = 0.0
## Whether it's the left hand that aims.
var left: bool = false
## Holding on with the other hand, so only this one aims.
var one_handed: bool = false
## Whether both hands are closed round something.
var gripping: bool = false
## The kick of firing, 1 fading to 0.
var kick: float = 0.0
## How far the whole body is tipped back about the hips, in radians.
var tilt: float = 0.0

# The clip for each hand, the right first.
var _clips: Array[Animation] = []
var _character: CharacterModel = null
var _hips: int = -1
# Each bone's track in the clips, which are made alike.
var _upper: Dictionary[int, int] = {}
var _lower: Dictionary[int, int] = {}
# Each arm's bones, the right first.
var _arms: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]


## Adds one to [param character]'s skeleton, or null if they don't know the clip.
static func fit(character: CharacterModel) -> HookPose:
	var right_clip: Animation = character.clip_of(CLIP)
	var left_clip: Animation = character.clip_of(CLIP_LEFT)
	if right_clip == null or left_clip == null:
		return null
	var pose: HookPose = HookPose.new()
	pose._clips = [right_clip, left_clip]
	pose._character = character
	pose._hips = _find(character, "pelvis")
	for bone: String in UPPER:
		pose._add(character, bone, pose._upper)
	for bone: String in LOWER:
		pose._add(character, bone, pose._lower)
	for bone: String in RIGHT:
		pose._arms[0].append(_find(character, bone))
	for bone: String in LEFT:
		pose._arms[1].append(_find(character, bone))
	character.skeleton.add_child(pose)
	return pose


static func _find(character: CharacterModel, bone: String) -> int:
	return character.skeleton.find_bone(character.bone_name(bone))


func _add(character: CharacterModel, bone: String, to: Dictionary[int, int]) -> void:
	var index: int = _find(character, bone)
	var wanted: String = character.bone_name(bone)
	var clip: Animation = _clips[0]
	for track: int in clip.get_track_count():
		if index >= 0 and clip.track_get_type(track) == Animation.TYPE_ROTATION_3D \
				and String(clip.track_get_path(track).get_concatenated_subnames()) == wanted:
			to[index] = track


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if amount > 0.001:
		var at: float = (clampf(up + kick * 14.0, -SWEEP, SWEEP) + SWEEP) / (2.0 * SWEEP) \
				* _clips[0].length
		var holding: PackedInt32Array = _arms[0 if left else 1]
		for bone: int in _upper:
			if not one_handed or not bone in holding:
				_blend(rig, bone, _upper[bone], at, amount)
		for bone: int in _lower:
			_blend(rig, bone, _lower[bone], at, amount * braced)
	if gripping:
		var names: Dictionary[String, String] = _character.finger_bones()
		# Palms in, thumbs up, the way a grip is held.
		for i: int in 2:
			var arm: Array[String] = LEFT if i == 1 else RIGHT
			# In the skeleton's own space, where it faces +Z with its left at +X.
			ArmReach.turn_palm(rig, StringName(_character.bone_name(arm[2])),
					StringName(_character.bone_name(arm[3])),
					Vector3.LEFT if i == 1 else Vector3.RIGHT, 1.0)
		for side: String in ["_l", "_r"]:
			ArmReach.close_hand(rig, side, CharacterModel.FINGER_CURL,
					CharacterModel.THUMB_CURL, CharacterModel.FINGER_CURL_AXIS,
					CharacterModel.THUMB_CURL_AXIS, names)
	if absf(tilt) > 0.001 and _hips >= 0:
		var pose: Transform3D = rig.get_bone_global_pose(_hips)
		pose.basis = pose.basis.rotated(Vector3.RIGHT, -tilt)
		rig.set_bone_global_pose(_hips, pose)


func _blend(rig: Skeleton3D, bone: int, track: int, at: float, share: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(
			_clips[1 if left else 0].rotation_track_interpolate(track, at), share))
