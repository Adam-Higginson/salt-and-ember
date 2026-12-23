class_name NetPose
extends SkeletonModifier3D
## Holds the landing net in both hands over whatever the legs are doing (#873), and swings
## it. The one clip, from tools/anim/fish_clips.py, starts at the ready and scoops from there.

const CLIP: StringName = &"Net_Scoop"
const FILE: String = "res://assets/placeholder/anims/fish/Net_Scoop.glb"

## How far the arms are up, 0 to 1, how far the legs join in, and how far through the clip.
var amount: float = 0.0
var braced: float = 0.0
var at: float = 0.0

var _clip: Animation = null
var _upper: Dictionary[int, int] = {}
var _lower: Dictionary[int, int] = {}
var _hands: PackedInt32Array = []


## Adds one to [param character]'s skeleton, or null if they can't learn the clip.
static func fit(character: CharacterModel) -> NetPose:
	if character == null or character.skeleton == null or not character.learn(CLIP, FILE):
		return null
	var pose: NetPose = NetPose.new()
	pose._clip = character.clip_of(CLIP)
	pose._map(character, HookPose.UPPER, pose._upper)
	pose._map(character, HookPose.LOWER, pose._lower)
	for bone: String in ["middle_01_r", "middle_01_l"]:
		pose._hands.append(character.skeleton.find_bone(character.bone_name(bone)))
	character.skeleton.add_child(pose)
	return pose


func _map(character: CharacterModel, bones: Array[String], to: Dictionary[int, int]) -> void:
	for bone: String in bones:
		var wanted: String = character.bone_name(bone)
		for track: int in _clip.get_track_count():
			if _clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(_clip
					.track_get_path(track).get_concatenated_subnames()) == wanted:
				to[character.skeleton.find_bone(wanted)] = track


func length() -> float:
	return _clip.length


func _process_modification() -> void:
	if amount < 0.001:
		return
	var rig: Skeleton3D = get_skeleton()
	for bone: int in _upper:
		_blend(rig, bone, _upper[bone], amount)
	for bone: int in _lower:
		_blend(rig, bone, _lower[bone], amount * braced)


func _blend(rig: Skeleton3D, bone: int, track: int, share: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(
			_clip.rotation_track_interpolate(track, at), share))


## Where the knuckles of each hand are in the skeleton's space, the right first.
func knuckles(side: int) -> Vector3:
	return get_skeleton().get_bone_global_pose(_hands[side]).origin
