class_name RopePose
extends SkeletonModifier3D
## A body on a rope (#1204): goes between the hang, tuck and arch that
## tools/anim/rope_clips.py makes, closes the fingers as rope_grip.py has them and pins
## both hands to the rope, one above the other, wherever the rest of the body has got to.
## Off the rope it plays the poses of tools/anim/rope_leap.py as a [RopeLeap] asks.

const CLIP: StringName = &"Rope_Swing"
const CLIP_PATH: String = "res://assets/placeholder/anims/rope/Rope_Swing.glb"
## The leap's files, in the order of [enum RopeLeap.Clip].
const LEAPS: Array[StringName] = [&"Rope_Leap", &"Rope_Leap_Else"]
const LEAP_FOLDER: String = "res://assets/placeholder/anims/rope/"
## The breathing loop of a rope that is nearly still.
const HANG: StringName = &"Rope_Hang"
const HANG_PATH: String = "res://assets/placeholder/anims/rope/Rope_Hang.glb"
## How far each finger stays curled in the air, as a share of the grip: a soft, open hand.
const AIR_CURL: Dictionary[String, float] = {"thumb": 0.12, "index": 0.18, "middle": 0.28,
		"ring": 0.38, "pinky": 0.48}
## How long after leaving each finger starts to open, and how long it takes: the thumb first,
## then one after another.
const OPENS_AFTER: Dictionary[String, float] = {"thumb": 0.0, "index": 0.025, "middle": 0.05,
		"ring": 0.075, "pinky": 0.1}
const OPENING: float = 0.11
## How much further than the grip's own the upper thumb closes, over the first finger.
const THUMB_OVER: float = 1.3
const GRIPS: Dictionary[PlayerLook.Body, String] = {
	PlayerLook.Body.BOY: "res://assets/placeholder/anims/rope/Rope_Grip_boy.glb",
	PlayerLook.Body.GIRL: "res://assets/placeholder/anims/rope/Rope_Grip_girl.glb",
}
## How far out from each palm the rope lies, right then left, as rope_grip.py prints it.
const HELD_OUT: Dictionary[PlayerLook.Body, Vector2] = {
	PlayerLook.Body.BOY: Vector2(0.0385, 0.0375),
	PlayerLook.Body.GIRL: Vector2(0.042, 0.042),
}
## Where the rope lies past the middle knuckle, towards the fingers.
const HELD_ALONG: float = 0.002
## When the clip holds the hang, the tuck and the arch, in seconds.
const TUCK_AT: float = 10.0 / 30.0
const ARCH_AT: float = 20.0 / 30.0
## How far behind the rest each part is through a leap, in seconds, so nothing arrives at
## once: the right arm leads the left, and hands and head come last.
const LATE: Dictionary[String, float] = {"upperarm_r": 0.0, "lowerarm_r": 0.03,
		"hand_r": 0.07, "upperarm_l": 0.04, "lowerarm_l": 0.08, "hand_l": 0.12,
		"neck_01": 0.05, "head": 0.08}
## How far each hand is above or below the middle of the grip, in metres.
const APART: float = 0.055
const SIDES: Array[String] = ["_r", "_l"]
## How far in front of the middle of the body the rope is held, in metres.
const FORWARD: float = 0.12
## How straight the arms are as they take the rope, as a share of their length: the rest is
## there to give.
const BENT: float = 0.84

