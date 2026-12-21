extends GameTestSuite
## Discoveries are personal, not a sorted list of story milestones.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Watch = preload("res://scripts/intro/first_watch.gd")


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
