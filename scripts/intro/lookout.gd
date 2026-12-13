extends Node
## The twins' first sight of the Returners. Only finding the flag is permanent.
## The downhill dash can be ignored or overtaken without affecting Nell's letter.

const Lens = preload("res://scripts/intro/spyglass_lens.gd")
const HOLD_SECONDS: float = 0.55
const RADIUS: float = 0.09

var _camera: Camera3D
var _previous: Camera3D
var _player: Player3D
var _lens: Lens
var _offset: Vector2
var _steady: float
var _racing: bool = false
var _speed: float
var _space: float
var _home: Transform3D

@onready var _glass: Find = get_node_or_null(
		^"../../LongWay/Hideout/Shelter/Spyglass") as Find
@onready var _ship: FarShip = get_node_or_null(^"../../FarWorld/Ships/ShipRight") as FarShip
@onready var _twin: Crewmate = $"../Twin"
@onready var _walker: GroundWalker = $"../Twin/Walker"
@onready var _animator: CrewAnimator = $"../Twin/Animator"


func _ready() -> void:
	set_process(false)
	set_process_input(false)
	if _glass == null or _ship == null:
		return
	_glass.inspect_first = _inspect
	Game.dialogue.restored.connect(_reset)


func _exit_tree() -> void:
	if _camera != null and is_instance_valid(_player):
		_player.controls_enabled = true


func _input(event: InputEvent) -> void:
	# Marked first, so the same press doesn't open the inventory once you can
	# move again.
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		_close()
	elif event.is_action_pressed(&"interact"):
		_offset = Vector2.ZERO
	elif event is InputEventMouseMotion:
		_shift((event as InputEventMouseMotion).relative * 0.0015)


func _process(delta: float) -> void:
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_shift(move * delta * 0.42)
	_aim()
	_steady = _steady + delta if _offset.length() <= RADIUS else 0.0
	_lens.focus = _steady / HOLD_SECONDS
	if _steady >= HOLD_SECONDS:
		_confirm()


func _inspect(player: Player3D) -> bool:
	if not Game.dialogue.is_set(&"home_first_watch") or Game.dialogue.is_set(&"home_notice"):
		return false
	if _camera != null:
		return true
	_previous = get_viewport().get_camera_3d()
	if _previous == null or not _ship.has_node(^"Body/Pennant"):
		return false
	_player = player
	player.controls_enabled = false
	_camera = Camera3D.new()
	_camera.fov = 14.0
	add_child(_camera)
	_offset = Vector2(0.14, 0.15)
	_steady = 0.0
	_aim()
	_camera.make_current()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 35
	_camera.add_child(layer)
	_lens = Lens.new()
	layer.add_child(_lens)
	set_process_input(true)
	set_process(true)
	return true


func _shift(amount: Vector2) -> void:
	_offset = (_offset + amount).limit_length(0.33)


func _aim() -> void:
	# Frame the live pennant broadside, even as the ship changes course.
	var mast: Node3D = _ship.get_node(^"Body/Pennant") as Node3D
	var cloth: MeshInstance3D = mast as MeshInstance3D
	if cloth == null:
		cloth = mast.get_node(^"Cloth") as MeshInstance3D
	var target: Vector3 = cloth.to_global(cloth.get_aabb().get_center())
	var right: Vector3 = -_ship.global_basis.z.normalized()
	var distance: float = _ship.hull_length * 2.75
	_camera.global_position = target + _ship.global_basis.x.normalized() * distance
	_camera.look_at(target + (right * _offset.x - Vector3.UP * _offset.y) * distance
			* 2.0 * tan(deg_to_rad(_camera.fov * 0.5)))


func _close() -> void:
	set_process(false)
	set_process_input(false)
	if is_instance_valid(_previous):
		_previous.make_current()
	_camera.queue_free()
	_camera = null
	_player.controls_enabled = true


func _confirm() -> void:
	_close()
	_home = _twin.global_transform
	_twin.global_position = Vector3(40.9, 26.5, 76.6)
	_twin.reset_physics_interpolation()
	_twin.face_towards(_player.global_position)
	_glass.complete(_player, &"pennant")
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.is_active():
		conversation.ended.connect(_start_race, CONNECT_ONE_SHOT)
	else:
		_start_race(&"look")


func _start_race(_talk: StringName) -> void:
	_twin.rest()
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.speed = 4.2
	_walker.personal_space = 0.0
	_racing = true
	# Follow the east lip and the bends past Ada's porch and the garden.
	var route: PackedVector3Array = PackedVector3Array([
		Vector3(39, 25, 71), Vector3(45.6, 19.5, 69.6), Vector3(46.5, 19.5, 66.6),
		Vector3(44.5, 17.6, 62.5), Vector3(41.2, 16.42, 58.75), Vector3(39.8, 16.4, 53.6),
		Vector3(35.8, 15.58, 53.3), Vector3(34.2, 13, 45), Vector3(30, 10.6, 36.7),
		Vector3(28.4, 9.8, 31.4), Vector3(28.3, 5.5, 26.7), Vector3(31.7, 3.5, 22.5),
		Vector3(35.3, 1.6, 16.5), Vector3(39, 1.6, 17.8), _home.origin,
	])
	_walker.walk_ended.connect(_finish, CONNECT_ONE_SHOT)
	_walker.walk_via(route, -_home.basis.z)
	_animator.direct(&"Jog_Fwd", &"loop")


func _finish() -> void:
	_racing = false
	_walker.speed = _speed
	_walker.personal_space = _space
	_animator.release_pose()
	if _twin.global_position.distance_to(_player.global_position) < 9.0 and not Game.dialogue.is_set(&"home_notice"):
		_twin.head.say("You took the short way!")


func _reset() -> void:
	if _camera != null:
		_close()
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.ended.is_connected(_start_race):
		conversation.ended.disconnect(_start_race)
		_twin.global_transform = _home
	if _racing:
		_walker.stop()
		_twin.global_transform = _home
