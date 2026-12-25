extends GameTestSuite
## Tests for what the running game is asked to write down of how bodies move (#1006).


func test_bodies_needs_a_folder_said_in_full() -> void:
	var preview: LivePreview = auto_free(LivePreview.new()) as LivePreview

	assert_str(str(preview.bodies({"path": "played"}).get("error", ""))).is_not_empty()


func test_a_recorder_with_nobody_to_watch_says_so() -> void:
	var recorder: BodyRecorder = auto_free(BodyRecorder.new()) as BodyRecorder
	var empty: Node3D = auto_free(Node3D.new()) as Node3D
	add_child(empty)

	assert_int(recorder.start(empty, "", 5.0)).is_equal(0)


func test_nobody_is_written_down_for_ever() -> void:
	var recorder: BodyRecorder = auto_free(BodyRecorder.new()) as BodyRecorder
	var empty: Node3D = auto_free(Node3D.new()) as Node3D
	add_child(empty)

	recorder.start(empty, "", 100000.0)

	assert_float(recorder.left).is_equal(BodyRecorder.LONGEST)
