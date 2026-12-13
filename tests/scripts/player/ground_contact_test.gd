extends GameTestSuite

const Surface = preload("res://scripts/player/step_surface.gd")
const Foley = preload("res://scripts/player/step_sound.gd")


func test_moving_across_an_authored_floor_and_stopping() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var floor_node: Node = player.get_parent().get_child(0)
	floor_node.set_meta(&"step_surface", "wood")
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var heard: Array[StringName] = []
	player._contact.sounded.connect(func(kind: StringName, _land: bool, _skid: bool) -> void:
		heard.append(kind))
	await physics_ticks(runner, 5)
	assert_array(heard).is_empty()
	await walk(runner, "move_up", 65)
	assert_int(heard.size()).is_greater(1)
	assert_str(String(heard[0])).is_equal("wood")
	floor_node.set_meta(&"step_surface", "shingle")
	await walk(runner, "move_down", 45)
	assert_str(String(heard[-1])).is_equal("shingle")
	player.controls_enabled = false
	heard.clear()
	await walk(runner, "move_up", 35)
	assert_array(heard).is_empty()


func test_one_ground_contact_after_a_jump_and_none_in_flight() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var events: Array[bool] = []
	player._contact.sounded.connect(func(_kind: StringName, landing: bool, _skid: bool) -> void:
		events.append(landing))
	await physics_ticks(runner, 4)
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 5)
	assert_bool(player.is_on_floor()).is_false()
	assert_array(events).is_empty()
	runner.simulate_action_release("jump")
	await physics_ticks(runner, 50)
	assert_array(events).contains_exactly([true])


func test_surface_palettes_are_independent_of_texture_order() -> void:
	assert_str(String(Surface.painted("Meadow"))).is_equal("grass")
	assert_str(String(Surface.painted("Flagstones"))).is_equal("stone")
	assert_str(String(Surface.painted("Unpainted"))).is_equal("earth")
	for kind: StringName in Surface.KINDS:
		var first: AudioStreamWAV = Foley.clip(kind, 0)
		assert_bool(first == Foley.clip(kind, 0)).is_true()
		assert_bool(first.data != Foley.clip(kind, 1).data).is_true()
