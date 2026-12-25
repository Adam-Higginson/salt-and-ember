extends GameTestSuite
## Tests for Player3D: walking relative to the camera, facing, gravity,
## walls, and riding the sailing ship's deck.

const PLAYER_SCENE: String = "res://scenes/prototype/player.tscn"
const SHIP_SCENE: String = "res://scenes/prototype/ship.tscn"
const StairGait = preload("res://scripts/player/stair_gait.gd")
## Where the player stands on the ship's aft deck, in the ship's own space.
const ON_DECK: Vector3 = Vector3(1.5, 5.35, 11.0)
const NEAR: Vector3 = Vector3(0.05, 0.05, 0.05)
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")


# --- Camera-relative directions -----------------------------------------------

func test_up_walks_the_way_the_camera_faces() -> void:
	# Yaw 0 looks along -Z.
	assert_vector(Player3D.camera_relative(Vector2.UP, 0.0)).is_equal_approx(
			Vector3.FORWARD, NEAR)
	# A quarter turn left looks along -X.
	assert_vector(Player3D.camera_relative(Vector2.UP, PI / 2.0)).is_equal_approx(
			Vector3.LEFT, NEAR)
	# Half a turn looks along +Z.
	assert_vector(Player3D.camera_relative(Vector2.UP, PI)).is_equal_approx(
			Vector3.BACK, NEAR)


func test_right_and_down_are_relative_to_the_camera_too() -> void:
	assert_vector(Player3D.camera_relative(Vector2.RIGHT, 0.0)).is_equal_approx(
			Vector3.RIGHT, NEAR)
	assert_vector(Player3D.camera_relative(Vector2.DOWN, 0.0)).is_equal_approx(
			Vector3.BACK, NEAR)
	assert_vector(Player3D.camera_relative(Vector2.RIGHT, PI / 2.0)).is_equal_approx(
			Vector3.FORWARD, NEAR)


func test_directions_stay_flat_and_keep_their_length() -> void:
	var input: Vector2 = Vector2(0.6, -0.8)

	var direction: Vector3 = Player3D.camera_relative(input, 1.234)

	assert_float(direction.y).is_equal(0.0)
	assert_float(direction.length()).is_equal_approx(1.0, 0.001)


func test_no_input_means_no_direction() -> void:
	assert_vector(Player3D.camera_relative(Vector2.ZERO, 2.0)).is_equal(Vector3.ZERO)


# --- Walking ------------------------------------------------------------------

func test_forward_walks_the_way_the_camera_faces() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	# Turn the camera a quarter turn left, so it looks along -X.
	(player.get_node("CameraRig") as CameraRig).yaw = PI / 2.0
	var start: Vector3 = player.global_position

	await walk(runner, "move_up", 30)

	var moved: Vector3 = player.global_position - start
	assert_float(moved.length()).is_greater(1.0)
	assert_vector(moved.normalized()).is_equal_approx(Vector3.LEFT, NEAR)


func test_up_walks_away_from_a_fixed_camera() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var zone: CameraZone = _add_far_zone(player)
	player.camera_rig.enter_zone(zone)
	await physics_ticks(runner, 5)
	var start: Vector3 = player.global_position

	await walk(runner, "move_up", 30)

	var moved: Vector3 = player.global_position - start
	assert_float(moved.length()).is_greater(1.0)
	assert_vector(moved.normalized()).is_equal_approx(Vector3.LEFT, NEAR)


func test_keeps_its_heading_when_the_camera_switches_mid_walk() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var zone: CameraZone = _add_far_zone(player)
	await physics_ticks(runner, 5)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 10)

	# The camera switches to the shot looking along -X while up is held.
	player.camera_rig.enter_zone(zone)
	var switched_at: Vector3 = player.global_position
	await physics_ticks(runner, 20)
	runner.simulate_action_release("move_up")
	await physics_ticks(runner, 2)

	# Still walking along -Z, the way the free camera looked.
	var moved: Vector3 = player.global_position - switched_at
	assert_float(moved.length()).is_greater(1.0)
	assert_vector(moved.normalized()).is_equal_approx(Vector3.FORWARD, NEAR)


