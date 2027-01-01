extends GameTestSuite
## Tests for HitFeel: each kind of blow freezes the game for its own length,
## shakes the camera, and a blow landing on the player muffles the sound for
## a moment.
##
## The player stands at the origin facing -Z with the crab just ahead. The
## crab is open from about tick 64 (see duellist_test.gd).

const PAN: Item = preload("res://data/items/frying_pan.tres")
const CLOSE: Vector3 = Vector3(0, 0, -1.3)
## Ticks until the crab is open after its first attack: its blow lands
## about tick 49 and freezes the game for a moment.
const FIRST_OPENING: int = 70 + HitStop.HURT_TICKS


func after_test() -> void:
	Engine.time_scale = 1.0


func test_a_strike_that_counts_freezes_the_game_briefly() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, FIRST_OPENING)

	await strike_and_land(runner, player)

	assert_int(_hit_stop(player).ticks_left).is_between(Duellist.CHOP.hitstop_ticks - 1,
			Duellist.CHOP.hitstop_ticks)
	assert_float(player.camera_rig.shake_amount()).is_greater(0.0)
	# No number floats up from it.
	assert_array(player.get_parent().find_children("*", "Label3D", true, false)).is_empty()


func test_the_strike_that_kills_freezes_longest() -> void:
	var player: Player3D = new_player_3d_on_floor()
	stand_firm(player)
	var crab: Crab = new_crab(player, CLOSE)
	crab.health_override = 1
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, FIRST_OPENING)

	await strike_and_land(runner, player)

	assert_bool(crab.is_dead()).is_true()
	assert_int(_hit_stop(player).ticks_left).is_between(HitStop.KILL_TICKS - 1,
			HitStop.KILL_TICKS)


func test_every_kind_of_creature_takes_a_cut_the_same_way() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var briar: Stumpback = Stumpback.new()
	player.get_parent().add_child(briar)
	briar.position = CLOSE
	var hollow: Crab = (load("res://hollow/foe.tscn") as PackedScene).instantiate() as Crab
	player.get_parent().add_child(hollow)
	hollow.position = CLOSE
	var crab: Crab = new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var stop: HitStop = _hit_stop(player)
	for foe: Node3D in [briar, hollow, crab] as Array[Node3D]:
		for killed: bool in [false, true]:
			duellist_of(player).strike_landed.emit(foe, killed, Duellist.CHOP)
			assert_int(stop.ticks_left).override_failure_message("%s, killed %s" % [foe, killed]) \
					.is_equal(HitStop.KILL_TICKS if killed else Duellist.CHOP.hitstop_ticks)
			await physics_ticks(runner, HitStop.KILL_TICKS + 2)


func test_the_briarthorn_is_thrown_back_as_the_blow_lands_even_by_the_last() -> void:
	for damage: int in [10, Stumpback.VITALITY]:
		var briar: Stumpback = Stumpback.new()
		auto_free(briar)
		add_child(briar)
		briar.phase = Stumpback.Phase.STUCK
		briar.rig.pose(0.0, 0.0, 1.0)
		var eyes: Node3D = briar.rig._eyes
		var before: Vector3 = eyes.position
		assert_bool(briar.cut(damage)).is_true()
		assert_vector(eyes.position).is_not_equal(before)


func test_the_knife_tells_everyone_when_it_meets_the_briarthorn() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var briar: Stumpback = Stumpback.new()
	player.get_parent().add_child(briar)
	briar.position = CLOSE
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var duellist: Duellist = duellist_of(player)
	duellist.woodland_opponent = briar
	var landed: Array[Node3D] = []
	var turned: Array[Node3D] = []
	duellist.strike_landed.connect(func(foe: Node3D, _killed: bool, _cut: KnifeCut) -> void:
		landed.append(foe))
	duellist.glanced.connect(func(foe: Node3D) -> void: turned.append(foe))
	briar.phase = Stumpback.Phase.HUNT
	duellist.call(&"_land", Duellist.CHOP)
	assert_array(turned).contains_exactly([briar])
	assert_array(landed).is_empty()
	briar.phase = Stumpback.Phase.STUCK
	duellist.call(&"_land", Duellist.CHOP)
	assert_array(turned).has_size(1)
	assert_array(landed).contains_exactly([briar])


func test_a_cut_turned_away_shows_chips_and_freezes_nothing() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var feel: Node = player.get_node("HitFeel")
	var before: int = feel.get_child_count()
	# Behind them, where a spin still reaches: the chips fly off the creature.
	var crab: Crab = new_crab(player, -CLOSE)
	duellist_of(player).glanced.emit(crab)
	assert_int(feel.get_child_count()).is_equal(before + 1)
	var chips: Node3D = feel.get_child(before) as Node3D
	assert_float(chips.global_position.distance_to(crab.global_position)).is_less(0.8)
	assert_int(_hit_stop(player).ticks_left).is_zero()


func test_each_cut_freezes_for_its_own_time_and_longer_to_crit_kill_or_flip() -> void:
	assert_int(HitFeel.strike_ticks(Duellist.CHOP, false, false)) \
			.is_equal(Duellist.CHOP.hitstop_ticks)
	assert_int(HitFeel.strike_ticks(Duellist.CLEAVE, false, false)) \
			.is_equal(Duellist.CLEAVE.hitstop_ticks)
	assert_int(HitFeel.strike_ticks(Duellist.CHOP, true, false)) \
			.is_equal(HitStop.KILL_TICKS)
	assert_int(HitFeel.strike_ticks(Duellist.CHOP, false, false, true)) \
			.is_equal(Duellist.CHOP.hitstop_ticks + HitStop.CRITICAL_EXTRA_TICKS)
	assert_int(HitFeel.strike_ticks(Duellist.FILLET, false, true)) \
			.is_equal(HitStop.FLIP_TICKS)


func test_a_perfect_parry_freezes_like_a_flip() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.toolbar.add(ItemInstance.new(preload("res://data/items/frying_pan.tres")))
	await physics_ticks(runner, 45)

	duellist_of(player).raise_pan()
	for tick: int in 10:
		if _hit_stop(player).is_frozen():
			break
		await physics_ticks(runner, 1)

	assert_int(_hit_stop(player).ticks_left).is_greater(HitStop.PARRY_TICKS)
	var sounds: DuelSounds = player.get_node("DuelSounds") as DuelSounds
	assert_int(sounds.times_played(DuelSounds.CHIME)).is_equal(1)


func test_a_strike_that_doesnt_count_doesnt_freeze() -> void:
	var player: Player3D = new_player_3d_on_floor()
	new_crab(player, CLOSE)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	# Still rearing up: not open.
	await physics_ticks(runner, 10)

	await strike_and_land(runner, player)

	assert_bool(_hit_stop(player).is_frozen()).is_false()


func test_a_blow_landing_freezes_the_game_and_shakes_hardest() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).receive_hit(1, CLOSE)

	assert_int(_hit_stop(player).ticks_left).is_equal(HitStop.HURT_TICKS)
	assert_float(player.camera_rig.shake_amount()).is_equal(_feel(player).hurt_shake)


func test_a_parry_freezes_the_game() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	player.toolbar.add(ItemInstance.new(PAN))
	await physics_ticks(runner, 2)
	duellist_of(player).raise_pan()
	# Past the perfect parry's moment, which freezes longer.
	await physics_ticks(runner, 10)

	duellist_of(player).receive_hit(1, CLOSE)

	assert_int(_hit_stop(player).ticks_left).is_equal(HitStop.PARRY_TICKS)


func test_the_camera_shake_fades_once_the_freeze_ends() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	duellist_of(player).receive_hit(1, CLOSE)
	await physics_ticks(runner, 60)

	assert_float(player.camera_rig.shake_amount()).is_equal(0.0)


