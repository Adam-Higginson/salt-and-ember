class_name RowingRig
extends Node
## Keeps a rowing kid's hands on the oars and feet on the brace (#291), with
## Godot's own two-bone IK ([TwoBoneIK3D]) over the rowing clip.
##
## The clip already rows: it swings the body, draws the arms in and pushes on
## the feet, and gets the hands to within a few centimetres of the handles.
## These modifiers, added to the kid's [Skeleton3D] after its animation, only
## close the gap:
## - [code]RowingTwist[/code] ([RowingTwist]): the shoulders twist into a turn,
##   and the body breathes at rest, before the arms reach.
## - [code]RowingArms[/code], a [TwoBoneIK3D] with a setting per arm: the
##   upper arm and forearm turn so the wrist lands on its target, the elbow
##   bending towards a pole marker behind and below it.
## - [code]HandGripL[/code] and [code]HandGripR[/code] ([HandGrip]): each hand
##   lies palm down along its forearm and closes round its handle.
## - [code]RowingLegs[/code], a [TwoBoneIK3D] with a setting per leg: each foot
##   on its brace, the knee bending towards a pole marker above it.
## - [code]HeadSteady[/code], a [LookAtModifier3D]: the head turns part of the
##   way towards a point astern at eye height, so it doesn't drop with the
##   body at the catch: a rower keeps their eyes on the stern.
##
## The wrist targets are worked out each frame from the handles: the palm
## [member grip_lift] above the handle, the wrist back from it along the
## forearm. A new outfit makes a new skeleton ([signal CharacterModel.rigged]),
## so the modifiers are added again then.

## The kid.
var character: CharacterModel = null
## Where each hand holds, left then right: a point on its oar's handle.
var grips: Array[Node3D] = []
## What each elbow bends towards, left then right.
var elbow_poles: Array[Node3D] = []
## Where each foot is braced, left then right, and what each knee bends
## towards. Empty leaves the legs as the clip has them.
var foot_braces: Array[Node3D] = []
var knee_poles: Array[Node3D] = []
## What the head keeps its eyes on (astern, at eye height), and how much:
## 0 the clip's own head, 1 looking right at it. Empty leaves the head alone.
var look_at: Node3D = null
var head_steady: float = 0.5
## How far above a grip's point the middle of the palm rests, in metres.
var grip_lift: float = 0.075
## How far the fingers close round the handle, as a share of a full grip.
var finger_grip: float = 0.5
## Where the palm is, past the wrist, as a share of the forearm's length
## (as [member ArmReach.palm_share]).
var palm_share: float = 0.3
## Which way of the elbow's and knee's own axes faces its pole.
var elbow_pole_direction: SkeletonModifier3D.SecondaryDirection = \
		SkeletonModifier3D.SECONDARY_DIRECTION_PLUS_Z
var knee_pole_direction: SkeletonModifier3D.SecondaryDirection = \
		SkeletonModifier3D.SECONDARY_DIRECTION_PLUS_Z

## Whether the hands and feet are held (sitting at the oars), against left as
## the animation has them (standing on the buoy).
var active: bool = true:
	set(value):
		active = value
		_apply_active()

var _twist: RowingTwist = null
var _head: LookAtModifier3D = null
var _arms: TwoBoneIK3D = null
var _legs: TwoBoneIK3D = null
var _hands: Array[HandGrip] = []
## The markers the arms reach for: where each wrist goes this frame.
var _wrists: Array[Marker3D] = []
## Each forearm, elbow to wrist, as the IK last left it (world space). Read
## once the skeleton is posed: before then, the bones are as the clip has
## them.
var _forearms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	for side: int in 2:
		var wrist: Marker3D = Marker3D.new()
		wrist.name = "WristTarget" + ("L" if side == 0 else "R")
		add_child(wrist)
		_wrists.append(wrist)
	if character != null:
		character.rigged.connect(attach)
		attach()


