extends GameTestSuite
## Tests for ShoreGuard (#294): you can wade and stand on the jetty, but not
## walk off the island into deep water.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _guard: ShoreGuard = null


func before_test() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	auto_free(root)
	_runner = scene_runner(root)
	hold_islanders_still(root)
	_world = root
	_guard = root.get_node(^"ShoreGuard") as ShoreGuard


func test_footfalls_follow_the_deck_then_meadow_earth_and_flagstones() -> void:
	await physics_ticks(_runner, 8)
	const Surface = preload("res://scripts/player/step_surface.gd")
	var player: Player3D = _guard.player
	assert_str(String(Surface.at(player, Vector3(38.3, 1.38, 6.5)))).is_equal("wood")
	assert_str(String(Surface.at(player, Vector3(6, 0.78, 2)))).is_equal("grass")
	assert_str(String(Surface.at(player, Vector3(40, 1.60, 18)))).is_equal("earth")
	assert_str(String(Surface.at(player, Vector3(36, 1.60, 26)))).is_equal("stone")


func test_the_jetty_deck_is_safe_over_deep_water() -> void:
	assert_bool(_guard.is_safe(Vector3(38.3, 1.4, 6.5))).is_true()


func test_the_land_is_safe_and_deep_water_is_not() -> void:
	assert_bool(_guard.is_safe(Vector3(30.0, 6.0, 40.0))).is_true()
	assert_bool(_guard.is_safe(Vector3(0.0, 0.0, -60.0))).is_false()


func test_off_the_map_is_never_safe() -> void:
	assert_bool(_guard.is_safe(Vector3(5000.0, 0.0, 5000.0))).is_false()


func test_you_are_put_back_when_you_walk_into_the_sea() -> void:
	# Landed on the jetty first, so there's somewhere you last stood.
	await physics_ticks(_runner, 40)
	var player: Player3D = _guard.player
	var safe: Vector3 = player.global_position
	place_player_3d(_runner, Vector3(-30.0, 0.0, -60.0))
	await physics_ticks(_runner, 3)
	assert_float(player.global_position.distance_to(safe)).is_less(1.0)


func test_walking_off_the_jettys_side_puts_you_back_on_its_planks() -> void:
	await physics_ticks(_runner, 5)
	var player: Player3D = _guard.player
	place_player_3d(_runner, Vector3(38.5, 1.2, 8.0))
	await physics_ticks(_runner, 30)
	assert_bool(player.is_on_floor()).is_true()
	# Off the side, over deep water: it falls, then is put back on the deck.
	place_player_3d(_runner, Vector3(40.4, 1.2, 8.0))
	await physics_ticks(_runner, 60)
	assert_float(player.global_position.distance_to(Vector3(38.5, 1.1, 8.0))).is_less(0.3)
	# And you can walk again from there (the title isn't holding you here).
	player.controls_enabled = true
	await walk(_runner, "move_down", 30)
	assert_float(player.global_position.z).is_greater(8.5)


func test_outward_jump_stays_over_the_jetty_even_with_air_steering() -> void:
	var player: Player3D = _guard.player
	place_player_3d(_runner, Vector3(38.5, 1.2, 8.0))
	await physics_ticks(_runner, 30)
	player.controls_enabled = true
	player.camera_rig.yaw = 0.0
	_runner.simulate_action_press("move_right")
	await physics_ticks(_runner, 6)
	_runner.simulate_action_press("jump")
	for tick: int in 16:
		await physics_ticks(_runner, 1)
		assert_bool(_guard.supported(player.global_position)).is_true()
	assert_bool(player.jumping).is_true()
	_runner.simulate_action_release("jump")
	for tick: int in 24:
		await physics_ticks(_runner, 1)
		assert_bool(_guard.supported(player.global_position)).is_true()
	_runner.simulate_action_release("move_right")
	await physics_ticks(_runner, 40)
	assert_bool(player.jumping).is_false()
	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.x).is_less(39.5)
	assert_float(player.travel.length()).is_zero()


func test_tapping_jump_stays_on_the_visible_planks() -> void:
	await _sprint_to_jetty_end(2)


func test_sprint_jump_stops_before_the_end_of_the_visible_planks() -> void:
	await _sprint_to_jetty_end(45)


