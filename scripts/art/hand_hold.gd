class_name HandHold
extends ArmReach
## One hand round one thing, the way a person holds it (#834). [member at] says
## where the thing is and how the hand lies on it: its Y is the way the fingers
## point, its Z is the way the palm faces, its origin the middle of what is held.
## The elbow hangs where [member elbow_pole] says, and the turn of the wrist is
## shared along the forearm, as the two bones in a real one do.

## How far each joint bends to close on a handle, in degrees.
const FIST: Vector3 = Vector3(62, 78, 48)
## Resting round something as wide as a mug.
const CUPPED: Vector3 = Vector3(24, 34, 26)

## Where the hand goes.
var at: Node3D
## How the fingers close: near, middle and end joint, in degrees.
var curl: Vector3 = FIST
var thumb: Vector3 = Vector3(18, 20, 24)
## From the wrist to the middle of the palm, and from there out to the middle of
## the thing, in metres.
var palm_along: float = 0.075
var palm_out: float = 0.03
## Whose sense of direction [member elbow_pole] is in; the world's without one.
var body: Node3D


## Gives [param model]'s hand something to hold. Free the answer to let go.
static func take(model: CharacterModel, left: bool, where: Node3D) -> HandHold:
	var hold: HandHold = HandHold.new()
	hold.at = where
	hold._join(model, left)
	return hold


func _process_modification() -> void:
	if not _aim():
		return
	var pole: Vector3 = elbow_pole
	if is_instance_valid(body):
		elbow_pole = body.global_basis.orthonormalized() * pole
	super()
	elbow_pole = pole
	var rig: Skeleton3D = get_skeleton()
	if amount > 0.0:
		_share_the_turn(rig)
	_close(rig)


# Becomes [param model]'s hand: which bones, and which way they turn.
func _join(model: CharacterModel, left: bool) -> void:
	var rig: Skeleton3D = model.skeleton
	side = "_l" if left else "_r"
	upper_bone = StringName(model.bone_name("upperarm" + side))
	lower_bone = StringName(model.bone_name("lowerarm" + side))
	hand_bone = StringName(model.bone_name("hand" + side))
	shoulder_bone = StringName(model.bone_name("clavicle" + side))
	shoulder_share = 0.12
	orient_wrist = true
	amount = 1.0
	elbow_pole = Vector3.DOWN
	# These rigs close their fingers about their own X.
	curl_axis = Vector3.RIGHT
	thumb_axis = Vector3.RIGHT
	var fingers: PackedStringArray = FINGERS.duplicate()
	fingers.append("thumb")
	for finger: String in fingers:
		for joint: int in [1, 2, 3]:
			var called: String = "%s_0%d%s" % [finger, joint, side]
			finger_names[called] = model.bone_name(called)
	rig.add_child(self)
	# Before the hair, which swings from wherever everything else ends up.
	var springs: Node = rig.get_node_or_null(^"HairSprings")
	if springs != null:
		rig.move_child(self, springs.get_index())


# Says where the wrist goes. Returns whether there is anything to hold.
func _aim() -> bool:
	if not is_instance_valid(at) or not at.is_inside_tree():
		return false
	var lie: Basis = at.global_basis.orthonormalized()
	wrist_basis = Basis(lie.y.cross(lie.z), lie.y, lie.z)
	target = at.global_position - lie.y * palm_along - lie.z * palm_out
	return true


# A hand turned on a still forearm pinches at the wrist like a sweet wrapper.
func _share_the_turn(rig: Skeleton3D) -> void:
	var lower: int = rig.find_bone(lower_bone)
	var hand: int = rig.find_bone(hand_bone)
	if lower < 0 or hand < 0:
		return
	var held: Transform3D = rig.get_bone_global_pose(hand)
	var fore: Transform3D = rig.get_bone_global_pose(lower)
	var along: Vector3 = (held.origin - fore.origin).normalized()
	var rest: Quaternion = rig.get_bone_rest(hand).basis.get_rotation_quaternion()
	var straight: Basis = fore.basis.orthonormalized() * Basis(rest)
	var turn: Quaternion = (held.basis.orthonormalized() * straight.inverse()) \
			.get_rotation_quaternion()
	var roll: float = wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(along), turn.w), -PI, PI)
	fore.basis = Basis(along, roll * 0.6) * fore.basis
	rig.set_bone_global_pose(lower, fore)
	rig.set_bone_global_pose(hand, held)


func _close(rig: Skeleton3D) -> void:
	for called: String in finger_names:
		var bone: int = rig.find_bone(finger_names[called])
		if bone < 0:
			continue
		var is_thumb: bool = called.begins_with("thumb")
		var joints: Vector3 = thumb if is_thumb else curl
		var joint: int = int(called.trim_suffix(side).right(1)) - 1
		rig.set_bone_pose_rotation(bone, rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				* Quaternion(thumb_axis if is_thumb else curl_axis, deg_to_rad(joints[joint])))
