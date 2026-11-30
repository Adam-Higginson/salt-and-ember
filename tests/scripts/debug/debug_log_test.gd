extends GameTestSuite
## Tests for the debug event log and the hub that feeds it (#325).


func test_lines_carry_a_time_and_a_kind() -> void:
	var log: DebugLog = DebugLog.new()
	log.add("flag", "home_asked = 1")
	assert_int(log.lines.size()).is_equal(1)
	assert_str(log.lines[0]).contains("home_asked = 1")
	assert_bool(log.has("flag", "home_asked")).is_true()
	assert_bool(log.has("cue", "home_asked")).is_false()


func test_it_keeps_only_the_last_entries() -> void:
	var log: DebugLog = DebugLog.new()
	for number: int in DebugLog.LIMIT + 20:
		log.add("flag", "n%d" % number)
	assert_int(log.lines.size()).is_equal(DebugLog.LIMIT)
	assert_str(log.tail(1)[0]).contains("n%d" % (DebugLog.LIMIT + 19))


func test_the_hub_logs_a_flag_changing() -> void:
	var hub: DebugHub = _hub()
	Game.dialogue.set_flag(&"home_asked")
	assert_bool(hub.log.has("flag", "home_asked = 1")).is_true()
	Game.dialogue.clear(&"home_asked")


func test_the_hub_logs_a_trigger_firing() -> void:
	var hub: DebugHub = _hub()
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	var conversation: Conversation = new_conversation(player)
	var trigger: StoryTrigger = StoryTrigger.new()
	trigger.name = "DeckTalkTrigger"
	trigger.cutscene = &"home_wake"
	world.add_child(trigger)
	var runner: GdUnitSceneRunner = scene_runner(world)
	assert_bool(trigger.play_for(player)).is_true()
	assert_bool(hub.log.has("trigger", "DeckTalkTrigger fired home_wake")).is_true()
	assert_bool(hub.log.has("talk", "home_wake started")).is_true()
	conversation.stop()
	await physics_ticks(runner, 1)


func _hub() -> DebugHub:
	return (Engine.get_main_loop() as SceneTree).root.get_node("DebugTools") as DebugHub
