extends MooringSuite
## The Chainkeeper on the bank of the pool, and the chest that is only there once he isn't.


func _path() -> String:
	return "user://mooring_keeper_%s_%d.cfg" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]


func _load(solved: Array) -> Crossing:
	if is_instance_valid(trial):
		trial.get_parent().remove_child(trial)
	var save: ConfigFile = ConfigFile.new()
	save.set_value("trial", "space", "crossing")
	save.set_value("trial", "solved", solved)
	save.save(_path())
	await open("saved", _path())
	await physics_ticks(runner, 12)
	return trial.spaces["crossing"] as Crossing


func _is_solid(crossing: Crossing) -> bool:
	return not (crossing.chest.get_node(^"Solid/Shape") as CollisionShape3D).disabled


func test_there_is_no_chest_until_he_is_beaten_and_losing_to_him_starts_again() -> void:
	var crossing: Crossing = await _load(["mill_shutter_disturbed", "sluices", "parted"])
	assert_bool(crossing.chest.visible).is_false()
	assert_bool(_is_solid(crossing)).is_false()
	assert_str(crossing.chest.prompt(player)).is_empty()
	var keeper: Chainkeeper = crossing.keeper
	if not await until(func() -> bool: return keeper.phase == &"windup", "the Chainkeeper coming"):
		return
	keeper.cut(100)
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	fighter.receive_hit(99, player.global_position + Vector3.FORWARD)
	await try_again(runner)
	await physics_ticks(runner, 10)
	assert_float(player.global_position.distance_to(Crossing.FACING_HIM)).is_less(1.0)
	assert_int(keeper.life).is_equal(Chainkeeper.HEALTH)
	assert_bool(trial.done(Crossing.BEATEN)).is_false()
	assert_bool(crossing.chest.visible).is_false()
	# He comes again, and this time he falls.
	if not await until(func() -> bool: return keeper.active, "the Chainkeeper coming again"):
		return
	fighter.hearts.restore(1)
	while keeper.life > 0:
		keeper.cut(Chainkeeper.HEALTH * 5)
	assert_bool(trial.done(Crossing.BEATEN)).is_true()
	assert_bool(fighter.hearts.is_full()).is_true()
	assert_bool(crossing.chest.visible).is_false()
	if not await until(func() -> bool: return crossing.chest.visible, "the chest"):
		return
	await physics_ticks(runner, 90)
	assert_bool(_is_solid(crossing)).is_true()
	assert_bool(crossing.chest.locked).is_false()
	assert_vector(crossing.chest.scale).is_equal_approx(Vector3.ONE, Vector3.ONE * 0.01)


func test_a_chest_won_is_still_there_after_loading() -> void:
	# Beaten, and quit before opening it. Then a save from before he was ever here.
	for solved: Array in [["sluices", "parted", "keeper"], ["sluices", "parted", "launcher"]]:
		solved.append("mill_shutter_disturbed")
		var crossing: Crossing = await _load(solved)
		assert_object(crossing.keeper).is_null()
		assert_bool(crossing.chest.visible).is_true()
		assert_bool(_is_solid(crossing)).is_true()
		assert_bool(crossing.chest.is_opened()).is_equal("launcher" in solved)
