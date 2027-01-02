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
	# There is no kitchen down here, so the whole group is worth one heart.
	var hearts: Hearts = (player.get_node(^"Duellist") as Duellist).hearts
	hearts.restore(1)
	for foe: Node in pack.get_children():
		if foe is MooringFoe:
			(foe as MooringFoe).retire()
	assert_bool(trial.done("shells")).is_true()
	assert_int(hearts.halves).is_equal(1 + Hearts.HALVES_PER_HEART)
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


func test_every_group_stands_on_firm_ground_and_holds_off_from_somebody_hanging() -> void:
	# The space to start from, and the group to be met there.
	var met: Dictionary[String, String] = {"mill": "shells", "well": "well_moths", "vault": "vault_band"}
	for from: String in met:
		if is_instance_valid(trial):
			trial.get_parent().remove_child(trial)
		await open(from)
		var key: String = met[from]
		if from == "well":
			await go_to([Vector3(10, 0, 84)], "the well")
		await physics_ticks(runner, 4)
		assert_bool(trial._encounters._packs.has(key)).override_failure_message(key).is_true()
		var pack: FoePack = trial._encounters._packs[key]
		var world: PhysicsDirectSpaceState3D = trial.get_world_3d().direct_space_state
		for child: Node in pack.get_children():
			var foe: MooringFoe = child as MooringFoe
			if foe == null:
				continue
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					foe.home + Vector3.UP * 0.5, foe.home + Vector3.DOWN * 0.5, 1)
			assert_bool(world.intersect_ray(ray).is_empty()).override_failure_message(
					"%s has no floor at %s" % [key, foe.home]).is_false()
	var band: FoePack = trial._encounters._packs["vault_band"]
	var stone: HeavyBlock = (trial.spaces["vault"] as Vault).stone
	player.global_position = trial.spaces["vault"].to_global(Vector3(-2.4, 0.05, 1.0))
	trial._encounters.step("vault")
	assert_bool(band.engaged).override_failure_message("awake before the stone has moved").is_false()
	stone.at_stop = 1
	trial._encounters.step("vault")
	assert_bool(band.engaged).is_true()
	# The far side of the room is no escape, and neither is standing by the last of them.
	player.global_position = trial.spaces["vault"].to_global(Vector3(5.6, 0.05, -5.6))
	trial._encounters.step("vault")
	assert_bool(band.engaged).is_true()
	player.global_position += Vector3.UP * 2.0
	trial._encounters.step("vault")
	assert_bool(band.engaged).is_false()
	# The stone goes home in front of them. They stay, and leave you alone.
	player.global_position += Vector3.DOWN * 2.0
	trial.flags["vault"] = true
	trial._encounters.step("vault")
	assert_bool(band.engaged).is_false()
	assert_bool(trial._encounters._packs.has("vault_band")).is_true()


func test_losing_to_a_group_takes_you_back_to_the_way_in_with_all_of_them_whole() -> void:
	await open("mill")
	await physics_ticks(runner, 10)
	var way_in: Vector3 = player.global_position
	var pack: FoePack = trial._encounters._packs["shells"]
	var count: int = pack.remaining
	(pack.get_child(0) as MooringFoe).retire()
	player.global_position = (pack.get_child(1) as MooringFoe).global_position + Vector3(0, 0.05, 1.2)
	await physics_ticks(runner, 3)
	assert_bool(pack.engaged).is_true()
	var fighter: Duellist = duellist_of(player)
	fighter.stand_up()
	assert_float(player.global_position.distance_to(way_in)).is_less(0.5)
	await physics_ticks(runner, 3)
	pack = trial._encounters._packs["shells"]
	assert_int(pack.remaining).is_equal(count)
	assert_bool(pack.engaged).is_false()
	assert_bool(get_tree().get_nodes_in_group(Duellist.LANDING_GROUP).any(
			func(node: Node) -> bool: return trial._encounters.is_ancestor_of(node))).is_false()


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
