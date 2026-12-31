extends MooringSuite
## The windlass, the wheels and the jaws work whether or not there are hands to put on them, and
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
	for i: int in Chamber.YOURS:
		if not await use("Turn"):
			return
		await physics_ticks(runner, 50)
	if not await until(func() -> bool: return _is_free(room), "hands off the windlass"):
		return
	assert_int(room._height).is_equal(Chamber.YOURS)
	assert_float(room._chain.position.y).is_equal_approx(Chamber.YOURS * Chamber.RISE, 0.01)
	assert_int(player.toolbar.selected_index).is_equal(held)
	if not await close_jaws():
		return
	# Clem's turn is the last of them.
	assert_float(room._chain.position.y).is_greater(Chamber.STEPS * Chamber.RISE - 0.4)
	if not await until(func() -> bool: return _is_free(room), "the look to end", 1500):
		return
	for jaw: HeavyBlock in room._jaws:
		assert_float(absf(jaw.position.x)).is_equal_approx(Chamber.SHUT, 0.01)
	assert_bool(room.hands_of(trial.get_node(^"Clem") as Node3D).is_busy()).is_false()
	assert_bool(hook.is_busy()).is_false()


func test_the_windlass_and_the_jaws_by_hand() -> void:
	await _raise_and_seat(await _in_the_chamber())


func test_the_windlass_and_the_jaws_with_no_hands() -> void:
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


func _fire_at_jaw(room: Chamber, i: int) -> void:
	var caught: HookCatch = HookCatch.new()
	caught.kind = HookCatch.Kind.HEAVE
	caught.heavy = room._jaws[i]
	caught.point = room._jaws[i].to_global(Chamber.EYE * Vector3(-1 if i == 0 else 1, 1, 1))
	assert_bool(hook.fire_at(caught)).is_true()


func test_a_jaw_holds_you_but_never_comes_alone_or_early() -> void:
	var room: Chamber = await _in_the_chamber()
	var stood: Vector3 = in_space("chamber", Vector3(-1.6, 0, 1.6))
	place_player_3d(runner, stood)
	await physics_ticks(runner, 10)
	# Too soon: it gives nothing, and nobody is carried over the water.
	_fire_at_jaw(room, 0)
	if not await until(func() -> bool: return hook.state == Grapple.State.READY, "the hook back", 300):
		return
	assert_bool(hook.is_busy()).is_false()
	room._height = Chamber.YOURS
	if not await until(func() -> bool: return room._clem_hold == 2, "Clem at the capstan") \
			or not await sights_seen("the rings"):
		return
	_fire_at_jaw(room, 0)
	if not await until(func() -> bool: return hook.state == Grapple.State.HANGING, "held", 300):
		return
	# Pushing on or jumping only ever lets go.
	await press(runner, "jump")
	await physics_ticks(runner, 60)
	assert_bool(hook.is_busy()).is_false()
	assert_bool(trial.done("chain")).is_false()
	assert_float(room._jaws[0].position.x).is_equal_approx(-Chamber.OPEN, 0.001)
	assert_float(player.global_position.distance_to(stood)).is_less(1.0)
	# Over the low wall at the edge there is only water, and it gives you back.
	for over: Vector3 in [Vector3(-1.6, 1.0, -1.5), Vector3((Chamber.GAP.x + Chamber.GAP.y) * 0.5, 0.5, 4)]:
		place_player_3d(runner, in_space("chamber", over))
		var is_back: Callable = func() -> bool:
			return player.is_on_floor() and room.here().x > Chamber.GAP.y and room.here().y > -0.3
		if not await until(is_back, "back on the near side"):
			return
	assert_bool(player.controls_enabled).is_true()


func test_leaving_in_the_middle_of_a_turn_gives_everything_back() -> void:
	var room: Chamber = await _in_the_chamber()
	var held: int = player.toolbar.selected_index
	place_player_3d(runner, in_space("chamber", Chamber.WINCH + Vector3(0.6, 0, 1.2)))
	await physics_ticks(runner, 4)
	if not await use("Turn"):
		return
	var hands: Space.HandsOn = room.hands_of(player)
	room.remove_child(hands)
	room.add_child(hands)
	assert_bool(player.controls_enabled).is_true()
	assert_int(player.toolbar.selected_index).is_equal(held)
