extends GameTestSuite
## The monitor: which shot it is looking from, scrubbing a shot's move, and
## what it says when it has nothing to show.

const PATH: String = "res://scenes/direct_monitor_room.tscn"

## Play's link to the game, as the monitor reads it.
class FakeLink extends RefCounted:
	signal now_changed
	signal running_changed(running: bool)
	var running: bool = false
	var now: Dictionary = {}
	var moment_msec: int = 0


var _editor: SeFakeEditor
var _services: SeServices
var _monitor: SeMonitor


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_editor.root = _build_room()
	_editor.root_path = PATH
	_services.location_opened(PATH)
	_monitor = auto_free(SeMonitor.new(_services))
	_monitor.size = Vector2(340, 400)
	add_child(_monitor)


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_it_looks_from_the_line_s_shot() -> void:
	_monitor.show_line_shot(PATH, "wide")

	assert_str(str(_monitor.se_report()["shot"])).is_equal("Wide")
	assert_vector(_camera().global_position).is_equal_approx(
			Vector3(0, 1, 3), Vector3.ONE * 0.001)


func test_a_shot_that_moves_can_be_scrubbed() -> void:
	_monitor.show_line_shot(PATH, "wide")
	assert_str(str(_monitor.se_report()["caption"])).contains("0.0 of 2.0 s")

	_scrub().value = 2.0

	assert_str(str(_monitor.se_report()["caption"])).contains("2.0 of 2.0 s")
	assert_vector(_camera().global_position).is_equal_approx(
			Vector3(0, 1, 1), Vector3.ONE * 0.001)


