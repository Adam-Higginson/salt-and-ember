extends GameTestSuite
## Tests for BookView, the open book you read in: it shows the open pages,
## turns them with left and right, closes with Interact or Cancel, holds the
## player still while it's open, and sets a page's words smaller when they
## wouldn't fit.

const VIEW_SCENE: String = "res://ui/book_view.tscn"


# The last device used is the whole game's, so each case starts at the keyboard.
func before_test() -> void:
	InputGlyphs.reset()


func test_it_starts_closed() -> void:
	var view: BookView = _new_view()

	assert_bool(view.is_open()).is_false()
	assert_bool(view.visible).is_false()
	assert_array(view.shown_text()).is_empty()


func test_opening_shows_the_first_two_pages() -> void:
	var view: BookView = _new_view()

	assert_bool(view.open(_book(3))).is_true()

	assert_bool(view.is_open()).is_true()
	assert_bool(view.visible).is_true()
	assert_array(view.shown_text()).contains_exactly(
			["Page 1", "Words of page 1.", "Page 2", "Words of page 2."])
	assert_str((view.get_node("%LeftNumber") as Label).text).is_equal("1")
	assert_str((view.get_node("%RightNumber") as Label).text).is_equal("2")


func test_turning_shows_the_next_pages_and_a_blank_one_after_the_last() -> void:
	var view: BookView = _new_view()
	view.open(_book(3))
	var turned: Array[int] = [0]
	view.page_turned.connect(func() -> void: turned[0] += 1)

	assert_bool(view.turn_forward()).is_true()
	assert_array(view.shown_text()).contains_exactly(["Page 3", "Words of page 3."])
	assert_str((view.get_node("%RightNumber") as Label).text).is_empty()
	assert_bool(view.turn_forward()).is_false()
	assert_int(turned[0]).is_equal(1)

	assert_bool(view.turn_back()).is_true()
	assert_array(view.shown_text()).contains(["Page 1"])
	assert_int(turned[0]).is_equal(2)


func test_another_book_cannot_open_over_an_open_one() -> void:
	var view: BookView = _new_view()
	view.open(_book(2))

	assert_bool(view.open(_book(4))).is_false()
	assert_int(view.reading.page_count()).is_equal(2)


func test_the_player_is_held_still_while_reading() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)

	view.open(_book(2), player)
	assert_bool(player.controls_enabled).is_false()

	view.close()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(view.is_open()).is_false()


func test_left_and_right_turn_and_interact_closes() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	view.open(_book(4), player)
	await physics_ticks(runner, 2)

	await press(runner, "move_right")
	assert_int(view.reading.left_index).is_equal(2)
	await press(runner, "move_left")
	assert_int(view.reading.left_index).is_equal(0)

	await press(runner, "interact")
	assert_bool(view.is_open()).is_false()
	assert_bool(player.controls_enabled).is_true()


func test_cancel_closes_it_too() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	view.open(_book(2), player)
	await physics_ticks(runner, 2)

	await press(runner, "ui_cancel")

	assert_bool(view.is_open()).is_false()


func test_it_fades_away_after_closing() -> void:
	var view: BookView = _new_view()
	view.open(_book(2))
	view.close()

	assert_bool(await wait_for_signal(view.visibility_changed, 1.0)).is_true()
	assert_bool(view.visible).is_false()


func test_a_full_page_is_set_smaller() -> void:
	var short: BookPage = BookPage.make("Short", PackedStringArray(["One line."]))
	var lines: PackedStringArray = PackedStringArray()
	for i: int in 6:
		lines.append("A longer line of words that runs over two lines of the page.")
	var full: BookPage = BookPage.make("Full", lines)

	assert_int(BookView.body_size_for(short)).is_equal(BookView.BODY_SIZES[0])
	assert_int(BookView.body_size_for(full)).is_less(BookView.BODY_SIZES[0])


func test_a_page_far_too_long_does_not_fit() -> void:
	var lines: PackedStringArray = PackedStringArray()
	for i: int in 30:
		lines.append("A line.")

	assert_bool(BookView.fits(BookPage.make("Too long", lines))).is_false()


func test_jump_leans_in_to_the_held_journal_and_back() -> void:
	var held: Array = await _hold_journal(4)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	var prompt: Label = view.get_node("%Prompt") as Label
	var lean: String = InputGlyphs.name_on(&"jump", InputGlyphs.Device.KEYBOARD_MOUSE)
	assert_str(prompt.text).contains("%s" % lean)
	var far: String = prompt.text

	await press(runner, "jump")
	assert_bool(view.is_closer()).is_true()
	assert_bool(view.is_open()).is_true()
	assert_str(prompt.text).is_not_equal(far).contains("%s" % lean)

	await press(runner, "jump")
	assert_bool(view.is_closer()).is_false()
	assert_bool(view.is_open()).is_true()
	assert_str(prompt.text).is_equal(far)