func _sprint_to_jetty_end(held: int) -> void:
	var player: Player3D = _guard.player
	await physics_ticks(_runner, 30)
	player.controls_enabled = true
	player.camera_rig.yaw = 0.0
	_runner.simulate_action_press("move_up")
	_runner.simulate_action_press("sprint")
	await physics_ticks(_runner, 10)
	_runner.simulate_action_press("jump")
	for tick: int in 45:
		if tick == held:
			_runner.simulate_action_release("jump")
		await physics_ticks(_runner, 1)
		assert_float(player.global_position.z).is_greater(4.6)
	_runner.simulate_action_release("jump")
	_runner.simulate_action_release("sprint")
	_runner.simulate_action_release("move_up")
	assert_bool(player.is_on_floor()).is_true()


func test_lantern_rescues_at_home_without_losing_items() -> void:
	var player: Player3D = _guard.player
	await physics_ticks(_runner, 30)
	var safe: Vector3 = player.global_position
	var duel: Duellist = duellist_of(player)
	var tomato: Item = preload("res://data/items/tomato.tres")
	var first: ItemInstance = ItemInstance.new(tomato)
	var second: ItemInstance = ItemInstance.new(tomato)
	player.toolbar.add(first)
	player.toolbar.add(second)
	for drop: float in [19.0, 6.0]:
		duel.hearts.hurt(5)
		player.global_position = safe - Vector3.UP * drop
		player.landed.emit(drop, safe)
		assert_vector(player.global_position).is_equal_approx(safe, Vector3.ONE * 0.01)
		assert_int(duel.hearts.halves).is_equal(6)
		assert_bool(player.toolbar.get_items().has(first)).is_true()
		assert_bool(player.toolbar.get_items().has(second)).is_true()
	await physics_ticks(_runner, 5)


func test_shallows_follow_the_wave_without_changing_the_safe_limit() -> void:
	var sea: Sea = _world.get_node("SeaSurface") as Sea
	var spot: Vector3 = Vector3(38.3, 0.0, 6.5)
	sea.global_position.y -= FloatOnSea.surface_height(sea, spot)
	assert_bool(_guard.in_shallows(spot + Vector3.DOWN * 0.2)).is_true()
	assert_bool(_guard.in_shallows(spot + Vector3.UP * 0.1)).is_false()
	sea.global_position.y += 0.25
	assert_bool(_guard.in_shallows(spot + Vector3.UP * 0.1)).is_true()
	assert_bool(_guard.in_shallows(spot + Vector3.DOWN * 0.6)).is_false()
	assert_bool(_guard.in_shallows(spot + Vector3.UP * 1.3)).is_false()
	assert_bool(_guard.is_safe(Vector3(0.0, 0.0, -60.0))).is_false()


func test_you_are_helped_out_of_a_pocket_with_no_way_out() -> void:
	var player: Player3D = await _in_a_pocket()
	var dry: Vector3 = Vector3(6.0, 0.9, 2.0)
	var helped: Array[bool] = []
	_guard.brought_ashore.connect(func() -> void: helped.append(true))
	for action: String in ["move_up", "move_right", "move_down", "move_left", "move_up"]:
		await walk(_runner, action, 45)
	await physics_ticks(_runner, 60)
	assert_array(helped).has_size(1)
	assert_float(player.global_position.distance_to(dry)).is_less(6.0)
	assert_bool(player.controls_enabled).is_true()


func test_leaning_on_a_rock_in_the_shallows_is_left_alone() -> void:
	var player: Player3D = await _in_a_pocket()
	var helped: Array[bool] = []
	_guard.brought_ashore.connect(func() -> void: helped.append(true))
	await walk(_runner, "move_up", 240)
	assert_array(helped).is_empty()
	assert_float(player.global_position.y).is_less(_guard.deck_height)


# Walls all round you at the waterline, after standing on the meadow.
func _in_a_pocket() -> Player3D:
	var player: Player3D = _guard.player
	place_player_3d(_runner, Vector3(6.0, 0.9, 2.0))
	player.controls_enabled = true
	await physics_ticks(_runner, 20)
	var at: Vector3 = Vector3(-22.9, 0.12, 8.4)
	for side: int in 8:
		var wall: StaticBody3D = StaticBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1.4, 6.0, 0.4)
		shape.shape = box
		wall.add_child(shape)
		_world.add_child(wall)
		wall.global_position = at + Vector3.FORWARD.rotated(Vector3.UP, TAU * side / 8.0) * 0.75
		wall.rotation.y = TAU * side / 8.0
	place_player_3d(_runner, at)
	await physics_ticks(_runner, 10)
	return player
