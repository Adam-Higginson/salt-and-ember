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


## Clem stands closer to light the lamp than your two bodies allow (#995): the gate
## must still open while you stand there.
func test_the_gate_opens_after_the_lamp_without_your_stepping_away() -> void:
	var flags: Array[StringName] = FED.duplicate()
	flags.append(&"quest.home_sail.started")
	flags.append_array(WOOD)
	await open_at(flags, ^"ShrineWood/WoodGate", false, Vector3(1.2, 0.3, -2.0))
	var gate: Node3D = _world.get_node(^"ShrineWood/WoodGate") as Node3D
	assert_object(gate.get("keeper")).is_not_null()
	var reach: Interactable3D = _world.get_node(^"ShrineWood/WoodGate/Reach") as Interactable3D
	var talk: Conversation = Conversation.find(_world)
	reach.interacted.emit(player())
	assert_bool(talk.is_active()).is_true()
	for press: int in 600:
		if not talk.is_active():
			break
		talk.press()
		await ticks(5)
	for i: int in 600:
		if Game.pockets.wood_unlocked():
			break
		await ticks(1)
	assert_bool(Game.pockets.wood_unlocked()).is_true()