func test_the_mouse_wheel_leans_in_and_out() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]

	await press(runner, "zoom_in")
	assert_bool(view.is_closer()).is_true()
	await press(runner, "zoom_in")
	assert_bool(view.is_closer()).is_true()
	await press(runner, "zoom_out")
	assert_bool(view.is_closer()).is_false()


func test_close_up_left_and_right_cross_the_spread_before_turning() -> void:
	var held: Array = await _hold_journal(4)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	await press(runner, "jump")
	assert_int(view.close_page()).is_equal(-1)

	await press(runner, "move_right")
	assert_int(view.reading.left_index).is_equal(0)
	assert_int(view.close_page()).is_equal(1)
	await press(runner, "move_right")
	assert_int(view.reading.left_index).is_equal(2)
	assert_int(view.close_page()).is_equal(-1)
	await press(runner, "move_left")
	assert_int(view.reading.left_index).is_equal(0)
	assert_int(view.close_page()).is_equal(1)
	assert_bool(view.is_closer()).is_true()


func test_up_and_down_look_at_the_top_and_foot_of_a_page() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	await press(runner, "jump")
	assert_int(view.close_row()).is_equal(1)

	await press(runner, "move_down")
	assert_int(view.close_row()).is_equal(-1)
	await press(runner, "move_up")
	assert_int(view.close_row()).is_equal(1)


func test_down_held_while_leaning_back_works_again_close_up() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	await press(runner, "jump")
	runner.simulate_action_press("move_down")
	await physics_ticks(runner, 2)
	await press(runner, "jump")
	runner.simulate_action_release("move_down")
	await physics_ticks(runner, 2)

	await press(runner, "jump")
	await press(runner, "move_down")

	assert_int(view.close_row()).is_equal(-1)


func test_the_last_page_stays_put_close_up() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	await press(runner, "jump")
	await press(runner, "move_right")

	await press(runner, "move_right")

	assert_int(view.reading.left_index).is_equal(0)
	assert_int(view.close_page()).is_equal(1)


func test_closing_from_close_up_gives_the_controls_back() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	var player: Player3D = held[2]
	await press(runner, "jump")

	await press(runner, "interact")

	assert_bool(view.is_open()).is_false()
	assert_bool(view.is_closer()).is_false()
	assert_bool(player.controls_enabled).is_true()


func test_a_printed_book_does_not_lean_in() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	view.open(_book(2), player)
	await physics_ticks(runner, 2)

	await press(runner, "jump")

	assert_bool(view.is_open()).is_true()
	assert_bool(view.is_closer()).is_false()
	assert_str((view.get_node("%Prompt") as Label).text).not_contains(
			InputGlyphs.name_on(&"jump", InputGlyphs.Device.KEYBOARD_MOUSE))


func test_a_pad_is_shown_its_own_lean_button() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true

	Input.parse_input_event(pad)
	Input.flush_buffered_events()
	await physics_ticks(runner, 1)
	pad.pressed = false
	Input.parse_input_event(pad)
	Input.flush_buffered_events()

	assert_str((view.get_node("%Prompt") as Label).text).contains(
			"%s Look closer" % InputGlyphs.name_on(&"jump", InputGlyphs.Device.PAD))


# The held book was drawn at six times the screen's pixels, which filled a
# laptop's video memory (#1060).
func test_the_held_journal_is_drawn_no_bigger_than_the_screen() -> void:
	var held: Array = await _hold_journal(2)
	var view: BookView = held[0]
	for found: Node in view.find_children("*", "SubViewport", true, false):
		var drawn: SubViewport = found as SubViewport
		if drawn.disable_3d:
			continue
		assert_float(drawn.scaling_3d_scale).is_equal(1.0)
		assert_int(drawn.size.y).is_less_equal(view.get_window().size.y)
		return
	fail("The held journal has no 3D view.")


