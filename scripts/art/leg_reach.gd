class_name LegReach
extends ArmReach
## One boot on one thing: bends a leg so its sole rests where [member at] is,
## whatever the animation has the leg doing. [HandHold], for feet. The knee goes
## out the way [member body] faces.

## Where the middle of the sole goes.
var at: Node3D
## Whose front the knee bends towards.
var body: Node3D
## How high the ankle is over the sole, and how far behind its middle, in metres.
var ankle_height: float = 0.075
var ankle_back: float = 0.06
## How far the toes point down, in radians.
var toes_down: float = 0.0

var _rest: Basis = Basis.IDENTITY


## Gives [param model]'s leg something to stand on. Free the answer to let go.
static func take(model: CharacterModel, left: bool, where: Node3D) -> LegReach:
	var reach: LegReach = LegReach.new()
	reach.at = where
	reach.body = model
	reach._join(model, left)
	return reach


func _process_modification() -> void:
	if not is_instance_valid(at) or not at.is_inside_tree() or not is_instance_valid(body):
		return
	var facing: Basis = body.global_basis.orthonormalized()
	var tipped: Basis = facing * Basis(Vector3.RIGHT, -toes_down)
	target = at.global_position + tipped.y * ankle_height + tipped.z * ankle_back
	elbow_pole = -facing.z + facing.y * 0.25
	wrist_basis = tipped * _rest
	super()


func _join(model: CharacterModel, left: bool) -> void:
	var rig: Skeleton3D = model.skeleton
	side = "_l" if left else "_r"
	upper_bone = StringName(model.bone_name("thigh" + side))
	lower_bone = StringName(model.bone_name("calf" + side))
	hand_bone = StringName(model.bone_name("foot" + side))
	orient_wrist = true
	amount = 1.0
	var foot: int = rig.find_bone(hand_bone)
	if foot >= 0:
		# How the foot lies when the body stands square to the front.
		var turned: Basis = model.global_basis.orthonormalized().inverse() \
				* rig.global_basis.orthonormalized()
		_rest = turned * rig.get_bone_global_rest(foot).basis.orthonormalized()
	rig.add_child(self)
	var springs: Node = rig.get_node_or_null(^"HairSprings")
	if springs != null:
		rig.move_child(self, springs.get_index())
