extends GameTestSuite
## Tests for the home island's warm shore sounds (#256): the waves follow the water's edge, each
## place has its own sound, and the daylight ones stop for the night. The sound itself isn't tested.

const SCENE: PackedScene = preload("res://scenes/audio/warm_shore_sound.tscn")


func _shore(parent: Node) -> ShoreSound:
	var shore: ShoreSound = SCENE.instantiate() as ShoreSound
	parent.add_child(shore)
	return shore


func _line(from: Vector3, to: Vector3) -> Path3D:
	var line: Path3D = Path3D.new()
	line.curve = Curve3D.new()
	line.curve.add_point(from)
	line.curve.add_point(to)
	return line


func test_waves_come_from_the_nearest_shore() -> void:
	var bed: SoundBed = auto_free(SoundBed.new())
	var ears: Node3D = Node3D.new()
	bed.add_child(ears)
	bed.listener = ears
	var coast: Path3D = _line(Vector3(-50, 0, 0), Vector3(50, 0, 0))
	bed.add_child(coast)
	var loop: BedLoop = BedLoop.new()
	loop.along = coast
	bed.add_child(loop)
	add_child(bed)
	ears.position = Vector3(20, 0, 12)
	assert_float(loop.sources()[0].distance_to(Vector3(20, 0, 0))).is_less(0.1)
	ears.position = Vector3(80, 0, 0)
	assert_float(loop.sources()[0].distance_to(Vector3(50, 0, 0))).is_less(0.1)


func test_a_layer_in_another_scene_finds_the_bed() -> void:
	var bed: SoundBed = auto_free(SoundBed.new())
	add_child(bed)
	var shore: ShoreSound = auto_free(_shore(self))
	var waves: BedLoop = shore.get_node(^"GentleWaves") as BedLoop
	assert_int(waves.sources().size()).is_equal(1)


func test_heard_waves_drift_to_a_new_shore_rather_than_jump() -> void:
	var coast: Path3D = auto_free(_line(Vector3(-50, 0, 0), Vector3(50, 0, 0)))
	add_child(coast)
	var wash: ShoreWash = auto_free(ShoreWash.new())
	wash.along = coast
	wash.far = 20.0
	add_child(wash)
	wash.follow(Vector3(-40, 0, 2), INF)
	assert_float(wash.level).is_greater(0.9)
	wash.follow(Vector3(40, 0, 2), 0.1)
	assert_float(wash.global_position.x).is_equal_approx(-40.0 + wash.slide * 0.1, 0.1)
	# Out of earshot nobody can tell, so it goes straight to where it is wanted.
	wash.follow(Vector3(0, 0, 90), 0.1)
	assert_float(wash.level).is_equal(0.0)
	wash.follow(Vector3(10, 0, 2), 0.1)
	assert_float(wash.global_position.x).is_equal_approx(10.0, 0.1)


func test_every_place_has_a_sound_of_its_own() -> void:
	var shore: ShoreSound = auto_free(_shore(self))
	var places: Array[AmbienceZone] = []
	for node: Node in shore.get_children():
		if node is AmbienceZone:
			places.append(node as AmbienceZone)
	assert_int(places.size()).is_greater(1)
	for place: AmbienceZone in places:
		assert_bool(place.get_children().any(
				func(child: Node) -> bool: return child is ZoneLoop or child is BedShot)) \
				.override_failure_message("%s has no sound." % place.name).is_true()
		for other: AmbienceZone in places:
			var weight: float = other.weight_at(place.global_position)
			assert_bool(weight > 0.9 if other == place else weight < 0.1) \
					.override_failure_message("%s is heard in the middle of %s." % [
					other.name, place.name]).is_true()


func test_every_call_can_be_heard_from_inside_its_place() -> void:
	var shore: ShoreSound = auto_free(_shore(self))
	for node: Node in shore.find_children("*", "", true, false):
		var shot: BedShot = node as BedShot
		if shot == null:
			continue
		assert_object(shot.zone).is_same(shot.get_parent())
		assert_int(BedMix.within(shot.zone.global_position, shot.spots(),
				shot.audible_range).size()).override_failure_message(
				"%s can't be heard." % shot.name).is_greater(0)


func test_daylight_sounds_fade_with_the_day() -> void:
	var shore: ShoreSound = auto_free(_shore(self))
	assert_int(shore.day_loops.size()).is_greater(0)
	assert_int(shore.day_shots.size()).is_greater(0)
	shore.show_daylight(0.0)
	for loop: ZoneLoop in shore.day_loops:
		assert_float(loop.gain).is_equal(0.0)
	shore.show_daylight(1.0)
	for loop: ZoneLoop in shore.day_loops:
		assert_float(loop.gain).is_equal(1.0)


func test_indoors_muffles_the_sea_and_the_gulls() -> void:
	var inside: AmbienceZone = auto_free(AmbienceZone.new())
	inside.muffles = {"sea": 900.0}
	inside.ducks = {"gulls": 0.5}
	add_child(inside)
	inside.snap(inside.global_position)
	inside.set_process(false)
	var coast: Path3D = auto_free(_line(Vector3(-50, 0, 0), Vector3(50, 0, 0)))
	add_child(coast)
	var wash: ShoreWash = auto_free(ShoreWash.new())
	wash.name = "PebbleWash"
	wash.along = coast
	add_child(wash)
	wash.follow(Vector3.ZERO, INF)
	assert_str(str(wash.bus)).is_equal(str(BedLayers.layer_bus("PebbleWash")))
	var shore: ShoreSound = auto_free(_shore(self))
	for node: Node in shore.find_children("*Gulls", "", true, false):
		var gulls: BedShot = node as BedShot
		if gulls != null:
			assert_float(AmbienceZone.gain_for(get_tree(), gulls.layer_names())) \
					.override_failure_message("%s aren't hushed with the gulls." % gulls.name) \
					.is_less(0.9)
