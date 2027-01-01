extends GameTestSuite
## The slip at the side of the screen that says what to do next: what's done is
## ticked where you can see it before the next thing takes its place.

const A_LONG_TIME: float = 60.0

var _slip: ObjectiveSlip


func before_test() -> void:
	_slip = ObjectiveSlip.new()
	auto_free(_slip)
	add_child(_slip)


func after_test() -> void:
	GameSettings.restore_defaults()
	get_tree().paused = false


func test_it_stays_while_you_explore_and_steps_aside_when_you_are_not_free() -> void:
	_slip.step(true, 0.1)
	assert_bool(_slip.visible).is_false()
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_run(A_LONG_TIME)
	assert_bool(_slip.visible).is_true()
	_slip.step(false, 0.1)
	assert_bool(_slip.visible).is_false()


func test_a_finished_note_is_ticked_before_the_next_even_after_a_long_talk() -> void:
	var first: QuestNote = _note(&"one", ["Find Clem."])
	_slip.show_note(first)
	_run(A_LONG_TIME)
	_slip.show_note(_note(&"two", ["Go home."]), true)
	# Handed over in a conversation: its time doesn't run where you can't see it.
	_slip.step(false, A_LONG_TIME)
	assert_object(_slip.note).is_same(first)
	assert_bool(first.steps[0].done).is_true()
	_run(ObjectiveSlip.TICK_SECONDS + ObjectiveSlip.HOLD_SECONDS * 0.5)
	assert_object(_slip.note).is_same(first)
	_run(A_LONG_TIME)
	assert_str(_slip.note.steps[0].words).is_equal("Go home.")
	assert_bool(_slip.note.steps[0].done).is_false()


func test_two_changes_at_once_end_on_the_latest() -> void:
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_run(A_LONG_TIME)
	_slip.show_note(_note(&"two", ["Go home."]), true)
	_slip.show_note(_note(&"three", ["Go to bed."]), true)
	_run(A_LONG_TIME)
	assert_str(String(_slip.note.stage)).is_equal("three")


func test_the_last_note_goes_when_nothing_is_left() -> void:
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_run(A_LONG_TIME)
	_slip.show_note(null, true)
	_run(A_LONG_TIME)
	assert_bool(_slip.visible).is_false()


func test_a_list_is_ticked_where_it_is() -> void:
	_slip.show_note(_note(&"one", ["Fish", "Spice"]))
	_run(A_LONG_TIME)
	var ticked: QuestNote = _note(&"one", ["Fish", "Spice"])
	ticked.steps[1].done = true
	_slip.show_note(ticked, true)
	assert_float(_slip._ticks[1]).is_equal(0.0)
	_run(A_LONG_TIME)
	assert_object(_slip.note).is_same(ticked)
	assert_array(_slip._ticks).is_equal([0.0, 1.0])


func test_a_loaded_voyage_and_a_note_never_seen_are_not_ticked_off() -> void:
	var unseen: QuestNote = _note(&"one", ["Find Clem."])
	_slip.show_note(unseen)
	_slip.show_note(_note(&"two", ["Go home."]), true)
	assert_bool(unseen.steps[0].done).is_false()
	assert_str(String(_slip.note.stage)).is_equal("two")
	_run(A_LONG_TIME)
	_slip.show_note(_note(&"three", ["Go to bed."]), true, true)
	assert_str(String(_slip.note.stage)).is_equal("three")


func test_it_fades_out_once_read_and_comes_up_again_for_a_tick() -> void:
	_slip.show_note(_note(&"one", ["Fish", "Spice"]))
	_slip.step(true, 0.1)
	assert_float(_slip.modulate.a).is_equal(1.0)
	for i: int in 200:
		_slip.step(true, 0.05)
	assert_float(_slip.modulate.a).is_equal(0.0)
	var ticked: QuestNote = _note(&"one", ["Fish", "Spice"])
	ticked.steps[0].done = true
	_slip.show_note(ticked)
	_run(0.3)
	assert_float(_slip.modulate.a).is_equal(1.0)
	for i: int in 200:
		_slip.step(true, 0.05)
	assert_float(_slip.modulate.a).is_equal(0.0)
	# New words on a line are news too.
	var reworded: QuestNote = _note(&"one", ["Fish", "Spice from Jo"])
	reworded.steps[0].done = true
	_slip.show_note(reworded)
	_run(0.3)
	assert_float(_slip.modulate.a).is_equal(1.0)


