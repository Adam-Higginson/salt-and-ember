extends NightKeeperSuite
## Saving between the shrine and the Driftseed (#880): you come back to the spot, the
## fights still to come are waiting, and the way on is open.


func test_a_save_from_outside_the_clearing_starts_the_fight_on_its_ground() -> void:
	await open_night(RESCUED)
	await stand_at(Vector3(-32.5, 22.2, 87.5))
	assert_bool(await play_until(func() -> bool:
		return night().fights.phase == Encounters.Phase.BRIAR, 2.0)).is_true()
	await ticks(60)
	var at: Vector3 = player().global_position
	var ground: float = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), at.x, at.z)
	assert_float(at.y).is_greater(ground - 0.3)


func test_from_the_shrine_past_the_briars() -> void:
	await open_night(RESCUED)
	give("bread", 2)
	await saves_here(Night.Part.RETURN)
	assert_bool(player().toolbar.has_item(&"bread")).is_true()
	# Up to the briars: no saving once they're close, nor while they're at you.
	await stand_at(Encounters.BRIAR + Vector3(0, 0, Encounters.BRIAR_UNEASY - 1.0))
	assert_str(keeper().why_not()).is_not_empty()
	await stand_at(Encounters.BRIAR + Vector3(0, 0, 3))
	assert_bool(await play_until(func() -> bool:
		return night().fights.phase == Encounters.Phase.BRIAR, 2.0)).is_true()
	assert_str(keeper().why_not()).is_not_empty()
	# Clem gets out of its way.
	assert_bool(await play_until(func() -> bool:
		return LockOn.flat_distance(twin().global_position, Encounters.CLEARING) \
				> Encounters.BRIAR_RING, 5.0)).is_true()
	night().fights._won()
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.WITNESS, 3.0)).is_true()
	# Quitting in the film after the fight doesn't cost you the fight.
	assert_str(str(newest_mark().get("stage"))).is_equal(String(Checkpoint.WITNESS))
	await go_back_to_the_newest()
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.DOOR and in_control(), 40.0)).is_true()
	await saves_here(Night.Part.DOOR)
