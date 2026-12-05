extends GameTestSuite
## The lines the background story check prints and the workspace reads back.


func test_problems_come_back_as_written_among_other_output() -> void:
	var output: String = "\n".join([
		"Godot Engine v4.7",
		StoryReport.line_for("error", "clip", "workshop.dlg line 4", "no clip \"x\", sadly"),
		"SCRIPT ERROR: something unrelated",
		StoryReport.line_for("warning", "unused", "talk.dlg line 2", "set but nothing reads it")
				+ "\r",
		StoryReport.done_line(1, 1),
	])

	var result: StoryReport.Result = StoryReport.read(output)

	assert_bool(result.finished).is_true()
	assert_int(result.errors()).is_equal(1)
	assert_int(result.warnings()).is_equal(1)
	assert_str(result.items[0].message).is_equal("no clip \"x\", sadly")
	assert_str(result.items[0].place).is_equal("workshop.dlg line 4")
	assert_bool(result.items[1].is_error()).is_false()


func test_a_run_that_stopped_early_is_not_finished() -> void:
	var output: String = StoryReport.line_for("error", "flag", "a.dlg", "bad") + "\nSE_PROBLEM {"

	var result: StoryReport.Result = StoryReport.read(output)

	assert_bool(result.finished).is_false()
	assert_int(result.items.size()).is_equal(1)