## Adds the modifiers to the kid's skeleton, if it has one (with no art it's
## the greybox, and nothing is added).
func attach() -> void:
	_arms = null
	_legs = null
	_twist = null
	_head = null
	_hands.clear()
	# Not yet in the scene, or with no art (the greybox): nothing to hold.
	# (Its targets are found by their paths, which need the scene.)
	if character == null or character.skeleton == null or not is_inside_tree() \
			or not character.skeleton.is_inside_tree():
		return
	var skeleton: Skeleton3D = character.skeleton
	_forearms = [Vector3.ZERO, Vector3.ZERO]
	if not skeleton.skeleton_updated.is_connected(_remember_forearms):
		skeleton.skeleton_updated.connect(_remember_forearms)
	for old: Node in skeleton.get_children():
		if old.name in [&"RowingTwist", &"RowingArms", &"RowingLegs", &"HandGripL", &"HandGripR",
				&"HeadSteady"]:
			skeleton.remove_child(old)
			old.queue_free()
	_twist = RowingTwist.new()
	_twist.name = "RowingTwist"
	for spine: String in RowingTwist.SPINE_SHARES:
		_twist.bones[spine] = character.bone_name(spine)
	skeleton.add_child(_twist)
	_arms = _two_bone("RowingArms", skeleton, ["upperarm", "lowerarm", "hand"],
			_wrists_as_nodes(), elbow_poles, elbow_pole_direction)
	var fingers: Dictionary[String, String] = character.finger_bones()
	for side: int in 2:
		var suffix: String = "_l" if side == 0 else "_r"
		var hand: HandGrip = HandGrip.new()
		hand.name = "HandGrip" + suffix.substr(1).to_upper()
		hand.side = suffix
		hand.lower_bone = StringName(character.bone_name("lowerarm" + suffix))
		hand.hand_bone = StringName(character.bone_name("hand" + suffix))
		hand.finger_names = fingers
		hand.curl_axis = CharacterModel.FINGER_CURL_AXIS
		hand.thumb_axis = CharacterModel.THUMB_CURL_AXIS
		hand.finger_curl = CharacterModel.FINGER_CURL
		hand.thumb_curl = CharacterModel.THUMB_CURL
		hand.grip = finger_grip
		skeleton.add_child(hand)
		_hands.append(hand)
	if foot_braces.size() == 2:
		_legs = _two_bone("RowingLegs", skeleton, ["thigh", "calf", "foot"], foot_braces,
				knee_poles, knee_pole_direction)
	if is_instance_valid(look_at):
		_head = LookAtModifier3D.new()
		_head.name = "HeadSteady"
		skeleton.add_child(_head)
		_head.bone_name = character.bone_name("Head")
		_head.target_node = _head.get_path_to(look_at)
		_head.influence = head_steady
	_apply_active()


## Moves the wrist targets to where the hands hold the handles now. Called
## every frame, before the skeleton is posed.
func place_targets() -> void:
	if character == null or character.skeleton == null or grips.size() != 2:
		return
	var skeleton: Skeleton3D = character.skeleton
	for side: int in 2:
		if not is_instance_valid(grips[side]):
			continue
		var suffix: String = "_l" if side == 0 else "_r"
		var palm: Vector3 = grips[side].global_position + Vector3.UP * grip_lift
		# The hand lies along the forearm, as the IK left it last frame; the
		# forearm's length sets how far the palm is past the wrist.
		var along: Vector3 = _forearms[side]
		if along.length() < 0.01:
			var elbow: Vector3 = _bone_point(skeleton, character.bone_name("lowerarm" + suffix))
			along = _bone_point(skeleton, character.bone_name("hand" + suffix)) - elbow
		if along.length() < 0.01:
			continue
		_wrists[side].global_position = palm - along * palm_share


## Where the middle of the palm of [param side] (0 left, 1 right) is, in the
## world: [member palm_share] of the forearm's length past the wrist.
func palm_point(side: int) -> Vector3:
	if character == null or character.skeleton == null:
		return Vector3.ZERO
	var suffix: String = "_l" if side == 0 else "_r"
	var elbow: Vector3 = _bone_point(character.skeleton, character.bone_name("lowerarm" + suffix))
	var wrist: Vector3 = _bone_point(character.skeleton, character.bone_name("hand" + suffix))
	return wrist + (wrist - elbow) * palm_share


