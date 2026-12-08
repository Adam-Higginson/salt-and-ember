extends GameTestSuite
## Tests for the far islands on the opening shot's horizon (FarIsle).


func _isle(with_arch: bool = false) -> FarIsle:
	var isle: FarIsle = FarIsle.new()
	isle.arch = with_arch
	add_child(isle)
	auto_free(isle)
	return isle


func test_it_builds_a_strip_mesh() -> void:
	var isle: FarIsle = _isle()
	assert_object(isle.mesh).is_not_null()
	assert_int(isle.mesh.get_surface_count()).is_equal(1)


func test_the_skyline_fades_out_to_the_sea_at_both_ends() -> void:
	var isle: FarIsle = _isle()
	assert_float(isle.skyline_at(0.0)).is_equal_approx(0.0, 0.001)
	assert_float(isle.skyline_at(1.0)).is_equal_approx(0.0, 0.001)
	var top: float = 0.0
	for step: int in 101:
		top = maxf(top, isle.skyline_at(float(step) / 100.0))
	assert_float(top).is_greater(isle.height * 0.3)


func test_the_same_seed_gives_the_same_skyline() -> void:
	var first: FarIsle = _isle()
	var second: FarIsle = _isle()
	assert_float(first.skyline_at(0.4)).is_equal(second.skyline_at(0.4))
	second.seed_value = 99
	assert_float(first.skyline_at(0.4)).is_not_equal(second.skyline_at(0.4))


func test_only_an_arched_island_has_an_opening() -> void:
	var plain: FarIsle = _isle()
	assert_float(plain.opening_at(plain.arch_at)).is_equal(0.0)
	var arched: FarIsle = _isle(true)
	assert_float(arched.opening_at(arched.arch_at)).is_greater(0.0)
	assert_float(arched.opening_at(0.05)).is_equal(0.0)


func test_the_arch_stands_under_solid_land() -> void:
	var arched: FarIsle = _isle(true)
	assert_float(arched.skyline_at(arched.arch_at)).is_greater(
			arched.opening_at(arched.arch_at))
