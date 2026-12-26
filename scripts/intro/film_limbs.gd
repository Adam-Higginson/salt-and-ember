class_name FilmLimbs
extends Node
## Puts a character's hands and feet exactly where a film needs them, over
## whatever clip is playing (#230): both hands closed round a ring somebody
## hangs by, and both feet flat on a floor the clip knows nothing about.
##
## It adds an [ArmReach] for each limb to the character's skeleton (a leg
## bends like an arm), and adds them again when the character is rebuilt.
## With no art there's no skeleton, and it does nothing.

const SIDES: PackedStringArray = ["_l", "_r"]
## The twins' hands closed round the ring, made in Blender by tools/anim/ring_grip.py:
## two shapes, the easy one and then the tight one.
const GRIPS: Dictionary[PlayerLook.Body, String] = {
	PlayerLook.Body.BOY: "res://assets/placeholder/anims/ring/Ring_Grip_boy.glb",
	PlayerLook.Body.GIRL: "res://assets/placeholder/anims/ring/Ring_Grip_girl.glb",
}
## How far out from the knuckles the bar lies in each hand, left then right, as
## ring_grip.py prints it.
const HELD_OUT: Dictionary[PlayerLook.Body, Vector2] = {
	PlayerLook.Body.BOY: Vector2(0.0245, 0.0255),
	PlayerLook.Body.GIRL: Vector2(0.0295, 0.0295),
}
## How far past the knuckles it lies, towards the fingertips.
const HELD_ALONG: float = 0.002
## How far apart the two shapes are in the clip, in seconds.
const TIGHT_SECONDS: float = 10.0 / 30.0

@export var character: CharacterModel
## What the hands hold: a bar along this node's own X, through [member bar].
@export var ring: Node3D
@export var bar: Vector3 = Vector3.ZERO
## How far apart the hands are on it, in metres.
@export var apart: float = 0.085
## How far the fingers close, as a share of a full grip.
@export_range(0.0, 1.0) var finger_grip: float = 1.0
## What the feet rest on, and where each ankle goes in its space, left then
## right.
@export var floor_of: Node3D
## The boat's own places are the default, and the scene doesn't override it: the
## exported scene loses the value stored there, cause not found (#1059).
@export var ankles: PackedVector3Array = PackedVector3Array(
		[Vector3(-0.15, -0.03, -0.66), Vector3(0.15, -0.03, -0.69)])

## How far the hands have hold, and the feet are planted: 0 as the clip has
## them, 1 there.
var hands: float = 0.0
var feet: float = 0.0
## How tight the hands are: 0 holding, 1 holding on for all you're worth.
var tight: float = 0.0

var _arms: Array[ArmReach] = []
var _legs: Array[ArmReach] = []
# The closed hands of whoever's here now, or null with no art.
var _grip: Animation = null
# Its track for each finger bone, left then right.
var _fingers: Array[Dictionary] = [{}, {}]
var _body: PlayerLook.Body = PlayerLook.Body.BOY
# The way each forearm ran when the body was last posed.
var _forearms: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
# Where the closed fingers go round, from the middle of each palm, as it was last
# posed: measured off the bones, since a hand never lies quite along its forearm.
var _offsets: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
# How far each palm was from its place when the body was last posed.
var _misses: PackedFloat32Array = [0.0, 0.0]


func _ready() -> void:
	character.rigged.connect(attach)
	attach()


func _process(_delta: float) -> void:
	place()


## Adds the limbs to the skeleton the character has now.
func attach() -> void:
	_arms.clear()
	_legs.clear()
	_grip = null
	_offsets = [Vector3.ZERO, Vector3.ZERO]
	_forearms = [Vector3.ZERO, Vector3.ZERO]
	if character.skeleton == null:
		return
	for side: String in SIDES:
		var arm: ArmReach = _limb("FilmArm", ["upperarm", "lowerarm", "hand"], side)
		arm.shoulder_bone = StringName(character.bone_name("clavicle" + side))
		arm.palm_down = true
		arm.palm_share = 0.42
		arm.finger_names = character.finger_bones()
		arm.curl_axis = CharacterModel.FINGER_CURL_AXIS
		arm.thumb_axis = CharacterModel.THUMB_CURL_AXIS
		arm.finger_curl = CharacterModel.FINGER_CURL
		arm.thumb_curl = CharacterModel.THUMB_CURL
		_arms.append(arm)
		var leg: ArmReach = _limb("FilmLeg", ["thigh", "calf", "foot"], side)
		leg.orient_wrist = true
		_legs.append(leg)
	_learn_grip()
	if not character.skeleton.skeleton_updated.is_connected(_see_how_close):
		character.skeleton.skeleton_updated.connect(_see_how_close)
	place()


