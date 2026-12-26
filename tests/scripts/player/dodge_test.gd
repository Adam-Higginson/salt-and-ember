extends GameTestSuite
## Tests for Dodge: Interact with nothing in front jumps out of the way.
## Locked on, the stick picks a sidehop, backflip or roll; not locked on, a
## roll the way you're walking. Never while a cut is on its way to landing.
##
## The player stands at the origin facing -Z, the camera behind them, so
## "move_right" points along +X.

const AHEAD: Vector3 = Vector3(0, 0, -4)


# --- Which dodge -------------------------------------------------------------------

func test_locked_on_left_and_right_sidehop() -> void:
	var facing: Vector3 = Vector3.FORWARD
	assert_int(Dodge.kind_for(Vector3.RIGHT, facing, true)).is_equal(Dodge.Kind.SIDEHOP_RIGHT)
	assert_int(Dodge.kind_for(Vector3.LEFT, facing, true)).is_equal(Dodge.Kind.SIDEHOP_LEFT)


func test_locked_on_back_or_nothing_backflips() -> void:
	var facing: Vector3 = Vector3.FORWARD
	assert_int(Dodge.kind_for(Vector3.BACK, facing, true)).is_equal(Dodge.Kind.BACKFLIP)
	assert_int(Dodge.kind_for(Vector3.ZERO, facing, true)).is_equal(Dodge.Kind.BACKFLIP)


func test_locked_on_forward_rolls() -> void:
	assert_int(Dodge.kind_for(Vector3.FORWARD, Vector3.FORWARD, true)).is_equal(Dodge.Kind.ROLL)


func test_the_stick_counts_against_the_way_you_face() -> void:
	# Facing +X, the stick pushed along -Z is to the left.
	assert_int(Dodge.kind_for(Vector3.FORWARD, Vector3.RIGHT, true)) \
			.is_equal(Dodge.Kind.SIDEHOP_LEFT)


func test_not_locked_on_walking_rolls_and_standing_does_nothing() -> void:
	assert_int(Dodge.kind_for(Vector3.LEFT, Vector3.FORWARD, false)).is_equal(Dodge.Kind.ROLL)
	assert_int(Dodge.kind_for(Vector3.ZERO, Vector3.FORWARD, false)).is_equal(Dodge.Kind.NONE)


func test_each_dodge_goes_its_way() -> void:
	var facing: Vector3 = Vector3.FORWARD
	assert_vector(Dodge.direction_for(Dodge.Kind.SIDEHOP_RIGHT, Vector3.ZERO, facing)) \
			.is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.001)
	assert_vector(Dodge.direction_for(Dodge.Kind.SIDEHOP_LEFT, Vector3.ZERO, facing)) \
			.is_equal_approx(Vector3.LEFT, Vector3.ONE * 0.001)
	assert_vector(Dodge.direction_for(Dodge.Kind.BACKFLIP, Vector3.ZERO, facing)) \
			.is_equal_approx(Vector3.BACK, Vector3.ONE * 0.001)
	assert_vector(Dodge.direction_for(Dodge.Kind.ROLL, Vector3.LEFT, facing)) \
			.is_equal_approx(Vector3.LEFT, Vector3.ONE * 0.001)


# --- Dodging -----------------------------------------------------------------------

func test_locked_on_interact_and_right_sidehops_right() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)

	runner.simulate_action_press("move_right")
	await press(runner, "interact")
	assert_bool(player.is_dodging()).is_true()
	assert_float(player.dodge_direction.dot(Vector3.RIGHT)).is_greater(0.95)
	await physics_ticks(runner, 30)
	runner.simulate_action_release("move_right")

	# A good step to the side, and still facing the target.
	assert_float(player.global_position.x).is_greater(1.5)
	assert_float(absf(player.global_position.z)).is_less(0.3)


func test_locked_on_interact_alone_backflips_away() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)

	await press(runner, "interact")
	assert_str(String(player.dodge_move.id)).is_equal("backflip")
	await physics_ticks(runner, 40)

	assert_float(player.global_position.z).is_greater(2.0)


