extends GameTestSuite
## Discoveries are personal, not a sorted list of story milestones.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Watch = preload("res://scripts/intro/first_watch.gd")


func test_the_song_waits_for_safety_and_the_witness_revises_the_same_spread() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	Notes.record(state, Notes.PASSAGE, false)
	state.set_flag(&"home_night_song")
	Notes.changed(state, &"home_night_song")
	assert_bool(Notes.has_unread(state)).is_false()
	state.set_flag(&"home_night_rescue")
	Notes.changed(state, &"home_night_rescue")
	var first: Book = Watch.island_journal(quests, state)
	var page: int = first.opens_at
	assert_str(first.pages[page].unread_flag).is_equal(Notes.UNREAD[Notes.NIGHT])
	state.clear(first.pages[page].unread_flag)
	state.set_flag(&"home_night_beacon")
	Notes.changed(state, &"home_night_beacon")
	var updated: Book = Watch.island_journal(quests, state)
	assert_bool(Notes.has_unread(state)).is_true()
	assert_int(updated.opens_at).is_equal(page)
	assert_int(updated.pages.size()).is_equal(first.pages.size())
	assert_bool(updated.pages[page + 1].lines != first.pages[page + 1].lines).is_true()
	state.clear(first.pages[page].unread_flag)
	Notes.restore(state, quests)
	assert_bool(Notes.has_unread(state)).is_false()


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
		assert_object(page.illustration.atlas).is_same(Notes.picture(Notes.STUMP))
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
	assert_object(book.pages[book.opens_at].illustration.atlas).is_same(Notes.picture(Notes.SIGNALS))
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
	assert_object(flag.pages[flag.opens_at].illustration.atlas).is_same(Notes.picture(Notes.OUR_FLAG))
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
		state.set_flag(Quest.started_flag(&"home_sail"))
		Notes.record(state, Notes.SAILS)
		Notes.record(state, Notes.STARBACK)
		var before: Book = Watch.island_journal(quests, state)
		var first: StringName = Notes.STARBACK if whale_first else Notes.SAILS
		var sails: int = 4 if whale_first else 2
		assert_str(before.pages[before.opens_at].unread_flag).is_equal(Notes.UNREAD[first])
		assert_object(before.pages[sails].illustration.atlas).is_same(Notes.picture(Notes.LOOKOUT))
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
		assert_object(after.pages[sails + 1].illustration.atlas).is_same(Notes.picture(Notes.RETURNERS))
		assert_bool(Notes.has_unread(loaded)).is_true()
		loaded.clear(after.pages[sails].unread_flag)
		assert_bool(Notes.has_unread(loaded)).is_false()


func test_restoring_an_old_save_does_not_announce_old_writing() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_journal")
	var book: QuestBook = QuestBook.load_default(state)
	state.set_flag(Quest.started_flag(&"home_sail"))
	var pages: Book = Watch.island_journal(book, state)
	var drawn: Array[BookPage] = pages.pages.filter(func(page: BookPage) -> bool:
		return page.illustration != null and page.illustration.atlas == Notes.picture(Notes.LOOKOUT))
	assert_array(drawn).is_not_empty()
	assert_bool(Notes.has_unread(state)).is_false()


## Clem used to lend the key. A voyage from then keeps the page that drew it.
func test_the_lamp_page_is_only_for_voyages_that_need_one() -> void:
	for errand: bool in [true, false]:
		var state: DialogueState = DialogueState.new()
		state.set_flag(&"home_journal")
		state.set_flag(Quest.started_flag(&"home_sail"))
		Notes.record(state, Notes.SAILS)
		if errand:
			state.set_flag(&"home_lamp_errand")
		state.set_flag(&"find_hideout_spyglass")
		state.set_flag(&"home_wood_trip")
		var pages: Book = Watch.island_journal(QuestBook.load_default(state), state)
		var art: Texture2D = Notes.picture(Notes.LAMP if errand else Notes.BORROWED)
		assert_bool(pages.pages.any(func(page: BookPage) -> bool:
			return page.illustration != null and page.illustration.atlas == art)).is_true()


## A save that wrote the sails page keeps it at every point along the way, and no
## page sends you to Nell at the jetty, where she no longer is (#761).
func test_a_save_that_already_has_the_sails_page_still_shows_it() -> void:
	for variant: int in 4:
		var state: DialogueState = DialogueState.new()
		state.set_flag(&"home_journal")
		state.set_flag(Quest.started_flag(&"home_sail"))
		Notes.record(state, Notes.PASSAGE, false)
		Notes.record(state, Notes.SAILS, variant == 3)
		var seen: bool = variant >= 1
		if seen:
			state.set_flag(&"find_hideout_spyglass")
		if variant == 2:
			state.set_flag(&"home_wood_trip")
			state.set_flag(&"find_twins_flag")
		var loaded: DialogueState = DialogueState.new()
		loaded.restore(state.to_dict())
		var book: QuestBook = QuestBook.load_default(loaded)
		var journal: Book = Watch.island_journal(book, loaded)
		var left: BookPage = null
		for page: BookPage in journal.pages:
			if page.unread_flag == Notes.UNREAD[Notes.SAILS] and page.heading != "":
				left = page
		assert_object(left).override_failure_message(
				"variant %d has no sails spread" % variant).is_not_null()
		if left == null:
			continue
		var index: int = journal.pages.find(left)
		assert_bool(BookView.fits(left)).is_true()
		assert_bool(BookView.fits(journal.pages[index + 1])).is_true()
		assert_bool(left.pennant).is_equal(seen)
		if variant != 2:
			assert_str(left.heading).is_equal("Three sails")
		assert_bool(loaded.is_set(Notes.UNREAD[Notes.SAILS])).is_equal(variant == 3)
		if variant == 3:
			assert_int(journal.opens_at).is_equal(index)
		if variant == 2:
			assert_str(" ".join(journal.pages[index + 1].lines)).not_contains("jetty")
			assert_str(" ".join(journal.pages[index + 1].lines)).not_contains("Nell")


func test_the_cleaning_page_comes_with_the_job_and_ticks_in_any_order() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.flag_changed.connect(func(flag: StringName, value: int) -> void:
		if value > 0:
			Notes.changed(state, flag))
	state.set_flag(&"home_journal")
	assert_bool(state.is_set(Notes.HOUSE)).is_false()
	state.set_flag(&"has_cleaning_bag")
	var unread: StringName = Notes.UNREAD[Notes.HOUSE]
	var pages: Book = Watch.island_journal(quests, state)
	var index: int = pages.opens_at
	assert_str(pages.pages[index].unread_flag).is_equal(unread)
	assert_bool(BookView.fits(pages.pages[index])).is_true()
	assert_int(pages.pages[index + 1].pencil_ticks.size()).is_equal(0)
	# The doorstep first, then the window: each is ticked as it's done.
	var work: Array[StringName] = []
	work.assign(Notes.Cleaning.WINDOWS.keys() + Notes.Cleaning.FLOORS.keys())
	work.reverse()
	var before: PackedStringArray = pages.pages[index + 1].lines.duplicate()
	for i: int in work.size():
		state.clear(unread)
		state.set_flag(work[i])
		assert_bool(state.is_set(unread)).is_true()
		var page: BookPage = Watch.island_journal(quests, state).pages[index + 1]
		assert_int(page.pencil_ticks.size()).is_equal(i + 1)
		assert_array(page.lines).is_not_equal(before)
		assert_bool(BookView.fits(page)).is_true()
		before = page.lines.duplicate()
	assert_int(pages.pages[index].pencil_ticks.size()).is_equal(0)
	for flag: StringName in [Notes.Cleaning.BUCKET, &"home_clean_praised", &"home_clean_reward"]:
		state.clear(unread)
		state.set_flag(flag)
		assert_bool(state.is_set(unread)).is_true()
	state.clear(unread)
	var restored: DialogueState = DialogueState.new()
	restored.restore(state.to_dict())
	var after: Book = Watch.island_journal(QuestBook.load_default(restored), restored)
	assert_int(after.pages[index + 1].pencil_ticks.size()).is_equal(work.size() + 2)
	assert_int(after.pages[index].pencil_ticks.size()).is_equal(1)
	assert_bool(restored.is_set(unread)).is_false()


func test_supper_keeps_the_recipe_and_remaining_ingredient_after_a_reload() -> void:
	for first: StringName in [&"home_supper_thyme", &"home_supper_herring",
			&"home_supper_spice"]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		state.set_flag(&"home_journal")
		state.set_flag(&"home_family_supper")
		quests.start(&"home_family")
		state.set_flag(first)
		state.set_flag(&"home_supper_split")
		var loaded: DialogueState = DialogueState.new()
		loaded.restore(state.to_dict())
		var restored: QuestBook = QuestBook.load_default(loaded)
		restored.recheck()
		var pages: Book = Watch.island_journal(restored, loaded)
		assert_int(pages.pages.size()).is_equal(4)
		assert_int(pages.opens_at).is_equal(2)
		var task: BookPage = pages.pages[pages.opens_at]
		assert_str(task.heading).is_equal("Supper for Three")
		assert_str(task.lines[0]).contains("Tom" if first == &"home_supper_thyme" else "Gran")
		assert_int(task.pencil_ticks.size()).is_equal(1)
		assert_bool(BookView.fits(task)).is_true()
		assert_bool(BookView.fits(pages.pages[3])).is_true()
		assert_object(task.illustration.atlas).is_same(Notes.picture(Notes.supper_page(loaded)))
		assert_bool(Notes.has_unread(loaded)).is_false()
		loaded.set_flag(&"home_supper_served")
		Notes.changed(loaded, &"home_supper_served")
		assert_bool(Notes.has_unread(loaded)).is_true()
		var cooked: Book = Watch.island_journal(restored, loaded)
		assert_int(cooked.opens_at).is_equal(2)
		assert_object(cooked.pages[3].illustration.atlas).is_same(Notes.picture(Notes.STEW))
		# The story gains nothing: the recipe goes behind it.
		assert_int(cooked.recipes_at).is_equal(pages.pages.size())


# Tom's price and the crab both explained, the longest it gets: the thyme is found first.
func test_the_supper_page_still_fits_once_the_crab_is_explained() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	for flag: StringName in [&"home_journal", &"home_family_supper", &"home_supper_split",
			&"home_tom_told", &"home_crab_shown", &"home_supper_thyme"]:
		state.set_flag(flag)
	quests.start(&"home_family")
	var pages: Book = Watch.island_journal(quests, state)
	var task: BookPage = pages.pages[pages.opens_at]
	assert_str(" ".join(task.lines)).contains("fish")
	assert_bool(BookView.fits(task)).is_true()


# The far pot teaches both halves of the launchers, so that's when they're drawn (#1029).
func test_the_far_crab_pot_draws_the_launchers_on_the_supper_page() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	state.set_flag(&"home_family_supper")
	quests.start(&"home_family")
	Notes.changed(state, &"quest.home_family.started")
	state.set_flag(Notes.UNREAD[Notes.FAMILY], 0)
	state.set_flag(&"home_pot_near")
	Notes.changed(state, &"home_pot_near")
	assert_bool(Notes.has_unread(state)).is_false()
	var before: Book = Watch.island_journal(quests, state)
	assert_object(before.pages[before.opens_at].illustration.atlas) \
			.is_same(Notes.picture(Notes.supper_page(state)))

	state.set_flag(&"home_pot_far")
	Notes.changed(state, &"home_pot_far")
	assert_bool(Notes.has_unread(state)).is_true()
	var loaded: DialogueState = DialogueState.new()
	loaded.restore(state.to_dict())
	assert_bool(Notes.has_unread(loaded)).is_true()
	var after: Book = Watch.island_journal(QuestBook.load_default(loaded), loaded)
	assert_int(after.pages.size()).is_equal(before.pages.size())
	assert_int(after.opens_at).is_equal(before.opens_at)
	# The list beside it still names only what you've heard about (#1036).
	assert_str(Notes.supper_page(loaded)).is_not_equal(Notes.SUPPER)
	assert_object(after.pages[after.opens_at].illustration.atlas) \
			.is_same(Notes.picture(Notes.supper_page(loaded)))
	var right: BookPage = after.pages[after.opens_at + 1]
	assert_object(right.illustration.atlas).is_same(Notes.picture(Notes.SUPPER_POTS))
	assert_bool(BookView.fits(right)).is_true()


# What the launchers do is worth looking up later, so supper gets a page of its own (#1029).
func test_serving_supper_leaves_the_launchers_in_the_journal() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	for flag: StringName in [&"home_journal", &"home_family_supper", &"home_pot_near", &"home_pot_far"]:
		state.set_flag(flag)
	quests.start(&"home_family")
	Notes.changed(state, &"quest.home_family.started")
	state.clear(Notes.UNREAD[Notes.FAMILY])
	var before: Book = Watch.island_journal(quests, state)
	var supper: int = before.opens_at

	state.set_flag(&"home_supper_served")
	# A voyage that served it before the page was drawn finds it there, and isn't told.
	var older: DialogueState = DialogueState.new()
	older.restore(state.to_dict())
	Notes.restore(older, QuestBook.load_default(older))
	assert_bool(older.is_set(Notes.SERVED)).is_true()
	assert_bool(Notes.has_unread_story(older)).is_false()

	Notes.changed(state, &"home_supper_served")
	var loaded: DialogueState = DialogueState.new()
	loaded.restore(state.to_dict())
	var after: Book = Watch.island_journal(QuestBook.load_default(loaded), loaded)
	assert_object(after.pages[supper].illustration.atlas).is_same(Notes.picture(Notes.SUPPER))
	assert_object(after.pages[supper + 1].illustration.atlas) \
			.is_same(Notes.picture(Notes.SUPPER_POTS))
	assert_int(after.pages[supper].pencil_ticks.size()).is_equal(3)
	assert_array(after.pages[supper + 1].lines).is_equal(before.pages[supper + 1].lines)
	# The book falls open at the new page, behind the old one.
	assert_int(after.opens_at).is_greater(supper)
	for side: int in 2:
		var leaf: BookPage = after.pages[after.opens_at + side]
		assert_str(leaf.unread_flag).is_equal(Notes.UNREAD[Notes.SERVED])
		assert_object(leaf.illustration.atlas).is_same(Notes.picture(Notes.THREE_BOWLS))
		assert_bool(BookView.fits(leaf)).is_true()
	loaded.clear(Notes.UNREAD[Notes.SERVED])
	assert_bool(Notes.has_unread_story(loaded)).is_false()


func test_the_supper_page_only_names_what_youve_heard_about() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_journal")
	Notes.changed(state, &"quest.home_family.started")
	assert_str(Notes.supper_page(state)).is_equal(Notes.SUPPER_THYME)
	state.set_flag(&"home_supper_spice")
	assert_str(Notes.supper_page(state)).is_equal(Notes.SUPPER_NO_HERRING)
	state.clear(&"home_supper_spice")
	# Or from the shops first, in either order. Hearing it again isn't news.
	for told: StringName in [&"home_tom_told", &"home_jo_told"]:
		state.clear(Notes.UNREAD[Notes.FAMILY])
		state.set_flag(told)
		Notes.changed(state, told)
		assert_bool(Notes.has_unread(state)).is_true()
	assert_str(Notes.supper_page(state)).is_equal(Notes.SUPPER)
	state.clear(Notes.UNREAD[Notes.FAMILY])
	state.set_flag(&"home_supper_split")
	Notes.changed(state, &"home_supper_split")
	assert_bool(Notes.has_unread(state)).is_false()
	for told: StringName in [&"home_tom_told", &"home_jo_told", &"home_supper_split"]:
		state.clear(told)
	# Each new line is news.
	for step: Array in [[&"home_supper_split", Notes.SUPPER_NO_SPICE],
			[&"home_crab_shown", Notes.SUPPER]]:
		var flag: StringName = step[0]
		state.clear(Notes.UNREAD[Notes.FAMILY])
		state.set_flag(flag)
		Notes.changed(state, flag)
		assert_str(Notes.supper_page(state)).is_equal(step[1])
		assert_bool(Notes.has_unread(state)).is_true()


func test_the_book_is_new_to_you_and_opens_at_clems_list() -> void:
	# The honey can be tasted before Nell has asked for anything.
	for tasted: bool in [false, true]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		if tasted:
			state.set_flag(&"home_honey_green")
			Notes.changed(state, &"home_honey_green")
		state.set_flag(&"home_journal")
		Notes.changed(state, &"home_journal")
		assert_bool(Notes.has_unread(state)).is_false()
		quests.start(&"home_family")
		Notes.changed(state, &"quest.home_family.started")
		assert_bool(Notes.has_unread(state)).is_true()
		assert_bool(state.is_set(Notes.BEES)).is_equal(tasted)
		var pages: Book = Watch.island_journal(quests, state)
		assert_object(pages.pages[pages.opens_at].illustration.atlas).is_same(Notes.picture(Notes.SUPPER_THYME))


