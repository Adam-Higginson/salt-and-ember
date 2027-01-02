class_name Tideglass
extends Node3D
## The pivot stays on the ground. The glass disappears in place on contact.
signal collected

const PAINT: Shader = preload("res://shaders/tideglass.gdshader")
const SIZE: float = 0.65
const FLECKS: float = 0.39
const HOVER: float = 0.69
## Nearer the player than this it always minds them, in metres, seen or not.
const CLOSE: float = 3.0

@export var found_flag: StringName
## Also gone once this is set: the find it belongs to ([LooseCoins]) was taken whole.
@export var whole_flag: StringName
@export var player: Player3D

var _grounded: bool = false
var _time: float
var _elapsed: float = -1.0

@onready var _drop: Node3D = $Drop
@onready var _spark: MeshInstance3D = $Spark
@onready var _shadow: MeshInstance3D = $Shade


func _ready() -> void:
	_drop.scale = Vector3.ONE * SIZE
	for child: Node in _drop.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh == null:
			continue
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.name == &"Glass" or mesh.name == &"Brass":
			var paint: ShaderMaterial = ShaderMaterial.new()
			paint.shader = PAINT
			paint.set_shader_parameter(&"brass", mesh.name == &"Brass")
			mesh.material_override = paint
	_time = fposmod(global_position.x * 0.61 + global_position.z * 0.48, 6.0)
	Game.dialogue.restored.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_elapsed = -1.0
	visible = not found_flag.is_empty() and not is_found()
	set_physics_process(visible)
	_shadow.show()
	_drop.show()
	_float()


## Whether it has been pocketed.
func is_found() -> bool:
	return Game.dialogue.is_set(found_flag) \
			or (not whole_flag.is_empty() and Game.dialogue.is_set(whole_flag))


## Lifts its shadow off the ground while it's thrown about, and lays it again under
## wherever it has come to rest.
func lift_shadow(lifted: bool) -> void:
	_shadow.visible = not lifted
	_grounded = lifted


func _float() -> void:
	var swell: float = _time * TAU / 2.35
	var angle: float = _time * TAU / 3.0
	_drop.position = Vector3.UP * (HOVER + 0.038 * sin(swell))
	_drop.rotation = Vector3(0.06, angle - 0.20 * sin(angle * 2.0), 0.075 * sin(swell - 0.55))
	# One catch per revolution. Match the projected width as the lens turns.
	var phase: float = fposmod(_time, 3.0) / 0.43
	_spark.visible = phase < 1.0
	if _spark.visible:
		_spark.transform = _drop.transform
		_spark.set_instance_shader_parameter(&"phase", phase - 1.0)
	_shadow.scale = Vector3.ONE * SIZE * (1.0 - 0.05 * sin(swell))


func _physics_process(delta: float) -> void:
	if not _grounded:
		_fit_shadow()
		_grounded = true
	_time += delta
	if _elapsed >= 0.0:
		_elapsed += delta
		_spark.set_instance_shader_parameter(&"phase", minf(1.0, _elapsed / FLECKS))
		if _elapsed >= FLECKS:
			hide()
			set_physics_process(false)
		return
	# Off where nobody can see it, it needn't bob, and nobody is near enough to touch it (#1215).
	if InSight.share(self, global_position, 1.0) <= 0.0 and not _is_close_to_player():
		return
	_float()
	if player == null or not is_visible_in_tree():
		return
	var reef := player.get_parent() as ReefWaters
	var swimming: bool = reef != null and reef.swimmer != null and reef.swimmer.player == player \
			and reef.swimmer.is_swimming() and reef.swimmer.is_listening()
	if not player.controls_enabled and not swimming:
		return
	var body: CollisionShape3D = player.get_node("Shape") as CollisionShape3D
	var capsule: CapsuleShape3D = body.shape as CapsuleShape3D
	if body.disabled:
		return
	var offset: Vector3 = body.to_local(_drop.global_position)
	var reach: float = 0.13 * SIZE
	var origin: Vector3 = player.global_position + Vector3.UP * 0.86
	if swimming and body.shape is SphereShape3D:
		reach += (body.shape as SphereShape3D).radius
		origin = body.global_position
	elif capsule != null:
		var half_axis: float = capsule.height * 0.5 - capsule.radius
		offset.y -= clampf(offset.y, -half_axis, half_axis)
		reach += capsule.radius
	else:
		return
	if offset.length_squared() > reach * reach:
		return
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, _drop.global_position,
			player.collision_mask, [player.get_rid()])
	ray.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	_elapsed = 0.0
	_drop.hide()
	_shadow.hide()
	_spark.transform = _drop.transform
	_spark.set_instance_shader_parameter(&"phase", 0.0)
	_spark.show()
	Game.dialogue.set_flag(found_flag)
	Game.pockets.earn(1)
	collected.emit()


## A cove height sample can sit above or below the actual triangle.
func _fit_shadow() -> void:
	var offset: Vector3 = Vector3.UP * 0.32
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + offset, global_position - offset)
	if player != null:
		ray.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var normal: Vector3 = hit["normal"]
		var point: Vector3 = hit["position"]
		_shadow.global_position = point + normal * 0.02
		_shadow.global_basis = Basis(Quaternion(Vector3.UP, normal))


# The camera can be off elsewhere while somebody walks into it.
func _is_close_to_player() -> bool:
	return player != null \
			and player.global_position.distance_squared_to(global_position) < CLOSE * CLOSE
