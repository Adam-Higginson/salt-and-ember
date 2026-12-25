extends GameTestSuite
## Whoever is with you in a fight says a thing as often as it's written, then leaves it be (#902).

const Ambush = preload("res://scripts/intro/woodland_ambush.gd")


func test_each_moment_is_spoken_of_once_for_each_section_until_it_starts_over() -> void:
	var coach: FightCoach = auto_free(FightCoach.new())
	var heard: Array[String] = []
	scene_runner(coach)
	for _round: int in 2:
		var said: int = _times_told(coach, &"briar_punch")
		assert_int(said).is_equal(_written(&"briar_punch"))
		coach.start_over()
		assert_bool(coach.is_busy()).is_false()
		heard.append(str(said))
	assert_str(heard[0]).is_equal(heard[1])


# The word for when to cut must be kept for when you can: a beginner is hit first (#902).
func test_being_hit_does_not_use_up_the_word_to_cut() -> void:
	var ambush: Ambush = auto_free(Ambush.new())
	for part: Node in [ambush.coach, ambush._view, ambush._view.music, ambush._view._shoulder]:
		auto_free(part)
	var runner: GdUnitSceneRunner = scene_runner(ambush.coach)
	ambush._answered(Stumpback.Attack.PUNCH, true)
	ambush._answered(Stumpback.Attack.PUNCH, true)
	assert_bool(ambush.coach._told.has(&"briar_stuck")).is_false()
	ambush._answered(Stumpback.Attack.PUNCH, false)
	assert_int(ambush.coach._told[&"briar_stuck"]).is_equal(1)
	await physics_ticks(runner, 1)


# Someone still being hit is told again, however often it's been said (#997).
func test_being_caught_has_the_word_to_dodge_said_again() -> void:
	var coach: FightCoach = auto_free(FightCoach.new())
	scene_runner(coach)
	assert_int(_times_told(coach, &"briar_punch")).is_greater(0)
	coach.again([&"briar_punch"])
	# And not the same words each time: its lines are taken in turn.
	var heard: Array[Remark] = []
	for _i: int in _written(&"briar_punch") * 2:
		heard.append(coach._next_for(&"briar_punch"))
		coach.hush()
		coach.tell(&"briar_punch")
		assert_bool(coach.is_busy()).is_true()
	for i: int in range(1, heard.size()):
		assert_object(heard[i]).is_not_same(heard[i - 1])


# "Not too soon" would be wrong for somebody who was late, or never pressed (#997).
func test_only_a_dodge_before_the_flash_is_called_too_soon() -> void:
	var ambush: Ambush = auto_free(Ambush.new())
	for part: Node in [ambush.coach, ambush._view, ambush._view.music, ambush._view._shoulder]:
		auto_free(part)
	var runner: GdUnitSceneRunner = scene_runner(ambush.coach)
	ambush._answered(Stumpback.Attack.PUNCH, true)
	ambush._answered(Stumpback.Attack.PUNCH, true)
	assert_bool(ambush.coach._told.has(&"briar_late")).is_false()
	ambush._early = true
	ambush._answered(Stumpback.Attack.PUNCH, true)
	assert_bool(ambush.coach._told.has(&"briar_late")).is_true()
	await physics_ticks(runner, 1)


func test_dodging_before_the_flash_of_a_charge_is_called_too_soon() -> void:
	var ambush: Ambush = auto_free(Ambush.new())
	for part: Node in [ambush.coach, ambush._view, ambush._view.music, ambush._view._shoulder]:
		auto_free(part)
	var runner: GdUnitSceneRunner = scene_runner(ambush.coach)
	var foe: Stumpback = auto_free(Stumpback.new())
	add_child(foe)
	ambush.enemy = foe
	ambush.beat = Ambush.Beat.DUEL
	foe.phase = Stumpback.Phase.PAW
	ambush._watch_it(Stumpback.Phase.PAW)
	ambush._dodged(null)
	ambush._answered(Stumpback.Attack.CHARGE, true)
	assert_bool(ambush.coach._told.has(&"briar_late")).is_true()
	assert_bool(ambush.coach._told.has(&"briar_run_down")).is_false()
	await physics_ticks(runner, 1)


