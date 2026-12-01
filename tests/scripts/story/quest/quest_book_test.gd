extends GameTestSuite
## Tests for the quest book (#327): when quests start, how stages are done in
## any order, forward-only progress, and that jumps run nothing.


## Writes its name in [member log] when it runs.
class NoteAction extends QuestAction:
	var log: Array[String] = []
	var label: String = ""

	func perform(_context: QuestContext) -> void:
		log.append(label)

	func describe() -> String:
		return label


var _state: DialogueState
var _book: QuestBook
var _log: Array[String]


func before_test() -> void:
	_state = DialogueState.new()
	_log = []


func _note(label: String) -> NoteAction:
	var action: NoteAction = NoteAction.new()
	action.label = label
	action.log = _log
	return action


func _stage(id: StringName, done_when: String, label: String = "") -> QuestStage:
	var stage: QuestStage = QuestStage.new()
	stage.id = id
	stage.done_when = done_when
	if label != "":
		stage.on_done = [_note(label)]
	return stage


# fish, herbs, chain, then (never) boat: like the home errand.
func _errand(priority: int = 0, id: StringName = &"errand") -> Quest:
	var quest: Quest = Quest.new()
	quest.id = id
	quest.priority = priority
	quest.stages = [_stage(&"fish", "got_fish", "fish"), _stage(&"herbs", "got_herbs", "herbs"),
			_stage(&"chain", "got_chain", "chain"), _stage(&"boat", "")]
	quest.on_complete = [_note("complete")]
	return quest


func _book_of(quests: Array[Quest]) -> QuestBook:
	_book = QuestBook.new(_state, quests)
	return _book


func _stage_of(id: StringName = &"errand") -> StringName:
	var stage: QuestStage = _book.current_stage(id)
	return stage.id if stage != null else &""


func test_a_quest_does_nothing_until_started() -> void:
	_book_of([_errand()])
	_state.set_flag(&"got_fish")
	assert_bool(_book.is_active(&"errand")).is_false()
	assert_array(_log).is_empty()
	assert_bool(_state.is_set(&"quest.errand.fish")).is_false()


func test_start_sets_the_started_flag_and_the_first_stage_is_current() -> void:
	_book_of([_errand()])
	assert_bool(_book.start(&"errand")).is_true()
	assert_bool(_state.is_set(&"quest.errand.started")).is_true()
	assert_bool(_book.is_active(&"errand")).is_true()
	assert_str(String(_stage_of())).is_equal("fish")
	assert_bool(_book.start(&"nothing")).is_false()


func test_setting_the_started_flag_by_hand_starts_it() -> void:
	_book_of([_errand()])
	_state.set_flag(&"quest.errand.started")
	assert_bool(_book.is_active(&"errand")).is_true()


func test_starts_when_starts_it_by_itself() -> void:
	var quest: Quest = _errand()
	quest.starts_when = "begin and not stop"
	_book_of([quest])
	_state.set_flag(&"begin")
	assert_bool(_book.is_active(&"errand")).is_true()


func test_a_stage_is_done_when_its_condition_holds_and_its_actions_run_once() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	assert_array(_log).contains_exactly(["fish"])
	assert_bool(_state.is_set(&"quest.errand.fish")).is_true()
	assert_str(String(_stage_of())).is_equal("herbs")
	_state.set_flag(&"got_fish", 2)
	_state.clear(&"got_fish")
	_state.set_flag(&"got_fish")
	assert_array(_log).contains_exactly(["fish"])


func test_stages_done_out_of_order_run_their_actions_then_and_current_is_first_not_done() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.set_flag(&"got_herbs")
	assert_array(_log).contains_exactly(["herbs"])
	assert_str(String(_stage_of())).is_equal("fish")
	assert_int(_book.done_count(&"errand")).is_equal(1)
	_state.set_flag(&"got_fish")
	assert_array(_log).contains_exactly(["herbs", "fish"])
	assert_str(String(_stage_of())).is_equal("chain")
	assert_int(_book.done_count(&"errand")).is_equal(2)


func test_a_done_stage_stays_done_when_its_flags_are_cleared() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	_state.clear(&"got_fish")
	assert_bool(_state.is_set(&"quest.errand.fish")).is_true()
	assert_str(String(_stage_of())).is_equal("herbs")


func test_stages_already_true_when_it_starts_are_done_at_once_in_order() -> void:
	_book_of([_errand()])
	_state.set_flag(&"got_herbs")
	_state.set_flag(&"got_fish")
	assert_array(_log).is_empty()
	_book.start(&"errand")
	assert_array(_log).contains_exactly(["fish", "herbs"])
	assert_str(String(_stage_of())).is_equal("chain")


