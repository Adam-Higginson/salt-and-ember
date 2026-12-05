extends GameTestSuite
## What Direct does to the open location, with a stand-in for the editor.

const PATH: String = "res://scenes/direct_room.tscn"

var _editor: SeFakeEditor
var _services: SeServices
var _director: SeDirector
var _room: Node3D
var _said: Array[String] = []


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_said = []
	_services.status_message.connect(
			func(text: String, _bad: bool) -> void: _said.append(text))
	_room = _build_room()
	_editor.root = _room
	_editor.root_path = PATH
	_editor.camera = auto_free(Camera3D.new())
	add_child(_editor.camera)
	_editor.camera.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 2, 6))
	_editor.camera.fov = 70.0
	var preview: PerformancePreview = auto_free(PerformancePreview.new())
	add_child(preview)
	_director = SeDirector.new(_services, preview)
	_services.location_opened(PATH)


func after_test() -> void:
	_services.shutdown()
	# Frees what undone changes still hold.
	_editor.history.clear_history()


func test_a_new_shot_comes_from_your_view_is_selected_and_undoes() -> void:
	_editor.size_of_view = Vector2(1000, 1000)

	var made: Node3D = _director.new_shot("From above")

	assert_object(made).is_not_null()
	assert_object(_editor.selected).is_same(made)
	assert_vector(made.global_position).is_equal_approx(Vector3(0, 2, 6), Vector3.ONE * 0.001)
	# The shot holds what the game's frame held in your square view.
	assert_float((made as Camera3D).fov).is_equal_approx(
			GameFrame.fov_in_frame(70.0, Vector2(1000, 1000)), 0.001)
	assert_str(_said.back()).contains("From above")
	_editor.history.undo()
	assert_bool(_room.has_node("Shots/FromAbove")).is_false()


func test_a_name_that_wont_do_adds_nothing() -> void:
	assert_object(_director.new_shot("free")).is_null()

	assert_bool(_editor.history.has_undo()).is_false()


func test_set_to_my_view_needs_a_shot_then_moves_it() -> void:
	_editor.size_of_view = Vector2(1000, 1000)
	assert_bool(_director.set_to_view()).is_false()
	_choose("Shots/Wide")

	assert_bool(_director.set_to_view()).is_true()

	var shot: Camera3D = _room.get_node("Shots/Wide") as Camera3D
	assert_vector(shot.global_position).is_equal_approx(Vector3(0, 2, 6), Vector3.ONE * 0.001)
	# And holds what the game's frame held in your square view.
	assert_float(shot.fov).is_equal_approx(
			GameFrame.fov_in_frame(70.0, Vector2(1000, 1000)), 0.001)
	_editor.history.undo()
	assert_vector(shot.position).is_equal_approx(Vector3(1, 1, 1), Vector3.ONE * 0.001)
	assert_float(shot.fov).is_equal_approx(75.0, 0.001)


func test_set_to_my_view_on_a_marker_says_it_keeps_the_game_s_lens() -> void:
	_choose("Shots/Door")

	assert_bool(_director.set_to_view()).is_true()

	assert_str(_said.back()).contains("marker shot")


func test_the_game_frame_shows_until_you_hide_it() -> void:
	assert_bool(_director.game_frame_on()).is_true()

	_director.toggle_game_frame()

	assert_bool(_director.game_frame_on()).is_false()
	_director.toggle_game_frame()
	assert_bool(_director.game_frame_on()).is_true()


func test_looking_through_a_camera_ticks_godot_s_preview() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	var shot: Node3D = _room.get_node("Shots/Wide") as Node3D

	await _director.look_through(shot)

	assert_bool(_editor.preview_tick.button_pressed).is_true()
	assert_object(_editor.selected).is_same(shot)
	assert_object(_director.looking()).is_same(shot)
	_director.stop_looking()
	assert_bool(_editor.preview_tick.button_pressed).is_false()
	assert_object(_director.looking()).is_null()


func test_looking_through_the_camera_you_are_in_keeps_looking() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	var shot: Node3D = _room.get_node("Shots/Wide")
	await _director.look_through(shot)

	await _director.look_through(shot)

	assert_bool(_editor.preview_tick.button_pressed).is_true()
	assert_object(_director.looking()).is_same(shot)


func test_the_move_opened_here_is_the_one_home_comes_back_to() -> void:
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"lamp_glows", Animation.new())
	player.add_animation_library(&"", library)
	_room.add_child(player)
	# The player is selected already, so selecting it again would say nothing.
	_editor.selected = player
	_services.workspace.set_selection(WorkspaceThing.from_node(player, _room))

	_director.open_timeline("Clips", &"lamp_glows")

	assert_str(_services.memory.timeline()).is_equal("lamp_glows")


func test_unticking_preview_by_hand_stops_the_look() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	await _director.look_through(_room.get_node("Shots/Wide") as Node3D)

	_editor.preview_tick.button_pressed = false

	assert_object(_director.looking()).is_null()


func test_without_the_preview_box_you_are_told_to_tick_it() -> void:
	await _director.look_through(_room.get_node("Shots/Wide") as Node3D)

	assert_str(_said.back()).contains("Tick Preview")


