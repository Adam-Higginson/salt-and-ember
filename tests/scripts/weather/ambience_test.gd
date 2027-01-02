extends GameTestSuite
## Tests for Ambience: the audio bus it plays on outlives its scene, so it must
## be left as it was found.


func test_a_scene_that_ends_under_the_water_leaves_nothing_muffled() -> void:
	var bus: int = AudioServer.get_bus_index(Ambience.BUS)
	var filter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(bus, 0) \
			as AudioEffectLowPassFilter
	var ambience: Ambience = auto_free(Ambience.new())
	for title: String in ["Rain", "Waves"]:
		var loop: AudioStreamPlayer = AudioStreamPlayer.new()
		loop.name = title
		ambience.add_child(loop)
	ambience.rain_path = ""
	ambience.waves_path = ""
	add_child(ambience)
	ambience.set_process(false)
	ambience.submerged = true
	ambience.hushed = true
	for i: int in 300:
		ambience._process(0.05)
	assert_float(filter.cutoff_hz).is_less(1000.0)
	assert_float(AudioServer.get_bus_volume_db(bus)).is_less(-20.0)

	remove_child(ambience)

	assert_float(filter.cutoff_hz).is_equal_approx(AmbienceMix.OPEN_CUTOFF_HZ, 1.0)
	assert_float(AudioServer.get_bus_volume_db(bus)).is_equal_approx(0.0, 0.01)
