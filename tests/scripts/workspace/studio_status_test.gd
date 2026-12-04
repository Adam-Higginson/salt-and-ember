extends GameTestSuite
## Reading what studio.sh prints for the editor (#350). The sample files hold
## real output; tools/studio/test_studio.sh checks the script still prints the
## same keys.

const FIXTURES: String = "res://tests/scripts/workspace/fixtures"


func test_reads_the_status() -> void:
	var status: StudioStatus = StudioStatus.parse(_sample("studio_status_plain.txt"))
	assert_bool(status.valid).is_true()
	assert_bool(status.running).is_false()
	assert_bool(status.on_studio_branch).is_true()
	assert_bool(status.git_unfinished).is_false()
	assert_bool(status.interrupted_update).is_false()
	assert_bool(status.interrupted_go_back).is_true()
	assert_int(status.go_back_number).is_equal(3)
	assert_int(status.changed).is_equal(2)
	assert_bool(status.scenes_changed).is_true()
	assert_array(status.files).contains_exactly(
			["M scenes/island.tscn", "?? data/dialogue/my new line.dlg"])
	assert_int(status.checkpoint_time).is_equal(1764861600)
	assert_str(status.checkpoint_when).is_equal("Fri 04 Dec 15:20")
	assert_str(status.checkpoint_message).is_equal("Rocks = 2 \"big\" ones")
	assert_bool(status.has_backup).is_true()
	assert_int(status.not_backed_up).is_equal(1)
	assert_int(status.art_changes).is_equal(4)
	assert_bool(status.art_moved).is_false()
	assert_bool(status.art_unpushed).is_true()


func test_reads_a_busy_status_and_windows_line_ends() -> void:
	var status: StudioStatus = StudioStatus.parse("format=1\r\nrunning=yes\r\n")
	assert_bool(status.valid).is_true()
	assert_bool(status.running).is_true()
	assert_int(status.changed).is_equal(0)


func test_words_and_other_formats_are_not_a_report() -> void:
	for text: String in [
		"",
		"C:\\ws isn't a studio workspace, so nothing was done.",
		"format=2\nrunning=no\n",
		"running=no\n",
	]:
		assert_bool(StudioStatus.parse(text).valid).override_failure_message(text).is_false()
		assert_bool(StudioStatus.parse_updates(text).valid).override_failure_message(text).is_false()
		assert_bool(StudioStatus.parse_checkpoint(text).valid).is_false()
		assert_bool(StudioStatus.parse_update_report(text).valid).is_false()


func test_reads_the_updates_waiting() -> void:
	var updates: StudioStatus.Updates = StudioStatus.parse_updates(
			_sample("studio_updates_waiting.txt"))
	assert_bool(updates.valid).is_true()
	assert_bool(updates.checked).is_true()
	assert_int(updates.waiting).is_equal(2)
	assert_array(updates.changes).contains_exactly(["A new line", "Bigger waves"])
	assert_bool(updates.art_checked).is_true()
	assert_bool(updates.art_waiting).is_true()


func test_offline_nothing_is_known_to_be_waiting() -> void:
	var updates: StudioStatus.Updates = StudioStatus.parse_updates(
			"format=1\nrunning=no\nchecked=no\nart_checked=no\n")
	assert_bool(updates.valid).is_true()
	assert_bool(updates.checked).is_false()
	assert_bool(updates.art_checked).is_false()


func test_reads_a_checkpoint() -> void:
	var done: StudioStatus.Checkpoint = StudioStatus.parse_checkpoint(
			_sample("studio_checkpoint.txt"))
	assert_bool(done.valid).is_true()
	assert_bool(done.saved()).is_true()
	assert_str(done.message).is_equal("Moved the rock")
	assert_int(done.files).is_equal(1)
	assert_bool(done.backed_up).is_true()
	assert_int(done.text.size()).is_equal(2)


func test_reads_a_refused_checkpoint() -> void:
	var refused: StudioStatus.Checkpoint = StudioStatus.parse_checkpoint(
			"format=1\nresult=refused\nreason=big_files\nmessage=x\n"
			+ "text=Nothing was saved.\ntext=  scenes/huge.bin\n")
	assert_bool(refused.valid).is_true()
	assert_bool(refused.saved()).is_false()
	assert_str(refused.reason).is_equal("big_files")
	assert_array(refused.text).contains_exactly(["Nothing was saved.", "  scenes/huge.bin"])


func test_reads_the_update_report() -> void:
	var report: StudioStatus.UpdateReport = StudioStatus.parse_update_report(
			_sample("studio_last_update.txt"))
	assert_bool(report.valid).is_true()
	assert_str(report.result).is_equal("updated")
	assert_str(report.summary).is_equal("Updated to the latest game and art.")
	assert_array(report.text).contains(["  - Bigger waves"])


func test_only_a_fresh_waiting_report_means_the_editor_may_close() -> void:
	var waiting: StudioStatus.UpdateReport = StudioStatus.parse_update_report(
			"format=1\nresult=waiting\ntime=1000\nsummary=Waiting.\n")
	assert_bool(waiting.is_waiting_since(1000.4)).is_true()
	assert_bool(waiting.is_waiting_since(1001.0)).is_false()
	var old: StudioStatus.UpdateReport = StudioStatus.parse_update_report(
			"format=1\nresult=updated\ntime=2000\n")
	assert_bool(old.is_waiting_since(1000.0)).is_false()


func test_it_runs_in_the_editor() -> void:
	var script: GDScript = load("res://scripts/workspace/studio_status.gd")
	assert_bool(script.is_tool()).is_true()


func _sample(file: String) -> String:
	var text: String = FileAccess.get_file_as_string(FIXTURES.path_join(file))
	assert_str(text).is_not_empty()
	return text
