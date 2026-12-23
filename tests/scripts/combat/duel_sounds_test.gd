extends GameTestSuite
## Tests for DuelSounds and CrabSounds: each thing that happens in a duel
## plays its sound, and nothing else does. (What they sound like isn't
## tested.)
##
## The player stands at the origin facing -Z with the crab just ahead. Its
## first hit lands about tick 49, and it's open from about tick 64.

const PAN: Item = preload("res://data/items/frying_pan.tres")
const SOUND_DIR: String = "res://assets/audio/combat/"
const SOUND_SETS: Array[String] = ["swing", "slice", "tink", "pan_up", "clang", "hurt",
		"crab_click", "crab_lunge", "heartbeat", "spin", "charge", "charged", "dodge",
		"land"]
const CLOSE: Vector3 = Vector3(0, 0, -1.3)
const FIRST_HIT: int = 56
const FIRST_OPENING: int = 70 + HitStop.HURT_TICKS


# --- The recordings --------------------------------------------------------------

func test_every_sound_has_recordings_to_pick_from() -> void:
	for set_name: String in SOUND_SETS:
		var sound: AudioStreamRandomizer = load(SOUND_DIR + set_name + ".tres") \
				as AudioStreamRandomizer
		assert_object(sound).override_failure_message("%s.tres didn't load" % set_name) \
				.is_not_null()
		assert_int(sound.streams_count).is_greater(1)
		for i: int in sound.streams_count:
			assert_object(sound.get_stream(i)).override_failure_message(
					"%s.tres: recording %d is missing" % [set_name, i]).is_not_null()
		# Never the same recording twice running.
		assert_int(sound.playback_mode).is_equal(
				AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)


func test_the_recordings_come_with_their_licences() -> void:
	for licence: String in ["LICENSE-Kenney-Impact-Sounds.txt", "LICENSE-Kenney-RPG-Audio.txt",
			"LICENSE-Kenney-Interface-Sounds.txt"]:
		assert_str(FileAccess.get_file_as_string(SOUND_DIR + licence)) \
				.contains("Creative Commons Zero")


func test_every_sound_node_has_its_stream() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, Vector3(0, 0, -20))
	scene_runner(player.get_parent())

	for sound: StringName in [DuelSounds.SWING, DuelSounds.SLICE, DuelSounds.TINK,
			DuelSounds.PAN_UP, DuelSounds.CLANG, DuelSounds.HURT, DuelSounds.HEARTBEAT,
			DuelSounds.SWING_HEAVY, DuelSounds.SPIN, DuelSounds.CHARGE, DuelSounds.CHARGED,
			DuelSounds.DODGE, DuelSounds.LAND] as Array[StringName]:
		var node: AudioStreamPlayer = _sounds(player).get_node(NodePath(sound)) \
				as AudioStreamPlayer
		assert_object(node.stream).override_failure_message("%s has no stream" % sound) \
				.is_not_null()
	for sound: StringName in [CrabSounds.CLICK, CrabSounds.LUNGE, CrabSounds.CRACK,
			CrabSounds.FLIP] as Array[StringName]:
		var node: AudioStreamPlayer3D = _crab_sounds(crab).get_node(NodePath(sound)) \
				as AudioStreamPlayer3D
		assert_object(node.stream).override_failure_message("%s has no stream" % sound) \
				.is_not_null()


# --- The player's sounds ---------------------------------------------------------

func test_a_swing_at_nothing_whooshes_and_no_more() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	await strike_and_land(runner, player)

	assert_int(_sounds(player).times_played(DuelSounds.SWING)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.SLICE)).is_equal(0)
	assert_int(_sounds(player).times_played(DuelSounds.TINK)).is_equal(0)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(0)


func test_only_one_note_per_arc_with_a_kill_in_either_order() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var a: Crab = new_crab(player, CLOSE)
	var b: Crab = new_crab(player, -CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var duel: Duellist = duellist_of(player)
	for first: bool in [true, false]:
		duel.strike_landed.emit(a, first, Duellist.FILLET)
		duel.strike_landed.emit(b, not first, Duellist.FILLET)
		duel.struck.emit(true)
	assert_int(_sounds(player).times_played(DuelSounds.RESOLVE)).is_equal(2)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(0)
	duel.strike_landed.emit(a, false, Duellist.CHOP)
	duel.strike_landed.emit(b, false, Duellist.CHOP)
	duel.struck.emit(true)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.RESOLVE)).is_equal(2)


func test_a_combo_plays_the_tune_and_restarts_on_the_first_note() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var duel: Duellist = duellist_of(player)
	var voices: Array[AudioStreamPlayer] = []
	for named: String in ["Note", "NoteC", "NoteB"]:
		voices.append(_sounds(player).get_node(named) as AudioStreamPlayer)
	var heard: Array[AudioStream] = []
	var cuts: Array[KnifeCut] = [Duellist.CHOP, Duellist.SLICE, Duellist.CLEAVE, Duellist.CHOP]
	for i: int in cuts.size():
		duel.strike_landed.emit(crab, false, cuts[i])
		duel.struck.emit(true)
		var voice: AudioStreamPlayer = voices[_sounds(player).note]
		heard.append(voice.stream)
		assert_bool(voice.playing).is_true()
		# The one before dies away under it, and isn't cut off.
		if i > 0:
			assert_bool(voices[i - 1].playing).is_true()
		# In tune, however often it is heard.
		assert_float(voice.pitch_scale).is_equal(1.0)
		assert_float((voice.stream as AudioStreamRandomizer).random_pitch).is_equal(1.0)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(4)
	assert_object(heard[3]).is_same(heard[0])
	assert_object(heard[1]).is_not_same(heard[0])
	assert_object(heard[2]).is_not_same(heard[1])
	assert_object(heard[2]).is_not_same(heard[0])


func test_a_strike_that_counts_slices() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, FIRST_OPENING)

	await strike_and_land(runner, player)

	assert_int(_sounds(player).times_played(DuelSounds.SWING)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.SLICE)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.TINK)).is_equal(0)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(1)


func test_a_strike_on_a_crab_that_isnt_open_tinks() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 20)

	await strike_and_land(runner, player)

	assert_int(_sounds(player).times_played(DuelSounds.SWING)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.TINK)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.SLICE)).is_equal(0)
	assert_int(_sounds(player).times_played(DuelSounds.NOTE)).is_equal(0)


func test_a_hit_that_lands_thumps_and_doesnt_clang() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, FIRST_HIT)

	assert_int(duellist_of(player).hearts.halves).is_equal(5)
	assert_int(_sounds(player).times_played(DuelSounds.HURT)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.CLANG)).is_equal(0)


func test_a_parry_that_lands_clangs_and_doesnt_thump() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.toolbar.add(ItemInstance.new(PAN))
	# The crab's first hit lands at 0.8 s: raise the pan at 0.67 s.
	await physics_ticks(runner, 40)

	duellist_of(player).raise_pan()
	assert_int(_sounds(player).times_played(DuelSounds.PAN_UP)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.CLANG)).is_equal(0)
	await physics_ticks(runner, FIRST_HIT - 40)

	assert_int(_sounds(player).times_played(DuelSounds.CLANG)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.HURT)).is_equal(0)


func test_raising_the_pan_at_nothing_never_clangs() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.toolbar.add(ItemInstance.new(PAN))
	await physics_ticks(runner, 2)

	duellist_of(player).raise_pan()
	await physics_ticks(runner, 30)

	assert_int(_sounds(player).times_played(DuelSounds.PAN_UP)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.CLANG)).is_equal(0)


func test_without_a_pan_the_parry_button_is_silent() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).raise_pan()

	assert_int(_sounds(player).times_played(DuelSounds.PAN_UP)).is_equal(0)


# --- The crab's sounds -----------------------------------------------------------

func test_the_crabs_claws_rattle_faster_as_it_rears_up() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	# The first half of the windup, then the second.
	await physics_ticks(runner, 24)
	var early: int = _crab_sounds(crab).times_played(CrabSounds.CLICK)
	await physics_ticks(runner, 23)
	var late: int = _crab_sounds(crab).times_played(CrabSounds.CLICK) - early

	assert_int(crab.cycle.state).is_equal(CrabCycle.State.WINDUP)
	assert_int(early).is_greater(0)
	assert_int(late).is_greater(early)


func test_the_rattle_stops_when_it_lunges_and_the_lunge_is_heard() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 47)
	assert_int(_crab_sounds(crab).times_played(CrabSounds.LUNGE)).is_equal(0)

	await physics_ticks(runner, 5)
	var clicks: int = _crab_sounds(crab).times_played(CrabSounds.CLICK)
	await physics_ticks(runner, 40)

	assert_int(_crab_sounds(crab).times_played(CrabSounds.LUNGE)).is_equal(1)
	# Lunging and open, it's quiet.
	assert_bool(crab.cycle.is_open()).is_true()
	assert_int(_crab_sounds(crab).times_played(CrabSounds.CLICK)).is_equal(clicks)


func test_a_far_off_crab_is_silent() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var crab: Crab = new_crab(player, Vector3(0, 0, -20))
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())

	await physics_ticks(runner, 120)

	assert_int(_crab_sounds(crab).times_played(CrabSounds.CLICK)).is_equal(0)
	assert_int(_crab_sounds(crab).times_played(CrabSounds.LUNGE)).is_equal(0)


func test_a_kill_cracks_its_shell_once_and_then_it_is_quiet() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	var crab: Crab = new_crab(player, CLOSE)
	crab.health_override = 1
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, FIRST_OPENING)

	await strike_and_land(runner, player)
	var clicks: int = _crab_sounds(crab).times_played(CrabSounds.CLICK)
	await physics_ticks(runner, 120)

	assert_bool(crab.is_dead()).is_true()
	assert_int(_crab_sounds(crab).times_played(CrabSounds.CRACK)).is_equal(1)
	assert_int(_crab_sounds(crab).times_played(CrabSounds.CLICK)).is_equal(clicks)


func test_on_the_last_heart_the_heart_thumps_lub_dub() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).hearts.hurt(4)
	# Two beats: 1.8 s.
	await physics_ticks(runner, 110)

	# Two thumps a beat, and the first of the third beat.
	assert_int(_sounds(player).times_played(DuelSounds.HEARTBEAT)).is_between(4, 5)


func test_the_heart_is_quiet_with_more_than_one_left() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).hearts.hurt(3)
	await physics_ticks(runner, 110)

	assert_int(_sounds(player).times_played(DuelSounds.HEARTBEAT)).is_equal(0)


func test_the_heartbeat_stops_when_the_hearts_refill() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	duellist_of(player).hearts.hurt(4)
	await physics_ticks(runner, 30)

	duellist_of(player).hearts.refill()
	var beats: int = _sounds(player).times_played(DuelSounds.HEARTBEAT)
	await physics_ticks(runner, 110)

	assert_int(_sounds(player).times_played(DuelSounds.HEARTBEAT)).is_equal(beats)


# --- The combo, the charge and dodging ---------------------------------------------

func test_each_cut_plays_its_own_swing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	for i: int in 3:
		duellist_of(player).strike()
		await physics_ticks(runner, 20)

	# The chop and the slice whoosh; the cleave swings heavy.
	assert_int(_sounds(player).times_played(DuelSounds.SWING)).is_equal(2)
	assert_int(_sounds(player).times_played(DuelSounds.SWING_HEAVY)).is_equal(1)


func test_a_charge_rises_glints_when_full_and_spins() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	await hold(runner, "use_tool")
	await physics_ticks(runner, 30)
	assert_int(_sounds(player).times_played(DuelSounds.CHARGE)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.CHARGED)).is_equal(0)
	var rising: float = (_sounds(player).get_node("Charge") as AudioStreamPlayer).pitch_scale
	await physics_ticks(runner, 32)
	assert_int(_sounds(player).times_played(DuelSounds.CHARGED)).is_equal(1)
	assert_float((_sounds(player).get_node("Charge") as AudioStreamPlayer).pitch_scale) \
			.is_greater(rising)
	await release(runner, "use_tool")

	assert_int(_sounds(player).times_played(DuelSounds.SPIN)).is_equal(1)


func test_a_dodge_takes_off_and_lands() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	player.dodge(Dodge.SIDEHOP, Vector3.RIGHT)
	await physics_ticks(runner, 2)
	assert_int(_sounds(player).times_played(DuelSounds.DODGE)).is_equal(1)
	assert_int(_sounds(player).times_played(DuelSounds.LAND)).is_equal(0)
	await physics_ticks(runner, 30)

	assert_int(_sounds(player).times_played(DuelSounds.LAND)).is_equal(1)


func test_a_flipped_crab_thuds_and_its_legs_clatter() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	var crab: Crab = new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 49 + HitStop.HURT_TICKS)

	crab.cycle.flip()
	var clicks: int = _crab_sounds(crab).times_played(CrabSounds.CLICK)
	await physics_ticks(runner, 60)

	assert_int(_crab_sounds(crab).times_played(CrabSounds.FLIP)).is_equal(1)
	# About ten a second.
	assert_int(_crab_sounds(crab).times_played(CrabSounds.CLICK) - clicks).is_greater(7)


func _sounds(player: Player3D) -> DuelSounds:
	return player.get_node("DuelSounds") as DuelSounds


func _crab_sounds(crab: Crab) -> CrabSounds:
	return crab.get_node("Sounds") as CrabSounds
