extends GameTestSuite
## The journal's Recipes section: always at the back, in the order learned,
## and a badge that waits until the page itself has been seen.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const Recipes = preload("res://scripts/reading/recipe_notes.gd")
const Watch = preload("res://scripts/intro/first_watch.gd")


func test_every_drawn_recipe_can_be_learned_and_fits_its_page() -> void:
	var pages: Array[StringName] = []
	for recipe: Recipe in Recipes.drawn():
		for flag: StringName in [recipe.learned_by, recipe.page_flag, recipe.unread_flag]:
			assert_str(flag).override_failure_message(recipe.title).is_not_empty()
			assert_bool(StoryRegistry.load_default().flags.has(flag)) \
					.override_failure_message(flag).is_true()
		assert_array(pages).not_contains([recipe.page_flag])
		pages.append(recipe.page_flag)
		var state: DialogueState = _with_book()
		_happen(state, recipe.learned_by)
		var section: Book = Book.new()
		Recipes.append_to(section, state)
		assert_int(section.pages.size()).is_equal(2)
		for leaf: BookPage in section.pages:
			assert_bool(BookView.fits(leaf)).override_failure_message(recipe.title).is_true()


func test_recipes_stay_behind_the_voyage_whatever_is_found_later() -> void:
	var state: DialogueState = _with_book()
	_happen(state, &"home_supper_served")
	assert_bool(Recipes.has_unread(state)).is_true()
	for later: StringName in [&"home_hives_asked", &"find_twins_flag", &"home_quay_heard"]:
		_happen(state, later)
		var book: Book = _read(state)
		assert_int(book.recipes_at % 2).is_equal(0)
		var recipe_flags: Array[StringName] = []
		for recipe: Recipe in Recipes.drawn():
			recipe_flags.append(recipe.unread_flag)
		for index: int in book.pages.size():
			assert_bool(book.pages[index].unread_flag in recipe_flags) \
					.is_equal(index >= book.recipes_at)


func test_something_found_out_later_is_added_and_makes_the_page_new_again() -> void:
	for recipe: Recipe in Recipes.drawn():
		if recipe.later_when == &"":
			continue
		var state: DialogueState = _with_book()
		_happen(state, recipe.learned_by)
		var before: Book = Book.new()
		Recipes.append_to(before, state)
		state.clear(recipe.unread_flag)

		_happen(state, recipe.later_when)

		assert_bool(state.is_set(recipe.unread_flag)).is_true()
		var after: Book = Book.new()
		Recipes.append_to(after, state)
		assert_int(after.pages.size()).is_equal(before.pages.size())
		assert_str(str(after.pages[1].lines)).is_not_equal(str(before.pages[1].lines))
		# A drawn page shows only what's painted, so the new words need painting in.
		var drawn_before: AtlasTexture = before.pages[1].illustration
		var drawn_after: AtlasTexture = after.pages[1].illustration
		assert_bool(drawn_after.atlas != drawn_before.atlas) \
				.override_failure_message(recipe.title).is_true()
		for leaf: BookPage in after.pages:
			assert_bool(BookView.fits(leaf)).override_failure_message(recipe.title).is_true()


func test_no_section_until_something_is_learned() -> void:
	var state: DialogueState = _with_book()
	assert_int(_read(state).recipes_at).is_equal(-1)


func test_the_book_opens_at_new_story_first_then_the_new_recipe() -> void:
	var state: DialogueState = _with_book()
	_happen(state, &"home_supper_served")
	_happen(state, &"home_hives_asked")
	var book: Book = _read(state)
	assert_str(book.pages[book.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.BEES])
	assert_bool(book.new_recipe).is_true()
	state.clear(Notes.UNREAD[Notes.BEES])
	assert_bool(Notes.has_unread(state)).is_true()
	book = _read(state)
	assert_int(book.opens_at).is_equal(book.recipes_at)
	state.clear(book.pages[book.opens_at].unread_flag)
	assert_bool(Notes.has_unread(state)).is_false()
	assert_bool(_read(state).new_recipe).is_false()


func test_the_storm_page_still_comes_first() -> void:
	var state: DialogueState = _with_book()
	_happen(state, &"home_supper_served")
	_happen(state, &"home_night_path")
	var book: Book = _read(state)
	assert_str(book.pages[book.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.NIGHT])


func test_aboard_the_lost_ship_the_book_opens_at_whats_new() -> void:
	var state: DialogueState = _with_book()
	_happen(state, &"home_night_path")
	state.clear(Notes.UNREAD[Notes.NIGHT])
	_happen(state, &"ship_lost_aboard")
	_happen(state, &"ship_soup_card_read")
	var book: Book = _read(state)
	assert_int(book.opens_at).is_equal(book.recipes_at)
	assert_bool(Recipes.has_unread(state)).is_true()
	state.clear(book.pages[book.opens_at].unread_flag)
	_happen(state, &"ship_great_lantern_lit")
	book = _read(state)
	assert_str(book.pages[book.opens_at].unread_flag).is_equal(Notes.UNREAD[Notes.LAMP_LIT])


func test_the_ship_is_no_news_without_the_book() -> void:
	var state: DialogueState = DialogueState.new()
	_happen(state, &"ship_soup_card_read")
	_happen(state, &"ship_great_lantern_lit")
	assert_bool(Notes.has_unread(state)).is_false()
	assert_int(Recipes.learned(state).size()).is_equal(1)


func test_an_older_voyage_gets_its_recipe_without_a_badge_and_keeps_it() -> void:
	var state: DialogueState = _with_book()
	state.set_flag(&"home_supper_served")
	Notes.restore(state, QuestBook.load_default(state))
	assert_bool(Recipes.has_unread(state)).is_false()
	assert_int(Recipes.learned(state).size()).is_equal(1)
	var loaded: DialogueState = DialogueState.new()
	loaded.restore(state.to_dict())
	Notes.changed(loaded, &"home_supper_served")
	assert_bool(Recipes.has_unread(loaded)).is_false()
	assert_int(_read(loaded).recipes_at).is_greater(0)


func _with_book() -> DialogueState:
	var state: DialogueState = DialogueState.new()
	_happen(state, &"home_journal")
	state.clear(Notes.UNREAD[Notes.PASSAGE])
	return state


func _happen(state: DialogueState, flag: StringName) -> void:
	state.set_flag(flag)
	Notes.changed(state, flag)


func _read(state: DialogueState) -> Book:
	return Watch.island_journal(QuestBook.load_default(state), state)
