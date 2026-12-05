extends GameTestSuite
## The changes Direct makes to a location: what each does, and that undo puts
## it all back (the editor performs the same [SceneChange] through its own
## history).

var _history: UndoRedo
var _room: Node3D


func before_test() -> void:
	_history = UndoRedo.new()
	_room = auto_free(Node3D.new())
	_room.name = "Room"
	add_child(_room)


func after_test() -> void:
	_history.free()


func test_a_typed_title_becomes_a_name_a_script_can_use() -> void:
	assert_str(StageEdits.node_name("Low and wide!")).is_equal("LowAndWide")
	assert_str(StageEdits.node_name("the twin's face")).is_equal("TheTwinSFace")
	assert_str(StageEdits.node_name("  ")).is_equal("")


func test_names_that_wont_do_say_why() -> void:
	var shots: StringName = WorkspaceThing.SHOTS_GROUP

	assert_str(StageEdits.title_problem(_room, "?!", shots)).contains("letter")
	assert_str(StageEdits.title_problem(_room, "2 up", shots)).contains("letter")
	assert_str(StageEdits.title_problem(_room, "Free", shots)).contains("already uses")
	_do(StageEdits.new_shot(_room, "Low and wide", Transform3D.IDENTITY, 50.0))
	assert_str(StageEdits.title_problem(_room, "low and wide!", shots)).contains("already")
	assert_str(StageEdits.title_problem(_room, "High", shots)).is_empty()


func test_a_new_shot_is_a_camera_in_the_shots_group_and_undoes_away() -> void:
	var view: Transform3D = Transform3D(Basis.looking_at(Vector3(1, 0, -1)), Vector3(2, 1.5, 3))
	var change: SceneChange = StageEdits.new_shot(_room, "Low and wide", view, 55.0)

	_do(change)

	var shot: Camera3D = _room.get_node("Shots/LowAndWide") as Camera3D
	assert_object(shot).is_not_null()
	assert_object(shot).is_same(change.added)
	assert_bool(shot.is_in_group(WorkspaceThing.SHOTS_GROUP)).is_true()
	assert_float(shot.fov).is_equal_approx(55.0, 0.001)
	assert_vector(shot.global_position).is_equal_approx(view.origin, Vector3.ONE * 0.001)
	assert_object(shot.owner).is_same(_room)
	assert_str(str(shot.get_meta(WorkspaceThing.TITLE_META))).is_equal("Low and wide")
	_history.undo()
	assert_bool(_room.has_node("Shots")).is_false()
	_history.redo()
	assert_bool(_room.has_node("Shots/LowAndWide")).is_true()


func test_a_second_shot_shares_the_shots_folder() -> void:
	_do(StageEdits.new_shot(_room, "One", Transform3D.IDENTITY, 50.0))
	_do(StageEdits.new_shot(_room, "Two", Transform3D.IDENTITY, 50.0))

	assert_int(_room.get_node("Shots").get_child_count()).is_equal(2)
	_history.undo()
	assert_int(_room.get_node("Shots").get_child_count()).is_equal(1)


func test_set_to_view_moves_the_shot_keeping_its_lens_and_undoes() -> void:
	var parent: Node3D = Node3D.new()
	parent.position = Vector3(10, 0, 0)
	_room.add_child(parent)
	var shot: Camera3D = Camera3D.new()
	shot.fov = 33.0
	parent.add_child(shot)
	var before: Transform3D = shot.transform
	var view: Transform3D = Transform3D(Basis(Vector3.UP, 1.0), Vector3(1, 2, 3))

	_do(StageEdits.set_to_view(shot, view, "Close"))

	assert_vector(shot.global_position).is_equal_approx(view.origin, Vector3.ONE * 0.001)
	assert_vector(-shot.global_basis.z).is_equal_approx(-view.basis.z, Vector3.ONE * 0.001)
	assert_float(shot.fov).is_equal(33.0)
	_history.undo()
	assert_bool(shot.transform.is_equal_approx(before)).is_true()


func test_set_to_view_gives_a_camera_the_width_asked_for_and_undoes() -> void:
	var shot: Camera3D = Camera3D.new()
	shot.fov = 60.0
	shot.keep_aspect = Camera3D.KEEP_WIDTH
	_room.add_child(shot)

	_do(StageEdits.set_to_view(shot, Transform3D.IDENTITY, "Close", 29.5))

	assert_float(shot.fov).is_equal_approx(29.5, 0.001)
	assert_int(shot.keep_aspect).is_equal(Camera3D.KEEP_HEIGHT)
	_history.undo()
	assert_float(shot.fov).is_equal_approx(60.0, 0.001)
	assert_int(shot.keep_aspect).is_equal(Camera3D.KEEP_WIDTH)


func test_a_mark_goes_where_the_view_meets_the_floor_facing_you() -> void:
	var view: Transform3D = Transform3D(Basis.looking_at(Vector3(0, -1, -1)), Vector3(0, 2, 4))

	var at: Transform3D = StageEdits.mark_placement(view, null)

	assert_vector(at.origin).is_equal_approx(Vector3(0, 0, 2), Vector3.ONE * 0.001)
	# A mark faces along -Z: back towards you.
	assert_vector(-at.basis.z).is_equal_approx(Vector3(0, 0, 1), Vector3.ONE * 0.001)