func test_a_short_host_gets_one_line_under_the_picture_with_the_time_first() -> void:
	_monitor.show_line_shot(PATH, "wide", "A shot with a rather long name to fit")
	_monitor.fit_into(200.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var caption: Label = _monitor.find_children("*", "Label", true, false) \
			.filter(func(each: Label) -> bool: return each.text.contains("2.0 s")).front()

	assert_str(caption.text).starts_with("0.0 of 2.0 s")
	assert_str(caption.tooltip_text).is_equal(caption.text)
	assert_int(caption.get_line_count()).is_equal(1)
	assert_float(_monitor.get_combined_minimum_size().y).is_less_equal(200.0)

	# With all the room it wants, it reads as it did.
	_monitor.fit_into(0.0)
	assert_str(caption.text).ends_with("0.0 of 2.0 s")


func test_a_free_line_says_the_game_s_camera_is_used() -> void:
	_monitor.show_line_shot(PATH, "free")

	assert_bool(_monitor.se_report()["showing"]).is_false()
	assert_str(str(_monitor.se_report()["notice"])).contains("own camera")


func test_a_shot_somewhere_else_offers_to_open_it() -> void:
	_monitor.show_line_shot("res://scenes/workshop/workshop.tscn", "wide")

	var notice: Dictionary = _monitor.se_report()["notice"]
	assert_str(str(notice["action"])).starts_with("Open ")


func test_it_survives_the_location_being_reloaded() -> void:
	_monitor.show_line_shot(PATH, "wide")
	var old: Node = _editor.root
	# Godot takes the old location out of the tree before the new one is in.
	remove_child(old)

	await assert_error(_monitor.refresh).is_success()
	assert_bool(_monitor.se_report()["showing"]).is_false()

	old.free()
	_editor.root = _build_room()
	await assert_error(_monitor.refresh).is_success()

	assert_str(str(_monitor.se_report()["shot"])).is_equal("Wide")


func test_live_with_nothing_running_says_to_play() -> void:
	_monitor.set_mode(SeMonitor.LIVE)

	assert_str(str(_monitor.se_report()["notice"])).contains("Play a moment")


func test_live_follows_the_game_s_shot_and_how_far_its_move_is() -> void:
	var link: FakeLink = FakeLink.new()
	_monitor.follow(link)
	_monitor.set_mode(SeMonitor.LIVE)
	assert_str(str(_monitor.se_report()["notice"])).contains("Play a moment")

	link.running = true
	link.now = {"shot": "wide", "clips": [{"name": "push_in", "pos": 2.0, "length": 2.0}]}
	link.now_changed.emit()

	assert_str(str(_monitor.se_report()["shot"])).is_equal("Wide")
	assert_str(str(_monitor.se_report()["caption"])).contains("Live")
	assert_vector(_camera().global_position).is_equal_approx(
			Vector3(0, 1, 1), Vector3.ONE * 0.001)

	link.running = false
	link.running_changed.emit(false)

	assert_bool(_monitor.se_report()["showing"]).is_false()


func test_live_stays_where_a_finished_move_left_the_shot() -> void:
	var link: FakeLink = FakeLink.new()
	_monitor.follow(link)
	_monitor.set_mode(SeMonitor.LIVE)
	link.running = true
	link.now = {"shot": "wide", "clips": [{"name": "push_in", "pos": 1.8, "length": 2.0}]}
	link.now_changed.emit()

	# The game only reports moves that are playing: this one has ended.
	link.now = {"shot": "wide", "clips": []}
	link.now_changed.emit()

	assert_vector(_camera().global_position).is_equal_approx(
			Vector3(0, 1, 1), Vector3.ONE * 0.001)


func test_live_forgets_the_moves_when_a_moment_starts_again() -> void:
	var link: FakeLink = FakeLink.new()
	_monitor.follow(link)
	_monitor.set_mode(SeMonitor.LIVE)
	link.running = true
	link.now = {"shot": "wide", "clips": [{"name": "push_in", "pos": 2.0, "length": 2.0}]}
	link.now_changed.emit()

	# F7 in the game: the scene is loaded again without the game stopping.
	link.moment_msec = 5000
	link.now = {"shot": "wide", "clips": []}
	link.now_changed.emit()

	assert_vector(_camera().global_position).is_equal_approx(
			Vector3(0, 1, 3), Vector3.ONE * 0.001)


func _camera() -> Camera3D:
	return _monitor.find_children("*", "Camera3D", true, false)[0]


func test_live_won_t_borrow_a_shot_from_another_location() -> void:
	var link: FakeLink = FakeLink.new()
	_monitor.follow(link)
	_monitor.set_mode(SeMonitor.LIVE)
	link.running = true

	# The game's "wide" is in the workshop: the room's own is another shot.
	link.now = {"shot": "wide", "shot_in": ["res://scenes/workshop/workshop.tscn"]}
	link.now_changed.emit()

	assert_bool(_monitor.se_report()["showing"]).is_false()
	var notice: Dictionary = _monitor.se_report()["notice"]
	assert_str(str(notice["action"])).starts_with("Open ")
	# The game talks on: the button under the pointer stays the one it was.
	var open: Node = _monitor.find_children("*", "Button", true, false) \
			.filter(func(each: Button) -> bool: return each.text.begins_with("Open ")).front()
	link.now_changed.emit()
	assert_bool(open.is_inside_tree()).is_true()

	# A script's slip: the game holds no such shot, so none is shown for it.
	link.now = {"shot": "wide", "shot_in": []}
	link.now_changed.emit()

	assert_bool(_monitor.se_report()["showing"]).is_false()
	assert_str(str(_monitor.se_report()["notice"])).contains("no shot called")

	# The room put inside a bigger scene is still this room.
	link.now = {"shot": "wide", "shot_in": [PATH, "res://scenes/prototype/sea.tscn"]}
	link.now_changed.emit()

	assert_str(str(_monitor.se_report()["shot"])).is_equal("Wide")


func _scrub() -> HSlider:
	return _monitor.find_children("*", "HSlider", true, false)[0]


# A room with one camera shot and a move that pushes it in over two seconds.
func _build_room() -> Node3D:
	var room: Node3D = auto_free(Node3D.new())
	room.name = "Room"
	room.scene_file_path = PATH
	var shot: Camera3D = Camera3D.new()
	shot.name = "Wide"
	shot.position = Vector3(0, 1, 3)
	shot.add_to_group(&"shots")
	room.add_child(shot)
	var clip: Animation = Animation.new()
	clip.length = 2.0
	var track: int = clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, NodePath("Wide:position"))
	clip.track_insert_key(track, 0.0, Vector3(0, 1, 3))
	clip.track_insert_key(track, 2.0, Vector3(0, 1, 1))
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"push_in", clip)
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Moves"
	player.add_to_group(&"clips")
	player.add_animation_library(&"", library)
	room.add_child(player)
	add_child(room)
	return room
