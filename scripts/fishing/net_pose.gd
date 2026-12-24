class_name NetPose
extends SkeletonModifier3D
## Holds the landing net over whatever the legs are doing (#873): in the right hand while
## it's carried, in both to hold it out, and swings it. The hands really close round the
## pole (#987): each wrist is turned to lay its palm along it, and the pole goes where the
## closed fingers go round.
##
## The clips are from tools/anim/fish_clips.py, the grips from tools/anim/net_grip.py.

const CLIP: StringName = &"Net_Scoop"
const FILE: String = "res://assets/placeholder/anims/fish/Net_Scoop.glb"
const CARRY: StringName = &"Net_Carry"
const CARRY_FILE: String = "res://assets/placeholder/anims/fish/Net_Carry.glb"
const GRIPS: Dictionary[PlayerLook.Body, String] = {
	PlayerLook.Body.BOY: "res://assets/placeholder/anims/fish/Net_Grip_boy.glb",
	PlayerLook.Body.GIRL: "res://assets/placeholder/anims/fish/Net_Grip_girl.glb",
}
## How far out from each palm the pole lies, the right first, and how far past the middle
## knuckle, in metres, as net_grip.py prints it.
const HELD_OUT: Dictionary[PlayerLook.Body, Vector2] = {
	PlayerLook.Body.BOY: Vector2(0.036, 0.035),
	PlayerLook.Body.GIRL: Vector2(0.042, 0.042),
}
const HELD_ALONG: float = -0.004
## Where the firm shape is in the grip's clip, in seconds. It starts with the easy one.
const FIRM: float = 10.0 / 30.0
## How far a wrist bends, in radians, and how much of its twist the forearm takes.
const WRIST: float = 0.85
const TWIST_SHARE: float = 0.5
## The way to their right in the skeleton's space, and the way the pole leans while it's
## carried: right out to the side, so the hoop's never over the water you're watching.
const RIGHT: Vector3 = Vector3(-1, 0, 0)
const LEANS: Vector3 = Vector3(-1, 0.42, 0.1)

## How far the right arm is up to carry it, 0 to 1.
var carry: float = 0.0
## How far both arms are up, 0 to 1, how far the legs join in, and how far through the clip.
var amount: float = 0.0
var braced: float = 0.0
var at: float = 0.0
## How far through the carrying clip, which goes round.
var carried_for: float = 0.0

var _clip: Animation = null
var _carry_clip: Animation = null
var _grip: Animation = null
var _upper: Dictionary[int, int] = {}
var _lower: Dictionary[int, int] = {}
var _carrying: Dictionary[int, int] = {}
# Each hand's things, the right first: its finger bones' tracks, its elbow and wrist, and
# where the pole lies in the hand bone's own space (along the hand, along the pole towards
# the thumb, out of the palm).
var _fingers: Array[Dictionary] = [{}, {}]
var _elbows: PackedInt32Array = []
var _wrists: PackedInt32Array = []
var _seats: Array[Transform3D] = []
# Where the pole is and the way it runs, in the skeleton's space.
var _from: Vector3 = Vector3.ZERO
var _way: Vector3 = LEANS.normalized()


## Adds one to [param character]'s skeleton, or null if they can't learn the clips.
static func fit(character: CharacterModel, body: PlayerLook.Body) -> NetPose:
	var grip: StringName = StringName("Net_Grip_%d" % body)
	if character == null or character.skeleton == null or character.finger_bones().is_empty() \
			or not character.learn(CLIP, FILE) or not character.learn(CARRY, CARRY_FILE) \
			or not character.learn(grip, GRIPS[body]):
		return null
	var pose: NetPose = NetPose.new()
	pose._clip = character.clip_of(CLIP)
	pose._carry_clip = character.clip_of(CARRY)
	pose._grip = character.clip_of(grip)
	_map(character, pose._clip, HookPose.UPPER, pose._upper)
	_map(character, pose._clip, HookPose.LOWER, pose._lower)
	_map(character, pose._carry_clip, HookPose.RIGHT, pose._carrying)
	for side: int in 2:
		pose._learn_hand(character, side, HELD_OUT[body][side])
	character.skeleton.add_child(pose)
	return pose


static func _map(character: CharacterModel, clip: Animation, bones: Array[String],
		to: Dictionary[int, int]) -> void:
	for bone: String in bones:
		var wanted: String = character.bone_name(bone)
		for track: int in clip.get_track_count():
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(clip
					.track_get_path(track).get_concatenated_subnames()) == wanted:
				to[character.skeleton.find_bone(wanted)] = track


func _learn_hand(character: CharacterModel, side: int, out: float) -> void:
	var rig: Skeleton3D = character.skeleton
	var ends: String = "_r" if side == 0 else "_l"
	var fingers: Array[String] = []
	for bone: String in character.finger_bones():
		if bone.ends_with(ends) and bone.get_slice("_", 0) in \
				["index", "middle", "ring", "pinky", "thumb"]:
			fingers.append(bone)
	var tracks: Dictionary[int, int] = {}
	_map(character, _grip, fingers, tracks)
	_fingers[side] = tracks
	_elbows.append(rig.find_bone(character.bone_name("lowerarm" + ends)))
	_wrists.append(rig.find_bone(character.bone_name("hand" + ends)))
	var wrist: Transform3D = rig.get_bone_global_rest(_wrists[side])
	var knuckles: PackedVector3Array = []
	for bone: String in ["middle_01", "index_01", "pinky_01"]:
		knuckles.append(rig.get_bone_global_rest(
				rig.find_bone(character.bone_name(bone + ends))).origin)
	var along: Vector3 = wrist.origin.direction_to(knuckles[0])
	var thumb: Vector3 = (knuckles[1] - knuckles[2]).slide(along).normalized()
	var frame: Basis = _hand_frame(side, along, thumb)
	_seats.append(wrist.affine_inverse() * Transform3D(frame,
			knuckles[0] + along * HELD_ALONG + frame.z * out))


