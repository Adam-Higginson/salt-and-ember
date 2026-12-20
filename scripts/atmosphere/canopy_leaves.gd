class_name CanopyLeaves
extends MultiMeshInstance3D
## A pocket of falling leaves. Each fall follows the island wind until it
## touches the ground. In the lee of the trees only the flutter remains.

const LEAF: Mesh = preload("res://assets/placeholder/shrine_wood/copper_leaf.res")
const RANGE: float = 30.0

@export_range(1, 32) var count: int = 7
@export var radius: float = 2.6
@export var drop: float = 4.5
@export_range(0.0, 1.0) var exposure: float = 0.25
@export var seed_value: int = 0

var _leaves: Array[Fall] = []
var _ground: Terrain3D


class Fall:
	var start: Vector3
	var drift: Vector3
	var phase: float
	var age: float
	var duration: float
	var size: float

	## Drift only during the airborne part of this step, even at low frame rates.
	func advance(delta: float, breeze: Vector3) -> void:
		var cycle: float = duration + 2.5
		age += delta
		if age >= cycle:
			age = fmod(age, cycle)
			drift = Vector3.ZERO
			delta = age
		var airborne: float = clampf(duration - (age - delta), 0.0, delta)
		drift += breeze * airborne


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	_ground = GroundSnap.terrain_in(get_tree())
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = LEAF
	multimesh.instance_count = count
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	for i: int in count:
		var leaf: Fall = Fall.new()
		var bearing: Vector2 = Vector2.from_angle(random.randf() * TAU)
		var offset: Vector2 = bearing * radius * sqrt(random.randf())
		leaf.start = global_position + Vector3(offset.x, 0, offset.y)
		leaf.start.y = _height(leaf.start) + drop * random.randf_range(0.8, 1.2)
		leaf.phase = random.randf() * TAU
		leaf.duration = random.randf_range(4.7, 7.3)
		leaf.age = random.randf() * (leaf.duration + 2.0)
		leaf.size = random.randf_range(0.15, 0.26)
		_leaves.append(leaf)
		multimesh.set_instance_color(i, Color.WHITE.lerp(Color(0.65, 0.94, 0.5), random.randf()))
	visible = false


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var near: bool = camera != null and camera.global_position.distance_to(global_position) < RANGE
	if visible != near:
		visible = near
	if not near:
		return
	var breeze: Vector3 = WindModel.shared.direction3() * WindModel.shared.push() * exposure * 0.55
	var inverse: Transform3D = global_transform.affine_inverse()
	for i: int in _leaves.size():
		var leaf: Fall = _leaves[i]
		leaf.advance(delta, breeze)
		var u: float = minf(leaf.age / leaf.duration, 1.0)
		var turn: float = leaf.phase + u * TAU * 2.0
		var sway: Vector3 = Vector3(sin(turn), 0, cos(turn * 1.5)) * 0.44
		var at: Vector3 = leaf.start + leaf.drift + sway
		var floor_y: float = _height(at) + 0.023
		at.y = lerpf(leaf.start.y, floor_y, u) + 0.08 * sin(turn * 2.0) * (1.0 - u)
		var tilt: float = 1.0 - smoothstep(0.88, 1.0, u)
		var spin: Basis = Basis.from_euler(Vector3(tilt * 0.62 * cos(turn),
				turn * 0.8, tilt * 1.25 * sin(turn * 1.5)))
		var size: float = leaf.size * smoothstep(0.0, 0.12, u) \
				* (1.0 - smoothstep(0.7, 2.3, leaf.age - leaf.duration))
		multimesh.set_instance_transform(i, inverse * Transform3D(spin.scaled(
				Vector3.ONE * maxf(size, 0.0001)), at))


func _height(at: Vector3) -> float:
	if not is_instance_valid(_ground):
		return global_position.y
	return GroundSnap.height_or_sea(_ground, at.x, at.z)
