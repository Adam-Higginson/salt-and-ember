@tool
class_name HairSprings
extends SpringBoneSimulator3D
## Swings a whole character's hair chains (#710, see [HairRig]): each chain
## lags behind as the character moves and turns, then springs back, and
## blows in the shared wind ([member WindModel.shared]), each lock in gusts of
## its own, out of step with its neighbours, so the hair flickers strand by
## strand rather than leaning as one.
##
## It's a Godot spring bone simulator: a bone modifier, so it runs after the
## animation and after the modifiers added before it ([HeadLook] turning the
## head), and the hair follows the head it hangs from.

## How far the character may move in one frame before it counts as being put
## somewhere new (a cutscene cut, a teleport): then the hair is put back at
## rest rather than whipped across the gap.
const JUMP_METRES: float = 0.75

## How far apart one lock's gusts are from the next's, in radians: the golden
## angle, so no two locks near each other in the list gust together.
const GUST_STEP: float = 2.39996
## Of any wind stronger than the usual ([constant WindModel.DEFAULT_STRENGTH]),
## the share the hair feels: a gale still tosses it, but doesn't whip it
## across the face.
const GALE_SHARE: float = 0.4

## How hard the wind pushes the hair, as metres a second for each unit of the
## wind's strength.
@export var wind: float = 0.3
## How much each lock's push wavers between its gusts, as a share of it, so
## the hair stirs even in a steady wind. At 1 a lock's push dips to nothing
## and rises to double.
@export_range(0.0, 1.0) var flutter: float = 0.9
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
# Each setting's own droop (its chain's gravity), which the wind is added to.
var _droop: PackedFloat32Array = PackedFloat32Array()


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
	_droop.resize(used.size())
	for s: int in used.size():
		var chain: HairChain = chains[used[s]]
		var joints: PackedInt32Array = bones[used[s]]
		set_root_bone(s, joints[0])
		set_end_bone(s, joints[joints.size() - 1])
		set_radius(s, 0.012)
		set_stiffness(s, chain.stiffness)
		set_drag(s, chain.drag)
		set_gravity(s, chain.gravity)
		_droop[s] = chain.gravity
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
	# The wind goes in through each setting's own gravity, not the shared
	# external force, so every lock can gust on its own.
	external_force = Vector3.ZERO
	# The editor has no weather (the wind script doesn't run there).
	var weather: WindModel = WindModel.shared
	var blow: Vector3 = Vector3.ZERO
	if weather != null:
		blow = weather.direction3() * felt(weather.push()) * wind
	for s: int in mini(setting_count, _droop.size()):
		var push: Vector3 = Vector3.DOWN * _droop[s] + blow * gust(_time, s, flutter)
		if push.is_zero_approx():
			set_gravity(s, 0.0)
			continue
		set_gravity_direction(s, push.normalized())
		set_gravity(s, push.length())


## How much of the wind's push [param push] the hair feels (see
## [constant GALE_SHARE]).
static func felt(push: float) -> float:
	var usual: float = WindModel.DEFAULT_STRENGTH
	if push <= usual:
		return push
	return usual + (push - usual) * GALE_SHARE


## How much of the wind's push lock [param lock] feels at [param seconds]: 1
## on average, wavering by up to [param amount] either side, in a gust of the
## lock's own (see [constant GUST_STEP]).
static func gust(seconds: float, lock: int, amount: float) -> float:
	var phase: float = float(lock) * GUST_STEP
	return 1.0 + amount * (0.5 * sin(seconds * 2.3 + phase) \
			+ 0.3 * sin(seconds * 5.7 + phase * 1.7) + 0.2 * sin(seconds * 11.3 + phase * 2.9))
