class_name Thrower
extends Node3D
## Lets the player throw the food they're holding (#873). Hold Use to throw
## further; dots and a ring on the sand show where it will go.

const NEAR: float = 2.5
const FAR: float = 13.0
const FULL_SECONDS: float = 0.9
const DOTS: int = 12

@export var player: Player3D

var _aiming: bool = false
var _held: float = 0.0
var _ring: MeshInstance3D = null
var _dots: Array[MeshInstance3D] = []

@onready var _detector: InteractionDetector3D = \
		player.get_node("InteractionDetector") as InteractionDetector3D


func _ready() -> void:
	_detector.describe_miss = _prompt
	_ring = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.6
	ring.outer_radius = 0.72
	_ring.mesh = ring
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color("ffe08a")
	_ring.material_override = look
	_ring.hide()
	add_child(_ring)
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	for i: int in DOTS:
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = ball
		dot.material_override = look
		dot.hide()
		add_child(dot)
		_dots.append(dot)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("use_tool") and _aiming:
		get_viewport().set_input_as_handled()
		throw()
	elif event.is_action_pressed("use_tool") and can_throw() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		_aiming = true
		_held = 0.0


func _process(delta: float) -> void:
	if _aiming and not can_throw():
		_aiming = false
	_ring.visible = _aiming
	for dot: MeshInstance3D in _dots:
		dot.visible = _aiming
	if not _aiming:
		return
	_held += delta
	var to: Vector3 = target()
	_ring.global_position = to + Vector3.UP * 0.05
	var speed: Vector3 = ThrownFood.speed_to(_hand(), to)
	var seconds: float = ThrownFood.seconds_to(_hand(), to)
	for i: int in DOTS:
		var at: float = seconds * (i + 1) / (DOTS + 1)
		_dots[i].global_position = _hand() + speed * at \
				+ Vector3.DOWN * ThrownFood.GRAVITY * at * at * 0.5
	player.face_towards(target())


## Whether there's food in hand and nothing in front that wants it more.
func can_throw() -> bool:
	var held: ItemInstance = player.toolbar.top()
	if held == null or held.is_vessel() or not player.controls_enabled:
		return false
	return not is_instance_valid(_detector.focused) \
			or _detector.focused.use_prompt(player).is_empty()


## Where it will come down.
func target() -> Vector3:
	var reach: float = lerpf(NEAR, FAR, clampf(_held / FULL_SECONDS, 0.0, 1.0))
	var away: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, player.camera_rig.view_yaw)
	if is_instance_valid(player.lock_target):
		away = (player.lock_target.global_position - player.global_position) \
				.slide(Vector3.UP).normalized()
	var to: Vector3 = player.global_position + away * reach
	to.y = 0.0
	return to


func throw() -> ThrownFood:
	_aiming = false
	if not can_throw():
		return null
	var speed: Vector3 = ThrownFood.speed_to(_hand(), target())
	return ThrownFood.throw(player.get_parent(), _hand(), speed, player.toolbar.take_top())


func _hand() -> Vector3:
	return player.global_position + Vector3.UP * 1.3


func _prompt(_player: Player3D) -> String:
	if not can_throw():
		return ""
	return "Throw %s (hold for further)" % player.toolbar.top().item.display_name
