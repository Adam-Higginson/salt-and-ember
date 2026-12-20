extends GameTestSuite
## Tests for the wait under a cover until a new scene runs smoothly (#675):
## quick frames in a row settle it, a slow one starts the count again, and a
## machine that is never quick still gets in.


func before_test() -> void:
	FrameSettle.most_seconds = 3.0


func after_test() -> void:
	FrameSettle.most_seconds = 0.0


func test_quick_frames_in_a_row_settle_it() -> void:
	var watch: FrameSettle = FrameSettle.new()
	for i: int in FrameSettle.QUICK_FRAMES - 1:
		assert_bool(watch.frame(FrameSettle.QUICK_MS * 0.5)).is_false()
	assert_bool(watch.frame(FrameSettle.QUICK_MS * 0.5)).is_true()


func test_a_slow_frame_starts_the_count_again() -> void:
	var watch: FrameSettle = FrameSettle.new()
	for i: int in FrameSettle.QUICK_FRAMES - 1:
		watch.frame(FrameSettle.QUICK_MS * 0.5)
	assert_bool(watch.frame(FrameSettle.QUICK_MS * 4.0)).is_false()
	for i: int in FrameSettle.QUICK_FRAMES - 1:
		assert_bool(watch.frame(FrameSettle.QUICK_MS * 0.5)).is_false()
	assert_bool(watch.frame(FrameSettle.QUICK_MS * 0.5)).is_true()


func test_a_machine_that_is_never_quick_gets_in_after_the_longest_wait() -> void:
	var watch: FrameSettle = FrameSettle.new()
	var slow: float = FrameSettle.QUICK_MS * 4.0
	var waited: float = 0.0
	while not watch.frame(slow):
		waited += slow / 1000.0
		assert_float(waited).is_less(FrameSettle.most_seconds)
	assert_float(waited + slow / 1000.0).is_greater_equal(FrameSettle.most_seconds)


func test_with_no_wait_allowed_one_frame_is_enough() -> void:
	FrameSettle.most_seconds = 0.0
	assert_bool(FrameSettle.new().frame(FrameSettle.QUICK_MS * 10.0)).is_true()


func test_waiting_takes_at_least_the_quick_frames() -> void:
	var frames: Array[int] = [0]
	var count: Callable = func() -> void: frames[0] += 1
	get_tree().process_frame.connect(count)
	await FrameSettle.wait(get_tree())
	get_tree().process_frame.disconnect(count)
	assert_int(frames[0]).is_greater_equal(FrameSettle.QUICK_FRAMES)


func test_the_scenes_own_first_frame_does_not_use_up_the_wait() -> void:
	# However long the first frame took, quick frames are still waited for.
	FrameSettle.most_seconds = 0.001
	var frames: Array[int] = [0]
	var count: Callable = func() -> void: frames[0] += 1
	get_tree().process_frame.connect(count)
	await FrameSettle.wait(get_tree())
	get_tree().process_frame.disconnect(count)
	assert_int(frames[0]).is_greater_equal(2)
