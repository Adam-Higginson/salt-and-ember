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
var _leading: bool = false
var _waiting: PackedVector3Array
var _route: PackedVector3Array
var _racing: bool = false
var _speed: float
var _space: float
var _home: Transform3D

@onready var _walk: HomeWalk = get_node_or_null(^"../../Walk") as HomeWalk
@onready var _glass: Find = get_node_or_null(
		^"../../LongWay/Hideout/Shelter/Spyglass") as Find
@onready var _ship: FarShip = get_node_or_null(^"../../FarWorld/Ships/ShipRight") as FarShip
@onready var _twin: Crewmate = $"../Twin"
@onready var _walker: GroundWalker = $"../Twin/Walker"
@onready var _animator: CrewAnimator = $"../Twin/Animator"


func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	if _glass == null or _ship == null:
		return
	_glass.inspect_first = _inspect
	Game.dialogue.restored.connect(_reset)
	if _walk != null:
		_walk.came_ashore.connect(_lead)
		if _walk.conversation != null:
			_walk.conversation.ended.connect(_left_cottage)
		Game.dialogue.restored.connect(_resume)


func _left_cottage(tree_id: StringName) -> void:
	if tree_id == &"out_of_nells" and Game.dialogue.is_set(&"home_journal_shared") \
			and Game.quests.is_active(&"home_sail") and not _racing:
		_meet_at_lookout()


func _meet_at_lookout() -> void:
	_home = ($"../Spots/CottageDoor" as Node3D).global_transform
	_walker.stop()
	_twin.directed = false
	_twin.set_present(true)
	_twin.global_transform = _home
	if not Game.dialogue.is_set(&"find_hideout_spyglass"):
		_twin.global_position = _waiting_spot()
		_twin.face_towards(_glass.global_position)
	_twin.reset_physics_interpolation()


func _resume() -> void:
	_lead.call_deferred()


# Use the path marks in the landscape, so moving a bend moves both walks.
func _trail() -> PackedVector3Array:
	var points: PackedVector3Array = []
	_append(points, ^"../../Island/Lines/Paths/JettyToSummit", 1, 6)
	# Continue up the stairs before doubling back across the cottage porch.
	# The direct line from the first landing meets a cliff below the garden.
	points.append_array(PackedVector3Array([Vector3(19.8, 10.1, 26.2),
			Vector3(23.7, 9.83, 28.65), Vector3(26.5, 9.83, 28.55)]))
	_append(points, ^"../../Island/Lines/Paths/Cottage2ToCottage4")
	_append(points, ^"../../Island/Lines/Paths/Cottage4ToSummit", 1, 6)
	_append(points, ^"../../Island/Lines/Paths/HiveWalk", 0, 1)
	if has_node(^"../../LongWay/LookoutWalk"):
		_append(points, ^"../../LongWay/LookoutWalk")
	else:
		# Older islands have no surfaced fork beyond the hives.
		points.append_array(PackedVector3Array([Vector3(26, 29.7, 88), Vector3(31, 29, 88.6),
				Vector3(37.6, 27.55, 86.8), Vector3(38, 27.7, 84.7), Vector3(40.6, 27.3, 82.5)]))
	return points


func _append(points: PackedVector3Array, path: NodePath, start: int = 0, end: int = -1) -> void:
	var line: Path3D = get_node_or_null(path) as Path3D
	if line == null or line.curve == null:
		return
	var count: int = line.curve.point_count
	for i: int in range(start, count if end < 0 else mini(count, end)):
		points.append(line.to_global(line.curve.get_point_position(i)))


func _lead() -> void:
	if Game.dialogue.is_set(&"home_journal_shared") and Game.quests.is_active(&"home_sail"):
		_meet_at_lookout()
		return
	if _walk.view_talk == HomeWalk.VIEW_TALK or _walk.view_talk == &"home_sails":
		return
	if _leading or _walk.player == null or _walk.phase != HomeWalk.Phase.ASHORE or _walk.is_holding() \
			or not Game.dialogue.is_set(&"home_first_watch") \
			or Game.dialogue.is_set(&"find_hideout_spyglass") \
			or not Game.quests.is_active(&"home_sail"):
		return
	var path: PackedVector3Array = _trail()
	if path.is_empty():
		return
	_player = _walk.player
	_home = ($"../Spots/CottageDoor" as Node3D).global_transform
	_speed = _walker.speed
	_space = _walker.personal_space
	_walker.stop()
	_animator.release_pose()
	_twin.directed = false
	_twin.set_present(true)
	# A skip can leave the sibling at any of the film's marks. On load,
	# pick up from the closest bend to the player.
	var nearest: int = 0
	for i: int in path.size():
		if path[i].distance_to(_player.global_position) < \
				path[nearest].distance_to(_player.global_position):
			nearest = i
	if nearest > 0 or _twin.global_position.distance_to(path[0]) > 2.0:
		_twin.global_position = path[nearest]
		_twin.reset_physics_interpolation()
	# Wait beside the entrance so the player can walk onto the deck.
	path[path.size() - 1] = _waiting_spot()
	_route = path
	_leading = true
	_walker.speed = 3.8
	_walker.personal_space = 0.0
	_walker.walk_via(path.slice(nearest))
	_animator.direct(&"Jog_Fwd", &"loop")
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if Game.dialogue.is_set(&"find_hideout_spyglass"):
		_stop_leading()
		_twin.global_transform = _home
		return
	var gap: float = _player.global_position.distance_to(_twin.global_position)
	var ahead: bool = gap >= 4.5 and _player_ahead()
	if _walker.is_walking and ((gap > 7.0 and not ahead) or not _player.controls_enabled):
		_waiting = _walker.remaining()
		_walker.stop()
		_animator.release_pose()
		_twin.face_towards(_player.global_position)
	elif not _waiting.is_empty() and (gap < 4.5 or ahead) and _player.controls_enabled:
		_walker.walk_via(_waiting)
		_waiting.clear()
		_animator.direct(&"Jog_Fwd", &"loop")
	elif not _walker.is_walking and _waiting.is_empty():
		_animator.release_pose()
		_twin.face_towards(_glass.global_position)
		set_physics_process(false)


# The walker flattens heights as it follows terrain. Use the original bends
# so someone on the stairs below a switchback cannot pull the guide uphill.
func _player_ahead() -> bool:
	var left: int = _walker.remaining().size() if _walker.is_walking else _waiting.size()
	var start: Vector3 = _twin.global_position
	for i: int in range(_route.size() - left, _route.size()):
		var end: Vector3 = _route[i]
		if not start.is_equal_approx(end):
			var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
					_player.global_position, start, end)
			if nearest.distance_to(_player.global_position) < 3.5:
				return true
		start = end
	return false


func _waiting_spot() -> Vector3:
	return Vector3(39.2, 27.4, 82.15)


func _stop_leading() -> void:
	_leading = false
	set_physics_process(false)
	_waiting.clear()
	_walker.stop()
	_animator.release_pose()
	_walker.speed = _speed
	_walker.personal_space = _space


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
	if Game.dialogue.is_set(&"home_first_watch") and (not Game.dialogue.is_set(&"home_island_map") \
			or not Game.quests.is_started(&"home_sail")) \
			and not Game.dialogue.is_set(&"home_notice"):
		return true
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
	if _leading:
		_stop_leading()
	elif not Game.dialogue.is_set(&"home_journal_shared"):
		_home = _twin.global_transform
	_twin.global_position = _waiting_spot()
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
	var route: PackedVector3Array = _trail()
	route.reverse()
	route.append(Vector3(39, 1.6, 17.8))
	route.append(_home.origin)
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
	if _leading:
		_stop_leading()
		_twin.global_transform = _home
	if _camera != null:
		_close()
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.ended.is_connected(_start_race):
		conversation.ended.disconnect(_start_race)
		_twin.global_transform = _home
	if _racing:
		_walker.stop()
		_twin.global_transform = _home