func test_a_backflip_leaves_the_ground_and_lands() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)
	var ground: float = player.global_position.y

	await press(runner, "interact")
	await physics_ticks(runner, 8)
	assert_float(player.global_position.y).is_greater(ground + 0.1)
	await physics_ticks(runner, 40)

	assert_bool(player.is_on_floor()).is_true()
	assert_bool(player.is_dodging()).is_false()


func test_walking_without_lock_on_interact_rolls() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	runner.simulate_action_press("move_left")
	await physics_ticks(runner, 2)
	await press(runner, "interact")
	runner.simulate_action_release("move_left")

	assert_str(String(player.dodge_move.id)).is_equal("roll")
	await physics_ticks(runner, 30)
	# A roll goes further than walking for the same time.
	assert_float(player.global_position.x).is_less(-2.5)


func test_every_dodge_flows_into_walking_if_the_stick_is_held() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	await hold(runner, "move_left")
	for move: DodgeMove in [Dodge.SIDEHOP, Dodge.BACKFLIP, Dodge.ROLL]:
		await physics_ticks(runner, 20)
		assert_bool(player.dodge(move, Vector3.LEFT)).is_true()
		await _until_dodge_ends(runner, player)
		var pace: float = -player.velocity.x
		assert_float(pace).is_greater(player.move_speed * 0.8)
		# Its own pace, not the dodge's: rolling is no way to run faster.
		assert_float(pace).is_less_equal(player.move_speed + 0.01)
	await release(runner, "move_left")


func test_a_roll_stops_if_the_stick_is_let_go() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	assert_bool(player.dodge(Dodge.ROLL, Vector3.LEFT)).is_true()
	await _until_dodge_ends(runner, player)
	await physics_ticks(runner, 1)

	assert_float(absf(player.velocity.x)).is_less(0.1)


func test_a_dodge_never_goes_faster_than_its_speed() -> void:
	for step: int in 11:
		assert_float(Dodge.ROLL.speed_at(step / 10.0, 99.0)).is_less_equal(Dodge.ROLL.speed)
		assert_float(Dodge.SIDEHOP.speed_at(step / 10.0, 1.0)).is_equal(Dodge.SIDEHOP.speed)
	assert_float(Dodge.ROLL.speed_at(1.0, 2.0)).is_equal_approx(2.0, 0.001)


func test_a_jump_pressed_as_a_dodge_ends_is_made() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var jumps: Array[bool] = []
	player.jumped.connect(func() -> void: jumps.append(true))
	assert_bool(player.dodge(Dodge.ROLL, Vector3.LEFT)).is_true()
	# Too soon: that press is lost.
	await press(runner, "jump")
	await physics_ticks(runner, 12)
	assert_array(jumps).is_empty()
	while player.dodge_progress() < player.dodge_move.break_from - 0.1:
		await physics_ticks(runner, 1)
	await press(runner, "jump")
	await physics_ticks(runner, 10)

	assert_int(jumps.size()).is_equal(1)


func test_a_jump_pressed_as_a_hop_ends_is_made_on_landing() -> void:
	for move: DodgeMove in [Dodge.SIDEHOP, Dodge.BACKFLIP]:
		var player: Player3D = new_player_3d_on_floor()
		var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
		await physics_ticks(runner, 2)
		var jumps: Array[bool] = []
		player.jumped.connect(func() -> void: jumps.append(true))
		assert_bool(player.dodge(move, Vector3.LEFT)).is_true()
		while (1.0 - player.dodge_progress()) * move.seconds > player.jump_buffer * 0.8:
			await physics_ticks(runner, 1)
		await press(runner, "jump")
		await physics_ticks(runner, 12)

		assert_int(jumps.size()).override_failure_message(
				"The jump after a %s was lost." % move.id).is_equal(1)


func test_a_roll_off_a_drop_isnt_broken_off_in_the_air() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	assert_bool(player.dodge(Dodge.ROLL, Vector3.LEFT)).is_true()
	player.global_position.y += 5.0
	while player.dodge_progress() < Dodge.ROLL.break_from:
		await physics_ticks(runner, 1)

	assert_bool(player.break_dodge()).is_false()
	assert_bool(player.is_dodging()).is_true()