func test_it_says_to_face_it_only_while_it_cannot_be_seen_and_nothing_is_coming() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)
	var ambush: Ambush = auto_free(Ambush.new())
	for part: Node in [ambush.coach, ambush._view, ambush._view.music, ambush._view._shoulder]:
		auto_free(part)
	var foe: Stumpback = auto_free(Stumpback.new())
	player.get_parent().add_child(foe)
	ambush.enemy = foe
	ambush._player = player
	ambush._fighter = player.get_node(^"Duellist") as Duellist
	ambush.beat = Ambush.Beat.DUEL
	foe.phase = Stumpback.Phase.STUCK
	var lens: Camera3D = player.camera_rig.camera
	var ahead: Vector3 = -lens.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	foe.global_position = player.global_position - ahead * 9.0
	ambush._look_for_it(0.1)
	assert_str(ambush.hud_hint()).is_equal("Face it")
	assert_str(str(ambush.hud_hint_action())).is_equal("lock_on")
	foe.phase = Stumpback.Phase.WIND
	assert_str(ambush.hud_hint()).is_not_equal("Face it")
	assert_str(str(ambush.hud_hint_action())).is_equal("interact")
	foe.phase = Stumpback.Phase.STUCK
	foe.global_position = player.global_position + ahead * 4.0
	ambush._look_for_it(Ambush.UNSEEN_HOLD)
	assert_str(ambush.hud_hint()).is_equal("Cut now, while it can't move")


func test_clem_speaks_in_the_first_fight_and_the_lantern_in_the_rest() -> void:
	for line: Remark in DialogueLibrary.remarks(FightCoach.FILE):
		var first: bool = String(line.moment).begins_with("briar_")
		assert_array(line.speakers).is_equal([&"twin" if first else &"lantern"])


func test_everything_the_fights_call_out_is_written() -> void:
	for script: String in ["res://scripts/intro/woodland_ambush.gd",
			"res://scripts/night/night_encounters.gd", "res://scripts/night/night_crossing.gd",
			"res://scripts/intro/net_crab_creature.gd"]:
		var calls: Array[RegExMatch] = RegEx.create_from_string("oach\\.tell\\(&\"(\\w+)\"") \
				.search_all(FileAccess.get_file_as_string(script))
		assert_array(calls).is_not_empty()
		for dropped: RegExMatch in RegEx.create_from_string("coach\\.drop\\((.*)\\)") \
				.search_all(FileAccess.get_file_as_string(script)):
			calls.append_array(RegEx.create_from_string("&\"(\\w+)\"") \
					.search_all(dropped.get_string(1)))
		for call: RegExMatch in calls:
			assert_int(_written(StringName(call.get_string(1)))) \
					.override_failure_message("%s has no line" % call.get_string(1)).is_greater(0)


# Losing to it buys more warning; someone who hasn't lost fights it as it was (#997).
func test_it_warns_sooner_only_for_someone_it_has_beaten() -> void:
	var foe: Stumpback = auto_free(Stumpback.new())
	# In the tree it takes on its rig, so both are freed.
	add_child(foe)
	foe.phase = Stumpback.Phase.WIND
	foe._tell = 1.13
	foe.elapsed = foe._tell - Stumpback.FIST_WARNING - 0.05
	assert_int(foe.lock_sign()).is_equal(LockOn.Sign.WATCH)
	foe.mercy = 1
	assert_int(foe.lock_sign()).is_equal(LockOn.Sign.DODGE)


func _times_told(coach: FightCoach, moment: StringName) -> int:
	var times: int = 0
	for _i: int in 10:
		coach.hush()
		coach.tell(moment)
		times += int(coach.is_busy())
	return times


func _written(moment: StringName) -> int:
	return DialogueLibrary.remarks(FightCoach.FILE).filter(func(line: Remark) -> bool:
		return line.moment == moment).size()
