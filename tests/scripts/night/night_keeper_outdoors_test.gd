extends NightKeeperSuite
## Saving from Nell's door to the pier (#880): you come back to the spot, the
## Hollow is still waiting until you have beaten it, and the way on is open.

## On the bridge, near enough to the door to be wary of it, a step short of the pan.
const ON_THE_BRIDGE: Vector3 = Vector3(-9.6, 14.4, 32.6)


func test_from_nells_door_to_the_pier() -> void:
	await open_night(UNDERSTOOD)
	night().fights._hear()
	assert_str(keeper().why_not()).is_not_empty()
	night().fights.reset()
	# The mask falls far from home, and you quit before the fog has you back.
	player().global_position = Vector3(0.0, 600.0, 0.0)
	night().fights.beaten.emit()
	await go_back_to_the_newest()
	assert_int(night().part).is_equal(Night.Part.QUAY)
	assert_int(night().fights.phase).is_equal(Encounters.Phase.OFF)
	var step: Node3D = _world.get_node(^"NellsStepOut") as Node3D
	assert_float(player().global_position.distance_to(step.global_position)).is_less(1.0)
	# Looking off the step, as the fog would have put you, not the way the fight left you.
	var out: Vector3 = Vector3(-21.6, 14.35, 29.8) - step.global_position
	assert_float(player().facing.dot(Vector3(out.x, 0.0, out.z).normalized())).is_greater(0.9)
	await stand_at(Vector3(-21.6, 14.35, 29.8))
	await saves_here(Night.Part.QUAY)
	await stand_at(Night.QUAY)
	assert_int(night().part).is_equal(Night.Part.PIER)
	await stand_at(Vector3(33.6, 1.62, 15.6))
	await saves_here(Night.Part.PIER)
	# On the jetty, by the boat.
	await stand_at(Vector3(37.8, 1.16, 10))
	assert_bool(await play_until(func() -> bool:
		return night().part == Night.Part.END, 2.0)).is_true()
	assert_str(keeper().why_not()).is_not_empty()


func test_coming_near_the_hollow_saves_by_itself_and_leaves_one_pan() -> void:
	await open_night(UNDERSTOOD)
	var before: int = VoyageSlots.turn_of(SaveGame.read(VoyageSlots.newest_file(1)))
	await stand_at(ON_THE_BRIDGE)
	await ticks(3)
	var newest: Dictionary = SaveGame.read(VoyageSlots.newest_file(1))
	assert_int(VoyageSlots.turn_of(newest)).is_equal(before + 1)
	# The pan is laid again by the night, so it isn't kept as a thing left lying.
	var loose: Array = HomeKeeper.part_of(newest, HomeKeeper.HERE)["loose"]
	assert_array(loose).is_empty()
	await go_back_to_the_newest()
	assert_int(night().fights.phase).is_equal(Encounters.Phase.LISTEN)
	assert_bool(player().controls_enabled).is_true()


func test_a_pan_you_carry_is_not_laid_on_the_bridge_again() -> void:
	await open_night(UNDERSTOOD, {"stage": "open"}, ON_THE_BRIDGE, ["frying_pan"])
	await ticks(3)
	assert_bool(duellist_of(player()).has_pan()).is_true()
	assert_int(night()._pan.get_child_count()).is_equal(0)