func test_a_roll_up_steep_stairs_never_drops_below_their_own_pace() -> void:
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
	# The test floor is flat, so they are kept on the bottom tread.
	var tread: Vector3 = flight.to_global(Vector3(0.0, 0.05, -0.2))
	player.global_position = tread
	player.face_towards(player.global_position - flight.global_basis.z)
	await physics_ticks(runner, 10)
	assert_object(player.stairs).is_same(flight)
	assert_bool(player.dodge(Dodge.ROLL, -flight.global_basis.z)).is_true()
	while player.is_dodging():
		player.global_position = tread
		await physics_ticks(runner, 1)
		assert_object(player.stairs).is_same(flight)
		if player.is_dodging():
			var pace: float = Vector2(player.velocity.x, player.velocity.z).length()
			assert_float(pace).is_greater_equal(player.move_speed - 0.05)


func test_swinging_the_stick_breaks_off_the_end_of_a_roll_and_no_sooner() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	await hold(runner, "move_left")
	assert_bool(player.dodge(Dodge.ROLL, Vector3.LEFT)).is_true()
	await release(runner, "move_left")
	await hold(runner, "move_right")
	await physics_ticks(runner, 3)
	assert_bool(player.is_dodging()).is_true()
	var last: float = 0.0
	while player.is_dodging():
		last = player.dodge_progress()
		await physics_ticks(runner, 1)
	await release(runner, "move_right")

	assert_float(last).is_between(Dodge.ROLL.break_from - 0.05, Dodge.ROLL.break_from + 0.1)


func test_standing_still_without_lock_on_interact_does_nothing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	await press(runner, "interact")

	assert_bool(player.is_dodging()).is_false()


# Told to dodge, a beginner is often standing still, not locked on and looking elsewhere (#902).
func test_in_a_fight_standing_still_flips_back_from_the_foe() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var foe: Marker3D = Marker3D.new()
	foe.position = Vector3(1.7, 0.0, 0.0)
	foe.add_to_group(LockOn.GROUP)
	player.get_parent().add_child(foe)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	(player.get_node(^"InteractionDetector") as InteractionDetector3D).duelling = true
	var before: Vector3 = player.global_position

	await press(runner, "interact")
	assert_bool(player.is_dodging()).is_true()
	await physics_ticks(runner, 20)

	assert_float(player.global_position.x).is_less(before.x - 0.5)
	assert_float(absf(player.global_position.z - before.z)).is_less(0.1)
	assert_float(player.facing.dot(Vector3.RIGHT)).is_greater(0.9)


# Backed against the edge of the ground, flipping back would go nowhere and every blow
# would land (#997).
func test_in_a_fight_with_no_room_behind_you_hop_aside_instead() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	(player.get_node(^"InteractionDetector") as InteractionDetector3D).duelling = true
	var dodge: Dodge = player.get_node(^"Dodge") as Dodge
	dodge.ring_middle = player.global_position + AHEAD
	dodge.ring = 4.3
	var before: Vector3 = player.global_position

	await press(runner, "interact")
	assert_str(String(player.dodge_move.id)).is_equal("sidehop")
	await physics_ticks(runner, 30)

	assert_float(absf(player.global_position.x - before.x)).is_greater(1.0)


# Backing into the edge and still holding back is a roll, which would fetch up there too (#997).
func test_holding_away_into_the_edge_without_lock_on_hops_aside() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_foe_ahead(player)
	(player.get_node(^"InteractionDetector") as InteractionDetector3D).duelling = true
	var dodge: Dodge = player.get_node(^"Dodge") as Dodge
	dodge.ring_middle = player.global_position + AHEAD
	dodge.ring = AHEAD.length()

	runner.simulate_action_press("move_down")
	await press(runner, "interact")

	assert_str(String(player.dodge_move.id)).is_equal("sidehop")
	runner.simulate_action_release("move_down")


