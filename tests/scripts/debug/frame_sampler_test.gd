extends GameTestSuite
## Tests for the frame times the performance page shows (#688).


func test_the_recent_frames_come_oldest_first_and_stop_at_the_count() -> void:
	var sampler: FrameSampler = FrameSampler.new()
	for index: int in 5:
		sampler.record(float(index + 1), index * 0.01)

	assert_array(Array(sampler.recent(3))).is_equal([3.0, 4.0, 5.0])
	assert_int(sampler.recent(99).size()).is_equal(5)
	assert_float(sampler.average_ms(2)).is_equal_approx(4.5, 0.001)


func test_frames_older_than_the_window_are_forgotten() -> void:
	var sampler: FrameSampler = FrameSampler.new()
	sampler.record(90.0, 0.0)
	sampler.record(10.0, 1.0)

	sampler.record(12.0, FrameSampler.WINDOW_SECONDS - 0.1)
	assert_float(sampler.worst_ms()).is_equal(90.0)

	sampler.record(12.0, FrameSampler.WINDOW_SECONDS + 0.5)
	assert_float(sampler.worst_ms()).is_equal(12.0)
	assert_int(sampler.size()).is_equal(3)


func test_only_frames_slower_than_thirty_fps_are_stutters() -> void:
	var sampler: FrameSampler = FrameSampler.new()
	sampler.record(FrameSampler.HITCH_MS - 1.0, 0.0)
	sampler.record(FrameSampler.HITCH_MS + 1.0, 0.1)
	sampler.record(200.0, 0.2)

	assert_int(sampler.hitches()).is_equal(2)


func test_with_no_frames_there_is_nothing_to_report() -> void:
	var sampler: FrameSampler = FrameSampler.new()

	assert_float(sampler.average_ms(10)).is_equal(0.0)
	assert_float(sampler.worst_ms()).is_equal(0.0)
	assert_int(sampler.hitches()).is_equal(0)