## How much of the body this has, and of each hand, right then left.
var amount: float = 0.0
var held: Array[float] = [0.0, 0.0]
## How much of [member held] the arms still have, while the fingers keep it all.
var arms: float = 1.0
## Seconds since leaving the rope in a leap or a drop, or less than none.
var let_go: float = -1.0
## From 1, tucked with the legs forward, to -1, arched with them behind.
var legs: float = 0.0
## How still the rope is, 0 to 1, and how long it has been breathing there.
var still: float = 0.0
var breath: float = 0.0
## The poses of a leap to mix, as [method RopeLeap.layers] gives them; none while on the
## rope.
var leap: Array[Vector3] = []
## How much the feet are kept at the height they stand at.
var on_feet: float = 0.0
## How far the body has got from the pose [method blend_from_here] caught to the one asked
## for now.
var blend: float = 1.0
## Where each hand goes, right then left, in the world; the way up the rope; and the way
## the body faces. Said each physics tick, with the body where that tick has it.
var points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var rope_up: Vector3 = Vector3.UP
var ahead: Vector3 = Vector3.FORWARD
## The middle of the two grips in the model's own space as it hangs.
var grip_at: Vector3 = Vector3(0.0, 1.4, -0.12)

var _clip: Animation = null
var _grip: Animation = null
var _hang: Animation = null
var _hang_turns: Dictionary[int, int] = {}
var _finger_curl: Dictionary[int, float] = {}
var _top_thumb: Dictionary[int, bool] = {}
var _finger_late: Dictionary[int, float] = {}
# Each bone's turning track, and the hips' moving one.
var _turns: Dictionary[int, int] = {}
var _hips: int = -1
var _hips_track: int = -1
var _fingers: Dictionary[int, int] = {}
var _finger_side: Dictionary[int, int] = {}
var _arms: Array[ArmReach] = []
var _shoulders: PackedInt32Array = []
# The middle of the shoulders as the hang has them, in the skeleton's space.
var _hung_shoulders: Vector3 = Vector3.ZERO
var _hands: PackedInt32Array = []
var _leaps: Array[Animation] = []
# Each leap clip's tracks: a turning one for each bone, and the hips' moving one.
var _leap_turns: Array[Dictionary] = []
var _leap_hips: PackedInt32Array = []
var _late: Dictionary[int, float] = {}
var _feet: PackedInt32Array = []
# The bones as this last had them, and as they were when a new pose was asked for.
var _last: Dictionary[int, Quaternion] = {}
var _last_hips: Vector3 = Vector3.ZERO
var _from: Dictionary[int, Quaternion] = {}
var _from_hips: Vector3 = Vector3.ZERO
# In each hand bone's own space: where the rope runs, which way, and which way the
# knuckles are from the wrist.
var _seats: Array[Vector3] = []
var _axes: Array[Vector3] = []
var _knuckles: Array[Vector3] = []


