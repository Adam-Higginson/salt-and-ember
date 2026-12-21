extends GameTestSuite
## Tests for a character's own wetness (#747): it builds out in the rain,
## never under a roof, and it dries once out of the rain, faster by a fire;
## and every character has their own.

const WEATHER: String = "res://scenes/prototype/weather/weather.tscn"


func test_the_rain_soaks_someone_out_in_it_and_harder_rain_soaks_faster() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	var drizzled: float = soaking.next(0.0, 5.0, 0.3, false, false)
	var poured: float = soaking.next(0.0, 5.0, 1.0, false, false)

	assert_float(drizzled).is_greater(0.0)
	assert_float(poured).is_greater(drizzled)
	assert_float(soaking.next(0.0, soaking.soak_seconds * 2.0, 1.0, false, false)).is_equal(1.0)


func test_under_a_roof_the_rain_soaks_no_one() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	assert_float(soaking.next(0.0, 10.0, 1.0, true, false)).is_zero()
	assert_float(soaking.next(0.5, 10.0, 1.0, true, false)).is_less(0.5)


func test_out_of_the_rain_they_dry_slowly_and_faster_by_a_fire() -> void:
	var soaking: Soaking = Soaking.new()
	auto_free(soaking)

	var indoors: float = soaking.next(1.0, 20.0, 0.0, true, false)
	var by_fire: float = soaking.next(1.0, 20.0, 0.0, true, true)

	assert_float(indoors).is_less(1.0)
	assert_float(by_fire).is_less(indoors)
	# Drying is slower than soaking: someone who comes in dripping stays wet a while.
	assert_float(1.0 - indoors).is_less(soaking.next(0.0, 20.0, 1.0, false, false))
	assert_float(soaking.next(1.0, soaking.dry_seconds * 2.0, 0.0, true, false)).is_zero()


func test_someone_out_in_the_storm_soaks_and_under_a_roof_stops() -> void:
	var weather: Weather = (load(WEATHER) as PackedScene).instantiate() as Weather
	auto_free(weather)
	add_child(weather)
	weather.intensity = 1.0
	var body: Node3D = Node3D.new()
	auto_free(body)
	add_child(body)
	var soaking: Soaking = Soaking.new()
	soaking.soak_seconds = 0.5
	body.add_child(soaking)

	await _frames(48)

	assert_float(soaking.soaked).is_greater(0.5)

	_new_zone(body.global_position + Vector3.UP * Soaking.HEAD_HEIGHT, Vector3(4.0, 4.0, 4.0))
	await _frames(24)
	var under: float = soaking.soaked
	await _frames(24)

	assert_float(soaking.soaked).is_less_equal(under)


func test_soaking_reaches_the_springs_in_the_hair() -> void:
	var weather: Weather = (load(WEATHER) as PackedScene).instantiate() as Weather
	auto_free(weather)
	add_child(weather)
	weather.intensity = 1.0
	var body: Node3D = Node3D.new()
	auto_free(body)
	add_child(body)
	var hair: HairSprings = HairSprings.new()
	body.add_child(hair)
	var soaking: Soaking = Soaking.new()
	soaking.soak_seconds = 0.5
	body.add_child(soaking)

	await _frames(48)

	assert_float(hair.soaked).is_greater(0.5)


func test_every_character_carries_its_own_wetness() -> void:
	var model: CharacterModel = CharacterModel.new()
	auto_free(model)
	add_child(model)

	assert_object(model.soaking).is_not_null()
	assert_float(model.soaking.soaked).is_zero()


# A roof in the tree, freed after the test, at [param at] with a box of
# [param size].
func _new_zone(at: Vector3, size: Vector3) -> ShelterZone:
	var zone: ShelterZone = ShelterZone.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	auto_free(zone)
	add_child(zone)
	zone.global_position = at
	return zone


# Waits [param count] frames: the wetness changes as the game's clock runs.
func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame
