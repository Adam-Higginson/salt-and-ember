extends GameTestSuite
## The editable line the island is built along (#330): it rebuilds once when
## the dragging stops, says when it is set up wrongly, and snaps to the ground.

var _rebuilds: int = 0


func _curve(points: Array[Vector3]) -> IslandCurve:
	var line: IslandCurve = auto_free(IslandCurve.new())
	line.curve = Curve3D.new()
	for at: Vector3 in points:
		line.curve.add_point(at)
	add_child(line)
	_rebuilds = 0
	line.rebuilt.connect(func() -> void: _rebuilds += 1)
	return line


func test_three_quick_changes_make_one_rebuild() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	line.curve.set_point_position(1, Vector3(6, 0, 0))
	line.curve.set_point_position(1, Vector3(7, 0, 0))
	line.curve.set_point_position(1, Vector3(8, 0, 0))
	assert_int(_rebuilds).is_equal(0)
	assert_bool(await wait_for_signal(line.rebuilt, 2.0)).is_true()
	await get_tree().create_timer(0.5).timeout
	assert_int(_rebuilds).is_equal(1)


func test_a_change_before_it_is_ready_does_not_build_it_twice() -> void:
	var line: IslandCurve = auto_free(IslandCurve.new())
	line.curve = Curve3D.new()
	line.rebuilt.connect(func() -> void: _rebuilds += 1)
	_rebuilds = 0
	# As a path laid just before the stream does, while the island is being made.
	line.tree_entered.connect(line._on_curve_changed)
	add_child(line)
	await get_tree().create_timer(IslandCurve.DEBOUNCE + 0.3).timeout
	assert_int(_rebuilds).is_equal(1)


func test_the_rebuild_button_rebuilds_now() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	line.rebuild_button.call()
	assert_int(_rebuilds).is_equal(1)


func test_changing_the_seed_rebuilds() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	line.seed_value = 7
	assert_int(_rebuilds).is_equal(1)


func test_handles_are_reported_as_ignored() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	new_test_terrain(0.0)
	assert_array(Array(line._get_configuration_warnings())).is_empty()
	line.curve.set_point_out(0, Vector3(1, 0, 1))
	var warnings: PackedStringArray = line._get_configuration_warnings()
	assert_bool(" ".join(warnings).contains("Handles are ignored")).is_true()


func test_too_few_points_and_no_terrain_are_reported() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0)])
	assert_bool(" ".join(line._get_configuration_warnings()).contains("two points")).is_true()
	line.curve.add_point(Vector3(3, 0, 0))
	assert_bool(" ".join(line._get_configuration_warnings()).contains("No terrain")).is_true()


func test_snapping_drops_points_onto_the_ground() -> void:
	new_test_terrain(4.0)
	var line: IslandCurve = _curve([Vector3(10, 9, 10), Vector3(15, -3, 10)])
	line.snap_points_to_ground()
	assert_float(line.curve.get_point_position(0).y).is_equal_approx(4.0, 0.01)
	assert_float(line.curve.get_point_position(1).y).is_equal_approx(4.0, 0.01)


func test_a_snapshot_puts_the_ground_back_exactly() -> void:
	var terrain: Terrain3D = new_test_terrain(2.0)
	var band: Rect2 = Rect2(10.0, 10.0, 6.0, 6.0)
	var before: Dictionary = IslandCurve.snapshot(terrain.data, band)
	assert_int(before.size()).is_equal(1)
	for at: Vector2 in IslandCurve.vertices_in(terrain, band):
		terrain.data.set_height(Vector3(at.x, 0.0, at.y), 9.0)
		IslandCurve.paint(terrain.data, at.x, at.y, 5)
	assert_float(GroundSnap.height_at(terrain, 12.0, 12.0)).is_equal_approx(9.0, 0.01)
	assert_int(terrain.data.get_control_base_id(Vector3(12.0, 0.0, 12.0))).is_equal(5)
	IslandCurve.restore(terrain.data, before)
	assert_float(GroundSnap.height_at(terrain, 12.0, 12.0)).is_equal_approx(2.0, 0.01)
	assert_int(terrain.data.get_control_base_id(Vector3(12.0, 0.0, 12.0))).is_equal(0)


func test_a_second_copy_takes_what_the_first_has_drawn_and_builds_nothing() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	var drawn: Node3D = Node3D.new()
	Unsaved.keep_in_world(line, drawn)
	var second: IslandCurve = _copy_of(line)
	assert_bool(second.take_over(line)).is_true()
	assert_object(drawn.get_parent()).is_same(second)
	add_child(second)
	# Rebuilding would have cleared it. What depends on the line still hears it's there.
	assert_bool(is_instance_valid(drawn)).is_true()
	assert_int(_rebuilds).is_equal(1)
	# Changed later, it draws itself like any other.
	second.rebuild()
	assert_bool(is_instance_valid(drawn)).is_false()


func test_a_copy_that_differs_takes_nothing() -> void:
	var line: IslandCurve = _curve([Vector3(0, 0, 0), Vector3(5, 0, 0)])
	var drawn: Node3D = Node3D.new()
	Unsaved.keep_in_world(line, drawn)
	var moved: IslandCurve = _copy_of(line)
	moved.curve.set_point_position(1, Vector3(6, 0, 0))
	var reseeded: IslandCurve = _copy_of(line)
	reseeded.seed_value = 9
	var elsewhere: IslandCurve = _copy_of(line)
	elsewhere.position.x = 1.0
	for other: IslandCurve in [moved, reseeded, elsewhere] as Array[IslandCurve]:
		assert_bool(other.take_over(line)).is_false()
	assert_object(drawn.get_parent()).is_same(line)


func _copy_of(line: IslandCurve) -> IslandCurve:
	var copy: IslandCurve = auto_free(IslandCurve.new())
	copy.curve = line.curve.duplicate() as Curve3D
	_rebuilds = 0
	copy.rebuilt.connect(func() -> void: _rebuilds += 1)
	return copy
