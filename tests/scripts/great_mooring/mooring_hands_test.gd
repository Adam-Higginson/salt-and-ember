extends MooringSuite
## The windlass and the levers work whether or not there are hands to put on them, and
## always give the player back what they took.

const Space = preload("res://scripts/great_mooring/spaces/space.gd")


func _in_the_chamber() -> Chamber:
	await open("chamber")
	trial.flags["clem_back"] = true
	var room: Chamber = trial.spaces["chamber"] as Chamber
	# The first look up the chain answers any press.
	room.look.finish(true)
	await physics_ticks(runner, 4)
	return room


# Nobody's hands: the machines have to manage alone, as with a placeholder body.
func _without_hands(room: Space) -> void:
	for whose: Node3D in [player, trial.get_node(^"Clem") as Node3D]:
		var nobody: Node3D = Node3D.new()
		auto_free(nobody)
		room.hands_of(whose).person = nobody


func _is_free(room: Chamber) -> bool:
	return player.controls_enabled and not room.look.is_on() \
			and not room.hands_of(player).is_busy()


func _raise_and_seat(room: Chamber) -> void:
	var held: int = player.toolbar.selected_index
	place_player_3d(runner, in_space("chamber", Chamber.WINCH + Vector3(0.6, 0, 1.2)))
	await physics_ticks(runner, 4)
	for i: int in Chamber.STEPS:
		if not await use("Turn"):
			return
		await physics_ticks(runner, 50)
	if not await until(func() -> bool: return _is_free(room), "hands off the windlass"):
		return
	assert_int(room._height).is_equal(Chamber.STEPS)
	assert_float(room._chain.position.y).is_equal_approx(Chamber.STEPS * Chamber.RISE, 0.01)
	assert_int(player.toolbar.selected_index).is_equal(held)
	if not await until(func() -> bool: return room._clem_hold == 2, "Clem on the lever"):
		return
	place_player_3d(runner, in_space("chamber", Chamber.LEFT + Vector3(0.5, 0, 1.2)))
	await physics_ticks(runner, 60)
	if not await use("Pull"):
		return
	# Kept from the press, so leaving in the middle of the pull loses nothing.
	assert_bool(trial.done("chain")).is_true()
	if not await until(func() -> bool: return room._handles[0].rotation.x > 0.45, "the lever over"):
		return
	if not await until(func() -> bool: return _is_free(room), "the look to end", 1500):
		return
	assert_float(room._handles[1].rotation.x).is_greater(0.45)
	assert_int(player.toolbar.selected_index).is_equal(held)


func test_the_windlass_and_the_levers_by_hand() -> void:
	await _raise_and_seat(await _in_the_chamber())


func test_the_windlass_and_the_levers_with_no_hands() -> void:
	var room: Chamber = await _in_the_chamber()
	_without_hands(room)
	await _raise_and_seat(room)


func test_leaving_in_the_middle_of_a_pull_gives_everything_back() -> void:
	var room: Chamber = await _in_the_chamber()
	var held: int = player.toolbar.selected_index
	place_player_3d(runner, in_space("chamber", Chamber.LEFT + Vector3(0, 0, 0.6)))
	await physics_ticks(runner, 4)
	if not await use("Pull"):
		return
	var hands: Space.HandsOn = room.hands_of(player)
	room.remove_child(hands)
	room.add_child(hands)
	assert_bool(player.controls_enabled).is_true()
	assert_int(player.toolbar.selected_index).is_equal(held)