# The view turns by itself to show a launcher ring (#996). That mustn't bend the walk, and
# mustn't leave the stick stuck once they look round for themselves.
func test_walks_straight_on_while_the_view_shows_something_until_you_turn_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var rig: CameraRig = player.camera_rig
	# A turn made just before doesn't count against the hold.
	rig.orbit(1.0, 0.0)
	rig.yaw = 0.0
	Input.action_press("move_up")
	await physics_ticks(runner, 20)
	rig.show_point(player.global_position + Vector3(-20.0, 5.0, 0.0))
	await physics_ticks(runner, 40)
	assert_float(rig.view_yaw).is_greater(1.0)
	assert_vector(player.stick_direction()).is_not_equal(Vector3.FORWARD)
	assert_vector(player.velocity.slide(Vector3.UP).normalized()).is_equal_approx(
			Vector3.FORWARD, NEAR)

	rig.orbit(30.0, 0.0)
	await physics_ticks(runner, 40)
	var view: Vector3 = Player3D.camera_relative(Vector2.UP, rig.view_yaw)
	assert_vector(player.velocity.slide(Vector3.UP).normalized()).is_equal_approx(view, NEAR)
	Input.action_release("move_up")


# Pressed just after landing, with the view still swinging round: straight, not an arc.
func test_a_direction_pressed_while_the_view_turns_goes_where_it_is_turning() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var rig: CameraRig = player.camera_rig
	rig.yaw = 0.0
	rig.show_point(player.global_position + Vector3(-20.0, 5.0, 0.0))
	await physics_ticks(runner, 5)
	Input.action_press("move_up")
	await physics_ticks(runner, 20)
	assert_vector(player.velocity.slide(Vector3.UP).normalized()).is_equal_approx(
			Vector3.LEFT, NEAR)
	Input.action_release("move_up")


func test_holding_sprint_goes_further_by_the_sprint_factor() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var start: Vector3 = player.global_position
	await walk(runner, "move_up", 30)
	var walked: float = player.global_position.distance_to(start)

	start = player.global_position
	runner.simulate_action_press("sprint")
	await walk(runner, "move_up", 30)
	runner.simulate_action_release("sprint")
	var sprinted: float = player.global_position.distance_to(start)

	assert_float(sprinted / walked).is_equal_approx(player.sprint_factor, 0.15)


# Garden steps barely slow anybody by their slope, but the boots still have to
# find a tread each step.
func test_a_gentle_flight_is_taken_no_faster_than_its_treads_allow() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var flight: StairFlight = StairFlight.new()
	flight.steps = 14
	flight.step_height = 0.02
	flight.step_depth = 0.46
	flight.first_height = 0.02
	flight.landing_height = 0.3
	flight.width = 4.0
	player.get_parent().add_child(flight)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	for sprinting: bool in [false, true]:
		player.global_position = flight.to_global(Vector3(0.0, 0.05, -1.0))
		player.camera_rig.yaw = 0.0
		if sprinting:
			runner.simulate_action_press("sprint")
		await walk(runner, "move_up", 20)
		runner.simulate_action_press("move_up")
		await physics_ticks(runner, 5)
		var limit: float = StairGait.pace_limit(flight, sprinting) \
				/ cos(deg_to_rad(flight.steepness()))
		# Slower than the flat would have them go, or there is nothing to see.
		assert_float(limit).is_less(
				player.speed * (player.sprint_factor if sprinting else 1.0))
		assert_float(Vector2(player.velocity.x, player.velocity.z).length()) \
				.is_equal_approx(limit, 0.1)
		runner.simulate_action_release("move_up")
		runner.simulate_action_release("sprint")


# Where the treads don't ask for anything slower than the slope does, the run up
# to a flight is only the slope's: nothing is taken off it twice.
func test_the_way_up_to_a_cottage_stair_is_slowed_only_by_its_slope() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var flight: StairFlight = StairFlight.new()
	flight.steps = 19
	flight.step_height = 0.1815
	flight.step_depth = 0.26
	flight.first_height = 0.17
	flight.landing_height = 3.63
	flight.width = 4.0
	player.get_parent().add_child(flight)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	for sprinting: bool in [false, true]:
		if sprinting:
			runner.simulate_action_press("sprint")
		var flat: float = player.speed * (player.sprint_factor if sprinting else 1.0)
		# Just onto the treads, and halfway along the run up to them.
		var on_the_treads: float = await _pace_at(player, runner, flight, 0.2)
		assert_float(on_the_treads).is_less(flat)
		var halfway: float = await _pace_at(player, runner, flight, -StairFlight.APPROACH * 0.5)
		assert_float(halfway).is_equal_approx(lerpf(flat, on_the_treads, 0.5), 0.02)
		runner.simulate_action_release("sprint")


# How fast they would go standing [param along] a flight, facing up it.
func _pace_at(player: Player3D, runner: GdUnitSceneRunner, flight: StairFlight,
		along: float) -> float:
	player.global_position = flight.to_global(Vector3(0.0, 0.05, -along))
	player.velocity = Vector3.ZERO
	player.face_towards(player.global_position - flight.global_basis.z)
	await physics_ticks(runner, 10)
	assert_bool(player.is_on_floor()).is_true()
	assert_object(player.stairs).is_same(flight)
	return player.move_speed


func test_you_cant_sprint_while_stumbling() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	runner.simulate_action_press("sprint")

	player.knock_back(Vector3.ZERO, 1.0)

	assert_bool(player.is_sprinting()).is_false()
	assert_float(player.move_speed).is_equal(player.speed)
	runner.simulate_action_release("sprint")


func test_follows_the_new_camera_after_letting_go() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	var zone: CameraZone = _add_far_zone(player)
	await physics_ticks(runner, 5)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 5)
	player.camera_rig.enter_zone(zone)
	# walk() presses again, then lets go.
	await walk(runner, "move_up", 5)
	var start: Vector3 = player.global_position

	await walk(runner, "move_up", 30)

	var moved: Vector3 = player.global_position - start
	assert_vector(moved.normalized()).is_equal_approx(Vector3.LEFT, NEAR)


func test_turning_the_free_camera_mid_walk_still_steers() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 5)

	# Turn the free camera a quarter turn left without letting go.
	player.camera_rig.yaw = PI / 2.0
	await physics_ticks(runner, 1)
	var turned_at: Vector3 = player.global_position
	await physics_ticks(runner, 20)
	runner.simulate_action_release("move_up")
	await physics_ticks(runner, 2)

	var moved: Vector3 = player.global_position - turned_at
	assert_vector(moved.normalized()).is_equal_approx(Vector3.LEFT, NEAR)


func test_is_walking_only_while_moving() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	assert_bool(player.is_walking).is_false()

	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 3)
	assert_bool(player.is_walking).is_true()

	runner.simulate_action_release("move_up")
	await physics_ticks(runner, 2)
	assert_bool(player.is_walking).is_false()


# --- Toolbar -----------------------------------------------------------------

func test_starts_with_the_knife_selected() -> void:
	var player: Player3D = new_player_3d_on_floor()
	scene_runner(player.get_parent())

	assert_object(player.toolbar.selected_tool()).is_same(KNIFE)
	assert_bool(player.arms.is_empty()).is_true()


func test_arms_is_the_toolbar() -> void:
	var player: Player3D = new_player_3d_on_floor()
	assert_object(player.arms).is_same(player.toolbar)


func test_carries_several_items_holding_the_last_picked_up() -> void:
	var player: Player3D = new_player_3d_on_floor()
	assert_bool(player.arms.add(ItemInstance.new(TOMATO))).is_true()
	assert_bool(player.arms.add(ItemInstance.new(LETTUCE))).is_true()
	assert_int(player.arms.size()).is_equal(2)
	assert_object(player.arms.top().item).is_same(LETTUCE)


func test_the_rotate_stack_key_does_nothing_in_3d() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.arms.add(ItemInstance.new(TOMATO))
	var lettuce: ItemInstance = ItemInstance.new(LETTUCE)
	player.arms.add(lettuce)

	await press(runner, "rotate_stack")

	assert_object(player.arms.top()).is_same(lettuce)


func test_slot_keys_select_toolbar_slots() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await press(runner, "select_slot_3")
	assert_int(player.toolbar.selected_index).is_equal(2)

	await press(runner, "select_slot_12")
	assert_int(player.toolbar.selected_index).is_equal(11)

	await press(runner, "select_slot_next")
	assert_int(player.toolbar.selected_index).is_equal(0)

	await press(runner, "select_slot_previous")
	assert_int(player.toolbar.selected_index).is_equal(11)


func test_faces_the_way_it_walks() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	await walk(runner, "move_right", 30)

	assert_vector(player.facing).is_equal_approx(Vector3.RIGHT, NEAR)


func test_keeps_facing_the_same_way_after_stopping() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await walk(runner, "move_down", 30)

	await physics_ticks(runner, 30)

	assert_vector(player.facing).is_equal_approx(Vector3.BACK, NEAR)


func test_jump_rises_once_and_lands_while_held() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var ground: float = player.position.y
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 16)
	assert_bool(player.jumping).is_true()
	assert_float(player.position.y - ground).is_equal_approx(player.jump_height, 0.09)
	await physics_ticks(runner, 30)
	runner.simulate_action_release("jump")
	assert_bool(player.is_on_floor()).is_true()
	assert_bool(player.jumping).is_false()