func test_a_blow_landing_muffles_the_sound_then_it_clears() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var master: int = AudioServer.get_bus_index(&"Master")

	duellist_of(player).receive_hit(1, CLOSE)

	assert_bool(AudioServer.is_bus_effect_enabled(master, 0)).is_true()
	assert_float(_feel(player).muffle).is_greater(0.5)
	# The freeze, then the muffle's 0.8 s.
	await physics_ticks(runner, HitStop.HURT_TICKS + 60)
	assert_float(_feel(player).muffle).is_equal(0.0)
	assert_bool(AudioServer.is_bus_effect_enabled(master, 0)).is_false()


func test_the_master_bus_has_the_muffle_switched_off() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")

	var effect: AudioEffect = AudioServer.get_bus_effect(master, 0)

	assert_object(effect).is_instanceof(AudioEffectLowPassFilter)
	assert_str(effect.resource_name).is_equal(String(HitFeel.MUFFLE_EFFECT))
	assert_bool(AudioServer.is_bus_effect_enabled(master, 0)).is_false()


func test_the_muffle_falls_evenly_through_the_octaves() -> void:
	assert_float(HitFeel.muffle_hz(0.0)).is_equal_approx(HitFeel.CLEAR_HZ, 0.1)
	assert_float(HitFeel.muffle_hz(1.0)).is_equal_approx(HitFeel.MUFFLED_HZ, 0.1)
	# Halfway is the geometric middle: sqrt(20000 * 500).
	assert_float(HitFeel.muffle_hz(0.5)).is_equal_approx(3162.3, 0.5)


func test_the_knife_glints_while_it_charges() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	assert_bool(_feel(player).is_glinting()).is_false()

	await hold(runner, "use_tool")
	await physics_ticks(runner, 30)
	assert_bool(_feel(player).is_glinting()).is_true()
	await release(runner, "use_tool")

	assert_bool(_feel(player).is_glinting()).is_false()


func _hit_stop(player: Player3D) -> HitStop:
	return player.get_node("HitStop") as HitStop


func _feel(player: Player3D) -> HitFeel:
	return player.get_node("HitFeel") as HitFeel


func test_hurt_keeps_the_player_visible_and_releases_the_rim() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var model: Node3D = player.get_node("Model") as Node3D
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = SphereMesh.new()
	model.add_child(body)
	duellist_of(player).receive_hit(1, CLOSE)
	assert_object(body.material_overlay).is_not_null()
	await physics_ticks(runner, 18)
	assert_bool(model.visible).is_true()
	model.hide()
	await physics_ticks(runner, 80)
	assert_object(body.material_overlay).is_null()
	assert_bool(model.visible).is_false()


func test_losing_heart_to_the_water_shows_no_blow() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var duellist: Duellist = duellist_of(player)
	duellist.drown()
	assert_bool(duellist.hurt_by_water).is_true()
	assert_bool(_hit_stop(player).is_frozen()).is_false()
	duellist.receive_hit(1, CLOSE)
	assert_bool(duellist.hurt_by_water).is_false()
	assert_bool(_hit_stop(player).is_frozen()).is_true()


func test_the_first_blow_is_rehearsed_unseen_and_leaves_nothing_behind() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var before: int = _feel(player).get_child_count()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	_feel(player)._process(0.0)
	assert_int(_feel(player).get_child_count()).is_equal(before + 1)
	assert_array(_feel(player)._lit).is_not_empty()
	var strength: float = _feel(player)._rim.get_shader_parameter(&"strength")
	assert_float(strength).is_zero()

	await physics_ticks(runner, HitFeel.REHEARSAL_FRAMES + 4)
	assert_int(_feel(player).get_child_count()).is_equal(before)
	for node: Node in player.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		assert_object((node as MeshInstance3D).material_overlay).is_null()


func test_a_blow_during_the_rehearsal_still_glows() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await get_tree().process_frame
	duellist_of(player).receive_hit(1, CLOSE)
	await physics_ticks(runner, HitFeel.REHEARSAL_FRAMES + 4)

	var glowing: int = 0
	for node: Node in player.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		var part: ShaderMaterial = (node as MeshInstance3D).material_overlay as ShaderMaterial
		if part != null:
			var strength: float = part.get_shader_parameter(&"strength")
			assert_float(strength).is_greater(0.4)
			glowing += 1
	assert_int(glowing).is_greater(0)
