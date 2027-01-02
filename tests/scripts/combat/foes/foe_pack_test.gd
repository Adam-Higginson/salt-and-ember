extends GameTestSuite


func test_only_the_last_defeat_clears_the_pack_once() -> void:
	var pack: FoePack = FoePack.new()
	add_child(pack)
	var one: MooringFoe = MooringFoe.new()
	var two: MooringFoe = MooringFoe.new()
	var clears: Array[int] = []
	pack.cleared.connect(func() -> void: clears.append(pack.remaining))
	pack.place(one, null, Vector3.ZERO)
	pack.place(two, null, Vector3.RIGHT)
	one.retire()
	one.retire()
	assert_bool(one.is_in_group(LockOn.GROUP)).is_false()
	assert_bool(two.is_in_group(LockOn.GROUP)).is_true()
	assert_bool(clears.is_empty()).is_true()
	two.retire()
	assert_int(clears.size()).is_equal(1)
	assert_int(pack.remaining).is_zero()
	pack.free()


func test_a_spin_hits_the_pack_but_not_another_floor() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var pack: FoePack = FoePack.new()
	player.get_parent().add_child(pack)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var left: Bristleback = Bristleback.new()
	var right: Bristleback = Bristleback.new()
	var below: Bristleback = Bristleback.new()
	pack.place(left, player, player.global_position + Vector3.LEFT)
	pack.place(right, player, player.global_position + Vector3.RIGHT)
	pack.place(below, player, player.global_position + Vector3.DOWN * 7.0)
	var fighter: Duellist = duellist_of(player)
	var before: int = below.life
	fighter._land(fighter.fillet)
	assert_int(left.life).is_less(before)
	assert_int(right.life).is_less(before)
	assert_int(below.life).is_equal(before)


func test_two_attackers_cannot_start_together() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var pack: FoePack = FoePack.new()
	player.get_parent().add_child(pack)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var first: MooringFoe = MooringFoe.new()
	var second: MooringFoe = MooringFoe.new()
	pack.place(first, player, Vector3.LEFT)
	pack.place(second, player, Vector3.RIGHT)
	assert_bool(first.can_attack()).is_true()
	assert_bool(second.can_attack()).is_false()
	await physics_ticks(runner, ceili(MooringFoe.ATTACK_GAP * Engine.physics_ticks_per_second) + 2)
	assert_bool(second.can_attack()).is_true()