func test_a_mark_goes_on_what_the_view_meets() -> void:
	var view: Transform3D = Transform3D(Basis.looking_at(Vector3(0, 0, -1)), Vector3(0, 1, 4))

	var at: Transform3D = StageEdits.mark_placement(view, Vector3(0, 0.5, 1))

	assert_vector(at.origin).is_equal_approx(Vector3(0, 0.5, 1), Vector3.ONE * 0.001)


func test_go_there_looks_at_the_mark_from_in_front() -> void:
	var mark: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1, 0, 1))

	var view: Transform3D = StageEdits.mark_view(mark)

	assert_vector(view.origin).is_equal_approx(
			Vector3(1, StageEdits.VIEW_HEIGHT, 1 - StageEdits.VIEW_DISTANCE), Vector3.ONE * 0.001)
	var to_mark: Vector3 = (mark.origin + Vector3.UP * StageEdits.VIEW_AIM - view.origin)
	assert_vector(-view.basis.z).is_equal_approx(to_mark.normalized(), Vector3.ONE * 0.001)


func test_someone_stands_on_a_mark_as_a_script_would_put_them() -> void:
	var person: Node3D = Node3D.new()
	person.position = Vector3(5, 0, 5)
	_room.add_child(person)
	var mark: Marker3D = Marker3D.new()
	mark.position = Vector3(1, 0, 2)
	mark.rotation.y = 1.5
	_room.add_child(mark)

	_do(StageEdits.put_at_mark(person, mark, "Your twin", "By the window"))

	assert_vector(person.position).is_equal_approx(mark.position, Vector3.ONE * 0.001)
	assert_float(person.rotation.y).is_equal_approx(1.5, 0.001)
	assert_str(_history.get_current_action_name()).is_equal("Put your twin at by the window")
	_history.undo()
	assert_vector(person.position).is_equal_approx(Vector3(5, 0, 5), Vector3.ONE * 0.001)


func test_you_are_moved_to_a_mark_without_turning_your_body() -> void:
	var player: Player3D = new_player_3d_on_floor()
	add_child(player.get_parent())
	var mark: Marker3D = Marker3D.new()
	mark.position = Vector3(1, 0, 2)
	mark.rotation.y = 1.5
	player.get_parent().add_child(mark)
	var before: Vector3 = player.position

	_do(StageEdits.put_at_mark(player, mark, "You", "By the window"))

	# Walking turns the model by the world's own angles: a turned body would
	# have you facing wrongly for the rest of the game.
	assert_vector(player.position).is_equal_approx(mark.position, Vector3.ONE * 0.001)
	assert_bool(player.basis.is_equal_approx(Basis.IDENTITY)).is_true()
	_history.undo()
	assert_vector(player.position).is_equal_approx(before, Vector3.ONE * 0.001)


func test_the_lantern_and_people_inside_other_scenes_arent_moved() -> void:
	var lantern: Node3D = Node3D.new()
	lantern.set_script(load("res://scripts/companion/lantern_spirit.gd"))
	auto_free(lantern)
	var inner: Node3D = Node3D.new()
	_room.add_child(inner)

	assert_str(StageEdits.move_problem(lantern, _room)).contains("follows you")
	# Not owned by the location: part of something put in it.
	assert_str(StageEdits.move_problem(inner, _room)).contains("another scene")
	inner.owner = _room
	assert_str(StageEdits.move_problem(inner, _room)).is_empty()


func test_a_new_move_pushes_in_on_a_shot_in_the_location_s_own_timeline() -> void:
	var shot: Camera3D = Camera3D.new()
	shot.name = "Close"
	shot.position = Vector3(0, 1, 3)
	_room.add_child(shot)
	shot.owner = _room

	_do(StageEdits.new_move(_room, "Slow push-in", shot))

	var player: AnimationPlayer = _room.get_node("Moves") as AnimationPlayer
	assert_bool(player.is_in_group(WorkspaceThing.CLIPS_GROUP)).is_true()
	var move: Animation = player.get_animation(&"slow_push_in")
	assert_float(move.length).is_equal(StageEdits.MOVE_SECONDS)
	assert_str(String(move.track_get_path(0))).is_equal("Close:position")
	var end: Vector3 = move.value_track_interpolate(0, StageEdits.MOVE_SECONDS)
	assert_vector(end).is_equal_approx(Vector3(0, 1, 2), Vector3.ONE * 0.001)
	_history.undo()
	assert_bool(_room.has_node("Moves")).is_false()


func test_a_second_move_joins_the_first_s_library_and_undoes_alone() -> void:
	_do(StageEdits.new_move(_room, "One"))
	_do(StageEdits.new_move(_room, "Two"))
	var player: AnimationPlayer = _room.get_node("Moves") as AnimationPlayer

	assert_array(Array(player.get_animation_list())).contains_exactly_in_any_order(["one", "two"])
	assert_str(StageEdits.move_title_problem(_room, "two")).contains("already")
	_history.undo()
	assert_array(Array(player.get_animation_list())).contains_exactly(["one"])


func test_the_story_s_shared_library_is_never_added_to() -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.add_to_group(WorkspaceThing.CLIPS_GROUP)
	_room.add_child(player)
	player.owner = _room
	var shared: AnimationLibrary = AnimationLibrary.new()
	shared.resource_path = "res://scenes/story/clips.tscn" + StageEdits.SHARED_LIBRARY
	player.add_animation_library(&"", shared)

	assert_object(StageEdits.own_clip_player(_room)).is_null()


func _do(change: SceneChange) -> void:
	change.apply_to(_history)
