extends GameTestSuite
## "Press E here" points: when they work, what they do, and that a quest stage
## waiting for each kind of condition is really done by the thing it waits for.

const POINT: PackedScene = preload("res://scenes/story/interaction_point.tscn")


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func _point(done: StringName = &"home_workshop_crate") -> InteractionPoint:
	var point: InteractionPoint = auto_free(POINT.instantiate())
	point.id = &"p1"
	point.prompt = "Look in the crate"
	point.done = done
	return point


# A book holding one quest, started, with one stage waiting for [param done_when].
# Quests in one test keep their progress in the same flags, so each needs its own id.
func _book(done_when: String, id: StringName = &"test_quest") -> QuestBook:
	var stage: QuestStage = QuestStage.new()
	stage.id = &"one"
	stage.done_when = done_when
	var quest: Quest = Quest.new()
	quest.id = id
	quest.stages = [stage]
	var book: QuestBook = QuestBook.new(Game.dialogue, [quest])
	book.tree = null
	book.start(id)
	return book


func test_using_it_sets_its_flags_and_it_works_once() -> void:
	var point: InteractionPoint = _point()
	assert_str(point.prompt_for()).is_equal("Look in the crate")

	assert_bool(point.use_for(null)).is_true()

	assert_bool(Game.dialogue.is_set(&"home_workshop_crate")).is_true()
	assert_bool(Game.dialogue.is_set(&"once.p1")).is_true()
	assert_str(point.prompt_for()).is_empty()
	assert_bool(point.use_for(null)).is_false()


func test_a_repeating_point_can_be_used_again() -> void:
	var point: InteractionPoint = _point()
	point.repeat = true
	assert_bool(point.use_for(null)).is_true()
	assert_bool(point.use_for(null)).is_true()
	# Still remembered as used, for a quest waiting for it.
	assert_bool(Game.dialogue.is_set(&"once.p1")).is_true()


func test_it_waits_for_what_it_requires() -> void:
	var point: InteractionPoint = _point()
	point.requires = &"home_workshop_met"
	assert_bool(point.is_ready_to_use()).is_false()
	Game.dialogue.set_flag(&"home_workshop_met")
	assert_bool(point.is_ready_to_use()).is_true()


func test_a_point_with_nothing_to_do_and_no_id_offers_nothing() -> void:
	var point: InteractionPoint = _point(&"")
	point.id = &""
	assert_bool(point.is_ready_to_use()).is_false()
	assert_str(" ".join(point._get_configuration_warnings())).contains("does nothing")


func test_a_bare_point_can_still_be_used_for_a_quest_to_wait_on() -> void:
	var point: InteractionPoint = _point(&"")
	assert_str(point.prompt_for()).is_equal("Look in the crate")

	assert_bool(point.use_for(null)).is_true()

	assert_bool(Game.dialogue.is_set(&"once.p1")).is_true()
	assert_bool(point.is_ready_to_use()).is_false()
	assert_array(Array(point._get_configuration_warnings())).is_empty()


func test_its_actions_run() -> void:
	var point: InteractionPoint = _point(&"")
	var set_flag: SetFlagAction = SetFlagAction.new()
	set_flag.flag = &"home_workshop_met"
	point.actions = [set_flag]
	assert_bool(point.use_for(null)).is_true()
	assert_bool(Game.dialogue.is_set(&"home_workshop_met")).is_true()


func test_it_plays_its_conversation_and_waits_while_one_is_on() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var conversation: Conversation = Conversation.new()
	player.get_parent().add_child(conversation)
	var point: InteractionPoint = POINT.instantiate()
	point.id = &"p3"
	point.cutscene = &"workshop"
	point.done = &"home_workshop_crate"
	var second: InteractionPoint = POINT.instantiate()
	second.id = &"p4"
	second.done = &"home_workshop_met"
	second.cutscene = &"workshop"
	player.get_parent().add_child(point)
	player.get_parent().add_child(second)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)

	assert_bool(point.use_for(player)).is_true()
	assert_bool(conversation.is_active()).is_true()
	# Nothing of the second one happens: it can be used afterwards.
	assert_bool(second.use_for(player)).is_false()
	assert_bool(Game.dialogue.is_set(&"once.p4")).is_false()
	conversation.stop()

	assert_bool(Game.dialogue.is_set(&"talked.workshop")).is_true()
	assert_bool(second.is_ready_to_use()).is_true()


func test_the_warnings_name_what_leads_nowhere() -> void:
	var point: InteractionPoint = _point(&"home_workshop_nonsense")
	point.cutscene = &"nowhere"
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"nothing_at_all"
	point.actions = [give]
	var said: String = " ".join(point._get_configuration_warnings())
	assert_str(said).contains("nowhere.dlg")
	assert_str(said).contains("home_workshop_nonsense")
	assert_str(said).contains("nothing_at_all")


