extends GameTestSuite
## A room built into a hill keeps people on its floor, and nobody outside it.


func test_people_stand_on_the_rooms_floor_only_inside_it() -> void:
	var room: RoomFloor = RoomFloor.new()
	auto_free(room)
	room.size = Vector3(4.0, 2.5, 6.0)
	add_child(room)
	room.global_position = Vector3(10.0, 1.6, 12.0)
	var tree: SceneTree = get_tree()
	assert_float(RoomFloor.height_at(tree, Vector3(11.5, 1.6, 14.0))).is_equal_approx(1.6, 0.001)
	assert_bool(is_nan(RoomFloor.height_at(tree, Vector3(12.5, 1.6, 12.0)))).is_true()
	# The hill above the roof is still the hill.
	assert_bool(is_nan(RoomFloor.height_at(tree, Vector3(10.0, 7.0, 12.0)))).is_true()
