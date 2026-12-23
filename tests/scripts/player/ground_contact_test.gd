extends GameTestSuite

const Surface = preload("res://scripts/player/step_surface.gd")
const Foley = preload("res://scripts/player/step_sound.gd")
const Feet = preload("res://scripts/art/grounded_feet.gd")


func test_heel_and_toe_clear_the_visible_slab_without_changing_the_floor() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var stones: PathStones = PathStones.new()
	player.get_parent().add_child(stones)
	var line: PathLine = PathLine.new()
	line.steps.append(Vector4(-1.0, 0.0, -1.0, 0.2))
	line.step_sizes.append(Vector2(0.15, 0.4))
	stones.build(IslandPath.STONE_MATERIAL, [line])
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var spot: Transform3D = stones.placed["Steps"][0]
	var at: Vector3 = spot.origin
	at.y = 0.0
	var top: float = PathStones.top_at(get_tree(), at)
	assert_float(top).is_between(spot.origin.y, spot.origin.y + 0.015)
	assert_str(String(Surface.at(player, at))).is_equal("stone")
	assert_bool(is_finite(PathStones.top_at(get_tree(), at + Vector3.UP))).is_false()
	var feet: Feet = Feet.new()
	feet.active = false
	feet.player = player
	feet.hips = -1
	player.add_child(feet)
	feet._contacts[0] = 1.0
	var outside: Vector3 = at + spot.basis.z.normalized() * 0.29
	assert_bool(is_finite(PathStones.top_at(get_tree(), outside))).is_false()
	assert_float(feet._tread_lift(outside, at, 0)).is_greater(0.04)
	assert_float(feet._tread_lift(at, outside, 0)).is_greater(0.04)
	var edge: Vector3 = at + spot.basis.z * 0.51
	assert_bool(is_finite(PathStones.top_at(get_tree(), edge))).is_false()
	assert_bool(is_finite(PathStones.top_at(get_tree(), edge, spot.basis.z * 0.15))).is_true()
	feet._contacts[0] = 0.0
	assert_float(feet._tread_lift(at, at, 0)).is_greater(top + 0.02)
	assert_float(feet._tread_lift(at + Vector3.UP, outside + Vector3.UP, 0)).is_zero()
	stones.hide()
	assert_float(feet._tread_lift(at, outside, 0)).is_zero()
	assert_str(String(Surface.at(player, at))).is_equal("earth")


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


func test_every_footstep_is_made_before_its_needed() -> void:
	Foley.finish()
	Foley._clips.clear()

	Foley.prepare()
	# A step taken meanwhile shares the clip the other thread makes.
	var early: AudioStreamWAV = Foley.clip(&"sand", 0)
	Foley.finish()

	for kind: StringName in Surface.KINDS:
		for take: int in Foley.TAKES:
			assert_bool(Foley._clips.has("%s%d" % [kind, take])).is_true()
	assert_bool(Foley.clip(&"sand", 0) == early).is_true()