func test_looking_through_a_marker_steers_your_view() -> void:
	var marker: Node3D = _room.get_node("Shots/Door") as Node3D

	await _director.look_through(marker)

	assert_vector(_editor.camera.global_position).is_equal_approx(
			marker.global_position, Vector3.ONE * 0.001)
	assert_object(_director.looking()).is_same(marker)


func test_stop_looking_after_a_marker_gives_you_your_view_back() -> void:
	var before: Vector3 = _editor.camera.global_position
	await _director.look_through(_room.get_node("Shots/Door") as Node3D)

	_director.stop_looking()

	assert_vector(_editor.camera.global_position).is_equal_approx(before, Vector3.ONE * 0.001)


func test_stop_looking_leaves_a_view_you_have_moved() -> void:
	await _director.look_through(_room.get_node("Shots/Door") as Node3D)
	_editor.camera.global_position += Vector3(0, 0, 1)
	var moved: Vector3 = _editor.camera.global_position

	_director.stop_looking()

	assert_vector(_editor.camera.global_position).is_equal_approx(moved, Vector3.ONE * 0.001)


func test_a_camera_shot_after_a_marker_leaves_your_view_where_it_is() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	var marker: Node3D = _room.get_node("Shots/Door") as Node3D
	_choose("Shots/Door")
	await _director.look_through(marker)
	_choose("Shots/Wide")
	await _director.look_through(_room.get_node("Shots/Wide") as Node3D)

	_director.stop_looking()

	assert_vector(_editor.camera.global_position).is_equal_approx(
			marker.global_position, Vector3.ONE * 0.001)


func test_nothing_new_is_made_while_looking_through_a_shot() -> void:
	_editor.preview_tick = auto_free(CheckBox.new())
	await _director.look_through(_room.get_node("Shots/Wide") as Node3D)

	assert_object(_director.new_shot("Another")).is_null()

	assert_str(_said.back()).is_equal(SeDirector.STOP_FIRST)


func test_a_new_mark_goes_where_the_view_s_middle_lands() -> void:
	_editor.hit = Vector3(1, 0, 1)

	var mark: Node3D = _director.new_mark("By the door")

	assert_vector(mark.global_position).is_equal_approx(Vector3(1, 0, 1), Vector3.ONE * 0.001)
	assert_bool(mark.is_in_group(WorkspaceThing.MARKS_GROUP)).is_true()
	assert_array(_editor.looked_through).contains_exactly([_room.get_node("Visitor")])


func test_someone_is_put_on_a_mark_and_undone() -> void:
	var visitor: Node3D = _room.get_node("Visitor") as Node3D
	var mark: Node3D = _room.get_node("Spot") as Node3D

	assert_bool(_director.put_at_mark(visitor, mark)).is_true()

	assert_vector(visitor.position).is_equal_approx(mark.position, Vector3.ONE * 0.001)
	_editor.history.undo()
	assert_vector(visitor.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)


func test_someone_with_no_model_here_isnt_previewed() -> void:
	assert_bool(_director.preview(_room.get_node("Visitor"), &"Wave")).is_false()

	assert_str(_said.back()).contains("can't be previewed")
	assert_object(_director.previewing()).is_null()


func test_a_new_move_on_the_selected_shot_opens_in_the_animation_panel() -> void:
	_choose("Shots/Wide")

	assert_bool(_director.new_move("Slow push-in")).is_true()

	assert_array(_editor.animations_shown).contains_exactly([&"slow_push_in"])
	assert_object(_editor.selected).is_same(_room.get_node("Moves"))
	assert_str(_said.back()).contains("push-in on")


# Selects the node at [param path], as the editor and then the workspace would.
func _choose(path: String) -> void:
	_services.workspace.set_selection(
			WorkspaceThing.from_node(_room.get_node(path), _room))


# A little room: a camera shot, a marker shot, a mark and a visitor.
func _build_room() -> Node3D:
	var room: Node3D = auto_free(Node3D.new())
	room.name = "Room"
	room.scene_file_path = PATH
	var shots: Node3D = Node3D.new()
	shots.name = "Shots"
	room.add_child(shots)
	shots.owner = room
	_spot(room, shots, Camera3D.new(), "Wide", Vector3(1, 1, 1), WorkspaceThing.SHOTS_GROUP)
	_spot(room, shots, Marker3D.new(), "Door", Vector3(2, 1, 0), WorkspaceThing.SHOTS_GROUP)
	_spot(room, room, Marker3D.new(), "Spot", Vector3(3, 0, 2), WorkspaceThing.MARKS_GROUP)
	var someone: GDScript = GDScript.new()
	someone.source_code = "extends Node3D\nvar person: Resource\n"
	someone.reload()
	var visitor: Node3D = Node3D.new()
	visitor.name = "Visitor"
	visitor.set_script(someone)
	visitor.set(&"person", load("res://data/people/heron.tres"))
	room.add_child(visitor)
	visitor.owner = room
	add_child(room)
	return room


func _spot(room: Node3D, parent: Node3D, spot: Node3D, spot_name: String, at: Vector3,
		group: StringName) -> void:
	spot.name = spot_name
	spot.position = at
	spot.add_to_group(group, true)
	parent.add_child(spot)
	spot.owner = room
