extends SkeletonModifier3D
## A short step turn between the last approach stride and Sitting_Enter.
## The walker still owns the mark, facing and collisions.

const SECONDS: float = 1.26

var actor: Crewmate
var walker: PersonWalker
var model: CharacterModel
var yaw: float
var sweep: float
var elapsed: float = 0.0
var _leg: ArmReach = ArmReach.new()


func _ready() -> void:
	# Use the existing two-bone solver with the ankle as the end of the limb.
	_leg.active = false
	_leg.palm_share = 0.0
	add_child(_leg)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= SECONDS or not _turning():
		active = false
		queue_free()


func _turning() -> bool:
	return actor.directed and not walker.is_walking and not model.is_directed()


func _process_modification() -> void:
	if not _turning():
		return
	var rig: Skeleton3D = get_skeleton()
	var u: float = clampf(elapsed / SECONDS, 0.0, 1.0)
	var weight: float = smoothstep(0.0, 0.085, u) * (1.0 - smoothstep(0.93, 1.0, u))
	# The walker turns faster than the feet can step. Let the hips follow
	# the full arc, catching up to the actor by the end of the turn.
	var to_rig: Transform3D = rig.global_transform.affine_inverse() * actor.global_transform
	var hips: int = rig.find_bone("Hips")
	var desired: float = yaw + sweep * smoothstep(0.0, 1.0, u)
	var delay: float = angle_difference(actor.rotation.y, desired)
	var frame: Transform3D = to_rig * Transform3D(Basis(Vector3.UP, delay), Vector3.ZERO)
	var pose: Transform3D = to_rig.affine_inverse() * rig.get_bone_global_pose(hips)
	var shift: float = 0.030 * sin(3.0 * PI * u) * weight
	var sink: float = -0.018 * sin(PI * u) - 0.008 * sin(2.0 * PI * u) ** 2
	var balance: Vector3 = frame.basis * Vector3(-shift, sink, 0.0)
	var centre: Transform3D = frame * pose
	centre.origin += balance
	rig.set_bone_global_pose(hips, centre)
	_step(rig, frame, u, weight, "_r", true, balance)
	_step(rig, frame, u, weight, "_l", false, balance)


# Open the seaward foot first. The other stays planted until the hips cross.
func _step(rig: Skeleton3D, frame: Transform3D, u: float, weight: float,
		side: String, lead: bool, balance: Vector3) -> void:
	var travel: float = smoothstep(0.33, 0.67, u)
	var lift: float = 0.055 * sin(PI * travel)
	if lead:
		var opening: float = smoothstep(0.0, 0.34, u)
		var closing: float = smoothstep(0.65, 1.0, u)
		travel = 0.46 * opening + 0.54 * closing
		lift = 0.05 * (sin(PI * opening) + sin(PI * closing))
	var angle: float = (travel - smoothstep(0.0, 1.0, u)) * sweep
	_leg.hand_bone = model.bone_name("foot" + side)
	_leg.lower_bone = model.bone_name("calf" + side)
	_leg.upper_bone = model.bone_name("thigh" + side)
	var ankle: int = rig.find_bone(_leg.hand_bone)
	var goal: Transform3D = rig.get_bone_global_pose(ankle)
	goal.origin -= balance
	goal = frame.affine_inverse() * goal
	goal = frame * Transform3D(Basis(Vector3.UP, angle), Vector3.UP * lift) * goal
	var pole: Vector3 = frame.basis * (Basis(Vector3.UP, angle * 0.5) * Vector3.FORWARD)
	var knee: Vector3 = _leg.elbow_for(rig, goal.origin, pole)
	ArmReach.aim(rig, _leg.upper_bone, _leg.lower_bone, knee, weight)
	ArmReach.aim(rig, _leg.lower_bone, _leg.hand_bone, goal.origin, weight)
	var sole: Transform3D = rig.get_bone_global_pose(ankle)
	sole.basis = sole.basis.slerp(goal.basis, weight)
	rig.set_bone_global_pose(ankle, sole)
