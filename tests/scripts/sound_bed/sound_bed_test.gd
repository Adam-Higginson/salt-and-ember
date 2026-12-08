extends GameTestSuite
## Tests for the home waters' sound bed (#256): the mixing sums, and how a
## layer's level and a one-shot's scheduling follow where the listener is.
## The sound itself isn't tested.


func _marker(parent: Node, at: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = at
	parent.add_child(marker)
	return marker


func _bed() -> SoundBed:
	var bed: SoundBed = SoundBed.new()
	auto_free(bed)
	return bed


func test_proximity_is_full_near_gone_far_and_falls_between() -> void:
	assert_float(BedMix.proximity(2.0, 5.0, 40.0)).is_equal(1.0)
	assert_float(BedMix.proximity(40.0, 5.0, 40.0)).is_equal(0.0)
	assert_float(BedMix.proximity(500.0, 5.0, 40.0)).is_equal(0.0)
	var mid: float = BedMix.proximity(22.5, 5.0, 40.0)
	assert_float(mid).is_between(0.4, 0.6)
	assert_float(BedMix.proximity(10.0, 5.0, 40.0)) \
			.is_greater(BedMix.proximity(30.0, 5.0, 40.0))


func test_offshore_grows_with_distance_from_the_island() -> void:
	assert_float(BedMix.offshore(50.0, 70.0, 170.0)).is_equal(0.0)
	assert_float(BedMix.offshore(170.0, 70.0, 170.0)).is_equal(1.0)
	assert_float(BedMix.offshore(120.0, 70.0, 170.0)).is_between(0.4, 0.6)


func test_wind_gain_runs_from_the_floor_to_full() -> void:
	assert_float(BedMix.wind_gain(0.0, 0.25)).is_equal(0.25)
	assert_float(BedMix.wind_gain(1.0, 0.25)).is_equal(1.0)
	assert_float(BedMix.wind_gain(5.0, 0.25)).is_equal(1.0)
	assert_float(BedMix.wind_gain(-1.0, 0.25)).is_equal(0.25)


func test_nearest_distance_and_within() -> void:
	var spots: Array[Vector3] = [Vector3(10, 0, 0), Vector3(0, 0, 100)]
	assert_float(BedMix.nearest_distance(Vector3.ZERO, spots)).is_equal(10.0)
	assert_float(BedMix.nearest_distance(Vector3.ZERO, [])).is_equal(INF)
	assert_int(BedMix.within(Vector3.ZERO, spots, 50.0).size()).is_equal(1)
	assert_int(BedMix.within(Vector3.ZERO, spots, 5.0).size()).is_equal(0)


func test_volume_is_max_at_full_level_and_silent_at_none() -> void:
	assert_float(BedMix.to_db(1.0, -8.0)).is_equal(-8.0)
	assert_float(BedMix.to_db(0.0, -8.0)).is_equal(BedMix.SILENT_DB)
	assert_float(BedMix.to_db(0.5, -8.0)).is_less(-8.0)


func test_shore_loop_is_louder_by_the_jetty_than_far_out() -> void:
	var loop: BedLoop = BedLoop.new()
	auto_free(loop)
	loop.near = 6.0
	loop.far = 45.0
	var piles: Array[Vector3] = [Vector3(24, 0, 31.5)]
	var at_jetty: float = loop.level_for(Vector3(24, 0, 28), piles, 0.0)
	var offshore: float = loop.level_for(Vector3(-10, 0, -100), piles, 0.0)
	assert_float(at_jetty).is_equal(1.0)
	assert_float(offshore).is_equal(0.0)


func test_swell_builds_away_from_the_island() -> void:
	var loop: BedLoop = BedLoop.new()
	auto_free(loop)
	loop.falloff = BedLoop.Falloff.OFFSHORE
	loop.near = 70.0
	loop.far = 170.0
	var island: Array[Vector3] = [Vector3(0, 0, 70)]
	var at_jetty: float = loop.level_for(Vector3(24, 0, 30), island, 0.0)
	var far_out: float = loop.level_for(Vector3(0, 0, -150), island, 0.0)
	assert_float(at_jetty).is_equal(0.0)
	assert_float(far_out).is_equal(1.0)


func test_wind_layer_follows_the_wind() -> void:
	var loop: BedLoop = BedLoop.new()
	auto_free(loop)
	loop.falloff = BedLoop.Falloff.OFFSHORE
	loop.near = 60.0
	loop.far = 180.0
	loop.follows_wind = true
	loop.wind_floor = 0.2
	var island: Array[Vector3] = [Vector3(0, 0, 70)]
	var far_out: Vector3 = Vector3(0, 0, -200)
	var calm: float = loop.level_for(far_out, island, 0.0)
	var gale: float = loop.level_for(far_out, island, 1.0)
	assert_float(calm).is_equal_approx(0.2, 0.001)
	assert_float(gale).is_equal_approx(1.0, 0.001)


func test_a_layer_with_no_wind_ignores_it() -> void:
	var loop: BedLoop = BedLoop.new()
	auto_free(loop)
	var spot: Array[Vector3] = [Vector3.ZERO]
	assert_float(loop.level_for(Vector3.ZERO, spot, 0.0)) \
			.is_equal(loop.level_for(Vector3.ZERO, spot, 1.0))


func test_hull_waves_follow_the_boat() -> void:
	var bed: SoundBed = _bed()
	var boat: Node3D = _marker(bed, Vector3(28, 0, 29))
	bed.boat = boat
	var loop: BedLoop = BedLoop.new()
	loop.at_boat = true
	bed.add_child(loop)
	var runner: GdUnitSceneRunner = scene_runner(bed)
	await physics_ticks(runner, 1)
	assert_int(loop.sources().size()).is_equal(1)
	assert_vector(loop.sources()[0]).is_equal(Vector3(28, 0, 29))


func test_listener_is_the_given_node() -> void:
	var bed: SoundBed = _bed()
	var ears: Node3D = _marker(bed, Vector3(1, 2, 3))
	bed.listener = ears
	var runner: GdUnitSceneRunner = scene_runner(bed)
	await physics_ticks(runner, 1)
	assert_vector(bed.listener_position()).is_equal(Vector3(1, 2, 3))


func test_shot_next_gap_is_within_its_bounds() -> void:
	var shot: BedShot = BedShot.new()
	auto_free(shot)
	shot.min_gap = 5.0
	shot.max_gap = 9.0
	for i: int in 50:
		assert_float(shot.next_gap()).is_between(5.0, 9.0)


func test_shot_plays_only_when_the_listener_is_in_range() -> void:
	var bed: SoundBed = _bed()
	var spot: Marker3D = _marker(bed, Vector3(-10, 3, -120))
	var shot: BedShot = BedShot.new()
	shot.anchors = [spot]
	shot.audible_range = 80.0
	# A real recording that ships with the repo, so the shot has one to play.
	shot.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	bed.add_child(shot)
	var runner: GdUnitSceneRunner = scene_runner(bed)
	await physics_ticks(runner, 1)
	assert_bool(shot.is_audible()).is_true()
	assert_bool(shot.play_now(Vector3(24, 0, 30))).is_false()
	assert_int(shot.played).is_equal(0)
	assert_bool(shot.play_now(Vector3(-10, 0, -60))).is_true()
	assert_int(shot.played).is_equal(1)


func test_shot_with_no_recordings_stays_silent() -> void:
	var bed: SoundBed = _bed()
	var spot: Marker3D = _marker(bed, Vector3.ZERO)
	var shot: BedShot = BedShot.new()
	shot.anchors = [spot]
	bed.add_child(shot)
	var runner: GdUnitSceneRunner = scene_runner(bed)
	await physics_ticks(runner, 1)
	assert_bool(shot.is_audible()).is_false()
	assert_bool(shot.play_now(Vector3.ZERO)).is_false()


func test_the_home_waters_scene_has_every_layer() -> void:
	var packed: PackedScene = load("res://scenes/prototype/intro/sound_bed.tscn")
	var bed: SoundBed = packed.instantiate() as SoundBed
	auto_free(bed)
	var loops: int = 0
	var shots: int = 0
	for child: Node in bed.get_children():
		if child is BedLoop:
			loops += 1
		elif child is BedShot:
			shots += 1
	assert_int(loops).is_equal(4)
	assert_int(shots).is_equal(5)


func test_wind_follows_the_shared_wind() -> void:
	WindModel.reset_shared()
	var bed: SoundBed = _bed()
	var loop: BedLoop = BedLoop.new()
	loop.falloff = BedLoop.Falloff.OFFSHORE
	loop.near = 60.0
	loop.far = 180.0
	loop.follows_wind = true
	loop.wind_floor = 0.0
	bed.add_child(loop)
	var runner: GdUnitSceneRunner = scene_runner(bed)
	var island: Array[Vector3] = [Vector3.ZERO]
	var far_out: Vector3 = Vector3(0, 0, 300)
	WindModel.shared.strength = 0.0
	WindModel.shared.target_strength = 0.0
	await physics_ticks(runner, 2)
	var calm: float = loop.level_for(far_out, island, bed.wind)
	WindModel.shared.strength = WindModel.MAX_STRENGTH
	WindModel.shared.target_strength = WindModel.MAX_STRENGTH
	await physics_ticks(runner, 2)
	var gale: float = loop.level_for(far_out, island, bed.wind)
	assert_float(calm).is_equal_approx(0.0, 0.001)
	assert_float(gale).is_greater(0.8)
	WindModel.reset_shared()


func test_the_usual_breeze_is_about_a_third() -> void:
	var model: WindModel = WindModel.new()
	assert_float(SoundBed.wind_level(model)).is_between(0.28, 0.38)


func test_wind_can_be_set_by_hand() -> void:
	var bed: SoundBed = _bed()
	bed.follow_shared_wind = false
	bed.wind = 0.9
	var runner: GdUnitSceneRunner = scene_runner(bed)
	await physics_ticks(runner, 2)
	assert_float(bed.wind).is_equal(0.9)


func test_every_layer_of_the_scene_loops_its_whole_recording() -> void:
	# A WAV set to loop with its boundaries left at 0 loops nothing and goes
	# quiet at once (#432): every layer must come back looping end to end.
	var packed: PackedScene = load("res://scenes/prototype/intro/sound_bed.tscn")
	var bed: SoundBed = packed.instantiate() as SoundBed
	auto_free(bed)
	var checked: int = 0
	for child: Node in bed.get_children():
		var loop: BedLoop = child as BedLoop
		if loop == null or not ResourceLoader.exists(loop.recording):
			continue
		checked += 1
		var stream: AudioStream = BedLoop.looping_copy(loop.recording)
		assert_object(stream).is_not_null()
		assert_float(stream.get_length()).is_greater(0.0)
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		if wav != null:
			assert_int(wav.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
			assert_int(wav.loop_begin).is_equal(0)
			assert_int(wav.loop_end).is_greater(0)
			# The loop runs to the end, not some fraction of it.
			var samples: int = int(wav.get_length() * float(wav.mix_rate))
			assert_int(wav.loop_end).is_equal(samples)
	assert_int(checked).is_greater(0)


func test_a_copy_loops_without_changing_the_shared_recording() -> void:
	var path: String = "res://assets/audio/sea/open_swell.wav"
	var shared: AudioStreamWAV = load(path) as AudioStreamWAV
	assert_object(shared).is_not_null()
	var before: int = shared.loop_end
	var copy: AudioStreamWAV = BedLoop.looping_copy(path) as AudioStreamWAV
	assert_object(copy).is_not_null()
	assert_int(copy.loop_end).is_greater(0)
	assert_int(shared.loop_end).is_equal(before)
