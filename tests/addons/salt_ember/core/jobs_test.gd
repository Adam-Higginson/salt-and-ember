extends GameTestSuite
## Background work: it runs off the main thread, one of each kind at a time.

var _jobs: SeJobs
var _done: Array[Variant] = []


func before_test() -> void:
	_jobs = SeJobs.new()
	_done.clear()


func after_test() -> void:
	_jobs.shutdown()


func test_a_task_hands_back_what_it_made() -> void:
	_jobs.run_task(&"sum", func() -> int: return 2 + 3, _done.append)

	await _until_done(1)

	assert_array(_done).contains_exactly([5])
	assert_bool(_jobs.is_busy(&"sum")).is_false()


func test_a_newer_request_replaces_the_one_waiting() -> void:
	_jobs.run_task(&"check", _slowly.bind("running"), _done.append)
	_jobs.run_task(&"check", _slowly.bind("replaced"), _done.append)
	_jobs.run_task(&"check", _slowly.bind("newest"), _done.append)

	await _until_done(2)
	await get_tree().process_frame

	assert_array(_done).contains_exactly(["running", "newest"])


func test_a_program_is_run_and_its_output_read() -> void:
	_jobs.run_process(&"version", OS.get_executable_path(), ["--headless", "--version"],
			_done.append)

	await _until_done(1)

	if _done.is_empty():
		return
	var result: SeJobs.Result = _done[0]
	assert_int(result.exit_code).is_equal(0)
	assert_str(result.output).contains(str(Engine.get_version_info()["major"]))


# A checkpoint stopped halfway could harm the user's work, so turning the
# plugin off waits for it instead.
func test_shutting_down_waits_for_a_job_that_must_finish() -> void:
	var mark: String = ProjectSettings.globalize_path("user://se_finish%s_%d.txt"
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id()])
	if FileAccess.file_exists(mark):
		DirAccess.remove_absolute(mark)
	var program: String = "sh"
	var arguments: PackedStringArray = ["-c", "sleep 1; echo done > '%s'" % mark]
	if OS.get_name() == "Windows":
		program = "powershell.exe"
		arguments = ["-NoProfile", "-Command",
				"Start-Sleep -Seconds 1; Set-Content -Path '%s' -Value done" % mark]
	_jobs.run_process(&"checkpoint", program, arguments, _done.append, true)
	OS.delay_msec(100)

	_jobs.shutdown()

	assert_bool(FileAccess.file_exists(mark)).is_true()
	await get_tree().process_frame
	assert_array(_done).is_empty()
	DirAccess.remove_absolute(mark)


func _slowly(answer: String) -> String:
	OS.delay_msec(50)
	return answer


func _until_done(count: int) -> void:
	var deadline: int = Time.get_ticks_msec() + 20000
	while _done.size() < count and Time.get_ticks_msec() < deadline:
		# run_tests.sh doesn't wait for the real clock between frames, and
		# gdUnit's own time limit counts game time: without this sleep a job
		# taking a second uses all of it up.
		OS.delay_msec(10)
		await get_tree().process_frame
	assert_int(_done.size()).is_greater_equal(count)
