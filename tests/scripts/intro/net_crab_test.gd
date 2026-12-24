extends GameTestSuite

const Encounter: GDScript = preload("res://scripts/intro/net_crab.gd")
const SCENE: PackedScene = preload("res://scenes/prototype/intro/net_crab.tscn")
const TOMATO: Item = preload("res://data/items/tomato.tres")


func test_kit_waits_for_the_new_watch_and_can_help_straight_away() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_watch_agreed")
	_talk(state, 0)
	assert_bool(state.is_set(&"home_net_started")).is_false()
	state.reset()
	state.set_flag(&"home_first_watch")
	_talk(state, 0)
	assert_bool(state.is_set(&"home_net_started")).is_false()
	state.set_flag(&"home_watch_agreed")
	_talk(state, 1)
	assert_bool(state.is_set(&"home_net_started")).is_true()
	assert_bool(state.is_set(&"home_net_help")).is_true()
	assert_bool(state.is_set(&"home_net_clear")).is_true()


func test_restore_and_help_during_a_fight_clear_the_target() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var encounter: Encounter = _prepare(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var focus: LockOn = player.get_node("LockOn") as LockOn
	focus.press()
	assert_object(focus.target).is_not_null()
	encounter.dialogue.reset()
	await physics_ticks(runner, 2)
	assert_object(focus.target).is_null()
	assert_int(encounter.get_child_count()).is_zero()
	_start(encounter.dialogue)
	focus.press()
	assert_object(focus.target).is_not_null()
	_talk(encounter.dialogue, 1)
	await physics_ticks(runner, 2)
	assert_object(focus.target).is_null()
	assert_int(encounter.get_child_count()).is_zero()
	assert_bool(encounter.dialogue.is_set(&"home_net_help")).is_true()
	assert_bool(encounter.dialogue.is_set(&"home_net_clear")).is_true()


func test_focus_dodge_and_cut_free_the_crab_safely_with_a_full_toolbar() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var encounter: Encounter = _prepare(player)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var spirit: Node3D = player.get_node("LanternSpirit") as Node3D
	spirit.hide()
	for index: int in Toolbar.SLOT_COUNT:
		player.toolbar.set_tool(index, null)
		player.toolbar.add(ItemInstance.new(TOMATO))
	var items: Array[ItemInstance] = player.toolbar.get_items().duplicate()
	var health: int = duellist_of(player).hearts.halves
	var focus: LockOn = player.get_node("LockOn") as LockOn
	focus.press()
	var crab: Crab = focus.target as Crab
	assert_object(crab).is_not_null()
	await physics_ticks(runner, 130)
	assert_int(duellist_of(player).hearts.halves).is_equal(health)
	assert_bool(crab.cycle.is_open()).is_true()
	assert_bool(crab.take_strike()).is_false()
	_press(crab, &"interact")
	assert_bool(player.is_dodging()).is_true()
	await physics_ticks(runner, 45)
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	await physics_ticks(runner, 3)
	_press(crab, &"use_tool")
	await physics_ticks(runner, 24)
	assert_bool(encounter.dialogue.is_set(&"home_net_clear")).is_true()
	assert_dict((player.get_node("InteractionDetector") as InteractionDetector3D).duel_prompts).is_empty()
	assert_bool(encounter.dialogue.is_set(&"home_net_help")).is_false()
	assert_int(encounter.get_child_count()).is_zero()
	assert_object(focus.target).is_null()
	assert_bool(spirit.visible).is_false()
	assert_array(player.toolbar.get_items()).is_equal(items)


func _prepare(player: Player3D) -> Encounter:
	var encounter: Encounter = SCENE.instantiate() as Encounter
	encounter.player = player
	encounter.position = Vector3(0, 0, -1.4)
	encounter.dialogue = DialogueState.new()
	_start(encounter.dialogue)
	player.get_parent().add_child(encounter)
	return encounter


func _start(state: DialogueState) -> void:
	state.set_flag(&"home_first_watch")
	state.set_flag(&"home_watch_agreed")
	_talk(state, 0)


func _press(crab: Crab, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	crab._input(event)


func _talk(state: DialogueState, choice: int) -> void:
	var talk: DialogueRunner = DialogueRunner.new()
	talk.start(DialogueLibrary.find(&"kit"), state)
	for step: int in 20:
		if not talk.is_active():
			return
		if talk.is_choosing():
			talk.choose(choice)
		else:
			talk.advance()
	fail("Kit's conversation did not end")