func test_the_bees_page_keeps_each_leaf_in_whichever_order_you_find_them() -> void:
	for tasted: bool in [false, true]:
		var state: DialogueState = DialogueState.new()
		var quests: QuestBook = QuestBook.load_default(state)
		state.set_flag(&"home_journal")
		# Told to ask them, you know no more than the map and the list say.
		state.set_flag(&"home_bees_told")
		Notes.changed(state, &"home_bees_told")
		var unread: StringName = Notes.UNREAD[Notes.BEES]
		assert_bool(state.is_set(Notes.BEES)).is_false()
		if tasted:
			state.set_flag(&"home_honey_green")
			Notes.changed(state, &"home_honey_green")
			assert_bool(state.is_set(unread)).is_true()
			state.clear(unread)
		state.set_flag(&"home_thyme_found")
		Notes.changed(state, &"home_thyme_found")
		assert_bool(state.is_set(unread)).is_true()
		var loaded: DialogueState = DialogueState.new()
		loaded.restore(state.to_dict())
		var pages: Book = Watch.island_journal(quests, loaded)
		var leaves: Array[BookPage] = []
		for page: BookPage in pages.pages:
			if page.unread_flag == unread:
				leaves.append(page)
		assert_int(leaves.size()).is_equal(2)
		assert_object(leaves[0].illustration.atlas).is_same(
				Notes.picture(Notes.PATCH if tasted else Notes.HIVES))
		assert_object(leaves[1].illustration.atlas).is_same(Notes.picture(Notes.PATCH))
		for leaf: BookPage in leaves:
			assert_bool(BookView.fits(leaf)).is_true()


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
	assert_object(before.pages[recipe].illustration.atlas).is_same(Notes.picture(Notes.SUPPER_THYME))
	state.set_flag(&"home_clean_door")
	Notes.changed(state, &"home_clean_door")
	state.set_flag(&"home_supper_served")
	Notes.changed(state, &"home_supper_served")
	var reminders: Book = Watch.island_journal(quests, state)
	assert_str(reminders.pages[reminders.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.HOUSE])
	state.clear(Notes.UNREAD[Notes.HOUSE])
	var after: Book = Watch.island_journal(quests, state)
	assert_int(after.opens_at).is_equal(recipe)
	assert_object(after.pages[recipe + 1].illustration.atlas).is_same(Notes.picture(Notes.STEW))


func test_climbing_and_humming_share_a_page_without_revealing_the_tune_early() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	Notes.record(state, Notes.PASSAGE, false)
	state.set_flag(&"home_night_path")
	Notes.changed(state, &"home_night_path")
	var climb: Book = Watch.island_journal(quests, state)
	var page: int = climb.opens_at
	assert_str(climb.pages[page].unread_flag).is_equal(Notes.UNREAD[Notes.NIGHT])
	state.clear(Notes.UNREAD[Notes.NIGHT])
	Notes.restore(state, quests)
	assert_bool(Notes.has_unread(state)).is_false()
	state.set_flag(&"home_night_song")
	Notes.changed(state, &"home_night_song")
	var song: Book = Watch.island_journal(quests, state)
	assert_int(song.pages.size()).is_equal(climb.pages.size())
	# Nothing at the stone is written down until the fog has let go.
	assert_array(song.pages[page].lines).is_equal(climb.pages[page].lines)
	# Read or not, the way through the storm is where the book falls open.
	assert_int(song.opens_at).is_equal(page)
	assert_bool(Notes.has_unread(state)).is_false()
	state.set_flag(&"home_night_rescue")
	Notes.changed(state, &"home_night_rescue")
	var safe: Book = Watch.island_journal(quests, state)
	assert_int(safe.pages.size()).is_equal(climb.pages.size())
	assert_bool(safe.pages[page].lines != climb.pages[page].lines).is_true()
	assert_bool(Notes.has_unread(state)).is_true()


func test_an_old_storm_save_opens_at_the_storm_even_with_supper_unfinished() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	for flag: StringName in [&"home_journal", &"home_family_supper", &"home_night_path",
			&"home_night_rescue"]:
		state.set_flag(flag)
	quests.start(&"home_family")
	Notes.restore(state, quests)
	for flag: StringName in Notes.UNREAD.values():
		state.clear(flag)
	var book: Book = Watch.island_journal(quests, state)
	assert_str(book.pages[book.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.NIGHT])
	# Nor does an older page nobody has read yet get in the way.
	state.set_flag(Notes.UNREAD[Notes.FAMILY])
	var unread: Book = Watch.island_journal(quests, state)
	assert_str(unread.pages[unread.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.NIGHT])


