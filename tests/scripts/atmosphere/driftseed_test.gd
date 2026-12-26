extends GameTestSuite
## The driftseeds reward a quiet visitor without returning under their feet.


func test_a_startled_seed_needs_quiet_or_distance_to_return() -> void:
	var close: float = lerpf(Driftseed.APPROACH, Driftseed.STARTLE, 0.5)
	var beyond: float = lerpf(Driftseed.STARTLE, Driftseed.RESET, 0.5)
	var waited: float = Driftseed.STILL_TIME + 1.0
	assert_bool(Driftseed.should_hide(false, close, 0.0, 0.0)).is_true()
	assert_bool(Driftseed.should_hide(true, beyond, 0.0, 0.0)).is_true()
	assert_bool(Driftseed.should_hide(true, close, waited, 0.0)).is_false()
	assert_bool(Driftseed.should_hide(true, Driftseed.RESET + 1.0, 0.0, 0.0)).is_false()


func test_the_lookout_stays_empty_underfoot_even_after_a_long_wait() -> void:
	var waited: float = Driftseed.STILL_TIME * 10.0
	assert_bool(Driftseed.should_hide(true, 0.0, waited, 0.0)).is_true()
	assert_bool(Driftseed.should_hide(false, 0.0, waited, 0.0)).is_true()


func test_the_bold_one_returns_before_its_companions() -> void:
	var between: float = Driftseed.STILL_TIME + 0.5
	assert_bool(Driftseed.should_hide(true, Driftseed.STARTLE, between, 0.0)).is_false()
	assert_bool(Driftseed.should_hide(true, Driftseed.STARTLE, between, 1.0)).is_true()


# Clem walking past startles them as you would.
func test_whoever_is_nearest_is_the_visitor() -> void:
	var seed: Driftseed = auto_free(Driftseed.new())
	add_child(seed)
	var player: Node3D = auto_free(Node3D.new())
	add_child(player)
	player.global_position = Vector3(6.0, 0.0, 0.0)
	seed.set("_player", player)
	assert_vector(seed.call("_nearest_visitor")).is_equal(player.global_position)
	var other: Node3D = auto_free(Node3D.new())
	other.add_to_group(Crewmate.GROUP)
	add_child(other)
	other.global_position = Vector3(1.0, 0.0, 0.0)
	assert_vector(seed.call("_nearest_visitor")).is_equal(other.global_position)
	other.hide()
	assert_vector(seed.call("_nearest_visitor")).is_equal(player.global_position)
