extends GameTestSuite
## Tests for F7, restarting the last beat (#328). The hub's own screens aren't
## tested: only that it remembers the beat and starts it again.


## A hub that notes the beats it's told to start instead of changing scene.
class StubHub extends DebugHub:
	var started: Array[BeatPreset] = []


	func start_beat(preset: BeatPreset) -> void:
		last_beat = preset
		started.append(preset)


func test_restart_starts_the_last_beat_again() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatPreset.new()
	hub.start_beat(preset)

	assert_bool(hub.restart_beat()).is_true()

	assert_array(hub.started).is_equal([preset, preset])


func test_restart_with_no_beat_says_so_and_starts_nothing() -> void:
	var hub: StubHub = _hub()

	assert_bool(hub.restart_beat()).is_false()

	assert_array(hub.started).is_empty()
	assert_bool(hub.log.has("beat", "no beat to restart")).is_true()


func test_a_beat_a_scene_started_itself_is_remembered() -> void:
	var hub: StubHub = _hub()
	var preset: BeatPreset = BeatPreset.new()

	hub.settle(preset)

	assert_object(hub.last_beat).is_same(preset)


func _hub() -> StubHub:
	var hub: StubHub = StubHub.new()
	add_child(hub)
	auto_free(hub)
	return hub
