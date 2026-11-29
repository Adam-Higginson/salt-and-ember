class_name HandGrip
extends SkeletonModifier3D
## Holds a bar from above with one hand (#291): turns the hand to lie along
## the forearm, palm down, knuckles up, and closes the fingers round the bar.
## It comes after the arm's IK ([TwoBoneIK3D], which puts the wrist in place
## but leaves the hand turned as the clip has it), so it works from wherever
## the arm has ended up. Its [member SkeletonModifier3D.influence] blends it
## in and out.

## The forearm and hand bones, as the skeleton names them.
@export var lower_bone: StringName = &"lowerarm_l"
@export var hand_bone: StringName = &"hand_l"
## The side, as the packs' finger names end ([code]_l[/code]).
@export var side: String = "_l"
## How far the fingers close, as a share of a full grip.
@export_range(0.0, 1.0) var grip: float = 0.5
## Each finger joint's and thumb joint's bend at a full grip, in radians,
## and the axes they bend about (see [method ArmReach.close_hand]).
@export var finger_curl: float = 0.95
@export var thumb_curl: float = 0.6
@export var curl_axis: Vector3 = Vector3(1, 0, 0)
@export var thumb_axis: Vector3 = Vector3(1, 0, 0)
## The skeleton's own name for each finger bone, by the packs' name for it.
## Empty: the hand has no finger bones, and only turns.
@export var finger_names: Dictionary[String, String] = {}


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	var up: Vector3 = (skeleton.global_basis.inverse() * Vector3.UP).normalized()
	ArmReach.turn_palm(skeleton, lower_bone, hand_bone, -up, 1.0)
	if grip > 0.0 and not finger_names.is_empty():
		ArmReach.close_hand(skeleton, side, grip * finger_curl, grip * thumb_curl, curl_axis,
				thumb_axis, finger_names)
