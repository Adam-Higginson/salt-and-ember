@tool
class_name ArmReach
extends SkeletonModifier3D
## Lifts one arm of a character towards a point, leaving the rest of the
## body exactly as its animation has it. It's a [SkeletonModifier3D]: a
## node under a [Skeleton3D] that gets a turn to change bones after the
## animation has posed them, every frame.
##
## It turns the upper arm so it points at the target, then the forearm so
## it carries on in the same line, then the hand: a straight arm and wrist,
## reaching. [member amount] blends from the animation's own arm (0) to the
## full reach (1), so a clip can raise the arm slowly. [member grip] curls
## the fingers and thumb, to hold something.

## The fingers, by the start of their bones' names: each has three joints,
## [code]<name>_01[/code] to [code]_03[/code], then the side
## ([code]_l[/code]).
const FINGERS: PackedStringArray = ["index", "middle", "ring", "pinky"]

## Joint bends in degrees, from knuckle to fingertip.
const BOARD_CURL: Dictionary[String, Vector3] = {
	"index": Vector3(56, 73, 32),
	"middle": Vector3(65, 79, 35),
	"ring": Vector3(67, 78, 34),
	"pinky": Vector3(70, 80, 34),
	"thumb": Vector3(26, 18, 12),
}

## A hand with nothing to do, joint by joint like [constant BOARD_CURL]: the middle joints bend
## most and the tips least, and each finger hangs more curled than the one before it. Every joint
## alike makes a flat board, on everybody, all the time (#1006).
const RESTING_CURL: Dictionary[String, Vector3] = {
	"index": Vector3(6, 22, 12),
	"middle": Vector3(10, 28, 14),
	"ring": Vector3(14, 32, 16),
	"pinky": Vector3(16, 33, 16),
	"thumb": Vector3(6, 14, 18),
}

## Blender poses use local offsets from each humanoid bone's rest rotation.
const LAYERS: AnimationLibrary = preload("res://data/art/player_layers.tres")

