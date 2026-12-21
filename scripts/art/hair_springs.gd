@tool
class_name HairSprings
extends SpringBoneSimulator3D
## Swings a whole character's hair chains (#710, see [HairRig]): each chain
## lags behind as the character moves and turns, then springs back, and
## leans in the shared wind ([member WindModel.shared]).
##
## It's a Godot spring bone simulator: a bone modifier, so it runs after the
## animation and after the modifiers added before it ([HeadLook] turning the
## head), and the hair follows the head it hangs from.

## How far the character may move in one frame before it counts as being put
## somewhere new (a cutscene cut, a teleport): then the hair is put back at
## rest rather than whipped across the gap.
const JUMP_METRES: float = 0.75

## How hard the wind pushes the hair, as metres a second for each unit of the
## wind's strength.
@export var wind: float = 0.08
## How much the push wavers between gusts, as a share of it, so the hair
## stirs even in a steady wind.
@export_range(0.0, 1.0) var flutter: float = 0.35
## How much of the character's travel the hair feels, from none to all. The
## springs drag the hair through still air, so with all of it a steady run
## holds the hair flat out behind; less lets it stream back a little.
@export_range(0.0, 1.0) var momentum: float = 0.3

# The frame the springs swing in: it follows the character's travel but for
# the share [member momentum] leaves out, so the hair only feels that share.
var _frame: Node3D = null
var _last_at: Vector3 = Vector3.ZERO
var _placed: bool = false
var _time: float = 0.0


## Sets up one setting per chain in [param chains], whose bones
## [param bones] holds root first (from [method HairRig.add_bones]).
## [param head_radius] (with [param head_offset] from the head bone) is a
## sphere the hair can't swing into. (An outfit that tucks hair in hides it
## by its own means, swinging or not.)
func configure(chains: Array[HairChain], bones: Array[PackedInt32Array], head_bone: int,
		head_offset: Vector3, head_radius: float) -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	_frame.top_level = true
	add_child(_frame)
	var used: Array[int] = []
	for c: int in chains.size():
		if bones[c].size() < 2:
			continue
		used.append(c)
	setting_count = used.size()
	for s: int in used.size():
		var chain: HairChain = chains[used[s]]
		var joints: PackedInt32Array = bones[used[s]]
		set_root_bone(s, joints[0])
		set_end_bone(s, joints[joints.size() - 1])
		set_radius(s, 0.012)
		set_stiffness(s, chain.stiffness)
		set_drag(s, chain.drag)
		set_gravity(s, chain.gravity)
		set_enable_all_child_collisions(s, true)
		set_center_from(s, SpringBoneSimulator3D.CENTER_FROM_NODE)
		set_center_node(s, NodePath("Frame"))
	if head_radius > 0.0:
		var skull: SpringBoneCollisionSphere3D = SpringBoneCollisionSphere3D.new()
		skull.name = "Skull"
		add_child(skull)
		skull.bone = head_bone
		skull.position_offset = head_offset
		skull.radius = head_radius


## Puts the hair back at rest as the body now stands, as if it had always
## been there: after a jump to a pose or a place.
func settle() -> void:
	reset()
	_placed = false


func _process(delta: float) -> void:
	_time += delta
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	# The skeleton's own position, not the drawn (interpolated) one: the
	# springs read the bones by it, so the frame must move with it.
	var at: Vector3 = skeleton.global_position
	if not _placed or at.distance_to(_last_at) > JUMP_METRES:
		if _placed:
			reset()
		if _frame != null:
			_frame.global_position = at
	elif _frame != null:
		_frame.global_position += (at - _last_at) * (1.0 - momentum)
	_last_at = at
	_placed = true
	# The editor has no weather (the wind script doesn't run there).
	var weather: WindModel = WindModel.shared
	if weather == null:
		external_force = Vector3.ZERO
		return
	var stir: float = 1.0 + flutter * (0.6 * sin(_time * 2.3) + 0.4 * sin(_time * 5.1 + 1.3))
	external_force = weather.direction3() * weather.push() * wind * stir
