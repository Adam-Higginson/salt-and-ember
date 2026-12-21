extends GameTestSuite
## Discoveries are personal, not a sorted list of story milestones.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Watch = preload("res://scripts/intro/first_watch.gd")


func test_read_shrine_spread_survives_a_reload_without_a_second_badge() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_journal")
	Notes.record(state, Notes.PASSAGE, false)
	state.set_flag(&"home_briar_cleared")
	Notes.changed(state, &"home_briar_cleared")
	var first: Book = Watch.island_journal(QuestBook.load_default(state), state)
	var index: int = first.opens_at
	assert_str(first.pages[index].unread_flag).is_equal(Notes.UNREAD[Notes.BRIAR])
	state.clear(first.pages[index].unread_flag)
	var loaded: DialogueState = DialogueState.new()
	loaded.restore(state.to_dict())
	var quests: QuestBook = QuestBook.load_default(loaded)
	Notes.restore(loaded, quests)
	var again: Book = Watch.island_journal(quests, loaded)
	assert_int(again.pages.size()).is_equal(first.pages.size())
	assert_bool(loaded.is_set(Notes.UNREAD[Notes.BRIAR])).is_false()
	for side: int in 2:
		var page: BookPage = again.pages[index + side]
		assert_object(page.illustration.atlas).is_same(Notes.STUMP)
		assert_str(page.unread_flag).is_equal(Notes.UNREAD[Notes.BRIAR])


func test_the_signal_is_recorded_after_the_flag_and_survives_reloading() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	state.set_flag(&"find_twins_flag")
	Notes.changed(state, &"find_twins_flag")
	assert_bool(state.is_set(Notes.ANSWER)).is_false()
	state.set_flag(&"home_quay_heard")
	Notes.changed(state, &"home_quay_heard")
	assert_int(state.value(Notes.ANSWER)).is_greater(state.value(Notes.FLAG))
	assert_bool(state.is_set(Notes.UNREAD[Notes.ANSWER])).is_true()
	state.clear(Notes.UNREAD[Notes.FLAG])
	var book: Book = Watch.island_journal(quests, state)
	assert_object(book.pages[book.opens_at].illustration.atlas).is_same(Notes.SIGNALS)
	state.clear(Notes.UNREAD[Notes.ANSWER])
	Notes.restore(state, quests)
	assert_bool(state.is_set(Notes.UNREAD[Notes.ANSWER])).is_false()


func test_flag_spread_waits_its_turn_and_stays_read_on_reload() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_journal")
	Notes.record(state, Notes.PASSAGE, false)
	state.set_flag(&"home_briar_cleared")
	Notes.changed(state, &"home_briar_cleared")
	var quests: QuestBook = QuestBook.load_default(state)
	var before: Book = Watch.island_journal(quests, state)
	assert_bool(state.is_set(Notes.FLAG)).is_false()
	state.set_flag(&"find_twins_flag")
	Notes.changed(state, &"find_twins_flag")
	var both: Book = Watch.island_journal(quests, state)
	assert_int(both.pages.size()).is_equal(before.pages.size() + 2)
	assert_str(both.pages[both.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.BRIAR])
	state.clear(Notes.UNREAD[Notes.BRIAR])
	var flag: Book = Watch.island_journal(quests, state)
	assert_str(flag.pages[flag.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.FLAG])
	assert_object(flag.pages[flag.opens_at].illustration.atlas).is_same(Notes.OUR_FLAG)
	state.clear(Notes.UNREAD[Notes.FLAG])
	var loaded: DialogueState = DialogueState.new()
	loaded.restore(state.to_dict())
	Notes.restore(loaded, QuestBook.load_default(loaded))
	assert_bool(Notes.has_unread(loaded)).is_false()