## Adds one to [param character]'s skeleton, or null if it can't be done.
static func fit(character: CharacterModel, model: Node3D, body: PlayerLook.Body) -> RopePose:
	var rig: Skeleton3D = character.skeleton
	if rig == null or character.finger_bones().is_empty() \
			or not character.learn(CLIP, CLIP_PATH):
		return null
	if not character.learn(HANG, HANG_PATH):
		return null
	var grip_name: StringName = StringName("Rope_Grip_%d" % body)
	if not character.learn(grip_name, GRIPS[body]):
		return null
	var pose: RopePose = RopePose.new()
	pose._clip = character.clip_of(CLIP)
	pose._grip = character.clip_of(grip_name)
	pose._hips = rig.find_bone(character.bone_name("pelvis"))
	for track: int in pose._clip.get_track_count():
		var bone: int = rig.find_bone(pose._clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		if pose._clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			pose._turns[bone] = track
		elif pose._clip.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == pose._hips:
			pose._hips_track = track
	pose._hang = character.clip_of(HANG)
	for track: int in pose._hang.get_track_count():
		var bone: int = rig.find_bone(pose._hang.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and pose._hang.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			pose._hang_turns[bone] = track
	for name_of: StringName in LEAPS:
		if not character.learn(name_of, LEAP_FOLDER + name_of + ".glb"):
			pose.free()
			return null
		pose._learn_leap(rig, character.clip_of(name_of))
	for part: String in LATE:
		pose._late[rig.find_bone(character.bone_name(part))] = LATE[part]
	for ends: String in SIDES:
		pose._feet.append(rig.find_bone(character.bone_name("foot" + ends)))
	rig.add_child(pose)
	pose._learn_hands(character, body)
	pose._measure(rig, model)
	return pose


## Whatever is asked for next is reached from the pose the body is in now, as
## [member blend] goes from 0 to 1.
func blend_from_here() -> void:
	_from = _last.duplicate()
	_from_hips = _last_hips
	blend = 0.0


## Off the body at once, the arms too: their helpers would otherwise go on reaching for
## where the rope was.
func rest() -> void:
	amount = 0.0
	active = false
	leap = []
	on_feet = 0.0
	held = [0.0, 0.0]
	for arm: ArmReach in _arms:
		arm.amount = 0.0


## Takes the arms' helpers away with it.
func remove() -> void:
	for arm: ArmReach in _arms:
		arm.queue_free()
	queue_free()


func _process_modification() -> void:
	var rig: Skeleton3D = get_skeleton()
	if rig == null or _clip == null:
		return
	var wanted: Dictionary[int, Quaternion] = {}
	var hips: Vector3 = _wanted(wanted)
	for bone: int in wanted:
		var want: Quaternion = wanted[bone]
		if blend < 1.0 and _from.has(bone):
			want = _from[bone].slerp(want, blend)
		_last[bone] = want
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(want, amount))
	if _hips_track >= 0:
		rig.set_bone_pose_position(_hips, rig.get_bone_pose_position(_hips).lerp(hips, amount))
	for bone: int in _fingers:
		var closed: Quaternion = _grip.rotation_track_interpolate(_fingers[bone], 0.0)
		var open: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		if _top_thumb.has(bone):
			closed = open.slerp(closed, THUMB_OVER)
		var now: Quaternion = rig.get_bone_pose_rotation(bone)
		if not leap.is_empty():
			now = now.slerp(open.slerp(closed, _finger_curl[bone]), amount)
		var shut: float = held[_finger_side[bone]]
		if let_go >= 0.0:
			shut = 1.0 - clampf((let_go - _finger_late[bone]) / OPENING, 0.0, 1.0)
		rig.set_bone_pose_rotation(bone, now.slerp(closed, shut * amount))
	if leap.is_empty():
		_keep_shoulders(rig)
	if blend < 1.0:
		var at: Vector3 = _from_hips.lerp(rig.get_bone_pose_position(_hips), blend)
		rig.set_bone_pose_position(_hips, at)
	_last_hips = rig.get_bone_pose_position(_hips)
	if on_feet > 0.0:
		_stand(rig)
	_reach(rig)


# The turn of each bone and the place of the hips that are asked for now.
func _wanted(turns: Dictionary[int, Quaternion]) -> Vector3:
	if leap.is_empty():
		var other: float = TUCK_AT if legs > 0.0 else ARCH_AT
		for bone: int in _turns:
			var hung: Quaternion = _clip.rotation_track_interpolate(_turns[bone], 0.0)
			if still > 0.0 and _hang_turns.has(bone):
				hung = hung.slerp(_hang.rotation_track_interpolate(_hang_turns[bone],
						fmod(breath, _hang.length)), still)
			turns[bone] = hung.slerp(
					_clip.rotation_track_interpolate(_turns[bone], other), absf(legs))
		return _clip.position_track_interpolate(_hips_track, 0.0) \
				if _hips_track >= 0 else Vector3.ZERO
	var hips: Vector3 = Vector3.ZERO
	for layer: Vector3 in leap:
		if layer.z <= 0.0:
			continue
		var which: int = int(layer.x)
		for bone: int in _leap_turns[which]:
			var track: int = _leap_turns[which][bone]
			# The other file is still poses, side by side: there is nothing earlier in it.
			var late: float = _late.get(bone, 0.0) if which == RopeLeap.Clip.LEAP else 0.0
			var want: Quaternion = _leaps[which].rotation_track_interpolate(
					track, maxf(layer.y - late, 0.0))
			turns[bone] = turns[bone].slerp(want, layer.z) if turns.has(bone) else want
		if _leap_hips[which] >= 0:
			hips = hips.lerp(_leaps[which].position_track_interpolate(
					_leap_hips[which], layer.y), layer.z)
	return hips


# Lets the hips down, or up, until the lower foot is where a standing one is.
func _stand(rig: Skeleton3D) -> void:
	var low: float = INF
	var standing: float = INF
	for foot: int in _feet:
		low = minf(low, rig.get_bone_global_pose(foot).origin.y)
		standing = minf(standing, rig.get_bone_global_rest(foot).origin.y)
	var shift: Vector3 = Vector3.UP * (standing - low) * on_feet
	var above: int = rig.get_bone_parent(_hips)
	if above >= 0:
		shift = rig.get_bone_global_pose(above).basis.inverse() * shift
	rig.set_bone_pose_position(_hips, rig.get_bone_pose_position(_hips) + shift)


func _learn_leap(rig: Skeleton3D, clip: Animation) -> void:
	var turns: Dictionary[int, int] = {}
	var hips: int = -1
	for track: int in clip.get_track_count():
		var bone: int = rig.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turns[bone] = track
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == _hips:
			hips = track
	_leaps.append(clip)
	_leap_turns.append(turns)
	_leap_hips.append(hips)


# Says where each wrist must be, and how it lies, for the rope to run through the palm.
func _reach(rig: Skeleton3D) -> void:
	# Where the tick has it, not where it's drawn: the points are from the same tick, and
	# the two are drawn smoothly together.
	var world: Transform3D = rig.global_transform
	var scale_in: float = world.basis.get_scale().x
	var right: Vector3 = ahead.cross(rope_up).normalized()
	for side: int in 2:
		var arm: ArmReach = _arms[side]
		arm.amount = held[side] * arms
		if arm.amount <= 0.0:
			continue
		# Thumb up the rope, knuckles forward and in towards the other hand.
		var wrist: Basis = _wrist(side, ahead, -right if side == 0 else right, rope_up)
		arm.wrist_basis = wrist
		arm.target = points[side] - wrist * (_seats[side] * scale_in)
		arm.elbow_pole = -rope_up - ahead * 0.25


# How a wrist lies with the thumb up the rope and the knuckles forward and in.
func _wrist(side: int, forward: Vector3, inward: Vector3, up: Vector3) -> Basis:
	var along: Vector3 = (forward + inward * 0.75).slide(up).normalized()
	var to: Basis = Basis(along, up, along.cross(up))
	var from: Basis = Basis(_knuckles[side], _axes[side], _knuckles[side].cross(_axes[side]))
	return (to * from.inverse()).orthonormalized()


# Where the hands can be, with the arms bent enough to give, and where the shoulders are.
func _measure(rig: Skeleton3D, model: Node3D) -> void:
	var into: Transform3D = model.global_transform.affine_inverse() * rig.global_transform
	var scale_in: float = into.basis.get_scale().x
	var high: float = INF
	var middle: Vector3 = Vector3.ZERO
	for side: int in 2:
		var shoulder: Vector3 = _hung(rig, _shoulders[side], Vector3.ZERO)
		middle += shoulder * 0.5
		var at: Vector3 = into * shoulder
		var lower: int = rig.get_bone_parent(_hands[side])
		var arm: float = (rig.get_bone_rest(lower).origin.length()
				+ rig.get_bone_rest(_hands[side]).origin.length()) * scale_in
		# The wrist, from the middle of the grip: the model faces -z, its right is +x.
		var inward: Vector3 = Vector3.LEFT if side == 0 else Vector3.RIGHT
		var wrist: Basis = _wrist(side, Vector3.FORWARD, inward, Vector3.UP)
		var from_grip: Vector3 = Vector3.UP * (APART if side == 0 else -APART) \
				- wrist * (_seats[side] * scale_in)
		var flat: Vector2 = Vector2(from_grip.x - at.x, from_grip.z - FORWARD - at.z)
		var reach: float = sqrt(maxf(pow(arm * BENT, 2.0) - flat.length_squared(), 0.0))
		high = minf(high, at.y + reach - from_grip.y)
	_hung_shoulders = middle
	grip_at = Vector3(0.0, high, -FORWARD)


# Tucking and arching bend the back: the hips move instead of the shoulders, so the
# hands stay in reach and the body turns about them.
func _keep_shoulders(rig: Skeleton3D) -> void:
	var now: Vector3 = (rig.get_bone_global_pose(_shoulders[0]).origin
			+ rig.get_bone_global_pose(_shoulders[1]).origin) * 0.5
	var shift: Vector3 = (_hung_shoulders - now) * amount
	var above: int = rig.get_bone_parent(_hips)
	if above >= 0:
		shift = rig.get_bone_global_pose(above).basis.inverse() * shift
	rig.set_bone_pose_position(_hips, rig.get_bone_pose_position(_hips) + shift)


func _learn_hands(character: CharacterModel, body: PlayerLook.Body) -> void:
	var rig: Skeleton3D = character.skeleton
	var names: Dictionary[String, String] = character.finger_bones()
	for side: int in 2:
		var ends: String = SIDES[side]
		var hand: int = rig.find_bone(character.bone_name("hand" + ends))
		_hands.append(hand)
		_shoulders.append(rig.find_bone(character.bone_name("upperarm" + ends)))
		var wrist: Transform3D = rig.get_bone_global_rest(hand)
		var middle: Vector3 = rig.get_bone_global_rest(rig.find_bone(names["middle_01" + ends])).origin
		var along: Vector3 = wrist.origin.direction_to(middle)
		var across: Vector3 = (rig.get_bone_global_rest(rig.find_bone(names["index_01" + ends])).origin
				- rig.get_bone_global_rest(rig.find_bone(names["pinky_01" + ends])).origin) \
				.slide(along).normalized()
		var palm: Vector3 = across.cross(along) if side == 0 else along.cross(across)
		var seat: Vector3 = middle + along * HELD_ALONG + palm * HELD_OUT[body][side]
		var into: Basis = wrist.basis.orthonormalized().inverse()
		_seats.append(wrist.affine_inverse() * seat)
		_axes.append(into * across)
		_knuckles.append(into * along)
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
					_finger_curl[bone] = AIR_CURL[pack_name.get_slice("_", 0)]
					_finger_late[bone] = OPENS_AFTER[pack_name.get_slice("_", 0)]
					if side == 0 and pack_name.begins_with("thumb") \
							and not pack_name.begins_with("thumb_01"):
						_top_thumb[bone] = true
		var arm: ArmReach = ArmReach.new()
		arm.side = ends
		arm.shoulder_bone = character.bone_name("clavicle" + ends)
		arm.upper_bone = character.bone_name("upperarm" + ends)
		arm.lower_bone = character.bone_name("lowerarm" + ends)
		arm.hand_bone = character.bone_name("hand" + ends)
		arm.shoulder_share = 0.25
		arm.orient_wrist = true
		arm.forearm_twist = 0.6
		arm.elbow_pole = Vector3.DOWN
		# After this one, so they work from the pose it has just made.
		rig.add_child(arm)
		_arms.append(arm)


# Where [param local] on [param bone] is as the hang pose has it, in the skeleton's space.
func _hung(rig: Skeleton3D, bone: int, local: Vector3) -> Vector3:
	var at: Vector3 = local
	while bone >= 0:
		var turn: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
		var place: Vector3 = rig.get_bone_rest(bone).origin
		if _turns.has(bone):
			turn = _clip.rotation_track_interpolate(_turns[bone], 0.0)
		if bone == _hips and _hips_track >= 0:
			place = _clip.position_track_interpolate(_hips_track, 0.0)
		at = place + Basis(turn) * at
		bone = rig.get_bone_parent(bone)
	return at
