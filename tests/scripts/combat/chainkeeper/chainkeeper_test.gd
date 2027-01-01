extends "res://tests/scripts/combat/chainkeeper/keeper_suite.gd"


func test_first_cast_holds_for_one_punch_and_releases() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	var start: Vector3 = player.global_position
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.phase == &"reel", "opening catch"):
		return
	assert_int(_halves()).is_equal(health)
	assert_bool(keeper.is_open()).is_false()
	if not await until(func() -> bool: return keeper.phase == &"punch", "the reel"):
		return
	assert_float(player.global_position.distance_to(keeper.global_position)).is_less(
			start.distance_to(keeper.global_position) - 1.0)
	assert_int(_halves()).is_equal(health)
	assert_str(fighter.foe()).is_equal("chainkeeper")
	assert_str(GameOver.HINTS[fighter.foe()]).is_not_empty()
	assert_bool(keeper.holding_player()).is_true()
	assert_bool(player.dodge(preload("res://data/combat/sidehop.tres"), Vector3.LEFT)).is_false()
	assert_bool(fighter.raise_pan()).is_false()
	assert_bool(fighter.strike()).is_false()
	if not await until(func() -> bool: return _halves() < health, "guaranteed punch"):
		return
	assert_bool(keeper.holding_player()).is_false()
	if not await until(func() -> bool: return player.can_dodge(), "free after the punch"):
		return
	assert_int(_halves()).is_equal(health - 1)
	fighter.stand_up()
	assert_bool(keeper.active).is_false()
	assert_bool(fighter.is_in_story_duel()).is_false()
	assert_bool(keeper.first_cast).is_true()


func test_killing_blow_releases_the_player_and_signals_once() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.phase == &"cast", "cast in progress"):
		return
	var wins: Array[float] = []
	keeper.beaten.connect(func(quality: float) -> void: wins.append(quality))
	assert_bool(keeper.cut(Chainkeeper.HEALTH * 5)).is_true()
	assert_bool(keeper.active).is_false()
	assert_bool(keeper.cut(1)).is_false()
	assert_bool(player.controls_enabled).is_true()
	if not await until(func() -> bool: return not trial.has_node(^"Chainkeeper"), "collapse ends"):
		return
	assert_int(wins.size()).is_equal(1)


func test_knife_victory_ends_the_duel() -> void:
	await open_trial()
	if not await beat_keeper(trial.get_node(^"Chainkeeper") as Chainkeeper):
		return
	assert_bool((player.get_node(^"Duellist") as Duellist).is_in_story_duel()).is_false()


func test_real_cast_can_be_parried_or_dodged() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	var health: int = _halves()
	if not await until(func() -> bool: return keeper.phase == &"cast" \
			and keeper.elapsed >= 0.44, "the returning cast", 1200):
		return
	assert_bool(fighter.raise_pan()).is_true()
	if not await until(func() -> bool: return keeper.phase == &"stunned", "a parried cast"):
		return
	assert_bool(keeper.is_open()).is_true()
	if not await until(func() -> bool: return keeper.phase == &"cast", "another throw"):
		return
	var before: Vector3 = player.global_position
	assert_bool(player.dodge(preload("res://data/combat/sidehop.tres"), Vector3.RIGHT)).is_true()
	if not await until(func() -> bool: return keeper.phase == &"miss", "a missed throw", 80):
		return
	assert_float(player.global_position.distance_to(before)).is_greater(1.0)
	assert_int(_halves()).is_equal(health)


func test_slipping_behind_the_committed_sweep_avoids_the_hit() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await evade_opening_hook(keeper):
		return
	var health: int = _halves()
	player.global_position = keeper.global_position + keeper.global_basis.z * 1.6
	if not await until(func() -> bool: return keeper.phase == &"sweep", "close sweep"):
		return
	player.global_position = keeper.global_position - keeper.global_basis.z * 1.6
	if not await until(func() -> bool: return keeper.is_open(), "flank counter"):
		return
	assert_str(keeper.phase).is_equal("sweep")
	assert_bool(keeper.cut(1)).is_true()
	if not await until(func() -> bool: return keeper.phase != &"sweep", "sweep ends"):
		return
	assert_int(_halves()).is_equal(health)


func test_hook_tracks_an_early_move_but_commits_before_release() -> void:
	await open_trial()
	var keeper: Chainkeeper = trial.get_node(^"Chainkeeper") as Chainkeeper
	if not await until(func() -> bool: return keeper.phase == &"windup" and keeper.first_cast,
			"the opening wind-up", 1200):
		return
	var initial: Vector3 = player.global_position
	player.global_position += Vector3.LEFT * 1.5
	if not await until(func() -> bool: return keeper.elapsed >= Chainkeeper.AIM_LOCK, "commit"):
		return
	var target: Vector3 = keeper._end
	assert_float(target.distance_to(player.global_position)).is_less(0.3)
	player.global_position = initial
	if not await until(func() -> bool: return keeper.phase == &"miss", "late escape", 100):
		return
	assert_float(keeper._end.distance_to(target)).is_less(0.05)