func test_optional_sighting_keeps_its_place_across_revisions_and_saves() -> void:
	for whale_first: bool in [true, false]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		var writer: Callable = func(flag: StringName, value: int) -> void:
			if value > 0:
				Notes.changed(state, flag)
		state.flag_changed.connect(writer)
		state.set_flag(&"home_journal")
		state.clear(Notes.UNREAD[Notes.PASSAGE])
		if whale_first:
			Notes.record(state, Notes.STARBACK)
		quests.start(&"home_sail")
		Notes.record(state, Notes.STARBACK)
		var before: Book = Watch.island_journal(quests, state)
		var first: StringName = Notes.STARBACK if whale_first else Notes.SAILS
		var sails: int = 4 if whale_first else 2
		assert_str(before.pages[before.opens_at].unread_flag).is_equal(Notes.UNREAD[first])
		assert_object(before.pages[sails].illustration.atlas).is_same(Notes.LOOKOUT)
		state.clear(Notes.UNREAD[Notes.SAILS])
		state.clear(Notes.UNREAD[Notes.STARBACK])
		Notes.record(state, Notes.STARBACK)
		assert_bool(Notes.has_unread(state)).is_false()
		state.set_flag(&"find_hideout_spyglass")
		state.flag_changed.disconnect(writer)
		var loaded: DialogueState = DialogueState.new()
		loaded.restore(state.to_dict())
		var after: Book = Watch.island_journal(QuestBook.load_default(loaded), loaded)
		assert_int(after.pages.size()).is_equal(before.pages.size())
		assert_int(after.opens_at).is_equal(sails)
		assert_object(after.pages[sails + 1].illustration.atlas).is_same(Notes.RETURNERS)
		assert_bool(Notes.has_unread(loaded)).is_true()
		loaded.clear(after.pages[sails].unread_flag)
		assert_bool(Notes.has_unread(loaded)).is_false()


func test_restoring_an_old_save_does_not_announce_old_writing() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_journal")
	var book: QuestBook = QuestBook.load_default(state)
	book.start(&"home_sail")
	var pages: Book = Watch.island_journal(book, state)
	assert_object(pages.pages[pages.opens_at].illustration.atlas).is_same(Notes.LOOKOUT)
	assert_bool(Notes.has_unread(state)).is_false()


func test_cottage_notes_follow_progress_in_either_pickup_order() -> void:
	for early: bool in [true, false]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		var writer: Callable = func(flag: StringName, value: int) -> void:
			if value > 0:
				Notes.changed(state, flag)
		state.flag_changed.connect(writer)
		if early:
			state.set_flag(&"home_journal")
		state.set_flag(&"has_cleaning_bag")
		if not early:
			assert_bool(Notes.has_unread(state)).is_false()
			state.set_flag(&"home_clean_kitchen")
			state.set_flag(&"home_clean_door")
			state.set_flag(&"home_island_map")
			state.set_flag(&"home_journal")
		state.clear(Notes.UNREAD[Notes.PASSAGE])
		var pages: Book = Watch.island_journal(quests, state)
		var index: int = pages.opens_at
		var unread: StringName = Notes.UNREAD[Notes.HOUSE]
		assert_str(pages.pages[index].unread_flag).is_equal(unread)
		assert_bool(BookView.fits(pages.pages[index])).is_true()
		if early:
			assert_object(pages.pages[index].illustration.atlas).is_same(Notes.BAG)
			assert_int(pages.pages[index + 1].pencil_ticks.size()).is_equal(0)
			state.clear(unread)
			state.set_flag(&"home_clean_kitchen")
			state.set_flag(&"home_clean_door")
			assert_bool(state.is_set(unread)).is_true()
			var finished: Book = Watch.island_journal(quests, state)
			assert_object(finished.pages[index].illustration.atlas).is_same(Notes.BAG)
			assert_int(finished.pages[index + 1].pencil_ticks.size()).is_equal(2)
			assert_array(finished.pages[index + 1].lines).is_not_equal(pages.pages[index + 1].lines)
			state.set_flag(&"home_island_map")
		var chores: Book = Watch.island_journal(quests, state)
		assert_object(chores.pages[index].illustration.atlas).is_same(Notes.HOUSEWORK)
		assert_int(chores.pages[index + 1].pencil_ticks.size()).is_equal(3)
		assert_bool(BookView.fits(chores.pages[index + 1])).is_true()
		state.clear(unread)
		quests.start(&"home_sail")
		for flag: StringName in Notes.Cleaning.WINDOWS.keys() + Notes.Cleaning.FLOORS.keys():
			state.set_flag(flag)
		assert_bool(state.is_set(unread)).is_true()
		var reward: Book = Watch.island_journal(quests, state)
		assert_int(reward.pages[index + 1].pencil_ticks.size()).is_equal(9)
		assert_array(reward.pages[index + 1].lines).is_not_equal(chores.pages[index + 1].lines)
		state.clear(unread)
		state.set_flag(&"home_clean_reward")
		assert_bool(state.is_set(unread)).is_true()
		state.clear(unread)
		state.flag_changed.disconnect(writer)
		var restored: DialogueState = DialogueState.new()
		restored.restore(state.to_dict())
		var after: Book = Watch.island_journal(QuestBook.load_default(restored), restored)
		assert_int(after.pages[index + 1].pencil_ticks.size()).is_equal(10)
		assert_str(after.pages[index].unread_flag).is_equal(unread)
		assert_bool(restored.is_set(unread)).is_false()