func test_being_reminded_brings_it_back() -> void:
	_slip.show_note(_note(&"one", ["Fish"]))
	_run(A_LONG_TIME)
	assert_float(_slip.modulate.a).is_equal(0.0)
	_slip.remind()
	_run(0.3)
	assert_float(_slip.modulate.a).is_equal(1.0)


func test_it_only_goes_faint_when_the_hud_stays_up() -> void:
	_slip.stays = true
	_slip.show_note(_note(&"one", ["Fish"]))
	_run(A_LONG_TIME)
	assert_float(_slip.modulate.a).is_equal_approx(ObjectiveSlip.FAINT, 0.001)
	_slip.stays = false
	GameSettings.toggle_hud_fades()
	_run(0.3)
	assert_float(_slip.modulate.a).is_equal_approx(ObjectiveSlip.FAINT, 0.001)


func test_pausing_puts_it_away() -> void:
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_run(A_LONG_TIME)
	get_tree().paused = true
	assert_bool(_slip.visible).is_false()
	get_tree().paused = false
	_slip.step(true, 0.1)
	assert_bool(_slip.visible).is_true()


func test_the_same_note_again_does_not_restart_the_slide() -> void:
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_slip.step(true, ObjectiveSlip.SLIDE_SECONDS * 0.5)
	var part_way: float = _slip._in
	assert_float(part_way).is_greater(0.0)
	_slip.show_note(_note(&"one", ["Find Clem."]))
	assert_float(_slip._in).is_equal(part_way)


func test_a_changing_bearing_does_not_restart_the_slide() -> void:
	const Notes := preload("res://scripts/first_voyage/field_notes.gd")
	_slip.show_note(Notes.Course.new(&"trip", &"rowing", "Trip", [QuestNote.Step.new("Pier 15 m")]))
	_slip.step(true, ObjectiveSlip.SLIDE_SECONDS * 0.5)
	var part_way := _slip._in
	_slip.show_note(Notes.Course.new(&"trip", &"rowing", "Trip", [QuestNote.Step.new("Pier 14 m")]))
	assert_float(_slip._in).is_equal(part_way)
	assert_str(_slip.note.steps[0].words).is_equal("Pier 14 m")


func test_the_steady_hud_does_not_slide_but_still_shows_what_was_done() -> void:
	GameSettings.steady_hud = true
	_slip.show_note(_note(&"one", ["Find Clem."]))
	_slip.step(true, 0.01)
	assert_float(_slip._in).is_equal(1.0)
	_slip.show_note(_note(&"two", ["Go home."]), true)
	_slip.step(true, 0.01)
	assert_str(String(_slip.note.stage)).is_equal("one")
	assert_float(_slip._ticks[0]).is_equal(1.0)


func test_every_objective_fits_between_the_prompt_and_the_toolbar() -> void:
	for quest: Quest in Game.quests.all():
		for stage: QuestStage in quest.stages:
			var shown: QuestNote = QuestNote.new(quest.id, stage.id, quest.title,
					[QuestNote.Step.new(stage.objective)] as Array[QuestNote.Step])
			assert_float(ObjectiveSlip.TOP + ObjectiveSlip.height_for(shown)) \
					.override_failure_message("%s.%s is too long for the slip" % [quest.id, stage.id]) \
					.is_less(240.0)


func _run(seconds: float) -> void:
	for i: int in ceili(minf(seconds, 10.0) / 0.05):
		_slip.step(true, 0.05)


func _note(stage: StringName, things: Array[String]) -> QuestNote:
	var steps: Array[QuestNote.Step] = []
	for thing: String in things:
		steps.append(QuestNote.Step.new(thing))
	return QuestNote.new(&"quest", stage, "A quest", steps)
