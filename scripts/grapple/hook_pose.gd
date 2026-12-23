class_name HookPose
extends SkeletonModifier3D
## Raises the hook arm over whatever the legs are doing, sighted where you look
## (#873), lies the body along the line in flight, and holds a launcher in each hand.
## The poses are the clips that tools/anim/hook_clips.py and hook_grip.py make.
##
## A launcher never moves in the hand. To point one somewhere, the wrist turns, as far
## as a wrist will, and [method gun_in] says where that has put it.

## The shapes a hand can take round a launcher, in the order the clip has them.
enum Shape {
	READY,
	AIMING,
	FIRING,
	HOLDING,
}

const CLIP: StringName = &"Hook_Aim"
const CLIP_LEFT: StringName = &"Hook_Aim_L"
const KICK: StringName = &"Hook_Kick"
const KICK_LEFT: StringName = &"Hook_Kick_L"
const GRIP: StringName = &"Hook_Grip"
## How far apart the shapes are in the clip, in seconds.
const SHAPE_SECONDS: float = 10.0 / 30.0
## Where a launcher sits in each hand, the right first, as hook_grip.py prints it: in a
## frame of the middle knuckle, the way the palm runs, the way to the thumb, and the way
## the palm faces.
const HELD: Array[Transform3D] = [
	Transform3D(Vector3(0, 0, -1), Vector3(-0.2250, 0.9744, 0), Vector3(-0.9744, -0.2250, 0),
			Vector3(-0.006, 0.013, 0.0355)),
	Transform3D(Vector3(0, 0, 1), Vector3(-0.2250, 0.9744, 0), Vector3(-0.9744, -0.2250, 0),
			Vector3(-0.006, 0.013, 0.0355)),
]
## How far a wrist bends, in radians, and how much of its twist the forearm takes.
const WRIST: float = 0.85
const TWIST_SHARE: float = 0.5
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
## Whether there's a launcher in each hand.
var gripping: bool = false
## The way each launcher should lie, in the world, the right hand's first.
var aims: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
## How far the whole body is tipped back about the hips, in radians.
var tilt: float = 0.0

# The clip for each hand, the right first.
var _clips: Array[Animation] = []
var _hips: int = -1
# Each bone's track in the clips, which are made alike.
var _upper: Dictionary[int, int] = {}
var _lower: Dictionary[int, int] = {}
# How firing throws the arm, for each hand, and how far through it is.
var _kicks: Array[Animation] = []
var _kick_time: float = INF
var _kick_left: bool = false
# The fingers: their tracks in the clip, which hand they're on, and how they're bent now.
var _grip: Animation = null
var _fingers: Dictionary[int, int] = {}
var _finger_side: Dictionary[int, int] = {}
var _bent: Dictionary[int, Quaternion] = {}
# The launcher in each hand bone's own space.
var _seats: Array[Transform3D] = []
# Each arm's bones, the right first.
var _arms: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]


## Adds one to [param character]'s skeleton, or null if they don't know the clip.
static func fit(character: CharacterModel) -> HookPose:
	var right_clip: Animation = character.clip_of(CLIP)
	var left_clip: Animation = character.clip_of(CLIP_LEFT)
	var grip: Animation = character.clip_of(GRIP)
	var kicks: Array[Animation] = [character.clip_of(KICK), character.clip_of(KICK_LEFT)]
	if right_clip == null or left_clip == null or grip == null or null in kicks \
			or character.finger_bones().is_empty():
		return null
	var pose: HookPose = HookPose.new()
	pose._clips = [right_clip, left_clip]
	pose._kicks = kicks
	pose._grip = grip
	pose._hips = _find(character, "pelvis")
	for bone: String in UPPER:
		pose._add(character, bone, pose._upper)
	for bone: String in LOWER:
		pose._add(character, bone, pose._lower)
	for bone: String in RIGHT:
		pose._arms[0].append(_find(character, bone))
	for bone: String in LEFT:
		pose._arms[1].append(_find(character, bone))
	pose._learn_grip(character)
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


# Reads which track of the clip bends which finger, and measures each palm.
func _learn_grip(character: CharacterModel) -> void:
	var names: Dictionary[String, String] = character.finger_bones()
	var rig: Skeleton3D = character.skeleton
	for side: int in 2:
		var ends: String = "_l" if side == 1 else "_r"
		for pack_name: String in names:
			if not pack_name.ends_with(ends) or not pack_name.get_slice("_", 0) in \
					["index", "middle", "ring", "pinky", "thumb"]:
				continue
			for track: int in _grip.get_track_count():
				if _grip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(_grip \
						.track_get_path(track).get_concatenated_subnames()) == names[pack_name]:
					var bone: int = rig.find_bone(names[pack_name])
					_fingers[bone] = track
					_finger_side[bone] = side
		var wrist: Transform3D = rig.get_bone_global_rest(_arms[side][3])
		var middle: Vector3 = _knuckle(rig, names["middle_01" + ends])
		var along: Vector3 = wrist.origin.direction_to(middle)
		var across: Vector3 = (_knuckle(rig, names["index_01" + ends])
				- _knuckle(rig, names["pinky_01" + ends])).slide(along).normalized()
		var palm: Vector3 = along.cross(across) if side == 1 else across.cross(along)
		_seats.append(wrist.affine_inverse()
				* Transform3D(Basis(along, across, palm), middle) * HELD[side])


