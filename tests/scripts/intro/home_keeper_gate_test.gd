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


## A talk cut short, or a voyage loaded, during the lighting keeps neither the camera
## nor your controls (#995).
func test_a_lighting_cut_short_gives_everything_back_at_once() -> void:
	for loaded: bool in [false, true]:
		await _talk_at_the_gate()
		var talk: Conversation = Conversation.find(_world)
		if loaded:
			# The save being gone back to already has the lamp lit.
			Game.dialogue.set_flag(&"home_lamp_lit")
			Game.pockets.restore(Game.pockets.to_dict())
		talk.stop()
		await ticks(3)
		assert_bool(player().controls_enabled).is_true()
		assert_object(player().camera_rig.held_shot()).is_null()
		_leave()


## Clem stands closer to light the lamp than your two bodies allow (#995): the gate
## must still open while you stand there.
func test_the_gate_opens_after_the_lamp_without_your_stepping_away() -> void:
	await _talk_at_the_gate()
	var talk: Conversation = Conversation.find(_world)
	await _hear_to_the_gate(talk)
	assert_bool(Game.pockets.wood_unlocked()).is_true()


## The lamp is lit some seconds before the gate opens (#995). A voyage saved between
## the two still gets through, by showing it again.
func test_a_save_between_the_lighting_and_the_gate_still_gets_through() -> void:
	await _talk_at_the_gate()
	Game.dialogue.set_flag(&"home_lamp_lit")
	Conversation.find(_world).stop()
	# As the save would have been written before the gate heard.
	Game.pockets.restore({})
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	await save_and_return()
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	var reach: Interactable3D = _world.get_node(^"ShrineWood/WoodGate/Reach") as Interactable3D
	var talk: Conversation = Conversation.find(_world)
	player().global_position = (_world.get_node(^"ShrineWood/WoodGate") as Node3D).to_global(
			Vector3(1.2, 0.3, -2.0))
	player().reset_motion()
	await ticks(20)
	reach.interacted.emit(player())
	assert_bool(talk.is_active()).is_true()
	await _hear_to_the_gate(talk)
	assert_bool(Game.pockets.wood_unlocked()).is_true()


# Reads the talk through, and waits for the gate the lamp is shown to.
func _hear_to_the_gate(talk: Conversation) -> void:
	for press: int in 600:
		if not talk.is_active():
			break
		talk.press()
		await ticks(5)
	for i: int in 600:
		if Game.pockets.wood_unlocked():
			break
		await ticks(1)


# Comes up to Clem with a lamp and starts showing it.
func _talk_at_the_gate() -> void:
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
