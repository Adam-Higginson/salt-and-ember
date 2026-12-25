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


func after_test() -> void:
	CharacterModel.packs_enabled = false
	super.after_test()


## Clem is waiting here by the game's own hand (lookout.gd), which mustn't take them
## back while they light the lamp, nor before the gate has opened (#995).
func test_clem_keeps_still_at_the_lamp_until_the_gate_opens() -> void:
	# The one check here that needs the real bodies, for the clip to be there to hold.
	CharacterModel.packs_enabled = true
	await _talk_at_the_gate()
	var animator: CrewAnimator = twin().get_node(^"Animator") as CrewAnimator
	var body: CharacterModel = twin().get_node_or_null(^"Model/Character") as CharacterModel
	# Without the art there is no clip to hold, only the turning to see.
	var posed: bool = body != null and body.clip_length(&"story/Lamp_Light") > 0.0
	var turned: int = twin().turns
	await ticks(20)
	assert_int(twin().turns).is_equal(turned)
	if posed:
		assert_bool(animator.is_directed()).is_true()
		assert_str(String(body.current_clip())).is_equal("story/Lamp_Light")
		# And the talk hasn't turned their head from it.
		assert_object(body.watch).is_not_same(player())
		assert_float(body.head_turn).is_equal_approx(0.0, 0.01)
	var talk: Conversation = Conversation.find(_world)
	for press: int in 600:
		if not talk.is_active():
			break
		talk.press()
		await ticks(5)
	await ticks(20)
	# Still lit and looked at: the gate is shut yet, and Clem where they were.
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	if posed:
		assert_bool(animator.is_directed()).is_true()
	var held: float = twin().facing
	await ticks(20)
	assert_float(twin().facing).is_equal_approx(held, 0.01)
	await _hear_to_the_gate(talk)
	assert_bool(Game.pockets.wood_unlocked()).is_true()
	# And then goes on through as ever.
	var walker: GroundWalker = twin().get_node(^"Walker") as GroundWalker
	for i: int in 600:
		if walker.is_walking:
			break
		await ticks(1)
	assert_bool(walker.is_walking).is_true()
	# Facing the way they go from the first step, and going round you rather than through.
	var front: Node3D = twin().get_node(^"Model") as Node3D
	var from: Vector3 = twin().global_position
	await ticks(6)
	var moved: Vector3 = (twin().global_position - from).slide(Vector3.UP).normalized()
	assert_float((-front.global_basis.z).slide(Vector3.UP).normalized().dot(moved)) \
			.is_greater(0.9)
	var nearest: float = INF
	for i: int in 30:
		await ticks(1)
		nearest = minf(nearest, (twin().global_position - player().global_position)
				.slide(Vector3.UP).length())
	assert_float(nearest).is_greater(0.44)
	assert_bool(animator.is_directed() and posed and body.current_clip() \
			== &"story/Lamp_Rest").is_false()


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
