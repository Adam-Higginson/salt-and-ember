extends GameTestSuite
## Tests for quests as data (#327): what [method Quest.problems] reports, and
## the actions' own checks.

const REMARKS: StringName = &"home_errand"


func _stage(id: StringName, done_when: String = "", nudge: StringName = &"",
		hint: StringName = &"") -> QuestStage:
	var stage: QuestStage = QuestStage.new()
	stage.id = id
	stage.done_when = done_when
	stage.nudge = nudge
	stage.hint_target = hint
	return stage


func _quest(stages: Array[QuestStage]) -> Quest:
	var quest: Quest = Quest.new()
	quest.id = &"errand"
	quest.remarks = REMARKS
	quest.stages = stages
	return quest


func _registry() -> StoryRegistry:
	return StoryRegistry.load_default()


func _found(quest: Quest, text: String) -> bool:
	for line: String in quest.problems(_registry()):
		if line.contains(text):
			return true
	return false


func test_a_good_quest_has_no_problems() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish", &"nudge_fish", &"fisherman"),
			_stage(&"boat")])
	assert_array(quest.problems(_registry())).is_empty()


func test_an_unreadable_condition_is_a_problem() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish or home_herbs")])
	assert_bool(_found(quest, "can't read")).is_true()


func test_an_unregistered_flag_is_a_problem_with_a_suggestion() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fsh")])
	assert_bool(_found(quest, "home_fish")).is_true()


func test_quest_progress_flags_are_registered() -> void:
	var quest: Quest = _quest([_stage(&"fish", "quest.other.done")])
	assert_array(quest.problems(_registry())).is_empty()


func test_an_unknown_person_target_is_a_problem_only_when_marks_are_known() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish", &"", &"nobody_here")])
	assert_array(quest.problems(_registry())).is_empty()
	var none: Callable = func(_name: String) -> bool: return false
	assert_int(quest.problems(_registry(), none).size()).is_equal(1)
	var has: Callable = func(name: String) -> bool: return name == "nobody_here"
	assert_array(quest.problems(_registry(), has)).is_empty()


func test_a_nudge_with_no_lines_is_a_problem() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish", &"nudge_nothing")])
	assert_bool(_found(quest, "nudge_nothing")).is_true()


func test_a_lantern_moment_with_no_lines_is_a_problem() -> void:
	var says: LanternSaysAction = LanternSaysAction.new()
	says.moment = &"no_such_moment"
	var quest: Quest = _quest([_stage(&"fish", "home_fish")])
	quest.on_complete = [says]
	assert_bool(_found(quest, "no_such_moment")).is_true()
	says.moment = &"bells"
	assert_array(quest.problems(_registry())).is_empty()


func test_duplicate_and_badly_named_stages_are_problems() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish"), _stage(&"fish", "home_herbs"),
			_stage(&"Bad Name")])
	assert_bool(_found(quest, "two stages have this id")).is_true()
	assert_bool(_found(quest, "lower case")).is_true()


func test_the_id_must_be_the_file_name() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish")])
	quest.take_over_path("res://data/quests/some_other_name.tres")
	assert_bool(_found(quest, "some_other_name")).is_true()


func test_a_remarks_file_that_is_not_listed_is_a_problem() -> void:
	var quest: Quest = _quest([_stage(&"fish", "home_fish")])
	quest.remarks = &"home_wake"
	assert_bool(_found(quest, "REMARK_FILES")).is_true()
	quest.remarks = &"no_such_file"
	assert_bool(_found(quest, "no file")).is_true()


func test_actions_report_their_own_problems() -> void:
	var flag: SetFlagAction = SetFlagAction.new()
	flag.flag = &"home_fsh"
	var give: GiveItemAction = GiveItemAction.new()
	give.item = &"no_such_item"
	var section: PlaySectionAction = PlaySectionAction.new()
	section.cutscene = &"home_wake"
	section.section = &"no_such_section"
	var quest: Quest = _quest([_stage(&"fish", "home_fish")])
	quest.stages[0].on_done = [flag, give, section]
	assert_bool(_found(quest, "home_fish")).is_true()
	assert_bool(_found(quest, "no_such_item")).is_true()
	assert_bool(_found(quest, "no_such_section")).is_true()
	flag.flag = &"home_herbs"
	give.item = &"herring"
	section.section = &""
	assert_array(quest.problems(_registry())).is_empty()


func test_an_empty_done_when_is_never_met() -> void:
	var state: DialogueState = DialogueState.new()
	assert_bool(_stage(&"boat").is_met(state)).is_false()
	state.set_flag(&"home_fish")
	assert_bool(_stage(&"fish", "home_fish").is_met(state)).is_true()


func test_set_flag_action_sets_and_clears() -> void:
	var state: DialogueState = DialogueState.new()
	var context: QuestContext = QuestContext.make(null, state, null)
	var action: SetFlagAction = SetFlagAction.new()
	action.flag = &"home_herbs"
	action.perform(context)
	assert_bool(state.is_set(&"home_herbs")).is_true()
	action.value = 0
	action.perform(context)
	assert_bool(state.is_set(&"home_herbs")).is_false()


func test_the_validator_catches_a_broken_copy_of_a_real_quest() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	var real: Quest = load("res://data/quests/home_errand.tres") as Quest
	# It only ever points at people, so there are no marks to find.
	var marks: Callable = func(_target: String) -> bool: return false
	assert_array(real.problems(registry, marks)).is_empty()
	var broken: Quest = real.duplicate(true) as Quest
	broken.stages[1].done_when = "home_fishh"
	broken.stages[2].hint_target = &"nowhere_at_all"
	broken.stages[3].id = broken.stages[2].id
	broken.stages[3].nudge = &"nudge_missing"
	var text: String = "\n".join(broken.problems(registry, marks))
	assert_str(text).contains("home_fishh")
	assert_str(text).contains("nowhere_at_all")
	assert_str(text).contains("two stages have this id")
	assert_str(text).contains("nudge_missing")