## Moves each hand and foot to where it should be now.
func place() -> void:
	for i: int in _arms.size():
		var arm: ArmReach = _arms[i]
		var leg: ArmReach = _legs[i]
		arm.amount = hands
		arm.grip = hands * finger_grip
		leg.amount = feet
		var body: Basis = character.global_basis.orthonormalized()
		if hands > 0.0 and ring != null:
			var way: Vector3 = body.inverse() * character.to_global(Vector3(0.0, 0.7, 0.0)) \
					.direction_to(ring.to_global(bar))
			# Overhand: arms up, the palms face front; arms out, they face down.
			arm.palm_facing = body * Vector3(0.0, way.z, -way.y).normalized()
			# Each hand on its own side of the bar, however the ring's turned.
			var along: Vector3 = ring.global_basis.x.normalized()
			along *= -1.0 if along.dot(body.x) < 0.0 else 1.0
			# Turned at the wrist so the bar runs straight across the knuckles, however
			# the ring's been swung about.
			var square: Vector3 = _forearms[i].cross(along)
			if _grip != null and square.length() > 0.3:
				arm.palm_facing = square.normalized()
			arm.target = ring.to_global(bar) + along * apart * (i - 0.5)
			_close_round(i)
			arm.elbow_pole = body * Vector3(0.0, -0.3, 0.2) - arm.palm_facing * 0.3
		if feet > 0.0 and floor_of != null:
			var skeleton: Skeleton3D = character.skeleton
			var foot: int = skeleton.find_bone(leg.hand_bone)
			leg.target = floor_of.to_global(ankles[i])
			leg.elbow_pole = body * Vector3(0.0, 1.0, -0.6)
			if foot >= 0:
				leg.wrist_basis = skeleton.global_basis.orthonormalized() \
						* skeleton.get_bone_global_rest(foot).basis.orthonormalized()


## How far a palm is from where it should hold, in metres (0 left, 1 right).
func palm_miss(side: int) -> float:
	return _misses[side]


# Only now are the bones where the arms have put them.
func _see_how_close() -> void:
	var skeleton: Skeleton3D = character.skeleton
	if skeleton == null or not skeleton.is_inside_tree():
		return
	for side: int in _arms.size():
		var palm: Vector3 = skeleton.global_transform * _arms[side].palm(skeleton)
		_misses[side] = palm.distance_to(_arms[side].target)
		var forearm: Vector3 = skeleton.global_basis * (_arms[side].palm(skeleton)
				- skeleton.get_bone_global_pose(
				skeleton.find_bone(_arms[side].hand_bone)).origin)
		if not forearm.is_zero_approx():
			_forearms[side] = forearm.normalized()
		if _grip != null:
			_offsets[side] = _held(side) - palm


# Where the bar should be in hand [param side], in the world: past the knuckles
# and out from the palm, as ring_grip.py found it.
func _held(side: int) -> Vector3:
	var skeleton: Skeleton3D = character.skeleton
	var at: Dictionary[String, Vector3] = {}
	for bone: String in ["hand", "middle_01", "index_01", "pinky_01"]:
		at[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(
				character.bone_name(bone + SIDES[side]))).origin
	var along: Vector3 = at["hand"].direction_to(at["middle_01"])
	var across: Vector3 = (at["index_01"] - at["pinky_01"]).slide(along).normalized()
	var palm: Vector3 = along.cross(across) if side == 0 else across.cross(along)
	return at["middle_01"] + along * HELD_ALONG + palm * HELD_OUT[_body][side]


func _learn_grip() -> void:
	_body = Game.look
	var called: StringName = StringName("Ring_Grip_%d" % _body)
	if character.finger_bones().is_empty() or not character.learn(called, GRIPS[_body]):
		return
	_grip = character.clip_of(called)
	var names: Dictionary[String, String] = character.finger_bones()
	for side: int in SIDES.size():
		_fingers[side] = {}
		for pack_name: String in names:
			if not pack_name.ends_with(SIDES[side]):
				continue
			for track: int in _grip.get_track_count():
				if _grip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(_grip \
						.track_get_path(track).get_concatenated_subnames()) == names[pack_name] \
						and pack_name.get_slice("_", 0) in ["index", "middle", "ring", "pinky", "thumb"]:
					_fingers[side][character.skeleton.find_bone(names[pack_name])] = track


# Aims hand [param side] so the bar lies where its closed fingers go round, not
# at the middle of its palm, and shapes the fingers. Its target is on the bar.
func _close_round(side: int) -> void:
	var arm: ArmReach = _arms[side]
	if _grip == null:
		arm.target -= arm.palm_facing * 0.018
		return
	arm.target -= _offsets[side]
	for bone: int in _fingers[side]:
		var track: int = _fingers[side][bone]
		arm.hold_shape[bone] = _grip.rotation_track_interpolate(track, 0.0).slerp(
				_grip.rotation_track_interpolate(track, TIGHT_SECONDS), tight)


func _limb(called: String, bones: PackedStringArray, side: String) -> ArmReach:
	var limb: ArmReach = ArmReach.new()
	limb.name = called + side.to_upper()
	limb.upper_bone = StringName(character.bone_name(bones[0] + side))
	limb.lower_bone = StringName(character.bone_name(bones[1] + side))
	limb.hand_bone = StringName(character.bone_name(bones[2] + side))
	limb.side = side
	character.skeleton.add_child(limb)
	return limb