## How far the palm of [param side] is from where it should hold, in metres.
func palm_miss(side: int) -> float:
	if grips.size() != 2 or not is_instance_valid(grips[side]):
		return 0.0
	return palm_point(side).distance_to(grips[side].global_position + Vector3.UP * grip_lift)


## How far the foot of [param side] is from its brace, in metres.
func foot_miss(side: int) -> float:
	if character == null or character.skeleton == null or foot_braces.size() != 2:
		return 0.0
	var suffix: String = "_l" if side == 0 else "_r"
	var foot: Vector3 = _bone_point(character.skeleton, character.bone_name("foot" + suffix))
	return foot.distance_to(foot_braces[side].global_position)


## Lets the hand of [param side] go off its handle, or puts it back.
func free_hand(side: int, free: bool) -> void:
	if _arms == null or side >= _hands.size():
		return
	_arms.set_target_node(side, NodePath() if free else _arms.get_path_to(_wrists[side]))
	_hands[side].influence = 0.0 if free else 1.0


## Twists the shoulders [param twist] radians to the right (into a turn) and
## leans the body [param breath] radians forward with a breath.
func set_body(twist: float, breath: float) -> void:
	if _twist != null:
		_twist.twist = twist
		_twist.breath = breath


## The head's steadying, for tests and the Lab.
func head() -> LookAtModifier3D:
	return _head


## The arms' and legs' IK, and the hands, for tests and the Lab.
func arms() -> TwoBoneIK3D:
	return _arms


func legs() -> TwoBoneIK3D:
	return _legs


func hands() -> Array[HandGrip]:
	return _hands


# A two-bone IK named [param ik_name] on [param skeleton], a setting per
# side: [param chain] the packs' names of its root, middle and end bones
# (without the side), each end reaching for its [param targets] node and its
# middle joint bending towards its [param poles] node.
func _two_bone(ik_name: String, skeleton: Skeleton3D, chain: Array[String],
		targets: Array[Node3D], poles: Array[Node3D],
		pole_direction: SkeletonModifier3D.SecondaryDirection) -> TwoBoneIK3D:
	var ik: TwoBoneIK3D = TwoBoneIK3D.new()
	ik.name = ik_name
	skeleton.add_child(ik)
	ik.setting_count = 2
	for side: int in 2:
		var suffix: String = "_l" if side == 0 else "_r"
		ik.set_root_bone_name(side, character.bone_name(chain[0] + suffix))
		ik.set_middle_bone_name(side, character.bone_name(chain[1] + suffix))
		ik.set_end_bone_name(side, character.bone_name(chain[2] + suffix))
		if side < targets.size() and is_instance_valid(targets[side]):
			ik.set_target_node(side, ik.get_path_to(targets[side]))
		if side < poles.size() and is_instance_valid(poles[side]):
			ik.set_pole_node(side, ik.get_path_to(poles[side]))
			ik.set_pole_direction(side, pole_direction)
	return ik


func _wrists_as_nodes() -> Array[Node3D]:
	var nodes: Array[Node3D] = []
	for wrist: Marker3D in _wrists:
		nodes.append(wrist)
	return nodes


# Keeps where each forearm ended up, once the skeleton is posed. It can still
# be posed after the rower's scene has been taken out of the tree.
func _remember_forearms() -> void:
	if character == null or character.skeleton == null or not active:
		return
	if not character.skeleton.is_inside_tree():
		return
	for side: int in 2:
		var suffix: String = "_l" if side == 0 else "_r"
		var elbow: Vector3 = _bone_point(character.skeleton, character.bone_name("lowerarm" + suffix))
		var wrist: Vector3 = _bone_point(character.skeleton, character.bone_name("hand" + suffix))
		_forearms[side] = wrist - elbow


func _apply_active() -> void:
	for modifier: SkeletonModifier3D in [_twist, _arms, _legs, _head]:
		if is_instance_valid(modifier):
			modifier.active = active
	for hand: HandGrip in _hands:
		if is_instance_valid(hand):
			hand.active = active


# Where [param bone]'s joint is in the world, as the skeleton is posed now.
static func _bone_point(skeleton: Skeleton3D, bone: String) -> Vector3:
	var index: int = skeleton.find_bone(bone)
	if index < 0:
		return skeleton.global_position
	return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin
