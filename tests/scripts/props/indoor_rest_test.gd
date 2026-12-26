extends GameTestSuite
## Tests for IndoorRest: indoors, only what is drawn and out of sight stops, and
## everything goes on as before once you're out.

const HOUSE_AT: Vector3 = Vector3(0, 300, 0)

var _world: Node3D
var _room: Node3D
var _rest: IndoorRest
var _camera: Camera3D
var _bird: Node3D
var _bell: Node3D
var _rope: MeshInstance3D


func before_test() -> void:
	_world = Node3D.new()
	auto_free(_world)
	_room = Node3D.new()
	_room.position = HOUSE_AT
	_world.add_child(_room)
	_camera = Camera3D.new()
	# Like the cameras behind the windows.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_world.add_child(_camera)
	_bird = Node3D.new()
	_bird.add_child(_box())
	_world.add_child(_bird)
	_bell = Node3D.new()
	_bell.add_child(AudioStreamPlayer3D.new())
	_rope = _box()
	_bell.add_child(_rope)
	_world.add_child(_bell)
	_rest = IndoorRest.new()
	_rest.room = _room
	_rest.outdoors = [_bird, _bell]
	_world.add_child(_rest)
	add_child(_world)
	_camera.make_current()


func test_scenery_rests_while_you_are_indoors_and_wakes_outside() -> void:
	await _go_in()
	assert_bool(_bird.can_process()).is_false()
	await _go_out()
	assert_bool(_bird.can_process()).is_true()
	assert_int(_bird.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)


func test_a_sound_goes_on_while_what_is_beside_it_rests() -> void:
	await _go_in()
	assert_bool(_bell.can_process()).is_true()
	assert_bool(_bell.get_child(0).can_process()).is_true()
	assert_bool(_rope.can_process()).is_false()


func test_nothing_rests_while_the_house_is_hidden() -> void:
	_room.hide()
	await _go_in()
	assert_bool(_bird.can_process()).is_true()


func test_something_already_stopped_stays_stopped() -> void:
	_bird.process_mode = Node.PROCESS_MODE_DISABLED
	await _go_in()
	await _go_out()
	assert_int(_bird.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)


func test_something_in_the_house_does_not_rest() -> void:
	_bird.position = HOUSE_AT
	await _go_in()
	assert_bool(_bird.can_process()).is_true()


func test_those_brought_into_the_house_all_wake_at_once() -> void:
	# More than are looked at in the two frames, so taking turns isn't enough.
	var flock: Array[Node3D] = []
	for bird: int in IndoorRest.LOOKS_PER_FRAME * 4:
		var one: Node3D = Node3D.new()
		one.add_child(_box())
		_world.add_child(one)
		flock.append(one)
	_rest.outdoors = flock
	_camera.position = HOUSE_AT + Vector3(0, 1.5, 0)
	await _frames()
	await _frames()
	for bird: Node3D in flock:
		assert_bool(bird.can_process()).is_false()
		bird.position = HOUSE_AT
	await get_tree().process_frame
	await get_tree().process_frame
	for bird: Node3D in flock:
		assert_bool(bird.can_process()).is_true()


func test_only_what_a_window_shows_counts_as_seen() -> void:
	_camera.position = Vector3(0, 0, 5)
	assert_bool(_rest.seen_from(_bird, [_camera])).is_true()
	_camera.rotation.y = PI
	assert_bool(_rest.seen_from(_bird, [_camera])).is_false()
	assert_bool(_rest.seen_from(_bird, [])).is_false()


func test_swinging_things_in_the_house_cast_no_shadow() -> void:
	var room: Node3D = Node3D.new()
	var net: Swinging = Swinging.new()
	var cord: MeshInstance3D = _box()
	var table: MeshInstance3D = _box()
	net.add_child(cord)
	room.add_child(net)
	room.add_child(table)
	var rest: IndoorRest = IndoorRest.new()
	rest.room = room
	room.add_child(rest)
	_world.add_child(room)
	assert_int(cord.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_int(table.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func _box() -> MeshInstance3D:
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	return box


func _go_in() -> void:
	_camera.position = HOUSE_AT + Vector3(0, 1.5, 0)
	await _frames()


func _go_out() -> void:
	_camera.position = Vector3(0, 1.5, 20)
	await _frames()


func _frames() -> void:
	for frame: int in 5:
		await get_tree().process_frame


# Stands for a ship: something that is somewhere else the longer it is left.
class Drifter:
	extends Node3D
	var caught_up: float = 0.0

	func catch_up(seconds: float) -> void:
		caught_up += seconds


func test_scenery_of_a_listed_kind_rests_and_is_told_how_long() -> void:
	var drifter: Drifter = Drifter.new()
	drifter.add_child(_box())
	_world.add_child(drifter)
	_rest.scenery = [Drifter]
	await _go_in()
	assert_bool(drifter.can_process()).is_false()
	await await_millis(200)
	# Moved on while still asleep, or it could never drift into a window's view.
	assert_float(drifter.caught_up).is_greater(0.0)
	assert_bool(drifter.can_process()).is_false()
	await _go_out()
	assert_bool(drifter.can_process()).is_true()
	assert_float(drifter.caught_up).is_greater(0.0)


func test_listed_scenery_goes_on_while_a_cutscene_has_the_controls() -> void:
	var drifter: Drifter = Drifter.new()
	drifter.add_child(_box())
	_world.add_child(drifter)
	var player: Player3D = auto_free(Player3D.new())
	player.add_to_group(Player3D.GROUP)
	player.controls_enabled = false
	# Only its say on the controls is wanted, not its moving about.
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_world.add_child(player)
	_rest.scenery = [Drifter]
	await _go_in()
	assert_bool(drifter.can_process()).is_true()
	assert_bool(_bird.can_process()).is_false()


# A window that is always being looked through, by a camera that stays where it is.
class Pane:
	extends PortalWindow
	var eye: Camera3D

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func drawing() -> bool:
		return true

	func view_camera() -> Camera3D:
		return eye


# Sails across, fast, only when told how long it was stopped.
class Sailer:
	extends Node3D

	func catch_up(seconds: float) -> void:
		position.x = minf(position.x + seconds * 200.0, 0.0)


func test_what_drifts_into_a_window_wakes_without_you_turning() -> void:
	var pane: Pane = Pane.new()
	pane.eye = Camera3D.new()
	pane.eye.position = Vector3(0, 0, 5)
	_world.add_child(pane.eye)
	_room.add_child(pane)
	_camera.make_current()
	var sailer: Sailer = Sailer.new()
	sailer.add_child(_box())
	sailer.position = Vector3(-60, 0, 0)
	_world.add_child(sailer)
	_rest.outdoors = [sailer]
	await _go_in()
	assert_bool(sailer.can_process()).is_false()
	await await_millis(600)
	assert_bool(sailer.can_process()).is_true()

