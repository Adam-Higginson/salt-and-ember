extends HomeKeeperSuite
## Saving anywhere on the home island (#878): you come back to the same spot with
## the same things, and at every step of the evening whatever could be done before
## saving can still be done after loading.

func test_you_come_back_to_the_same_spot_with_the_same_things() -> void:
	await open_at(ASKED, ^"NellsStepOut")
	give("herring", 3)
	give("crab")
	player().toolbar.select(1)
	player().face_towards(player().global_position + Vector3(1, 0, 1))
	player().camera_rig.yaw = 1.2
	player().camera_rig.pitch = -0.3
	(player().get_node(^"Duellist") as Duellist).hearts.hurt(3)
	Pickup3D.spawn(_world, player().global_position + Vector3(0.8, 0, 0),
			ItemInstance.from_dict({"id": "bread", "quality": 2}))
	var pot: Haul = _world.get_node(^"SideJobs/CrabPots/Pot1") as Haul
	assert_bool(pot.pick_up(player())).is_true()
	assert_str(keeper().why_not()).is_empty()
	var at: Vector3 = player().global_position
	var facing: Vector3 = player().facing
	var before: Dictionary[String, String] = offers()
	await save_and_return()
	assert_float(player().global_position.distance_to(at)).is_less(0.15)
	assert_float(player().facing.angle_to(facing)).is_less(0.05)
	assert_float(player().camera_rig.yaw).is_equal_approx(1.2, 0.01)
	assert_float(player().camera_rig.pitch).is_equal_approx(-0.3, 0.01)
	var held: Array[String] = []
	for item: ItemInstance in player().toolbar.get_items():
		held.append("%s %d" % [item.item.id, item.quality])
	assert_array(held).is_equal(["herring 3", "crab 1", "crab 1"])
	assert_int(player().toolbar.selected_index).is_equal(2)
	assert_int((player().get_node(^"Duellist") as Duellist).hearts.halves).is_equal(3)
	assert_bool((_world.get_node(^"SideJobs/CrabPots/Pot1") as Haul).taken).is_true()
	var lying: Array[Node] = get_tree().get_nodes_in_group(Pickup3D.GROUP)
	assert_int(lying.size()).is_equal(1)
	assert_int((lying[0] as Pickup3D).item.quality).is_equal(2)
	assert_dict(_without_loose(offers())).is_equal(_without_loose(before))
	assert_bool(player().controls_enabled).is_true()
	assert_str(keeper().why_not()).is_empty()


func test_the_walk_to_nells_goes_on_with_clem_waiting_there() -> void:
	await open_at(TO_NELL, ^"NellsStepOut", false, Vector3(0, 0, -9))
	var stages: Array[String] = quests()
	await save_and_return()
	assert_array(quests()).is_equal(stages)
	assert_bool(twin().is_present()).is_true()
	assert_float(twin().global_position.distance_to(
			(_world.get_node(^"NellsStep") as Node3D).global_position)).is_less(4.0)


func test_clem_stays_in_the_kitchen_while_you_shop() -> void:
	await open_at(ASKED, ^"NellsStepOut")
	twin().global_transform = (_world.get_node(
			^"NellsCottage/Marks/kitchen_table_end") as Node3D).global_transform
	await holds_together(1.0)


func _without_loose(what: Dictionary[String, String]) -> Dictionary[String, String]:
	var kept: Dictionary[String, String] = {}
	for path: String in what:
		if not path.contains("Pickup"):
			kept[path] = what[path]
	return kept
