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


## In at the door at bedtime, then asleep: what's said in the night must not set the
## supper-time kitchen going again, which walked Nell down through the bedroom floor.
func test_talk_in_the_night_sends_nell_nowhere() -> void:
	var flags: Array[StringName] = SHOPPED.duplicate()
	flags.append_array(WOOD)
	flags.append_array([&"home_supper_herring", &"home_supper_spice", &"home_supper_served",
			&"home_quay_heard", &"home_bedtime"] as Array[StringName])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	Game.dialogue.set_flag(&"home_twins_asleep")
	var nell: Crewmate = _world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	var walker: GroundWalker = nell.get_node(^"Walker") as GroundWalker
	walker.stop()
	walker.follow_ground = false
	var upstairs: Vector3 = house().to_global(Vector3(-1.5, 3.64, -1.62))
	nell.global_position = upstairs

	var talk: Conversation = Conversation.find(_world)
	assert_bool(talk.play(&"night_story", player(), &"stay")).is_true()
	for press: int in 200:
		if not talk.is_active():
			break
		talk.press()
		await ticks(6)
	assert_bool(talk.is_active()).is_false()
	await ticks(30)
	assert_bool(walker.is_walking).is_false()
	assert_vector(nell.global_position).is_equal_approx(upstairs, Vector3.ONE * 0.05)


func house() -> Node3D:
	return _world.get_node(^"NellsCottage") as Node3D
