extends HomeKeeperSuite
## Going in to bed after the Returners' news (#995): who is in the house, which bed is
## yours, and no window washing once the storm night has begun.


func test_nell_stays_on_the_quay_and_only_your_bed_sleeps() -> void:
	var flags: Array[StringName] = FED.duplicate()
	flags.append_array(WOOD)
	flags.append_array([&"quest.home_sail.started", &"home_lamp_lit", &"home_wood_entered",
			&"find_twins_flag", &"home_quay_heard", &"home_bedtime", &"has_cleaning_bag",
			&"home_cottage_visit"] as Array[StringName])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	var nell: Crewmate = _world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	# The house is built high above the island, so anybody in it is up there too.
	assert_bool(nell.is_present()).is_true()
	assert_float(nell.global_position.y).is_less(house().global_position.y - 50.0)
	assert_str(String(nell.talk)).is_equal("quay_nell")

	var mine: Interactable3D = house().get_node(^"Bedtime/WindowBed") as Interactable3D
	var clems: Interactable3D = house().get_node(^"Bedtime/MapBed") as Interactable3D
	clems.interacted.emit(player())
	await get_tree().create_timer(1.5).timeout
	assert_bool(Game.dialogue.is_set(&"home_twins_asleep")).is_false()

	var cleaning: Node = house().get_node(^"Cleaning")
	var areas: Dictionary = cleaning.get("_areas")
	var window: Interactable3D = areas[&"home_clean_kitchen"]
	assert_bool(window.enabled).is_true()

	mine.interacted.emit(player())
	for tick: int in 600:
		if Game.dialogue.is_set(&"home_twins_asleep"):
			break
		await get_tree().physics_frame
	assert_bool(Game.dialogue.is_set(&"home_twins_asleep")).is_true()
	assert_bool(window.enabled).is_false()


func house() -> Node3D:
	return _world.get_node(^"NellsCottage") as Node3D
