extends GameTestSuite
## Tests for the shared test helpers.


func test_the_test_save_belongs_to_this_process_alone() -> void:
	# Worktrees and runs share the user folder, so the shard number alone
	# lets two runs at once use the same file (#267).
	assert_str(GameTestSuite.test_save).contains("_%d." % OS.get_process_id())
	assert_str(GameTestSuite.test_save).starts_with("user://test_voyage")
	assert_str(SaveGame.path).is_equal(GameTestSuite.test_save)


func test_every_slot_is_a_test_save() -> void:
	for slot: int in range(1, VoyageSlots.COUNT + 1):
		assert_str(VoyageSlots.path_of(slot)).starts_with(GameTestSuite.test_prefix)


func test_erasing_the_test_save_removes_it_and_is_safe_without_one() -> void:
	var file: FileAccess = FileAccess.open(GameTestSuite.test_save, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	GameTestSuite.erase_test_save()
	assert_bool(FileAccess.file_exists(GameTestSuite.test_save)).is_false()
	GameTestSuite.erase_test_save()
	assert_bool(FileAccess.file_exists(GameTestSuite.test_save)).is_false()