func test_the_held_journal_never_takes_more_pixels_than_it_covers() -> void:
	const Held = preload("res://scripts/reading/held_journal.gd")
	# Each window with the UI units its layer has: the game widens or heightens to fit.
	var layers: Dictionary[Vector2i, Vector2] = {
		Vector2i(1280, 720): Vector2(480, 270), Vector2i(1920, 1080): Vector2(480, 270),
		Vector2i(1024, 768): Vector2(480, 360), Vector2i(3840, 2160): Vector2(480, 270),
	}
	for window: Vector2i in layers:
		var drawn: Vector2i = Held.stage_size(window, layers[window])
		assert_int(drawn.y).is_less_equal(window.y)
		assert_int(drawn.x).is_less_equal(window.x + 1)
	# As sharp as the screen, up to the tallest it is ever drawn.
	var layer: Vector2 = Vector2(480, 270)
	assert_int(Held.stage_size(Vector2i(1920, 1080), layer).y).is_equal(1080)
	assert_int(Held.stage_size(Vector2i(3840, 2160), layer).y).is_equal(Held.TALLEST)


# The handwritten journal of [param pages] pages held up by a player on a
# floor: [the view, its scene runner, the player].
func _hold_journal(pages: int) -> Array:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var book: Book = _book(pages)
	book.title = "Journal"
	for page: BookPage in book.pages:
		page.handwritten = true
	assert_bool(view.open(book, player)).is_true()
	await physics_ticks(runner, 2)
	return [view, runner, player]


func _press_pad(runner: GdUnitSceneRunner, button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await physics_ticks(runner, 2)


# A book view added to [param parent] (the test suite if none): freed with it,
# or after the test.
func _new_view(parent: Node = null) -> BookView:
	var view: BookView = (load(VIEW_SCENE) as PackedScene).instantiate() as BookView
	if parent == null:
		add_child(view)
		auto_free(view)
	else:
		parent.add_child(view)
	return view


func _book(pages: int) -> Book:
	var book: Book = Book.new()
	for i: int in pages:
		book.pages.append(BookPage.make("Page %d" % (i + 1),
				PackedStringArray(["Words of page %d." % (i + 1)])))
	return book


func test_the_bumpers_turn_one_page_at_a_time_into_the_recipes() -> void:
	var held: Array = await _hold_journal(6)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	view.reading.book.recipes_at = 4
	for left: int in [2, 4, 4]:
		await _press_pad(runner, JOY_BUTTON_RIGHT_SHOULDER)
		assert_int(view.reading.left_index).is_equal(left)
	assert_bool(view.reading.in_recipes()).is_true()
	await _press_pad(runner, JOY_BUTTON_LEFT_SHOULDER)
	assert_int(view.reading.left_index).is_equal(2)
	await _press_pad(runner, JOY_BUTTON_Y)
	assert_bool(view.reading.in_recipes()).is_true()
	assert_bool(view.is_open()).is_true()


func test_one_button_jumps_to_the_recipes_and_back() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	var book: Book = _book(6)
	book.recipes_at = 4
	for page: BookPage in book.pages:
		page.handwritten = true
	view.open(book, player)
	await physics_ticks(runner, 2)
	var prompt: Label = view.get_node("%Prompt") as Label
	assert_str(prompt.text).contains("Recipes")

	await press(runner, "journal_recipes")
	assert_int(view.reading.left_index).is_equal(4)
	assert_str(prompt.text).contains("Voyage")
	await press(runner, "journal_recipes")
	assert_int(view.reading.left_index).is_equal(0)
	view.close()


func test_the_recipes_button_opens_the_journal_there_from_play() -> void:
	var saved: Dictionary = Game.dialogue.to_dict()
	var player: Player3D = new_player_3d_on_floor()
	var view: BookView = _new_view(player.get_parent())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 2)
	Game.dialogue.clear(RecipeBook.OWNED_FLAG)
	runner.simulate_key_pressed(KEY_R)
	await physics_ticks(runner, 2)
	assert_bool(view.is_open()).is_false()

	Game.dialogue.set_flag(RecipeBook.OWNED_FLAG)
	runner.simulate_key_pressed(KEY_R)
	await physics_ticks(runner, 2)
	assert_bool(view.is_open()).is_true()
	assert_bool(view.reading.in_recipes()).is_true()
	view.close()
	Game.dialogue.restore(saved)


func test_flipping_close_up_lands_at_the_top_of_the_left_page() -> void:
	var held: Array = await _hold_journal(6)
	var view: BookView = held[0]
	var runner: GdUnitSceneRunner = held[1]
	view.reading.book.recipes_at = 4
	await press(runner, "jump")
	await press(runner, "move_down")
	assert_int(view.close_row()).is_equal(-1)

	await press(runner, "journal_recipes")

	assert_int(view.reading.left_index).is_equal(4)
	assert_int(view.close_page()).is_equal(-1)
	assert_int(view.close_row()).is_equal(1)