static func _knuckle(rig: Skeleton3D, bone: String) -> Vector3:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin


## The recoil of firing from one hand.
func recoil(from_left: bool) -> void:
	_kick_time = 0.0
	_kick_left = from_left


## Moves the recoil on, and each hand towards the shape it should have, the right first.
## Once a frame: the skeleton can be posed more often than that.
func advance(delta: float, shapes: Array[Shape]) -> void:
	_kick_time += delta
	for bone: int in _fingers:
		var shape: Shape = shapes[_finger_side[bone]]
		# A trigger is squeezed faster than a hand settles.
		var quick: float = 45.0 if shape == Shape.FIRING else 16.0
		var goal: Quaternion = _grip.rotation_track_interpolate(_fingers[bone],
				shape * SHAPE_SECONDS)
		_bent[bone] = goal if not _bent.has(bone) \
				else _bent[bone].slerp(goal, 1.0 - exp(-quick * delta))


## Where the launcher in that hand is, in the skeleton's space.
func gun_in(side: int) -> Transform3D:
	return get_skeleton().get_bone_global_pose(_arms[side][3]).orthonormalized() * _seats[side]


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if amount > 0.001:
		var at: float = (clampf(up, -SWEEP, SWEEP) + SWEEP) / (2.0 * SWEEP) \
				* _clips[0].length
		var holding: PackedInt32Array = _arms[0 if left else 1]
		for bone: int in _upper:
			if not one_handed or not bone in holding:
				_blend(rig, bone, _upper[bone], at, amount)
		for bone: int in _lower:
			_blend(rig, bone, _lower[bone], at, amount * braced)
	_throw_arm(rig)
	if absf(tilt) > 0.001 and _hips >= 0:
		var pose: Transform3D = rig.get_bone_global_pose(_hips)
		pose.basis = pose.basis.rotated(Vector3.RIGHT, -tilt)
		rig.set_bone_global_pose(_hips, pose)
	if gripping:
		for side: int in 2:
			_point(rig, side)
		for bone: int in _bent:
			rig.set_bone_pose_rotation(bone, _bent[bone])


# Adds the recoil to however the arm and back already are.
func _throw_arm(rig: Skeleton3D) -> void:
	var clip: Animation = _kicks[1 if _kick_left else 0]
	if _kick_time >= clip.length:
		return
	var holding: PackedInt32Array = _arms[0 if _kick_left else 1]
	for bone: int in _upper:
		if one_handed and bone in holding:
			continue
		var still: Quaternion = clip.rotation_track_interpolate(_upper[bone], 0.0)
		var thrown: Quaternion = clip.rotation_track_interpolate(_upper[bone], _kick_time)
		rig.set_bone_pose_rotation(bone,
				rig.get_bone_pose_rotation(bone) * still.inverse() * thrown)


# Turns the wrist to lay its launcher the way it should lie, or as near as it can.
func _point(rig: Skeleton3D, side: int) -> void:
	var elbow: int = _arms[side][2]
	var wrist: int = _arms[side][3]
	var forearm: Transform3D = rig.get_bone_global_pose(elbow)
	var hand: Transform3D = rig.get_bone_global_pose(wrist)
	var way: Vector3 = forearm.origin.direction_to(hand.origin)
	var wanted: Basis = rig.global_basis.orthonormalized().inverse() * aims[side] \
			* _seats[side].basis.inverse()
	# Bones run along their own +Y.
	var bend: Quaternion = Quaternion(way, wanted.y.normalized())
	var over: float = bend.get_angle() - WRIST
	if over > 0.0:
		wanted = Basis(bend.get_axis(), -over) * wanted
	# The hand turns over with the forearm, not on the end of it.
	var straight: Basis = Basis(Quaternion(wanted.y.normalized(), way)) * wanted
	var across: Vector3 = (forearm.basis * rig.get_bone_rest(wrist).basis).x.slide(way)
	var twist: float = across.signed_angle_to(straight.x.slide(way), way)
	forearm.basis = Basis(way, twist * TWIST_SHARE) * forearm.basis
	rig.set_bone_global_pose(elbow, forearm)
	rig.set_bone_global_pose(wrist, Transform3D(wanted.orthonormalized(), hand.origin))


func _blend(rig: Skeleton3D, bone: int, track: int, at: float, share: float) -> void:
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(
			_clips[1 if left else 0].rotation_track_interpolate(track, at), share))
