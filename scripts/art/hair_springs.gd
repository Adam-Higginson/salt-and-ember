@tool
class_name HairSprings
extends SpringBoneSimulator3D
## Swings a whole character's hair chains (#710, see [HairRig]): each chain
## lags behind as the character moves and turns, then springs back, and
## blows in the shared wind ([member WindModel.shared]), each lock in gusts of
## its own, out of step with its neighbours, so the hair flickers strand by
## strand rather than leaning as one. Under a roof ([ShelterZone]) the wind
## eases away.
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
## How long the wind takes to ease away on going in under a roof, or back on
## coming out, in seconds.
const SHELTER_SECONDS: float = 1.0
## How high above the character's feet its hair is, in metres, for asking
## whether it's under a roof (when there's no skull to ask by).
const HAIR_HEIGHT: float = 1.25

## How hard the wind pushes the hair, as metres a second for each unit of the
## wind's strength.
@export var wind: float = 0.45
## How much each lock's push wavers between its gusts, as a share of it, so
## the hair stirs even in a steady wind. At 1 a lock's push dips to nothing
## and rises to double.
@export_range(0.0, 1.0) var flutter: float = 0.9
## How much of the character's travel the hair feels, from none to all. The
## springs drag the hair through still air, so with all of it a steady run
## holds the hair flat out behind; less lets it stream back a little.
@export_range(0.0, 1.0) var momentum: float = 0.3

@export_group("Wet (#747)")
## Soaked hair hangs heavier: its droop times this when drenched.
@export var wet_weight: float = 2.2
## Soaked hair springs back more lazily: its stiffness times this.
@export_range(0.0, 1.0) var wet_spring: float = 0.45
## Soaked hair settles sooner: its drag times this (to at most 1).
@export var wet_drag: float = 1.8
## Soaked hair still moves in a gust, but as a rope rather than a wisp: the
## wind's push times this.
@export_range(0.0, 1.0) var wet_wind: float = 0.7
@export_group("")

## How soaked the hair is, 0 dry to 1 drenched ([Soaking] sets it).
var soaked: float = 0.0

# The frame the springs swing in: it follows the character's travel but for
# the share [member momentum] leaves out, so the hair only feels that share.
var _frame: Node3D = null
var _last_at: Vector3 = Vector3.ZERO
var _placed: bool = false
var _time: float = 0.0
# How much of the wind reaches the hair: 1 out in it, 0 under a roof.
var _open: float = 1.0
# Each setting's own droop (its chain's gravity), which the wind is added to.
var _droop: PackedFloat32Array = PackedFloat32Array()
# Each setting's own stiffness and drag, dry.
var _spring: PackedFloat32Array = PackedFloat32Array()
var _drag: PackedFloat32Array = PackedFloat32Array()
# How soaked the springs were last set for.
var _set_for: float = 0.0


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
	_spring.resize(used.size())
	_drag.resize(used.size())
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
		_spring[s] = chain.stiffness
		_drag[s] = chain.drag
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


## Adds a ball the hair rests on, round [param bone]: [param offset] from it, in its own
## space, and [param radius] metres big.
func rest_on(bone: int, offset: Vector3, radius: float) -> void:
	if bone < 0 or radius <= 0.0:
		return
	var ball: SpringBoneCollisionSphere3D = SpringBoneCollisionSphere3D.new()
	add_child(ball)
	ball.bone = bone
	ball.position_offset = offset
	ball.radius = radius


## Puts the hair back at rest as the body now stands, as if it had always
## been there: after a jump to a pose or a place.
func settle() -> void:
	reset()
	_placed = false
	_open = 0.0 if sheltered() else 1.0
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton != null:
		_calm_the_shader(skeleton)


## Whether this character's hair is under a roof ([ShelterZone]) now.
func sheltered() -> bool:
	if not is_inside_tree():
		return false
	return ShelterZone.any_covers(get_tree(), _hair_point())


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
		# Put somewhere new, the hair is at once as in or out of the wind as
		# it now stands.
		_open = 0.0 if sheltered() else 1.0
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
	_open = move_toward(_open, 0.0 if sheltered() else 1.0, delta / SHELTER_SECONDS)
	_calm_the_shader(skeleton)
	if weather != null:
		blow = weather.direction3() * felt(weather.push()) * wind * _open
	blow *= lerpf(1.0, wet_wind, soaked)
	var weight: float = lerpf(1.0, wet_weight, soaked)
	if absf(soaked - _set_for) > 0.01 or (soaked == 0.0 and _set_for != 0.0):
		_set_for = soaked
		for s: int in mini(setting_count, _spring.size()):
			set_stiffness(s, _spring[s] * lerpf(1.0, wet_spring, soaked))
			set_drag(s, minf(1.0, _drag[s] * lerpf(1.0, wet_drag, soaked)))
	for s: int in mini(setting_count, _droop.size()):
		var push: Vector3 = Vector3.DOWN * _droop[s] * weight + blow * gust(_time, s, flutter)
		if push.is_zero_approx():
			set_gravity(s, 0.0)
			continue
		set_gravity_direction(s, push.normalized())
		set_gravity(s, push.length())


# The character shader stirs a twin's hair by itself, so it has to be told of the
# roof too: the third of each mesh's "surface" (the other two are [Soaking]'s).
func _calm_the_shader(skeleton: Skeleton3D) -> void:
	for child: Node in skeleton.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh == null:
			continue
		var was: Variant = mesh.get_instance_shader_parameter(&"surface")
		if was is Vector4:
			var surface: Vector4 = was
			if not is_equal_approx(surface.z, 1.0 - _open):
				surface.z = 1.0 - _open
				mesh.set_instance_shader_parameter(&"surface", surface)


# Where to ask whether the hair is under a roof: the skull, or a head's
# height above the feet.
func _hair_point() -> Vector3:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return global_position
	var skull: SpringBoneCollisionSphere3D = get_node_or_null(^"Skull") as SpringBoneCollisionSphere3D
	if skull != null and skull.bone >= 0 and skull.bone < skeleton.get_bone_count():
		return skeleton.global_transform * skeleton.get_bone_global_pose(skull.bone) \
				* skull.position_offset
	return skeleton.global_position + Vector3.UP * HAIR_HEIGHT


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