## The bones of the arm, from the shoulder out: upper arm, forearm, hand.
@export var upper_bone: StringName = &"upperarm_l"
@export var lower_bone: StringName = &"lowerarm_l"
@export var hand_bone: StringName = &"hand_l"
## The collarbone, which lifts a share of the way too when the arm reaches
## high ([member shoulder_share]): a real shoulder rises with a raised arm,
## and without it the arm looks short and bunched at the top. Empty leaves
## the shoulder as the animation has it.
@export var shoulder_bone: StringName = &""
@export_range(0.0, 1.0) var shoulder_share: float = 0.35
## The side the bones are on, as their names end.
@export var side: String = "_l"
## How far the arm has gone from where the animation has it (0) to
## reaching for the target (1).
@export_range(0.0, 1.0) var amount: float = 0.0
## How far the fingers have closed: 0 as the animation has them, 1 holding.
@export_range(0.0, 1.0) var grip: float = 0.0
## How far each finger joint bends at a full grip, in radians, and each of
## the thumb's.
@export var finger_curl: float = 0.62
@export var thumb_curl: float = 0.45
## Which way a finger joint bends to close the hand, about its own axis, and
## which way the thumb's do (the thumb lies across the others).
@export var curl_axis: Vector3 = Vector3(0, 0, 1)
@export var thumb_axis: Vector3 = Vector3(1, 0, 0)
## Which way the elbow bends, in the world, to put the hand right on the
## target when it's nearer than the arm is long (holding an oar's handle,
## #278): the elbow goes that way and outwards from the body. Zero reaches
## with a straight arm, the hand on the line to the target, instead.
@export var elbow_pole: Vector3 = Vector3.ZERO
## Where the hand holds, past the wrist along the forearm's line, as a share
## of the forearm's length: the middle of the palm.
@export var palm_share: float = 0.3
## Whether the hand holds a bar from above (an oar's handle): wrist in line
## with the forearm, palm down over it, knuckles up. Off, the hand points at
## the target as the forearm does, turned as the animation has it.
@export var palm_down: bool = false
## How the hand bone is scaled while it holds, for a rig with no finger
## bones: shorter and a little broader, it reads as a closed fist. One leaves
## it alone.
@export var fist: Vector3 = Vector3.ONE
## How far the hand bends down at the wrist round what it holds from above,
## in radians: with no finger bones, the fingers drape round the far side
## of the bar instead of lying flat on top.
@export var wrist_curl: float = 0.0
## The skeleton's own name for each finger bone, by the packs' name for it
## ([code]index_01_l[/code]); a name left out is its own. A whole character
## has them by the humanoid's names ([code]LeftIndexProximal[/code], #290).
@export var finger_names: Dictionary[String, String] = {}
## How far the hand rests closed when the animation has left its fingers
## alone (a clip with no finger tracks), as a share of [constant RESTING_CURL]: a relaxed
## hand instead of a flat board. A finger an animation does move is left as
## it has it.
@export_range(0.0, 1.0) var relaxed_grip: float = 0.0
## Finger bones on their way back to rest from a clip that moved them (see
## [method CharacterModel._ease_fingers]): they close no further than
## [member relaxed_grip] has them, so they settle into it without a jump.
var easing: Dictionary[int, bool] = {}
## How much of [constant RESTING_CURL] each finger bone has, from 1 (all of it, as a bone not named
## here) to 0 for one the clip gives a shape of its own (see [method CharacterModel._ease_fingers]).
var resting: Dictionary[int, float] = {}
## A hand made to go round something: each finger bone's own turn. With this
## set, [member grip] goes towards it instead of curling every joint alike.
var hold_shape: Dictionary[int, Quaternion] = {}
## Optional coat fit, measured in the chest frame.
var sleeve_clearance: float = 0.0
var chest_bone: StringName
## Where it's reaching, in the world.
var target: Vector3 = Vector3.ZERO
## Optional world orientation for a wrist holding a tool. When set, target
## denotes the wrist itself, since the palm no longer follows the forearm.
var wrist_basis: Basis = Basis.IDENTITY
var orient_wrist: bool = false
## How much of that wrist's twist the forearm takes, from 0 to 1. A real one takes nearly all of
## it: with none, the skin wrings at the wrist when the hand is turned far from the forearm's own way.
var forearm_twist: float = 0.0
## Which way the palm faces with [member palm_down], in the world: down, on
## top of a bar, unless what it holds hangs some other way.
var palm_facing: Vector3 = Vector3.DOWN
var _fingers: Dictionary[int, Quaternion] = {}


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if amount > 0.0:
		var aim_at: Vector3 = skeleton.global_transform.affine_inverse() * target
		if shoulder_bone != &"":
			aim(skeleton, shoulder_bone, upper_bone, aim_at, amount * shoulder_share)
		if elbow_pole.is_zero_approx():
			aim(skeleton, upper_bone, lower_bone, aim_at, amount)
		else:
			var pole: Vector3 = skeleton.global_basis.inverse() * elbow_pole
			aim(skeleton, upper_bone, lower_bone, elbow_for(skeleton, aim_at, pole), amount)
		aim(skeleton, lower_bone, hand_bone, aim_at, amount)
		# The wrist straight too, so the hand doesn't hang off the end.
		aim(skeleton, hand_bone, StringName("middle_01" + side), aim_at, amount)
		if palm_down:
			var facing: Vector3 = (skeleton.global_basis.inverse() * palm_facing).normalized()
			turn_palm(skeleton, lower_bone, hand_bone, facing, amount, wrist_curl)
		if fist != Vector3.ONE:
			var hand_index: int = skeleton.find_bone(hand_bone)
			if hand_index >= 0:
				skeleton.set_bone_pose_scale(hand_index, Vector3.ONE.lerp(fist, amount))
	if sleeve_clearance > 0.0:
		_clear_sleeve(skeleton)
	if orient_wrist and amount > 0.0:
		var wrist: int = skeleton.find_bone(hand_bone)
		if wrist >= 0:
			var pose: Transform3D = skeleton.get_bone_global_pose(wrist)
			var local: Basis = skeleton.global_basis.orthonormalized().inverse() * wrist_basis
			if forearm_twist > 0.0:
				twist_forearm(skeleton, upper_bone, lower_bone, wrist, local, forearm_twist * amount)
				pose = skeleton.get_bone_global_pose(wrist)
			pose.basis = pose.basis.orthonormalized().slerp(local, amount)
			skeleton.set_bone_global_pose(wrist, pose)
	if grip > 0.0 and not hold_shape.is_empty():
		for bone: int in hold_shape:
			skeleton.set_bone_pose_rotation(bone,
					skeleton.get_bone_pose_rotation(bone).slerp(hold_shape[bone], grip))
	elif grip > 0.0:
		close_hand(skeleton, side, grip * finger_curl, grip * thumb_curl, curl_axis, thumb_axis,
				finger_names)
	elif not _fingers.is_empty():
		for bone: int in _fingers:
			var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(bone, rest * _fingers[bone])
	elif relaxed_grip > 0.0:
		rest_hand(skeleton)


# Work in the moving chest frame. Let a forward reach pass in front of
# the coat, but open an elbow hanging down beside it. Keep bone lengths.
func _clear_sleeve(rig: Skeleton3D) -> void:
	var chest: int = rig.find_bone(chest_bone)
	var upper: int = rig.find_bone(upper_bone)
	var lower: int = rig.find_bone(lower_bone)
	if mini(chest, mini(upper, lower)) < 0:
		return
	var frame: Basis = rig.get_bone_global_pose(chest).basis.orthonormalized() \
			* rig.get_bone_global_rest(chest).basis.orthonormalized().inverse()
	var lateral: float = rig.get_bone_global_rest(upper).origin.x - rig.get_bone_global_rest(chest).origin.x
	var outside: Vector3 = frame.x * signf(lateral)
	var shoulder: Vector3 = rig.get_bone_global_pose(upper).origin
	var arm: Vector3 = rig.get_bone_global_pose(lower).origin - shoulder
	var down: float = -arm.dot(frame.y)
	if down <= 0.0:
		return
	var missing: float = down * tan(deg_to_rad(sleeve_clearance)) - arm.dot(outside)
	if missing <= 0.0:
		return
	aim(rig, upper_bone, lower_bone, shoulder + arm + outside * missing, 1.0)
	if amount > 0.0:
		aim(rig, lower_bone, hand_bone, rig.to_local(target), amount)


## Curls the fingers the animation has left alone as [constant RESTING_CURL] has them.
func rest_hand(rig: Skeleton3D) -> void:
	for finger: String in RESTING_CURL:
		var axis: Vector3 = thumb_axis if finger == "thumb" else curl_axis
		for joint: int in 3:
			var name_in_rig: String = _named(finger_names, "%s_0%d%s" % [finger, joint + 1, side])
			var bone: int = rig.find_bone(name_in_rig)
			var share: float = resting.get(bone, 1.0)
			# On its way to a clip's shape the finger is off its rest already, and keeps what is left.
			bend(rig, StringName(name_in_rig),
					deg_to_rad(RESTING_CURL[finger][joint]) * relaxed_grip * share,
					axis, share >= 1.0 or easing.has(bone), easing)


## A lighter pinch near the heel of the kitchen knife. Let the index
## lead and curl the smaller fingers more tightly under the handle.
func shape_board_hand(rig: Skeleton3D, delta: float) -> void:
	var blend: float = 1.0 - exp(-32.0 * delta)
	for finger: String in BOARD_CURL:
		var angles: Vector3 = BOARD_CURL[finger]
		var axis: Vector3 = thumb_axis if finger == "thumb" else curl_axis
		for joint: int in 3:
			var name_in_rig: String = _named(finger_names, "%s_0%d_r" % [finger, joint + 1])
			var bone: int = rig.find_bone(name_in_rig)
			if bone >= 0:
				var curl: Quaternion = Quaternion(axis, deg_to_rad(angles[joint]))
				var previous: Quaternion = _fingers.get(bone, curl)
				_fingers[bone] = previous.slerp(curl, blend)


## Blend once per gameplay frame. Skeleton modifiers can run several times per frame.
func shape_hand(skeleton: Skeleton3D, shape: StringName, delta: float) -> void:
	if shape == &"":
		_fingers.clear()
		return
	var clip: Animation = LAYERS.get_animation(shape)
	var blend: float = 1.0 - exp(-32.0 * delta)
	for track: int in clip.get_track_count():
		var name_in_rig: String = clip.track_get_path(track).get_concatenated_subnames()
		var bone: int = skeleton.find_bone(name_in_rig)
		if bone < 0:
			continue
		var target_pose: Quaternion = clip.rotation_track_interpolate(track, 0.0)
		var previous: Quaternion = _fingers.get(bone, target_pose)
		_fingers[bone] = previous.slerp(target_pose, blend)


## Hands the fingers over to the clip that's playing, as gently as [method shape_hand] takes them:
## letting go of them all at once would snap them open or shut.
func follow_clip(skeleton: Skeleton3D, delta: float) -> void:
	var blend: float = 1.0 - exp(-32.0 * delta)
	for bone: int in _fingers:
		# They are kept as turns from the bone's rest, and a clip's are whole.
		var rest: Quaternion = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		_fingers[bone] = _fingers[bone].slerp(
				rest.inverse() * skeleton.get_bone_pose_rotation(bone), blend)


## Bends every joint of the fingers on [param hand_side] by
## [param finger_angle] radians, and the thumb's by [param thumb_angle],
## about [param axis] (each bone's own; the thumb's about [param thumb]):
## closing the hand. [param names] says what the skeleton calls each bone, by
## the packs' name for it (see [member finger_names]). Missing bones are left
## alone. With [param only_at_rest], so are the bones the animation has moved,
## but not those [param easing] back to rest (see [method bend]).
static func close_hand(skeleton: Skeleton3D, hand_side: String, finger_angle: float,
		thumb_angle: float, axis: Vector3 = Vector3(0, 0, 1),
		thumb: Vector3 = Vector3(1, 0, 0), names: Dictionary[String, String] = {},
		only_at_rest: bool = false, eased: Dictionary[int, bool] = {}) -> void:
	for finger: String in FINGERS:
		for joint: int in [1, 2, 3]:
			var pack_name: String = "%s_0%d%s" % [finger, joint, hand_side]
			bend(skeleton, StringName(_named(names, pack_name)), finger_angle, axis,
					only_at_rest, eased)
	for joint: int in [1, 2, 3]:
		var thumb_name: String = "thumb_0%d%s" % [joint, hand_side]
		bend(skeleton, StringName(_named(names, thumb_name)), thumb_angle, thumb,
				only_at_rest, eased)


## What [param names] calls [param pack_name]: itself, if it doesn't say.
static func _named(names: Dictionary[String, String], pack_name: String) -> String:
	return names[pack_name] if names.has(pack_name) else pack_name


## Turns [param bone] by [param angle] radians about [param axis], in its own
## space, on top of its pose. Does nothing if it's missing, or, with
## [param only_at_rest], if its pose isn't its rest (an animation moved it).
## One that's [param eased] back to rest isn't left alone for that: once it's
## nearer rest than [param angle], it's taken the rest of the way to the bend.
static func bend(skeleton: Skeleton3D, bone: StringName, angle: float, axis: Vector3,
		only_at_rest: bool = false, eased: Dictionary[int, bool] = {}) -> void:
	var index: int = skeleton.find_bone(bone)
	if index < 0 or is_zero_approx(angle):
		return
	if only_at_rest:
		var rest: Quaternion = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
		var off: float = skeleton.get_bone_pose_rotation(index).angle_to(rest)
		if off > 0.01:
			# By as much as it is nearer rest than the bend, so it never jumps,
			# whichever way it was bent.
			if eased.has(index) and off < absf(angle):
				var pose: Quaternion = skeleton.get_bone_pose_rotation(index)
				var closed: Quaternion = rest * Quaternion(axis.normalized(), angle)
				var away: float = pose.angle_to(closed)
				if away > 0.001:
					skeleton.set_bone_pose_rotation(index,
							pose.slerp(closed, minf((absf(angle) - off) / away, 1.0)))
			return
	skeleton.set_bone_pose_rotation(index,
			skeleton.get_bone_pose_rotation(index) * Quaternion(axis.normalized(), angle))


## How long the arm is from shoulder to wrist in [param skeleton]'s own
## space, in metres: the furthest it can reach. 0 if a bone is missing.
func arm_length(skeleton: Skeleton3D) -> float:
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if lower < 0 or hand < 0:
		return 0.0
	return skeleton.get_bone_rest(lower).origin.length() + skeleton.get_bone_rest(hand).origin.length()


## Where the hand holds (the middle of the palm, [member palm_share] along
## past the wrist), in [param skeleton]'s own space.
func palm(skeleton: Skeleton3D) -> Vector3:
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if lower < 0 or hand < 0:
		return Vector3.ZERO
	var elbow: Vector3 = skeleton.get_bone_global_pose(lower).origin
	var wrist: Vector3 = skeleton.get_bone_global_pose(hand).origin
	return wrist + (wrist - elbow) * palm_share


## Where the elbow goes for the palm to be right on [param aim_at] (both in
## [param skeleton]'s space), bending towards [param pole] and outwards from
## the body: the two sides of the arm and the reach make a triangle. Past the
## arm's length it's straight, towards the target.
func elbow_for(skeleton: Skeleton3D, aim_at: Vector3, pole: Vector3) -> Vector3:
	var upper: int = skeleton.find_bone(upper_bone)
	var lower: int = skeleton.find_bone(lower_bone)
	var hand: int = skeleton.find_bone(hand_bone)
	if upper < 0 or lower < 0 or hand < 0:
		return aim_at
	var shoulder: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var upper_length: float = skeleton.get_bone_rest(lower).origin.length()
	var fore_length: float = skeleton.get_bone_rest(hand).origin.length()
	if not orient_wrist:
		fore_length *= 1.0 + palm_share
	var towards: Vector3 = aim_at - shoulder
	var reach_length: float = clampf(towards.length(), absf(upper_length - fore_length) + 0.001,
			upper_length + fore_length - 0.0001)
	var along: Vector3 = towards.normalized() if not towards.is_zero_approx() else Vector3.DOWN
	# Outwards: from the bone the shoulder hangs off, out to the shoulder.
	var outwards: Vector3 = Vector3.ZERO
	var above: int = skeleton.get_bone_parent(upper)
	if above >= 0:
		outwards = (shoulder - skeleton.get_bone_global_pose(above).origin).normalized()
	var bend_to: Vector3 = pole.normalized() + outwards * 0.5
	bend_to -= along * bend_to.dot(along)
	if bend_to.is_zero_approx():
		bend_to = Vector3.DOWN - along * along.y
	var out: float = (upper_length * upper_length - fore_length * fore_length
			+ reach_length * reach_length) / (2.0 * reach_length)
	var up_from_line: float = sqrt(maxf(upper_length * upper_length - out * out, 0.0))
	return shoulder + along * out + bend_to.normalized() * up_from_line


## Turns the hand ([param hand]) to lie along the forearm (from
## [param lower]'s joint to the wrist), its palm facing [param palm_to] (in
## [param skeleton]'s space) as near as it can: [param how_far] of the way
## from the pose it has. Where the palm faces is read off the rest pose,
## which for our characters is a T-pose, palms down. [param curl] then bends
## it down at the wrist that far, in radians, the fingers towards the palm.
static func turn_palm(skeleton: Skeleton3D, lower: StringName, hand: StringName,
		palm_to: Vector3, how_far: float, curl: float = 0.0) -> void:
	var lower_index: int = skeleton.find_bone(lower)
	var hand_index: int = skeleton.find_bone(hand)
	if lower_index < 0 or hand_index < 0:
		return
	var wrist: Transform3D = skeleton.get_bone_global_pose(hand_index)
	var along: Vector3 = wrist.origin - skeleton.get_bone_global_pose(lower_index).origin
	if along.is_zero_approx():
		return
	along = along.normalized()
	var facing: Vector3 = palm_to - along * palm_to.dot(along)
	if facing.is_zero_approx():
		return
	facing = facing.normalized()
	var rest: Basis = skeleton.get_bone_global_rest(hand_index).basis.orthonormalized()
	var rest_along: Vector3 = rest.y
	var rest_palm: Vector3 = Vector3.DOWN - rest_along * Vector3.DOWN.dot(rest_along)
	if rest_palm.is_zero_approx():
		return
	rest_palm = rest_palm.normalized()
	var from: Basis = Basis(rest_along, rest_palm, rest_along.cross(rest_palm))
	var to: Basis = Basis(along, facing, along.cross(facing))
	var wanted: Basis = (to * from.inverse() * rest).orthonormalized()
	if not is_zero_approx(curl):
		wanted = (Basis(along.cross(facing).normalized(), curl) * wanted).orthonormalized()
	var now: Quaternion = wrist.basis.orthonormalized().get_rotation_quaternion()
	var turned: Basis = Basis(now.slerp(wanted.get_rotation_quaternion(), clampf(how_far, 0.0, 1.0)))
	var parent_index: int = skeleton.get_bone_parent(hand_index)
	var above: Basis = Basis.IDENTITY
	if parent_index >= 0:
		above = skeleton.get_bone_global_pose(parent_index).basis
	skeleton.set_bone_pose_rotation(hand_index,
			(above.inverse() * turned).orthonormalized().get_rotation_quaternion())