func test_release_during_ascent_varies_height_without_a_second_boost() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var ground: float = player.position.y
	var peaks: Array[float] = []
	for held: int in [2, 8, 20]:
		runner.simulate_action_press("jump")
		var peak: float = 0.0
		for tick: int in 40:
			if tick == held:
				runner.simulate_action_release("jump")
			if held == 2 and tick == 5:
				var before: float = player.velocity.y
				runner.simulate_action_press("jump")
				assert_float(player.velocity.y).is_less_equal(before)
			await physics_ticks(runner, 1)
			peak = maxf(peak, player.position.y - ground)
		runner.simulate_action_release("jump")
		assert_bool(player.is_on_floor()).is_true()
		peaks.append(peak)
	assert_float(peaks[0]).is_between(0.25, 0.5)
	assert_float(peaks[1]).is_between(peaks[0] + 0.05, peaks[2] - 0.04)
	assert_float(peaks[2]).is_equal_approx(player.jump_height, 0.05)


func test_jump_just_after_leaving_a_ledge_still_takes_off() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	player.global_position.x = 21.0
	await physics_ticks(runner, 2)
	assert_bool(player.is_on_floor()).is_false()
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 2)
	runner.simulate_action_release("jump")
	assert_bool(player.jumping).is_true()
	assert_float(player.velocity.y).is_greater(0.0)


func test_jump_pressed_just_before_landing_is_buffered() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 23)
	runner.simulate_action_release("jump")
	await physics_ticks(runner, 8)
	assert_bool(player.is_on_floor()).is_false()
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 9)
	runner.simulate_action_release("jump")
	assert_bool(player.jumping).is_true()
	assert_float(player.velocity.y).is_greater(0.0)


func test_jump_during_dialogue_does_not_carry_over() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	player.controls_enabled = false
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 2)
	runner.simulate_action_release("jump")
	player.controls_enabled = true
	await physics_ticks(runner, 3)
	assert_bool(player.is_on_floor()).is_true()


func test_sailing_alone_makes_no_footsteps_but_walking_plays_wood() -> void:
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3.ZERO)
	curve.add_point(Vector3(0, 0, -200))
	var rig: Array[Node3D] = _new_ship_with_player(curve)
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	var steps: Array[StringName] = []
	player._contact.sounded.connect(func(kind: StringName, _land: bool, _skid: bool) -> void:
		steps.append(kind))
	ship.set_sail()
	await physics_ticks(runner, 50)
	assert_array(steps).is_empty()
	await walk(runner, "move_up", 40)
	assert_array(steps).is_not_empty()
	assert_str(String(steps[0])).is_equal("wood")


func test_jump_keeps_the_sailing_decks_momentum() -> void:
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3.ZERO)
	curve.add_point(Vector3(0, 0, -200))
	var rig: Array[Node3D] = _new_ship_with_player(curve)
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	ship.set_sail()
	await physics_ticks(runner, 40)
	var start: Vector3 = ship.to_local(player.global_position)
	runner.simulate_action_press("jump")
	await physics_ticks(runner, 14)
	runner.simulate_action_release("jump")
	assert_bool(player.jumping).is_true()
	await physics_ticks(runner, 30)
	assert_bool(player.is_on_floor()).is_true()
	assert_vector(ship.to_local(player.global_position)).is_equal_approx(start, Vector3.ONE * 0.2)


func test_movement_accelerates_and_reverses_promptly() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	runner.simulate_action_press("move_up")
	await physics_ticks(runner, 2)
	assert_float(player.travel.length()).is_between(0.1, player.speed - 0.1)
	await physics_ticks(runner, 9)
	assert_float(player.travel.length()).is_equal_approx(player.speed, 0.05)
	runner.simulate_action_release("move_up")
	runner.simulate_action_press("move_down")
	await physics_ticks(runner, 7)
	runner.simulate_action_release("move_down")
	assert_float(player.travel.z).is_greater(0.0)


func test_stops_when_the_input_is_released() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	await walk(runner, "move_up", 20)
	var stopped_at: Vector3 = player.global_position

	await physics_ticks(runner, 20)

	assert_float(player.global_position.distance_to(stopped_at)).is_less(0.16)
	assert_float(player.travel.length()).is_zero()


func test_falls_onto_the_floor() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	place_player_3d(runner, Vector3(0, 3, 0))

	# A 3 m fall takes under a second.
	await physics_ticks(runner, 60)

	assert_bool(player.is_on_floor()).is_true()
	assert_float(player.global_position.y).is_equal_approx(0.0, 0.05)


