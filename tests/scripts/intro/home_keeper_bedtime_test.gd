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


func _heard_the_news() -> Array[StringName]:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	flags.append_array([&"home_lamp_lit", &"home_wood_entered", &"home_driftseeds",
			&"home_stumpback_defeated", &"home_briar_cleared", &"find_twins_flag",
			&"home_quay_heard", &"home_bedtime"] as Array[StringName])
	return flags
