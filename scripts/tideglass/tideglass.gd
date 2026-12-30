class_name Tideglass
extends Node3D
## The pivot stays on the ground. Only the visual travels to the pocket.
signal collected

const PAINT: Shader = preload("res://shaders/tideglass.gdshader")
const FLIGHT: float = 0.21
const RANGE: float = 1.22
const FLECKS: float = 0.39
const HOVER: float = 0.69

@export var found_flag: StringName
@export var player: Player3D

var _grounded: bool = false
var _time: float
var _flying: float = -1.0
var _start: Vector3
var _spin: float
var _surfaces: Array[MeshInstance3D] = []

@onready var _drop: Node3D = $Drop
@onready var _spark: MeshInstance3D = $Spark
@onready var _shadow: MeshInstance3D = $Shade


func _ready() -> void:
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
			_surfaces.append(mesh)
	_time = fposmod(global_position.x * 0.61 + global_position.z * 0.48, 6.0)
	Game.dialogue.restored.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_flying = -1.0
	visible = not found_flag.is_empty() and not Game.dialogue.is_set(found_flag)
	set_physics_process(visible)
	_shadow.show()
	_drop.show()
	_drop.scale = Vector3.ONE
	_flash(0.0)
	_float()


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
	_shadow.scale = Vector3.ONE * (1.0 - 0.05 * sin(swell))


func _physics_process(delta: float) -> void:
	if not _grounded:
		_fit_shadow()
		_grounded = true
	_time += delta
	if _flying >= 0.0:
		_flying += delta
		_spark.set_instance_shader_parameter(&"phase", minf(1.0, _flying / FLECKS))
		if _flying >= FLIGHT:
			_drop.hide()
			if _flying >= FLECKS:
				hide()
				set_physics_process(false)
			return
		var t: float = _flying / FLIGHT
		var hip: Vector3 = player.facing.cross(Vector3.UP) * 0.17
		var pocket: Vector3 = player.global_position + Vector3.UP * 0.76 + hip
		var pull: float = 1.0 - (1.0 - t) * (1.0 - t)
		var lift: float = 0.13 * sin(PI * minf(t / 0.8, 1.0))
		_drop.global_position = _start.lerp(pocket, pull) + Vector3.UP * lift
		_drop.rotation.y = _spin + t * 0.65 + t * t * 1.65
		_drop.scale = Vector3.ONE * (1.0 - 0.96 * smoothstep(0.70, 1.0, t))
		_flash(0.52 * sin(t * PI))
		return
	_float()
	if player == null or not player.controls_enabled:
		return
	if player.global_position.distance_squared_to(global_position) > RANGE * RANGE:
		return
	if absf(player.global_position.y - global_position.y) > 0.68:
		return
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			player.global_position + Vector3.UP * 0.86, _drop.global_position,
			player.collision_mask, [player.get_rid()])
	ray.hit_from_inside = true
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return
	# Commit the find before the first frame of flight, including a mid-flight save.
	_start = _drop.global_position
	_spin = _drop.rotation.y
	_flying = 0.0
	_shadow.hide()
	_spark.position = _drop.position
	_spark.set_instance_shader_parameter(&"phase", 0.0)
	_spark.show()
	Game.dialogue.set_flag(found_flag)
	Game.pockets.earn(1)
	collected.emit()


func _flash(amount: float) -> void:
	for surface: MeshInstance3D in _surfaces:
		surface.set_instance_shader_parameter(&"flash", amount)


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