func test_finishing_runs_on_complete_once_and_a_stage_with_no_condition_ends_the_walk() -> void:
	var quest: Quest = _errand()
	quest.stages.remove_at(3)
	_book_of([quest])
	var done: Array[bool] = [false]
	_book.finished.connect(func(_quest: Quest) -> void: done[0] = true)
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	_state.set_flag(&"got_herbs")
	assert_bool(_book.is_done(&"errand")).is_false()
	_state.set_flag(&"got_chain")
	assert_bool(_book.is_done(&"errand")).is_true()
	assert_bool(done[0]).is_true()
	assert_array(_log).contains_exactly(["fish", "herbs", "chain", "complete"])
	assert_bool(_book.is_active(&"errand")).is_false()
	assert_object(_book.current_stage(&"errand")).is_null()
	_state.clear(&"quest.errand.done")
	_state.set_flag(&"got_fish", 2)
	assert_array(_log).contains_exactly(["fish", "herbs", "chain", "complete", "complete"])


func test_the_quest_with_a_never_done_stage_does_not_finish() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	for flag: StringName in [&"got_fish", &"got_herbs", &"got_chain"]:
		_state.set_flag(flag)
	assert_bool(_book.is_done(&"errand")).is_false()
	assert_str(String(_stage_of())).is_equal("boat")


func test_signals_say_what_moved() -> void:
	_book_of([_errand()])
	var seen: Array[String] = []
	_book.started.connect(func(_quest: Quest) -> void: seen.append("started"))
	_book.stage_done.connect(func(_quest: Quest, stage: QuestStage) -> void:
			seen.append("done %s" % stage.id))
	_book.stage_changed.connect(func(_quest: Quest, stage: QuestStage) -> void:
			seen.append("now %s" % stage.id))
	_book.progressed.connect(func(_quest: Quest, count: int) -> void:
			seen.append("count %d" % count))
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	assert_array(seen).contains_exactly(["started", "now fish", "done fish", "now herbs",
			"count 1"])


func test_an_action_that_sets_a_flag_can_finish_another_stage() -> void:
	var quest: Quest = _errand()
	var set_herbs: SetFlagAction = SetFlagAction.new()
	set_herbs.flag = &"got_herbs"
	quest.stages[0].on_done = [set_herbs]
	_book_of([quest])
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	assert_bool(_state.is_set(&"quest.errand.herbs")).is_true()
	assert_array(_log).contains_exactly(["herbs"])


func test_one_quests_reward_can_start_another() -> void:
	var first: Quest = _errand()
	first.stages.remove_at(3)
	var start_second: SetFlagAction = SetFlagAction.new()
	start_second.flag = &"quest.second.started"
	first.on_complete = [start_second]
	var second: Quest = _errand(0, &"second")
	_book_of([first, second])
	_book.start(&"errand")
	for flag: StringName in [&"got_fish", &"got_herbs", &"got_chain"]:
		_state.set_flag(flag)
	assert_bool(_book.is_active(&"second")).is_true()


func test_rewards_that_set_each_others_conditions_settle() -> void:
	# A's stage sets x, which is B's condition; B's stage clears go, which A's
	# stage "not x" is waiting for: a loop. It must stop, not hang.
	var a: Quest = Quest.new()
	a.id = &"a"
	var a_stage: QuestStage = QuestStage.new()
	a_stage.id = &"one"
	a_stage.done_when = "go"
	var set_x: SetFlagAction = SetFlagAction.new()
	set_x.flag = &"x"
	a_stage.on_done = [set_x]
	a.stages = [a_stage]
	var b: Quest = Quest.new()
	b.id = &"b"
	var b_stage: QuestStage = QuestStage.new()
	b_stage.id = &"one"
	b_stage.done_when = "x"
	var clear_go: SetFlagAction = SetFlagAction.new()
	clear_go.flag = &"go"
	clear_go.value = 0
	b_stage.on_done = [clear_go]
	b.stages = [b_stage]
	_book_of([a, b])
	_book.start(&"a")
	_book.start(&"b")
	_state.set_flag(&"go")
	# Stages never go back, so this settles at once rather than looping.
	assert_bool(_book.is_done(&"a")).is_true()
	assert_bool(_book.is_done(&"b")).is_true()


func test_the_lantern_follows_the_highest_priority_then_the_latest_started() -> void:
	var low: Quest = _errand(1, &"low")
	var high: Quest = _errand(5, &"high")
	var other: Quest = _errand(5, &"other")
	for quest: Quest in [low, high, other]:
		quest.stages[0].hint_target = &"here"
	_book_of([low, high, other])
	var resolves: Callable = func(target: StringName) -> bool: return target == &"here"
	assert_object(_book.lead_quest(resolves)).is_null()
	_book.start(&"low")
	assert_str(String(_book.lead_quest(resolves).id)).is_equal("low")
	_book.start(&"high")
	assert_str(String(_book.lead_quest(resolves).id)).is_equal("high")
	_book.start(&"other")
	assert_str(String(_book.lead_quest(resolves).id)).is_equal("other")
	var nowhere: Callable = func(_target: StringName) -> bool: return false
	assert_object(_book.lead_quest(nowhere)).is_null()


func test_flags_changed_in_bulk_run_no_actions() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.reset()
	_book.quietly(func() -> void:
		_state.set_flag(&"quest.errand.started")
		_state.set_flag(&"got_fish")
		_state.set_flag(&"got_herbs"))
	assert_array(_log).is_empty()
	assert_bool(_state.is_set(&"quest.errand.fish")).is_true()
	assert_bool(_state.is_set(&"quest.errand.herbs")).is_true()
	assert_str(String(_stage_of())).is_equal("chain")
	_state.set_flag(&"got_chain")
	assert_array(_log).contains_exactly(["chain"])


func test_a_beat_preset_is_a_jump() -> void:
	_book_of([_errand()])
	var preset: BeatPreset = BeatPreset.new()
	preset.flags = {&"quest.errand.started": 1, &"got_fish": 1}
	var stand_in: Node = auto_free(Node.new())
	BeatStarter.prepare(preset, stand_in, _state, _book)
	assert_array(_log).is_empty()
	assert_str(String(_stage_of())).is_equal("herbs")


func test_restoring_a_save_runs_nothing_and_a_second_restore_neither() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	var saved: Dictionary = _state.to_dict()
	_log.clear()
	var fresh_state: DialogueState = DialogueState.new()
	var other: QuestBook = QuestBook.new(fresh_state, [_errand()])
	fresh_state.restore(saved)
	assert_array(_log).is_empty()
	assert_str(String(other.current_stage(&"errand").id)).is_equal("herbs")
	fresh_state.restore(saved)
	assert_array(_log).is_empty()
	fresh_state.set_flag(&"got_herbs")
	assert_array(_log).contains_exactly(["herbs"])


func test_a_save_taken_before_the_flags_agree_is_brought_into_line_quietly() -> void:
	_book_of([_errand()])
	_state.restore({"quest.errand.started": 1, "got_fish": 1, "got_herbs": 1})
	assert_array(_log).is_empty()
	assert_int(_book.done_count(&"errand")).is_equal(2)


func test_reset_forgets_the_quest_and_it_can_start_again() -> void:
	_book_of([_errand()])
	_book.start(&"errand")
	_state.set_flag(&"got_fish")
	_state.reset()
	assert_bool(_book.is_started(&"errand")).is_false()
	_book.start(&"errand")
	assert_array(_log).contains_exactly(["fish"])
	_state.set_flag(&"got_fish")
	assert_array(_log).contains_exactly(["fish", "fish"])


func test_set_stage_jumps_forward_and_back_without_actions() -> void:
	_book_of([_errand()])
	assert_str(_book.set_stage(&"errand", &"chain")).is_empty()
	assert_array(_log).is_empty()
	assert_str(String(_stage_of())).is_equal("chain")
	assert_bool(_state.is_set(&"got_fish")).is_true()
	assert_str(_book.set_stage(&"errand", &"herbs")).is_empty()
	assert_str(String(_stage_of())).is_equal("herbs")
	assert_bool(_state.is_set(&"quest.errand.chain")).is_false()
	assert_bool(_state.is_set(&"got_herbs")).is_false()
	assert_array(_log).is_empty()
	assert_str(_book.set_stage(&"errand", &"nope")).contains("no stage")
	assert_str(_book.set_stage(&"nope", &"fish")).contains("no quest")


func test_conditions_can_be_made_true_and_false() -> void:
	var state: DialogueState = DialogueState.new()
	assert_bool(DialogueCondition.satisfy("a and not b and n >= 3 and m == 2", state)).is_true()
	assert_bool(DialogueCondition.holds("a and not b and n >= 3 and m == 2", state)).is_true()
	assert_bool(DialogueCondition.unsatisfy("a and not b", state)).is_true()
	assert_bool(DialogueCondition.holds("a and not b", state)).is_false()
	state.set_fact(&"night", func() -> int: return 1)
	assert_bool(DialogueCondition.satisfy("not night", state)).is_false()
