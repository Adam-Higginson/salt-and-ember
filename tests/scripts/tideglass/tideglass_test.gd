extends GameTestSuite

const DROP: PackedScene = preload("res://scenes/props/tideglass.tscn")
const FLAG: StringName = &"cove_tideglass_test"


func test_wall_blocks_pickup_and_mid_flight_restore_never_pays_twice() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	var wall: StaticBody3D = static_box(Vector3(3, 2, 0.08), Vector3(0, 1, -0.6))
	world.add_child(wall)
	var drop: Tideglass = DROP.instantiate() as Tideglass
	drop.found_flag = FLAG
	drop.player = player
	drop.position = Vector3.FORWARD * 1.1
	world.add_child(drop)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	assert_bool(Game.dialogue.is_set(FLAG)).is_false()
	assert_int(Game.pockets.coins).is_zero()
	wall.queue_free()
	await physics_ticks(runner, 4)
	assert_bool(Game.dialogue.is_set(FLAG)).is_true()
	assert_int(Game.pockets.coins).is_equal(1)
	var flags: Dictionary = Game.dialogue.to_dict()
	var purse: Dictionary = Game.pockets.to_dict()
	Game.dialogue.reset()
	Game.pockets.reset()
	assert_bool(drop.visible).is_true()
	Game.pockets.restore(purse)
	Game.dialogue.restore(flags)
	await physics_ticks(runner, 18)
	assert_bool(drop.visible).is_false()
	assert_int(Game.pockets.coins).is_equal(1)
	Game.dialogue.reset()
	Game.pockets.reset()


func test_sprinting_through_a_trail_collects_each_drop_once() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	for i: int in 3:
		var drop: Tideglass = DROP.instantiate() as Tideglass
		drop.player = player
		drop.found_flag = StringName("cove_tideglass_sprint_%d" % i)
		drop.position = Vector3.FORWARD * (2.0 + i * 1.5)
		world.add_child(drop)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 4)
	runner.simulate_action_press("sprint")
	await walk(runner, "move_up", 72)
	runner.simulate_action_release("sprint")
	assert_int(Game.pockets.coins).is_equal(3)
	await walk(runner, "move_down", 100)
	assert_int(Game.pockets.coins).is_equal(3)
	Game.dialogue.reset()
	Game.pockets.reset()
