extends GameTestSuite
## The breathing hole on the reef (#1143) throws whoever came up through the passage, and nobody
## who only sank in from above.


func test_only_the_passage_counts_as_coming_from_below() -> void:
	var vent: ReefVent = ReefVent.new()
	auto_free(vent)
	var passage: Vector3 = vent.passage
	var in_the_hole: Vector3 = Vector3(passage.x, -2.0, passage.z)

	assert_bool(vent.came_from_below(false, in_the_hole, 2.0)).is_false()
	assert_bool(vent.came_from_below(false, passage, 5.0)).is_true()
	assert_bool(vent.came_from_below(true, in_the_hole, 2.0)).is_true()
	# As deep, but out in the open sea.
	assert_bool(vent.came_from_below(false, passage + Vector3(30.0, 0.0, 0.0), 5.0)).is_false()
	# Up for air, and the passage has to be swum again.
	assert_bool(vent.came_from_below(true, in_the_hole, 0.2)).is_false()
