extends GameTestSuite
## Plays every quest saved in data/quests from its start to its end (#327): it
## starts, and satisfying each stage's condition in turn moves it on. A new quest
## file that can't be finished (a condition on something no flag can set, a typo
## in a flag) fails here, with its name.


func test_every_quest_file_is_valid() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	var quests: Array[Quest] = QuestBook.load_all()
	assert_array(quests).is_not_empty()
	for quest: Quest in quests:
		var problems: PackedStringArray = quest.problems(registry)
		assert_array(problems).override_failure_message(
				"quest %s: %s" % [quest.id, "; ".join(problems)]).is_empty()


func test_every_quest_can_be_played_through() -> void:
	for quest: Quest in QuestBook.load_all():
		var state: DialogueState = DialogueState.new()
		var book: QuestBook = QuestBook.new(state, [quest])
		# No scene: an action that needs a player says so and carries on.
		book.tree = null
		var finished: Array[bool] = [false]
		book.finished.connect(func(_done: Quest) -> void: finished[0] = true)
		if not quest.starts_when.is_empty():
			assert_bool(DialogueCondition.satisfy(quest.starts_when, state)).is_true()
		else:
			book.start(quest.id)
		assert_bool(book.is_active(quest.id)).override_failure_message(
				"quest %s did not start" % quest.id).is_true()
		var walked: int = 0
		for stage: QuestStage in quest.stages:
			assert_str(String(book.current_stage(quest.id).id)).override_failure_message(
					"quest %s should be at stage %s" % [quest.id, stage.id]).is_equal(
					String(stage.id))
			if stage.done_when.strip_edges().is_empty():
				# Never done by itself: this is where the walk ends.
				assert_bool(finished[0]).is_false()
				break
			assert_bool(DialogueCondition.satisfy(stage.done_when, state)) \
					.override_failure_message("quest %s stage %s: can't make '%s' true"
					% [quest.id, stage.id, stage.done_when]).is_true()
			walked += 1
			assert_bool(book.is_stage_done(quest.id, stage.id)).is_true()
		if walked == quest.stages.size():
			assert_bool(finished[0]).override_failure_message(
					"quest %s never finished" % quest.id).is_true()
