extends NightKeeperSuite
## Saving from Nell's door to the pier (#880): you come back to the spot, the
## fights still to come are waiting, and the way on is open.


func test_from_nells_door_to_the_pier() -> void:
	await open_night(UNDERSTOOD)
	await _beats_the_hollow(Night.Part.QUAY)
	await stand_at(Vector3(-21.6, 14.35, 29.8))
	await saves_here(Night.Part.QUAY)
	await _beats_the_hollow(Night.Part.PIER)
	await stand_at(Vector3(33.6, 1.62, 15.6))
	await saves_here(Night.Part.PIER)
	# On the jetty, by the boat.
	await stand_at(Vector3(37.8, 1.16, 10))
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.END, 2.0)).is_true()
	assert_str(keeper().why_not()).is_not_empty()


func test_coming_near_a_hollow_saves_by_itself_before_it_sees_you() -> void:
	await open_night(DOOR_CLEAR)
	var before: int = VoyageSlots.turn_of(SaveGame.read(VoyageSlots.newest_file(1)))
	await stand_at(Encounters.QUAY + Vector3(4.4, 0, 13.6))
	await ticks(3)
	var newest: Dictionary = SaveGame.read(VoyageSlots.newest_file(1))
	assert_int(VoyageSlots.turn_of(newest)).is_equal(before + 1)
	await go_back_to_the_newest()
	assert_int(night().fights.phase).is_equal(Encounters.Phase.LISTEN)
	assert_bool(player().controls_enabled).is_true()


func _beats_the_hollow(next: Night.Part) -> void:
	night().fights._begin_duel()
	assert_str(keeper().why_not()).is_not_empty()
	night().fights._won()
	assert_bool(await play_until(func() -> bool:
		return night().part == next and in_control(), 6.0)).is_true()
