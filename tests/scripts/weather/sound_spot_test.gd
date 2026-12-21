extends GameTestSuite
## Tests for the ship's sound spots: silent without recordings (as on CI),
## and waits between sounds that stay in range.


func test_it_stays_silent_without_its_recordings() -> void:
	var spot: SoundSpot = SoundSpot.new()
	spot.recordings = ["res://assets/third_party/audio/ship/not_here.ogg"]
	add_child(spot)
	auto_free(spot)

	spot._process(60.0)

	assert_bool(spot.is_audible()).is_false()
	assert_bool(spot.playing).is_false()


func test_gaps_between_sounds_stay_in_range() -> void:
	var spot: SoundSpot = SoundSpot.new()
	spot.min_gap = 3.0
	spot.max_gap = 7.0
	auto_free(spot)

	for i: int in 50:
		assert_float(spot.next_gap()).is_between(3.0, 7.0)


func test_it_plays_on_the_ambience_bus() -> void:
	var spot: SoundSpot = SoundSpot.new()
	add_child(spot)
	auto_free(spot)

	assert_str(String(spot.bus)).is_equal(String(Ambience.BUS))


func test_a_zone_can_quiet_a_sound_already_in_progress_and_release_it() -> void:
	var zone: AmbienceZone = AmbienceZone.new()
	zone.ducks = {"LongNote": 0.0}
	add_child(zone)
	auto_free(zone)
	var spot: SoundSpot = SoundSpot.new()
	spot.name = "LongNote"
	spot.automatic = false
	spot.recordings = ["res://assets/audio/intro/island_bells.mp3"]
	add_child(spot)
	auto_free(spot)
	zone.snap(Vector3.ONE * 1000.0)
	spot.play_now()
	var full: float = spot.volume_db
	zone.snap(Vector3.ZERO)
	spot._process(0.1)
	assert_float(spot.volume_db).is_less(full)
	assert_bool(spot.playing).is_true()
	zone.snap(Vector3.ONE * 1000.0)
	spot._process(0.1)
	assert_float(spot.volume_db).is_equal(full)
