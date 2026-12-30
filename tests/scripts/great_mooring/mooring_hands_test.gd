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
	var clems: Space.HandsOn = room.hands_of(trial.get_node(^"Clem") as Node3D)
	var by_hand: bool = clems.is_busy()
	if by_hand and not await until(clems.is_keeping, "Clem hanging on"):
		return
	place_player_3d(runner, in_space("chamber", Chamber.LEFT + Vector3(0.5, 0, 1.2)))
	await physics_ticks(runner, 60)
	if not await use("Pull"):
		return
	# Kept from the press, so leaving in the middle of the pull loses nothing.
	assert_bool(trial.done("chain")).is_true()
	# One holds while the other pulls.
	assert_bool(clems.is_keeping()).is_equal(by_hand)
	if not await until(func() -> bool: return room._handles[0].rotation.x > 0.45, "the lever over"):
		return
	if not await until(func() -> bool: return _is_free(room), "the look to end", 1500):
		return
	assert_float(room._handles[1].rotation.x).is_greater(0.45)
	assert_bool(clems.is_busy()).is_false()
	assert_int(player.toolbar.selected_index).is_equal(held)


func test_the_windlass_and_the_levers_by_hand() -> void:
	await _raise_and_seat(await _in_the_chamber())


func test_the_windlass_and_the_levers_with_no_hands() -> void:
	var room: Chamber = await _in_the_chamber()
	_without_hands(room)
	await _raise_and_seat(room)


func _at_a_wheel() -> Sluices:
	await open("sluices")
	var room: Sluices = trial.spaces["sluices"] as Sluices
	room.look.finish(true)
	place_player_3d(runner, in_space("sluices", Sluices.WHEELS[0] + Vector3(0, 0, 0.9)))
	await physics_ticks(runner, 8)
	return room


func _turn_twice(room: Sluices) -> void:
	var free: Callable = func() -> bool:
		return room._turning <= 0.0 and not room.hands_of(player).is_busy()
	var poured: Array[bool] = room.pouring.duplicate()
	if not await use("Turn"):
		return
	# Clem isn't on the plate, so it won't go.
	assert_array(room.pouring).is_equal(poured)
	if not await until(free, "the wheel let go"):
		return
	assert_float(room._hands[0].rotation.z).is_equal_approx(0.0, 0.001)
	room._clem_on = true
	room.follow = false
	var clem: Node3D = trial.get_node(^"Clem") as Node3D
	clem.global_position = room.to_global(Sluices.PLATE)
	await physics_ticks(runner, 2)
	if not await use("Turn"):
		return
	assert_bool(room.pouring[0]).is_equal(not poured[0])
	# A press late in the turn asks for another.
	var late: Callable = func() -> bool: return room._turning > 0.1 and room._turning < 0.8
	if not await until(late, "nearly round"):
		return
	await physics_ticks(runner, 2)
	await press(runner, "interact")
	if not await until(func() -> bool: return room.pouring[0] == poured[0], "round again"):
		return
	if not await until(free, "the second turn done"):
		return
	assert_float(absf(wrapf(room._hands[0].rotation.z, -PI, PI))).is_less(0.01)
	assert_bool(player.controls_enabled).is_true()


func test_a_wheel_by_hand_and_with_no_hands() -> void:
	var room: Sluices = await _at_a_wheel()
	await _turn_twice(room)
	room._clem_on = false
	await physics_ticks(runner, 4)
	_without_hands(room)
	await _turn_twice(room)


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
