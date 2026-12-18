extends GameTestSuite
## Tests for [Sightline]: a wall between the camera and someone hides the
## body long before it hides the head, which is the whole reason this exists.


func test_a_wall_hides_the_body_while_the_head_still_clears_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	_wall(world, Vector3(10.0, 0.6, 0.0), Vector3(6.0, 1.2, 0.4))
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var space: PhysicsDirectSpaceState3D = player.get_viewport().world_3d.direct_space_state

	# Low and on the far side, as a seat looking up at a terrace.
	var answer: Dictionary = Sightline.look(space, Vector3(10.0, 0.9, -6.0),
			Vector3(10.0, 0.0, 4.0))

	# The head clears the wall and the rest of her does not: one ray at head
	# height would have called this spot fine.
	assert_int(answer["seen"]).is_less(Sightline.HEIGHTS.size())
	assert_int(answer["seen"]).is_greater(0)
	assert_str(str(answer["blocked_by"])).is_not_empty()


func test_nothing_in_the_way_means_every_height_is_seen() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var space: PhysicsDirectSpaceState3D = player.get_viewport().world_3d.direct_space_state

	var answer: Dictionary = Sightline.look(space, Vector3(10.0, 1.6, -6.0), Vector3(10.0, 0.0, 4.0))

	assert_int(answer["seen"]).is_equal(Sightline.HEIGHTS.size())
	assert_str(str(answer["blocked_by"])).is_empty()


func test_feet_are_put_on_the_ground_rather_than_left_hanging() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var space: PhysicsDirectSpaceState3D = player.get_viewport().world_3d.direct_space_state

	var found: Array[bool] = []
	var foot: Vector3 = Sightline.ground(space, Vector3(10.0, 9.0, 1.0), found)

	assert_bool(found[0]).is_true()
	assert_float(foot.y).is_less(1.0)


func test_a_sweep_puts_the_worst_spots_first_so_the_best_are_last() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	# A wall across half the ground that is swept.
	_wall(world, Vector3(10.0, 0.6, 2.0), Vector3(8.0, 1.2, 0.4))
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	var space: PhysicsDirectSpaceState3D = player.get_viewport().world_3d.direct_space_state

	var spots: Array[Dictionary] = Sightline.sweep(space, Vector3(10.0, 0.9, -6.0),
			Vector3(10.0, 0.0, 2.0), 6.0, 1.0)

	assert_array(spots).is_not_empty()
	var first: int = spots[0]["seen"]
	var last: int = spots[spots.size() - 1]["seen"]
	assert_int(first).is_less_equal(last)


func _wall(world: Node, at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.name = "TheWall"
	world.add_child(body)
	body.global_position = at