func test_grans_song_needs_the_last_note_and_stays_read_on_reload() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	Notes.changed(state, &"home_journal")
	state.set_flag(&"home_supper_served")
	Notes.changed(state, &"home_supper_served")
	assert_bool(state.is_set(Notes.SONG)).is_false()
	state.clear(Notes.UNREAD[Notes.PASSAGE])
	state.set_flag(&"home_grans_song")
	Notes.changed(state, &"home_grans_song")
	var saved: DialogueState = DialogueState.new()
	saved.restore(state.to_dict())
	Notes.restore(saved, quests)
	var pages: Book = Watch.island_journal(quests, saved)
	assert_object(pages.pages[pages.opens_at].illustration.atlas).is_same(Notes.picture(Notes.TUNE))
	assert_bool(saved.is_set(Notes.UNREAD[Notes.SONG])).is_true()
	saved.clear(Notes.UNREAD[Notes.SONG])
	saved.clear(&"home_unread_recipe_stew")
	Notes.changed(saved, &"home_grans_song")
	Notes.restore(saved, quests)
	assert_bool(Notes.has_unread(saved)).is_false()


func test_the_window_sketch_waits_for_the_invitation_and_keeps_the_flag_blank() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	state.set_flag(&"home_grans_song")
	Notes.restore(state, quests)
	assert_bool(state.is_set(Notes.SAILS)).is_false()
	quests.start(&"home_sail")
	Notes.changed(state, &"quest.home_sail.started")
	var pages: Book = Watch.island_journal(quests, state)
	var index: int = pages.opens_at
	assert_object(pages.pages[index].illustration.atlas).is_same(Notes.picture(Notes.SUPPER_SAILS))
	assert_bool(pages.pages[index].pennant).is_false()
	state.set_flag(&"find_hideout_spyglass")
	pages = Watch.island_journal(quests, state)
	assert_object(pages.pages[index].illustration.atlas).is_same(Notes.picture(Notes.RETURNERS))
	assert_bool(pages.pages[index].pennant).is_true()


func test_every_painting_a_page_can_show_is_there_and_read_behind_the_title() -> void:
	var ahead: PackedStringArray = Notes.pictures()
	var constants: Dictionary = (Notes as GDScript).get_script_constant_map()
	var named: int = 0
	for constant: String in constants:
		var path: String = str(constants[constant])
		if path.ends_with(".png"):
			named += 1
			assert_array(ahead).contains([path])
			assert_object(Notes.picture(path)).is_not_null()
	assert_int(named).is_greater(0)
	assert_object(Notes.picture("")).is_null()


# Whoever tells you what smoke does, it goes in the book (#996).
func test_being_told_about_smoke_is_written_on_the_bees_page() -> void:
	var state: DialogueState = DialogueState.new()
	var quests: QuestBook = QuestBook.load_default(state)
	state.set_flag(&"home_journal")
	state.set_flag(&"home_bees_smoke_known")
	Notes.changed(state, &"home_bees_smoke_known")
	assert_bool(state.is_set(Notes.UNREAD[Notes.BEES])).is_true()
	var leaves: Array[BookPage] = []
	for page: BookPage in Watch.island_journal(quests, state).pages:
		if page.unread_flag == Notes.UNREAD[Notes.BEES]:
			leaves.append(page)
	assert_object(leaves[1].illustration.atlas).is_same(Notes.picture(Notes.HIVES_SMOKE))
	assert_bool(BookView.fits(leaves[1])).is_true()
	# And it all still fits with everything there is to say about them.
	for flag: StringName in [&"home_honey_green", &"home_thyme_found"]:
		state.set_flag(flag)
		Notes.changed(state, flag)
	var full: int = 0
	for page: BookPage in Watch.island_journal(quests, state).pages:
		if page.unread_flag == Notes.UNREAD[Notes.BEES]:
			full += 1
			assert_bool(BookView.fits(page)).is_true()
	assert_int(full).is_equal(2)


func test_running_out_of_breath_is_news_only_once_you_carry_the_journal() -> void:
	for carried: bool in [false, true]:
		var state: DialogueState = DialogueState.new()
		if carried:
			state.set_flag(&"home_journal")
		state.set_flag(&"home_winded")
		Notes.changed(state, &"home_winded")
		assert_bool(state.is_set(Notes.UNREAD[Notes.BREATH])).is_equal(carried)

		state.set_flag(Notes.UNREAD[Notes.BREATH])
		var pages: Book = Watch.island_journal(QuestBook.load_default(state), state)
		var leaves: Array[BookPage] = []
		for page: BookPage in pages.pages:
			if page.unread_flag == Notes.UNREAD[Notes.BREATH]:
				leaves.append(page)
		assert_int(leaves.size()).is_equal(2)
		for leaf: BookPage in leaves:
			assert_bool(BookView.fits(leaf)).is_true()