# A hand's own axes: along it, across it to the thumb, and out of the palm.
static func _hand_frame(side: int, along: Vector3, thumb: Vector3) -> Basis:
	return Basis(along, thumb, thumb.cross(along) if side == 0 else along.cross(thumb))


func length() -> float:
	return _clip.length


func _process_modification() -> void:
	if carry < 0.001 and amount < 0.001:
		return
	var rig: Skeleton3D = get_skeleton()
	var turned: float = fposmod(carried_for, _carry_clip.length)
	for bone: int in _carrying:
		_blend(rig, bone, _carry_clip, _carrying[bone], turned, carry)
	for bone: int in _upper:
		_blend(rig, bone, _clip, _upper[bone], at, amount)
	for bone: int in _lower:
		_blend(rig, bone, _clip, _lower[bone], at, amount * braced)
	_take_hold(rig)


func _blend(rig: Skeleton3D, bone: int, clip: Animation, track: int, when: float,
		share: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(
			clip.rotation_track_interpolate(track, when), share))


# Turns the wrists to the pole and closes the fingers round it.
func _take_hold(rig: Skeleton3D) -> void:
	var leans: Vector3 = LEANS.normalized()
	var way: Vector3 = leans
	# Turning a hand moves its palm, which moves the pole: a few goes settle it.
	for go: int in 5:
		var back: Vector3 = _palm(rig, 0, _wanted(rig, 0, way))
		var front: Vector3 = _palm(rig, 1, _wanted(rig, 1, way))
		way = leans.slerp(back.direction_to(front), amount)
	var holds: PackedFloat32Array = [maxf(carry, amount), amount]
	for side: int in 2:
		_turn(rig, side, _wanted(rig, side, way), holds[side])
	_way = way
	_from = grip_of(0)
	# The left hand only closes once it's there.
	holds[1] = smoothstep(0.85, 1.0, amount)
	for side: int in 2:
		for bone: int in _fingers[side]:
			var track: int = _fingers[side][bone]
			_blend(rig, bone, _grip, track, FIRM * amount, holds[side])


# How a hand should be turned to have the pole across its palm, thumb towards the hoop, or
# as near as its wrist goes.
func _wanted(rig: Skeleton3D, side: int, way: Vector3) -> Basis:
	var arm: Vector3 = _forearm(rig, side)
	var along: Vector3 = arm.slide(way).normalized()
	var frame: Basis = _hand_frame(side, along, way)
	var bend: Quaternion = Quaternion(arm, along)
	var over: float = bend.get_angle() - WRIST
	if over > 0.0:
		frame = Basis(bend.get_axis(), -over) * frame
	return frame * _seats[side].basis.inverse()


func _forearm(rig: Skeleton3D, side: int) -> Vector3:
	return rig.get_bone_global_pose(_elbows[side]).origin.direction_to(
			rig.get_bone_global_pose(_wrists[side]).origin)


func _palm(rig: Skeleton3D, side: int, hand: Basis) -> Vector3:
	return rig.get_bone_global_pose(_wrists[side]).origin + hand * _seats[side].origin


# The forearm turns over with the hand, or the wrist would wring.
func _turn(rig: Skeleton3D, side: int, wanted: Basis, share: float) -> void:
	if share < 0.001:
		return
	var forearm: Transform3D = rig.get_bone_global_pose(_elbows[side])
	var hand: Transform3D = rig.get_bone_global_pose(_wrists[side])
	var way: Vector3 = _forearm(rig, side)
	var to: Basis = Basis(hand.basis.get_rotation_quaternion().slerp(
			wanted.get_rotation_quaternion(), share))
	# Bones run along their own +Y.
	var straight: Basis = Basis(Quaternion(to.y.normalized(), way)) * to
	var across: Vector3 = (forearm.basis * rig.get_bone_rest(_wrists[side]).basis).x.slide(way)
	var twist: float = across.signed_angle_to(straight.x.slide(way), way)
	forearm.basis = Basis(way, twist * TWIST_SHARE * share) * forearm.basis
	rig.set_bone_global_pose(_elbows[side], forearm)
	rig.set_bone_global_pose(_wrists[side], Transform3D(to, hand.origin))


## Where the pole goes through a hand, in the skeleton's space: 0 the right, 1 the left.
## Only true while the skeleton is being posed, or as it says it's [signal
## Skeleton3D.skeleton_updated].
func grip_of(side: int) -> Vector3:
	return get_skeleton().get_bone_global_pose(_wrists[side]).orthonormalized() \
			* _seats[side].origin


## How far a hand's palm is off square to the pole, in radians, by the same rule.
func skew_of(side: int) -> float:
	var hand: Basis = get_skeleton().get_bone_global_pose(_wrists[side]).basis.orthonormalized()
	return (hand * _seats[side].basis.y).angle_to(_way)


## The net in the skeleton's space: its origin in the right hand, its hoop along -Z.
func net() -> Transform3D:
	return Transform3D(Basis.looking_at(_way, RIGHT.cross(_way)), _from)