# Without a set ring, as on the storm night, a dodge is what it always was.
func test_with_no_set_ring_holding_away_still_rolls() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_foe_ahead(player)
	(player.get_node(^"InteractionDetector") as InteractionDetector3D).duelling = true

	runner.simulate_action_press("move_down")
	await press(runner, "interact")

	assert_str(String(player.dodge_move.id)).is_equal("roll")
	runner.simulate_action_release("move_down")


func _foe_ahead(player: Player3D) -> void:
	var foe: Marker3D = Marker3D.new()
	foe.position = AHEAD
	foe.add_to_group(LockOn.GROUP)
	player.get_parent().add_child(foe)


func test_with_something_in_front_interact_uses_it_instead() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var thing: Interactable3D = Interactable3D.new()
	thing.position = Vector3(0, 0.9, -0.8)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3.ONE * 0.4
	shape.shape = box
	thing.add_child(shape)
	player.get_parent().add_child(thing)
	var used: Array[int] = [0]
	thing.interacted.connect(func(_p: Player3D) -> void: used[0] += 1)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 4)
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)

	await press(runner, "interact")

	assert_int(used[0]).is_equal(1)
	assert_bool(player.is_dodging()).is_false()


func test_a_dodge_breaks_off_a_charge() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	await hold(runner, "use_tool")
	await physics_ticks(runner, 30)
	assert_bool(duellist_of(player).is_charging()).is_true()

	await press(runner, "interact")

	assert_bool(player.is_dodging()).is_true()
	assert_bool(duellist_of(player).is_charging()).is_false()
	await release(runner, "use_tool")


func test_a_press_mid_swing_waits_for_the_cut_to_land_and_no_longer() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	var duellist: Duellist = duellist_of(player)
	var landed: Array[bool] = []
	duellist.struck.connect(func(_hit: bool) -> void: landed.append(player.is_dodging()))
	duellist.strike()
	assert_bool(duellist.is_swinging()).is_true()
	var dodge: Dodge = player.get_node(^"Dodge") as Dodge
	dodge.ask()
	assert_bool(player.is_dodging()).is_false()
	for i: int in 30:
		if player.is_dodging():
			break
		await physics_ticks(runner, 1)
	# The cut was seen through first, then the rest of it was given up.
	assert_array(landed).contains_exactly([false])
	assert_bool(player.is_dodging()).is_true()
	assert_bool(duellist.is_striking()).is_false()


func test_nothing_lands_as_a_dodge_begins_but_it_does_afterwards() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	var duellist: Duellist = duellist_of(player)
	assert_bool((player.get_node(^"Dodge") as Dodge).try_dodge()).is_true()
	assert_int(duellist.receive_hit(1, AHEAD)).is_equal(Duellist.Hit.IGNORED)
	assert_bool(duellist.is_invulnerable()).is_false()
	await physics_ticks(runner, 40)
	assert_int(duellist.receive_hit(1, AHEAD)).is_equal(Duellist.Hit.LANDED)


func test_a_cut_pressed_as_a_dodge_ends_follows_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	var duellist: Duellist = duellist_of(player)
	var cuts: Array[KnifeCut] = []
	duellist.cut_started.connect(func(cut: KnifeCut) -> void: cuts.append(cut))
	assert_bool((player.get_node(^"Dodge") as Dodge).try_dodge()).is_true()
	# Too soon: that press is lost.
	assert_bool(duellist.press_knife()).is_false()
	while (1.0 - player.dodge_progress()) * player.dodge_move.seconds > duellist.follow_up_seconds:
		await physics_ticks(runner, 1)
	assert_bool(duellist.press_knife()).is_true()
	assert_array(cuts).is_empty()
	await physics_ticks(runner, 20)
	assert_int(cuts.size()).is_equal(1)


