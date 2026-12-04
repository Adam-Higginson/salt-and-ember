extends GameTestSuite
## What the editor says for a condition, an action and a problem.


func _names() -> WorkspaceQuestWords.Names:
	var names: WorkspaceQuestWords.Names = WorkspaceQuestWords.Names.new()
	names.talkers["workshop"] = "Your twin"
	names.items["herbs"] = "Herbs"
	names.set_by["home_workshop_crate"] = "Used “Look in the crate”"
	names.quests["oil"] = "Lantern oil"
	return names


func test_conditions_read_as_sentences_without_ids() -> void:
	var names: WorkspaceQuestWords.Names = _names()
	assert_str(WorkspaceQuestWords.condition("talked.workshop and holds.herbs", names)) \
			.is_equal("Talked to Your twin, and holding Herbs")
	assert_str(WorkspaceQuestWords.condition("talked.workshop.again", names)) \
			.is_equal("Heard “Again” in Workshop")
	assert_str(WorkspaceQuestWords.condition("home_workshop_crate", names)) \
			.is_equal("Used “Look in the crate”")
	assert_str(WorkspaceQuestWords.condition("quest.oil.done and talked.heron", names)) \
			.is_equal("Finished the quest Lantern oil, and finished the conversation Heron")
	assert_str(WorkspaceQuestWords.condition("not night", names)).is_equal("Not yet: Flag Night")
	assert_str(WorkspaceQuestWords.condition("", names)) \
			.is_equal("Nothing: the story moves it on")


func test_actions_read_as_what_they_do() -> void:
	var names: WorkspaceQuestWords.Names = _names()
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"herbs"
	give.count = 3
	assert_str(WorkspaceQuestWords.action(give, names)).is_equal("Give 3 × Herbs")
	var cleared: SetFlagAction = SetFlagAction.new()
	cleared.flag = &"home_fish"
	cleared.value = 0
	assert_str(WorkspaceQuestWords.action(cleared, names)).is_equal("Clear the flag Home fish")
	var play: PlaySectionAction = PlaySectionAction.new()
	play.cutscene = &"workshop"
	play.section = &"again"
	assert_str(WorkspaceQuestWords.action(play, names)).is_equal("Play Workshop › Again")
	var says: LanternSaysAction = LanternSaysAction.new()
	says.moment = &"nudge_oil"
	assert_str(WorkspaceQuestWords.action(says, names)).is_equal("The lantern says “Nudge oil”")


func test_problems_name_the_stage_and_never_a_path() -> void:
	var quest: Quest = Quest.new()
	quest.id = &"oil"
	var stage: QuestStage = QuestStage.new()
	stage.id = &"ask_your_twin"
	stage.title = "Ask your twin"
	quest.stages = [stage]
	var registry: StoryRegistry = StoryRegistry.parse("flag home_fish Caught.")
	stage.done_when = "home_fsh"
	var said: PackedStringArray = PackedStringArray()
	for message: String in quest.problems(registry):
		said.append(WorkspaceQuestWords.problem(message, quest))
	assert_str("\n".join(said)).contains(
			"Stage Ask your twin, complete when: there is no flag called “home_fsh”. " \
			+ "Did you mean “home_fish”?")
	assert_str("\n".join(said)).not_contains("res://")


func test_an_empty_quest_says_it_has_no_stages() -> void:
	assert_str(WorkspaceQuestWords.problem("it has no stages", Quest.new())) \
			.is_equal("This quest has no stages yet.")


func test_a_quest_condition_naming_a_missing_item_or_part_is_a_problem() -> void:
	var quest: Quest = Quest.new()
	quest.id = &"oil"
	var stage: QuestStage = QuestStage.new()
	stage.id = &"one"
	stage.done_when = "holds.lantern_oil and talked.workshop.nowhere"
	quest.stages = [stage]
	var registry: StoryRegistry = StoryRegistry.load_default()
	var said: String = "\n".join(quest.problems(registry))
	assert_str(said).contains("there's no item called 'lantern_oil'")
	assert_str(said).contains("workshop.dlg has no section 'nowhere'")
	stage.done_when = "holds.herbs and talked.workshop.again and talked.workshop"
	assert_array(quest.problems(registry)).is_empty()
