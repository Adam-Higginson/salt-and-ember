extends HomeKeeperSuite
## Saving in Shrine Wood (#878): on the path before the Stumpback, and after it on
## the way to the hideout. Never in the fight.

const LEFT: NodePath = ^"ShrineWood/WoodGate"


func test_the_path_before_the_stumpback() -> void:
	var flags: Array[StringName] = _in_the_wood()
	await open_at(flags, LEFT, false, Vector3(1.6, 0.3, 4.0))
	await holds_together()


func test_after_the_stumpback() -> void:
	var flags: Array[StringName] = _in_the_wood()
	flags.append_array([&"home_driftseeds", &"home_stumpback_defeated",
			&"home_briar_cleared"] as Array[StringName])
	await open_at(flags, LEFT, false, Vector3(1.6, 0.3, 4.0))
	await holds_together(14.0)
	# In a duel there's no saving.
	var ambush: Node = _world.get_node(^"Islanders/Lookout/Ambush")
	ambush.set(&"beat", 3)
	assert_str(keeper().why_not()).is_equal(HomeKeeper.NOT_NOW)
	ambush.set(&"beat", 0)


func _in_the_wood() -> Array[StringName]:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	flags.append_array([&"home_lamp_lit", &"home_wood_entered"] as Array[StringName])
	return flags
