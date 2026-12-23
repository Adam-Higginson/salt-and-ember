extends GameTestSuite
## What the slip says on the home island, and when it counts as done.

const HomeObjective = preload("res://scripts/intro/home_objective.gd")
const Shopping = preload("res://scripts/intro/shopping.gd")

var _state: DialogueState
var _book: QuestBook


func before_test() -> void:
	_state = DialogueState.new()
	_book = QuestBook.load_default(_state)
	for flag: StringName in [&"home_family_supper", &"home_bees_told", Shopping.HERRING,
			Shopping.SPICE, Shopping.THYME, &"home_thyme_found"]:
		_state.set_flag(flag)


func test_going_to_the_table_first_does_not_tick_off_showing_nell_the_thyme() -> void:
	var asked: QuestNote = _current()
	assert_str(asked.steps[0].words).contains("Show Nell")
	_state.set_flag(&"home_supper_cut")
	assert_bool(_book.is_stage_done(asked.quest, asked.stage)).is_true()
	assert_bool(asked.is_finished(_book, _state, _current())).is_false()


func test_showing_nell_the_thyme_ticks_it_off() -> void:
	var asked: QuestNote = _current()
	_state.set_flag(&"home_thyme_shown")
	var next: QuestNote = _current()
	assert_bool(asked.is_same(next)).is_false()
	assert_bool(asked.is_finished(_book, _state, next)).is_true()
	# Now it's the stage's own job, which the stage says is done.
	_state.set_flag(&"home_supper_cut")
	assert_bool(next.is_finished(_book, _state, _current())).is_true()


func _current() -> QuestNote:
	return HomeObjective.note(_book.find(&"home_family"),
			_book.current_stage(&"home_family"), _state)