func test_supper_keeps_the_recipe_and_remaining_ingredient_after_a_reload() -> void:
	for first: StringName in [&"home_supper_thyme", &"shop.fishmonger.herring"]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		state.set_flag(&"home_journal")
		state.set_flag(&"home_family_supper")
		quests.start(&"home_family")
		state.set_flag(first)
		var loaded: DialogueState = DialogueState.new()
		loaded.restore(state.to_dict())
		var restored: QuestBook = QuestBook.load_default(loaded)
		restored.recheck()
		var pages: Book = Watch.island_journal(restored, loaded)
		assert_int(pages.pages.size()).is_equal(4)
		assert_int(pages.opens_at).is_equal(2)
		var task: BookPage = pages.pages[pages.opens_at]
		assert_str(task.heading).is_equal("Supper for Three")
		assert_str(task.lines[0]).contains("Tom" if first == &"home_supper_thyme" else "Bea")
		assert_bool(BookView.fits(task)).is_true()
		assert_bool(BookView.fits(pages.pages[3])).is_true()
		assert_bool(restored.is_started(&"home_sail")).is_false()
		assert_object(task.illustration.atlas).is_same(Notes.SUPPER)
		assert_bool(Notes.has_unread(loaded)).is_false()
		loaded.set_flag(&"home_supper_served")
		Notes.changed(loaded, &"home_supper_served")
		assert_bool(Notes.has_unread(loaded)).is_true()
		var cooked: Book = Watch.island_journal(restored, loaded)
		assert_int(cooked.opens_at).is_equal(2)
		assert_object(cooked.pages[3].illustration.atlas).is_same(Notes.STEW)
		assert_int(cooked.pages.size()).is_equal(pages.pages.size())


func test_cleaning_updates_keep_the_recipe_in_place() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"has_cleaning_bag")
	state.set_flag(&"home_island_map")
	state.set_flag(&"home_journal")
	Notes.changed(state, &"home_journal")
	state.clear(Notes.UNREAD[Notes.PASSAGE])
	state.clear(Notes.UNREAD[Notes.HOUSE])
	quests.start(&"home_family")
	var before: Book = Watch.island_journal(quests, state)
	var recipe: int = before.opens_at
	assert_object(before.pages[recipe].illustration.atlas).is_same(Notes.SUPPER)
	state.set_flag(&"home_clean_landing")
	Notes.changed(state, &"home_clean_landing")
	state.set_flag(&"home_supper_served")
	Notes.changed(state, &"home_supper_served")
	var reminders: Book = Watch.island_journal(quests, state)
	assert_str(reminders.pages[reminders.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.HOUSE])
	state.clear(Notes.UNREAD[Notes.HOUSE])
	var after: Book = Watch.island_journal(quests, state)
	assert_int(after.opens_at).is_equal(recipe)
	assert_object(after.pages[recipe + 1].illustration.atlas).is_same(Notes.STEW)