func test_standing_by_it_interact_uses_it() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var point: InteractionPoint = POINT.instantiate()
	point.id = &"p2"
	point.prompt = "Look in the crate"
	point.done = &"home_workshop_crate"
	point.position = Vector3(0, 0.4, -1.0)
	player.get_parent().add_child(point)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 5)

	var detector: InteractionDetector3D = \
			player.get_node(^"InteractionDetector") as InteractionDetector3D
	assert_str(detector.interact_prompt()).is_equal("Look in the crate")
	assert_bool(detector.try_interact()).is_true()

	assert_bool(Game.dialogue.is_set(&"home_workshop_crate")).is_true()
	await physics_ticks(runner, 3)
	assert_object(detector.focused).is_null()


# ---- each kind of condition, done by the thing it waits for ------------------

func test_a_stage_waiting_for_a_point_is_done_by_using_it() -> void:
	var book: QuestBook = _book("home_workshop_crate")
	assert_bool(book.is_done(&"test_quest")).is_false()
	_point().use_for(null)
	assert_bool(book.is_done(&"test_quest")).is_true()


func test_a_stage_waiting_for_an_area_is_done_by_walking_in() -> void:
	var book: QuestBook = _book("home_workshop_crate")
	var trigger: StoryTrigger = auto_free(StoryTrigger.new())
	trigger.id = &"t9"
	trigger.done = &"home_workshop_crate"
	trigger.play_for(null)
	assert_bool(book.is_done(&"test_quest")).is_true()


func test_a_stage_waiting_for_a_flag_is_done_by_setting_it() -> void:
	var book: QuestBook = _book("home_workshop_met")
	Game.dialogue.set_flag(&"home_workshop_met")
	assert_bool(book.is_done(&"test_quest")).is_true()


func test_a_stage_waiting_for_a_talk_or_a_part_is_done_when_it_ends() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var conversation: Conversation = Conversation.new()
	player.get_parent().add_child(conversation)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var script: String = "~ start\ntwin: Hello.\n-> more\n~ more\ntwin: Again."
	var talk: QuestBook = _book("talked.workshop_test", &"talk_quest")
	var part: QuestBook = _book("talked.workshop_test.more", &"part_quest")
	var unheard: QuestBook = _book("talked.workshop_test.other", &"other_quest")

	assert_bool(conversation.begin_tree(
			DialogueScript.parse(script, &"workshop_test"), player, null)).is_true()
	conversation.stop()

	assert_bool(talk.is_done(&"talk_quest")).is_true()
	# Stopped at the first line: the second part wasn't heard.
	assert_bool(part.is_done(&"part_quest")).is_false()

	assert_bool(conversation.begin_tree(
			DialogueScript.parse(script, &"workshop_test"), player, null, &"more")).is_true()
	conversation.stop()

	assert_bool(part.is_done(&"part_quest")).is_true()
	assert_bool(unheard.is_done(&"other_quest")).is_false()


func test_an_item_held_before_the_facts_arrive_still_counts() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	player.toolbar.add(ItemInstance.new(load("res://data/items/herbs.tres") as Item))
	var stage: QuestStage = QuestStage.new()
	stage.id = &"one"
	stage.done_when = "holds.herbs"
	var quest: Quest = Quest.new()
	quest.id = &"held_quest"
	quest.stages = [stage]
	var game_quests: Array[Quest] = Game.quests.all()
	game_quests.append(quest)
	Game.quests.start(&"held_quest")

	var facts: DialogueFacts = DialogueFacts.new()
	player.get_parent().add_child(facts)
	await physics_ticks(runner, 3)
	var done: bool = Game.quests.is_done(&"held_quest")
	game_quests.erase(quest)

	assert_bool(done).is_true()


func test_a_stage_waiting_for_an_item_is_done_as_it_is_picked_up() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var facts: DialogueFacts = DialogueFacts.new()
	player.get_parent().add_child(facts)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 3)
	var stage: QuestStage = QuestStage.new()
	stage.id = &"one"
	stage.done_when = "holds.herbs"
	var quest: Quest = Quest.new()
	quest.id = &"test_quest"
	quest.stages = [stage]
	# The game's own book is the one the facts ask to look again.
	var game_quests: Array[Quest] = Game.quests.all()
	game_quests.append(quest)
	Game.quests.start(&"test_quest")
	var done_before: bool = Game.quests.is_done(&"test_quest")

	player.toolbar.add(ItemInstance.new(load("res://data/items/herbs.tres") as Item))
	var done_after: bool = Game.quests.is_done(&"test_quest")
	game_quests.erase(quest)

	assert_bool(done_before).is_false()
	assert_bool(done_after).is_true()
