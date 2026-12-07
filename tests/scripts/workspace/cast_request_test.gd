extends GameTestSuite
## The note the Cast browser leaves for the rehearsal room (#422): fresh, once, and only in a
## game the editor started.

const NOW: float = 1000000.0

var _path: String = "user://test_cast_watch%s_%d.cfg" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func after_test() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))


func _request() -> CastRequest:
	return CastRequest.make(PackedStringArray(["res://a.tres", "res://b.tres"]),
			PackedStringArray(["Approved 001", "Candidate 002"]), "res://art/ref.png")


func test_a_fresh_note_is_read_by_a_game_with_a_debugger() -> void:
	assert_int(_request().write(_path, NOW)).is_equal(OK)

	var taken: CastRequest = CastRequest.take(_path, true, NOW + 2.0)

	assert_array(taken.parts).contains_exactly(["res://a.tres", "res://b.tres"])
	assert_array(taken.labels).contains_exactly(["Approved 001", "Candidate 002"])
	assert_str(taken.reference).is_equal("res://art/ref.png")


func test_a_note_counts_once() -> void:
	_request().write(_path, NOW)

	assert_object(CastRequest.take(_path, true, NOW)).is_not_null()
	assert_object(CastRequest.take(_path, true, NOW)).is_null()


func test_an_old_note_or_one_without_a_debugger_is_ignored_and_removed() -> void:
	_request().write(_path, NOW)
	assert_object(CastRequest.take(_path, true, NOW + CastRequest.MAX_AGE_SECONDS + 1.0)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()

	_request().write(_path, NOW)
	assert_object(CastRequest.take(_path, false, NOW)).is_null()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_a_note_naming_nobody_is_nothing() -> void:
	CastRequest.make(PackedStringArray(), PackedStringArray()).write(_path, NOW)

	assert_object(CastRequest.take(_path, true, NOW)).is_null()
