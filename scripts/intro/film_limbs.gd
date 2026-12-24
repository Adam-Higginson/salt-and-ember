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

@export var character: CharacterModel
## What the hands hold: a bar along this node's own X, through [member bar].
@export var ring: Node3D
@export var bar: Vector3 = Vector3.ZERO
## How far apart the hands are on it, in metres, and how far the middle of a
## palm stands off it.
@export var apart: float = 0.085
@export var palm_gap: float = 0.018
## Moves each hand from its place, left then right, in the ring's own space: a
## rig's two hands needn't close the same way, and one can end up over the bar.
@export var settle: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
## How far the fingers close, as a share of a full grip.
@export_range(0.0, 1.0) var finger_grip: float = 1.0
## What the feet rest on, and where each ankle goes in its space, left then
## right.
@export var floor_of: Node3D
@export var ankles: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]

## How far the hands have hold, and the feet are planted: 0 as the clip has
## them, 1 there.
var hands: float = 0.0
var feet: float = 0.0

var _arms: Array[ArmReach] = []
var _legs: Array[ArmReach] = []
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
			arm.target = ring.to_global(bar) + along * apart * (i - 0.5) - arm.palm_facing * palm_gap \
					+ ring.global_basis * settle[i]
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


func _limb(called: String, bones: PackedStringArray, side: String) -> ArmReach:
	var limb: ArmReach = ArmReach.new()
	limb.name = called + side.to_upper()
	limb.upper_bone = StringName(character.bone_name(bones[0] + side))
	limb.lower_bone = StringName(character.bone_name(bones[1] + side))
	limb.hand_bone = StringName(character.bone_name(bones[2] + side))
	limb.side = side
	character.skeleton.add_child(limb)
	return limb