func test_a_cut_breaks_off_the_end_of_a_roll() -> void:
	# Pressed once it can be broken off, and pressed a little before.
	for early: float in [0.0, 0.1]:
		var player: Player3D = new_player_3d_on_floor()
		var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
		await physics_ticks(runner, 2)
		var duellist: Duellist = duellist_of(player)
		var cuts: Array[KnifeCut] = []
		duellist.cut_started.connect(func(cut: KnifeCut) -> void: cuts.append(cut))
		assert_bool(player.dodge(Dodge.ROLL, Vector3.LEFT)).is_true()
		var ticks: int = 0
		while player.dodge_progress() < Dodge.ROLL.break_from - early:
			await physics_ticks(runner, 1)
			ticks += 1
		assert_bool(duellist.press_knife()).is_true()
		while cuts.is_empty() and ticks < 60:
			await physics_ticks(runner, 1)
			ticks += 1

		# Before the roll would have run out by itself.
		assert_float(ticks / 60.0).is_less(Dodge.ROLL.seconds * 0.95)


func test_no_knife_mid_dodge() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)
	await press(runner, "interact")

	assert_bool(duellist_of(player).strike()).is_false()


func test_a_dodge_breaks_off_the_knifes_chain() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	_lock_on_ahead(player)
	duellist_of(player).strike()
	await physics_ticks(runner, 18)
	assert_int(duellist_of(player).combo.next_index).is_equal(1)

	await press(runner, "interact")

	assert_int(duellist_of(player).combo.next_index).is_equal(0)


func test_a_sidehop_as_the_crab_commits_dodges_its_lunge() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, Vector3(0, 0, -1.3))
	crab.scuttle_speed = 0.0
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await hold(runner, "lock_on")
	# Just into the last 0.2 s of its 0.8 s windup: it's committed.
	await physics_ticks(runner, 35)
	assert_bool(crab.cycle.is_committed()).is_true()

	runner.simulate_action_press("move_right")
	await press(runner, "interact")
	runner.simulate_action_release("move_right")
	await physics_ticks(runner, 20)

	assert_int(crab.cycle.state).is_not_equal(CrabCycle.State.WINDUP)
	assert_int(duellist_of(player).hearts.halves).is_equal(6)
	await release(runner, "lock_on")


func test_standing_still_as_it_commits_you_are_hit() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, Vector3(0, 0, -1.3))
	crab.scuttle_speed = 0.0
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await hold(runner, "lock_on")

	await physics_ticks(runner, 60)

	assert_int(duellist_of(player).hearts.halves).is_equal(5)
	await release(runner, "lock_on")


# --- The prompt --------------------------------------------------------------------

func test_dodge_and_prompt_use_the_new_target_before_the_camera_turns() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var dodge: Dodge = player.get_node("Dodge") as Dodge
	_lock_on_ahead(player)
	player.lock_target.global_position = player.global_position + Vector3.RIGHT * 4.0
	runner.simulate_action_press("move_up")
	assert_str(dodge.prompt()).is_equal("Roll")
	runner.simulate_action_release("move_up")
	runner.simulate_action_press("move_right")
	assert_str(dodge.prompt()).is_equal("Sidehop")
	assert_bool(dodge.try_dodge()).is_true()
	assert_str(player.dodge_move.display_name).is_equal("Sidehop")
	runner.simulate_action_release("move_right")
	await physics_ticks(runner, 6)
	assert_float(player.global_position.z).is_greater(0.3)


func test_locked_on_the_prompt_names_the_dodge() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var dodge: Dodge = player.get_node("Dodge") as Dodge
	assert_str(dodge.prompt()).is_empty()
	_lock_on_ahead(player)
	await physics_ticks(runner, 2)

	assert_str(dodge.prompt()).is_equal("Backflip")
	runner.simulate_action_press("move_right")
	await physics_ticks(runner, 1)
	assert_str(dodge.prompt()).is_equal("Sidehop")
	runner.simulate_action_release("move_right")


# Locks the player on to a marker ahead of them, as LockOn would.
func _lock_on_ahead(player: Player3D) -> void:
	var target: Marker3D = Marker3D.new()
	target.position = AHEAD
	player.get_parent().add_child(target)
	player.lock_target = target


func _until_dodge_ends(runner: GdUnitSceneRunner, player: Player3D) -> void:
	while player.is_dodging():
		await physics_ticks(runner, 1)
