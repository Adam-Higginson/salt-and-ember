extends GameTestSuite
## Tests for the shared test helpers.


func test_the_test_save_belongs_to_this_process_alone() -> void:
	# Worktrees and runs share the user folder, so the shard number alone
	# lets two runs at once use the same file (#267).
	assert_str(GameTestSuite.test_save).contains("_%d." % OS.get_process_id())
	assert_str(GameTestSuite.test_save).starts_with("user://test_voyage")
	assert_str(SaveGame.path).is_equal(GameTestSuite.test_save)