func test_a_wall_stops_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node3D = player.get_parent() as Node3D
	# A wall whose near face is 2 m in front of the player (along -Z).
	world.add_child(static_box(Vector3(10, 4, 1), Vector3(0, 2, -2.5)))
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)

	await walk(runner, "move_up", 60)

	# Stopped by the wall: the capsule's 0.4 m radius away from its face.
	assert_float(player.global_position.z).is_equal_approx(-1.6, 0.05)


# --- Riding the ship ----------------------------------------------------------

func test_stays_on_the_deck_while_the_ship_sails_straight() -> void:
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3.ZERO)
	curve.add_point(Vector3(0, 0, -200))
	var rig: Array[Node3D] = _new_ship_with_player(curve)
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	# Let the player land on deck first.
	await physics_ticks(runner, 10)
	var on_deck: Vector3 = ship.to_local(player.global_position)
	ship.set_sail()

	await physics_ticks(runner, 120)

	assert_float(ship.global_position.length()).is_greater(5.0)
	assert_bool(player.is_on_floor()).is_true()
	assert_vector(ship.to_local(player.global_position)).is_equal_approx(
			on_deck, Vector3(0.1, 0.1, 0.1))


func test_stays_on_the_deck_while_the_ship_turns() -> void:
	# A quarter circle to the left, about 40 m long.
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3.ZERO, Vector3.ZERO, Vector3(0, 0, -15))
	curve.add_point(Vector3(-25, 0, -25), Vector3(15, 0, 0), Vector3.ZERO)
	var rig: Array[Node3D] = _new_ship_with_player(curve, 6.0)
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	await physics_ticks(runner, 10)
	var on_deck: Vector3 = ship.to_local(player.global_position)
	ship.set_sail()

	await physics_ticks(runner, 240)

	# The ship has turned well round, and the player turned with it.
	assert_float(-ship.global_basis.z.x).is_less(-0.5)
	assert_bool(player.is_on_floor()).is_true()
	assert_vector(ship.to_local(player.global_position)).is_equal_approx(
			on_deck, Vector3(0.2, 0.1, 0.2))


# A camera zone far from the player, so only direct enter_zone calls use it,
# with an instant glide. Its shot looks along -X (a quarter turn left).
func _add_far_zone(player: Player3D) -> CameraZone:
	var shot: Transform3D = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 3, 0))
	var zone: CameraZone = new_camera_zone(Vector3(2, 2, 2), Vector3(15, 1, 15), shot)
	player.get_parent().add_child(zone)
	player.camera_rig.blend_seconds = 0.0
	return zone


# A ship moored at the start of [param curve], and a player on its aft deck.
# Returns [ship, player]. Hand the ship's parent to scene_runner to start it.
func _new_ship_with_player(curve: Curve3D, speed: float = 3.0) -> Array[Node3D]:
	var world: Node3D = Node3D.new()
	auto_free(world)
	var route: Path3D = Path3D.new()
	route.curve = curve
	world.add_child(route)
	var ship: Ship = (load(SHIP_SCENE) as PackedScene).instantiate() as Ship
	ship.route = route
	ship.speed = speed
	ship.sail_on_ready = false
	world.add_child(ship)
	var player: Player3D = (load(PLAYER_SCENE) as PackedScene).instantiate() as Player3D
	# The ship starts at the origin facing -Z, so ship space is world space here.
	player.position = ON_DECK
	world.add_child(player)
	return [ship, player]


func test_holding_forward_pulls_you_onto_a_low_bank() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node3D = player.get_parent() as Node3D
	player.shore = ShoreGuard.new()
	player.shore.player = player
	world.add_child(player.shore)
	world.add_child(static_box(Vector3(5, 0.9, 4), Vector3(0, 0.45, -3.0)))
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	await walk(runner, "move_up", 55)
	await physics_ticks(runner, 10)
	assert_float(player.position.y).is_equal_approx(0.9, 0.05)
	assert_bool(player.is_on_floor()).is_true()


func test_a_low_ceiling_blocks_the_pull_up() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node3D = player.get_parent() as Node3D
	player.shore = ShoreGuard.new()
	player.shore.player = player
	world.add_child(player.shore)
	world.add_child(static_box(Vector3(5, 0.9, 4), Vector3(0, 0.45, -3.0)))
	world.add_child(static_box(Vector3(5, 0.2, 6), Vector3(0, 2.2, -2.0)))
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 5)
	await walk(runner, "move_up", 55)
	assert_float(player.position.y).is_less(0.05)
	assert_float(player.position.z).is_greater(-0.7)