## Turns the forearm ([param lower]) about its own length by [param share] of the twist between
## it and the hand ([param hand_index]) lying as [param hand_to], in [param skeleton]'s space, and
## the upper arm ([param upper]) half as far, so the elbow doesn't wring instead.
static func twist_forearm(skeleton: Skeleton3D, upper: StringName, lower: StringName,
		hand_index: int, hand_to: Basis, share: float) -> void:
	var upper_index: int = skeleton.find_bone(upper)
	var lower_index: int = skeleton.find_bone(lower)
	if upper_index < 0 or lower_index < 0:
		return
	var arm: Transform3D = skeleton.get_bone_global_pose(lower_index)
	var along: Vector3 = skeleton.get_bone_global_pose(hand_index).origin - arm.origin
	if along.is_zero_approx():
		return
	along = along.normalized()
	# How the hand would lie on this forearm with the wrist at rest.
	var straight: Basis = arm.basis.orthonormalized() \
			* skeleton.get_bone_global_rest(lower_index).basis.orthonormalized().inverse() \
			* skeleton.get_bone_global_rest(hand_index).basis.orthonormalized()
	var turn: Quaternion = (hand_to.orthonormalized() * straight.inverse()).get_rotation_quaternion()
	# Turned in from the arm's own way, a right hand on a knife goes most of the way round one way
	# only: the angle starts again on the side no hand gets to, or it would flick over.
	var twist: float = wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(along), turn.w),
			-PI * 0.5, PI * 1.5) * share
	var shoulder: Transform3D = skeleton.get_bone_global_pose(upper_index)
	shoulder.basis = Basis((arm.origin - shoulder.origin).normalized(), twist * 0.5) * shoulder.basis
	skeleton.set_bone_global_pose(upper_index, shoulder)
	arm.basis = Basis(along, twist) * arm.basis
	skeleton.set_bone_global_pose(lower_index, arm)


## Turns [param bone] so that the joint of [param tip] (a child of it) lies
## on the line from [param bone]'s own joint to [param aim_at], a point in
## [param skeleton]'s space. With [param how_far] below 1 it turns only that
## share of the way. Does nothing if a bone is missing or already there.
static func aim(skeleton: Skeleton3D, bone: StringName, tip: StringName, aim_at: Vector3,
		how_far: float) -> void:
	var bone_index: int = skeleton.find_bone(bone)
	var tip_index: int = skeleton.find_bone(tip)
	if bone_index < 0 or tip_index < 0:
		return
	var here: Transform3D = skeleton.get_bone_global_pose(bone_index)
	var points: Vector3 = skeleton.get_bone_global_pose(tip_index).origin - here.origin
	var wanted: Vector3 = aim_at - here.origin
	if points.is_zero_approx() or wanted.is_zero_approx():
		return
	var turn: Quaternion = Quaternion(points.normalized(), wanted.normalized())
	turn = Quaternion.IDENTITY.slerp(turn, clampf(how_far, 0.0, 1.0))
	var turned: Basis = Basis(turn) * here.basis
	# Poses are kept relative to the bone above, so work back to that.
	var parent_index: int = skeleton.get_bone_parent(bone_index)
	var above: Basis = Basis.IDENTITY
	if parent_index >= 0:
		above = skeleton.get_bone_global_pose(parent_index).basis
	skeleton.set_bone_pose_rotation(bone_index,
			(above.inverse() * turned).orthonormalized().get_rotation_quaternion())
