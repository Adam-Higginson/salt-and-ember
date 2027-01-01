extends GameTestSuite
## Tests for the home island's warm shore sounds (#256): the waves follow the water's edge, each
## place has its own sound, and it all keeps the hours of the day. The sound itself isn't tested.

const SCENE: PackedScene = preload("res://scenes/audio/warm_shore_sound.tscn")


func _shore(parent: Node) -> Node3D:
	var shore: Node3D = SCENE.instantiate() as Node3D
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
	var shore: Node3D = auto_free(_shore(self))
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
	var shore: Node3D = auto_free(_shore(self))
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
	var shore: Node3D = auto_free(_shore(self))
	for node: Node in shore.find_children("*", "", true, false):
		var shot: BedShot = node as BedShot
		if shot == null:
			continue
		assert_object(shot.zone).is_same(shot.get_parent())
		assert_int(BedMix.within(shot.zone.global_position, shot.spots(),
				shot.audible_range).size()).override_failure_message(
				"%s can't be heard." % shot.name).is_greater(0)


func _amount(shore: Node3D, sound: NodePath, hour: float) -> float:
	return (shore.get_node(str(sound) + "/Hours") as SoundHours).amount_at(hour)


func test_each_part_of_the_day_has_its_own_voices() -> void:
	var shore: Node3D = auto_free(_shore(self))
	var dawn: float = 6.0
	var noon: float = 13.0
	var evening: float = 19.0
	var night: float = 23.5
	assert_float(_amount(shore, ^"TwinsBay/DawnChorus", dawn)).is_greater(0.5)
	assert_float(_amount(shore, ^"TwinsBay/DawnChorus", noon)).is_equal_approx(0.0, 0.01)
	assert_float(_amount(shore, ^"TwinsBay/Cicadas", dawn)).is_equal_approx(0.0, 0.01)
	assert_float(_amount(shore, ^"TwinsBay/Cicadas", noon)).is_greater(0.5)
	assert_float(_amount(shore, ^"TwinsBay/EveningBlackbird", evening)).is_greater(0.5)
	assert_float(_amount(shore, ^"TwinsBay/EveningBlackbird", noon)).is_equal_approx(0.0, 0.01)
	assert_float(_amount(shore, ^"TwinsBay/NightCrickets", night)).is_greater(0.5)
	assert_float(_amount(shore, ^"TwinsBay/NightCrickets", noon)).is_equal_approx(0.0, 0.01)


func test_no_day_bird_or_cicada_is_up_at_night_and_midnight_has_no_jump() -> void:
	var shore: Node3D = auto_free(_shore(self))
	for node: Node in shore.find_children("Hours", "", true, false):
		var hours: SoundHours = node as SoundHours
		var who: String = str(hours.get_parent().name)
		assert_float(hours.amount_at(0.0)).override_failure_message("%s jumps at midnight." % who) \
				.is_equal_approx(hours.amount_at(24.0), 0.01)
		for bird: String in ["bird", "Gulls", "Skylark", "Swifts", "Colony", "Cicadas", "Chorus"]:
			if who.contains(bird):
				assert_float(hours.amount_at(1.0)).override_failure_message(
						"%s is up at one in the morning." % who).is_equal_approx(0.0, 0.01)


func test_every_loop_and_call_that_lives_keeps_hours() -> void:
	var shore: Node3D = auto_free(_shore(self))
	for zone: Node in shore.get_children():
		for sound: Node in zone.get_children():
			var moored: bool = str(sound.name).begins_with("Boat")
			if (sound is ZoneLoop or sound is BedShot) and not moored:
				assert_bool(sound.has_node(^"Hours")).override_failure_message(
						"%s is the same all day and night." % sound.name).is_true()


func test_the_hour_sets_how_loud_a_loop_is_and_how_often_a_call_comes() -> void:
	var hours: SoundHours = SoundHours.new()
	hours.through_the_day = Curve.new()
	hours.through_the_day.max_domain = 24.0
	hours.through_the_day.max_value = 2.0
	hours.through_the_day.add_point(Vector2(0, 0), 0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	hours.through_the_day.add_point(Vector2(12, 2), 0, 0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	var loop: ZoneLoop = auto_free(ZoneLoop.new())
	loop.add_child(hours)
	hours.show_hour(3.0)
	assert_float(loop.gain).is_equal_approx(0.5, 0.05)
	hours.show_hour(12.0)
	assert_float(loop.gain).is_equal_approx(1.0, 0.01)
	var call: BedShot = auto_free(BedShot.new())
	hours.reparent(call, false)
	hours.show_hour(12.0)
	assert_float(call.often).is_equal_approx(2.0, 0.05)
	hours.show_hour(0.0)
	assert_float(call.often).is_equal_approx(0.0, 0.01)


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
	var shore: Node3D = auto_free(_shore(self))
	for node: Node in shore.find_children("*Gulls", "", true, false):
		var gulls: BedShot = node as BedShot
		if gulls != null:
			assert_float(AmbienceZone.gain_for(get_tree(), gulls.layer_names())) \
					.override_failure_message("%s aren't hushed with the gulls." % gulls.name) \
					.is_less(0.9)
