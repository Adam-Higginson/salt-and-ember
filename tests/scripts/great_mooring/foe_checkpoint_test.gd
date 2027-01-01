extends MooringSuite
## A practice visit cannot replace a real clear, or save a half-finished attack.


func test_partial_pack_resets_and_a_full_clear_survives_practice() -> void:
	var path: String = "user://foes_%s_%d.cfg" % [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	var saved: ConfigFile = ConfigFile.new()
	saved.set_value("trial", "space", "mill")
	saved.set_value("trial", "solved", [Door.DISTURBED])
	assert_int(saved.save(path)).is_equal(OK)
	await open("saved", path)
	var pack: FoePack = trial._encounters._packs["shells"]
	var count: int = pack.remaining
	assert_int(count).is_greater(1)
	(pack.get_child(0) as MooringFoe).retire()
	trial._save()
	var partial: Expedition = Expedition.new()
	partial.checkpoint_path = path
	partial._load()
	assert_bool(partial.done("shells")).is_false()
	trial._encounters.flags = partial.flags
	trial._encounters.step("falls")
	trial._encounters.step("mill")
	trial.flags = partial.flags
	partial.free()
	pack = trial._encounters._packs["shells"]
	assert_int(pack.remaining).is_equal(count)
	for foe: Node in pack.get_children():
		if foe is MooringFoe:
			(foe as MooringFoe).retire()
	assert_bool(trial.done("shells")).is_true()
	var practice: Expedition = Expedition.new()
	practice.preview = "wickwings"
	practice.checkpoint_path = path
	practice._load()
	practice._save()
	assert_str(practice.checkpoint_path).is_empty()
	practice.free()
	var resumed: Expedition = Expedition.new()
	resumed.checkpoint_path = path
	resumed._load()
	assert_bool(resumed.done("shells")).is_true()
	trial._encounters.flags = resumed.flags
	trial._encounters.step("mill")
	assert_bool(trial._encounters._packs.has("shells")).is_false()
	resumed.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_return_from_the_loft_exposes_a_hookable_spitter() -> void:
	await open("well")
	trial.flags["freed"] = true
	trial.flags["loft"] = true
	player.global_position = trial.spaces["mill"].to_global(
			Mill.on_walk(Mill.STAIR_WAY, 14.6) + Vector3.UP * Mill.LOW)
	await physics_ticks(runner, 4)
	assert_bool(trial.done("launcher")).is_true()
	var pack: FoePack = trial._encounters._packs["well_spitter"]
	var frog: Guttergob = pack.get_child(0) as Guttergob
	assert_bool(frog.active).is_true()
	# The frog turns in the air. The player needs a clear hook window on
	# the ground while the cheeks swell, before the first bubble leaves.
	for tick: int in 150:
		if frog.phase == Guttergob.Phase.INFLATE:
			break
		await physics_ticks(runner, 1)
	assert_int(frog.phase).is_equal(Guttergob.Phase.INFLATE)
	assert_bool(frog._hook.is_loose()).is_true()


func test_fresh_spitter_preview_can_return_bubbles_with_the_pan() -> void:
	await open("guttergob")
	var fighter: Duellist = duellist_of(player)
	assert_bool(fighter.has_pan()).is_true()
	var before: int = fighter.hearts.halves
	var pack: FoePack = trial._encounters._packs["spitter"]
	var frog: Guttergob = pack.get_child(0) as Guttergob
	for tick: int in 210:
		await physics_ticks(runner, 1)
		if not frog._bubbles.is_empty():
			var lead: Vector3 = frog._bubbles[0].global_position
			if lead.distance_to(player.global_position + Vector3.UP) < 1.24:
				break
	assert_bool(fighter.raise_pan()).is_true()
	await physics_ticks(runner, 60)
	assert_bool(trial.done("spitter")).is_true()
	assert_int(fighter.hearts.halves).is_equal(before)
