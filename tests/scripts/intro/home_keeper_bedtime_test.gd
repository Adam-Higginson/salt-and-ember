extends HomeKeeperSuite
## Saving after the Returners' news (#878): on the lamplit quay, and in Nell's
## cottage with bed upstairs still to come.


func test_the_walk_home_to_bed() -> void:
	await open_at(_heard_the_news(), ^"NellsStepOut")
	await holds_together()


func test_bed_is_still_upstairs() -> void:
	# Once Nell has said it: you can't save while they're speaking (#1060).
	var flags: Array[StringName] = _heard_the_news()
	flags.append(&"home_sent_up")
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	await holds_together(1.0)
	assert_bool(keeper().is_indoors()).is_true()


# A save made while Clem was still on the stairs, with Nell's lines skipped (#1060).
func test_clem_is_not_left_on_the_stairs() -> void:
	var flags: Array[StringName] = _heard_the_news()
	flags.append(&"home_sent_up")
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	var house: Node3D = _world.get_node(^"NellsCottage") as Node3D
	var clem: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	clem.global_position = house.to_global(Vector3(-3.225, 1.8, -0.2))
	await save_and_return()
	house = _world.get_node(^"NellsCottage") as Node3D
	clem = _world.get_node(^"Islanders/Twin") as Crewmate
	assert_float(house.to_local(clem.global_position).y).is_equal_approx(3.63, 0.1)


func _heard_the_news() -> Array[StringName]:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	flags.append_array([&"home_lamp_lit", &"home_wood_entered", &"home_driftseeds",
			&"home_stumpback_defeated", &"home_briar_cleared", &"find_twins_flag",
			&"home_quay_heard", &"home_bedtime"] as Array[StringName])
	return flags
