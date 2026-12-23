extends HomeKeeperSuite
## Saving on the way to the wood (#878): at the summit spyglass, and at the gate
## with Clem.


func test_the_spyglass_still_waits_at_the_summit() -> void:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	await open_at(flags, ^"SummitLookout/Clem", false, Vector3(1.2, 0, 0.6))
	await holds_together()


func test_clem_is_still_at_the_gate() -> void:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	await open_at(flags, ^"ShrineWood/WoodGate", false, Vector3(1.2, 0.3, -4.0))
	await holds_together()
