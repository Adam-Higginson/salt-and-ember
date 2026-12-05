extends GameTestSuite
## Where a shot is part way through a move, for the monitor to scrub.

var _room: Node3D
var _shot: Camera3D
var _player: AnimationPlayer


func before_test() -> void:
	_room = auto_free(Node3D.new())
	add_child(_room)
	_shot = Camera3D.new()
	_shot.name = "Close"
	_shot.fov = 50.0
	_shot.position = Vector3(0, 1, 4)
	_room.add_child(_shot)
	_player = AnimationPlayer.new()
	_player.add_to_group(WorkspaceThing.CLIPS_GROUP)
	_room.add_child(_player)
	var library: AnimationLibrary = AnimationLibrary.new()
	var push: Animation = Animation.new()
	push.length = 2.0
	var track: int = push.add_track(Animation.TYPE_VALUE)
	push.track_set_path(track, ^"Close:position")
	push.track_insert_key(track, 0.0, Vector3(0, 1, 4))
	push.track_insert_key(track, 2.0, Vector3(0, 1, 2))
	var zoom: int = push.add_track(Animation.TYPE_VALUE)
	push.track_set_path(zoom, ^"Close:fov")
	push.track_insert_key(zoom, 0.0, 50.0)
	push.track_insert_key(zoom, 2.0, 40.0)
	library.add_animation(&"push", push)
	var other: Animation = Animation.new()
	other.add_track(Animation.TYPE_VALUE)
	other.track_set_path(0, ^"Elsewhere:position")
	library.add_animation(&"other", other)
	_player.add_animation_library(&"", library)


func test_only_the_moves_that_move_the_shot_are_listed() -> void:
	var moves: Array[ShotMotion.Moving] = ShotMotion.moves_of(_room, _shot)

	assert_array(moves).has_size(1)
	assert_str(String(moves[0].animation)).is_equal("push")
	assert_float(moves[0].length).is_equal(2.0)


func test_the_pose_half_way_is_half_way_and_the_scene_is_untouched() -> void:
	var pose: ShotPose = ShotMotion.pose_at(_shot, _player, &"push", 1.0)

	assert_vector(pose.transform.origin).is_equal_approx(Vector3(0, 1, 3), Vector3.ONE * 0.001)
	assert_float(pose.fov).is_equal_approx(45.0, 0.001)
	assert_vector(_shot.position).is_equal(Vector3(0, 1, 4))
	assert_float(_shot.fov).is_equal(50.0)


func test_past_the_end_holds_the_end() -> void:
	var pose: ShotPose = ShotMotion.pose_at(_shot, _player, &"push", 9.0)

	assert_vector(pose.transform.origin).is_equal_approx(Vector3(0, 1, 2), Vector3.ONE * 0.001)


func test_a_move_that_doesnt_touch_the_shot_leaves_its_pose() -> void:
	var pose: ShotPose = ShotMotion.pose_at(_shot, _player, &"other", 0.5)

	assert_vector(pose.transform.origin).is_equal_approx(Vector3(0, 1, 4), Vector3.ONE * 0.001)


func test_a_track_switched_off_moves_nothing() -> void:
	var push: Animation = _player.get_animation(&"push")
	push.track_set_enabled(0, false)

	var pose: ShotPose = ShotMotion.pose_at(_shot, _player, &"push", 1.0)

	assert_vector(pose.transform.origin).is_equal_approx(Vector3(0, 1, 4), Vector3.ONE * 0.001)
	assert_float(pose.fov).is_equal_approx(45.0, 0.001)
	push.track_set_enabled(1, false)
	assert_array(ShotMotion.moves_of(_room, _shot)).is_empty()


func test_a_width_lens_s_zoom_is_seen_as_the_game_sees_it() -> void:
	_shot.keep_aspect = Camera3D.KEEP_WIDTH

	var pose: ShotPose = ShotMotion.pose_at(_shot, _player, &"push", 1.0)

	var upright: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(45.0) / 2.0) * 9.0 / 16.0))
	assert_float(pose.fov).is_equal_approx(upright, 0.001)
