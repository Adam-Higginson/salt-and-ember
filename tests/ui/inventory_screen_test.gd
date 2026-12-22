extends GameTestSuite
## Tests for the inventory screen (#546): opening and closing, what it shows
## of the toolbar and the things worn, and when it refuses to open.

var _runner: GdUnitSceneRunner
var _player: Player3D
var _screen: PauseScreen
var _things: InventoryScreen


func before_test() -> void:
	Game.pockets.reset()
	_player = new_player_3d_on_floor()
	var hud: Hud3D = new_hud_3d(_player)
	_screen = hud.find_child("PauseScreen", true, false) as PauseScreen
	_things = hud.find_child("InventoryScreen", true, false) as InventoryScreen
	_runner = scene_runner(_player.get_parent())
	await physics_ticks(_runner, 10)


func after_test() -> void:
	# A failing test could leave the game paused, which would stall later suites.
	get_tree().paused = false
	Game.pockets.reset()


# --- Opening and closing ------------------------------------------------------

func test_starts_hidden_and_works_while_paused() -> void:
	assert_bool(_screen.is_open()).is_false()
	assert_int(_screen.process_mode).is_equal(Node.PROCESS_MODE_ALWAYS)


func test_the_inventory_press_opens_it_and_pauses() -> void:
	await _tap(&"inventory")
	assert_bool(_screen.is_open()).is_true()
	assert_bool(get_tree().paused).is_true()


func test_the_press_that_opened_it_does_not_close_it() -> void:
	await _tap(&"inventory")
	await get_tree().process_frame
	assert_bool(_screen.is_open()).is_true()


func test_the_inventory_press_closes_it_and_unpauses() -> void:
	await _tap(&"inventory")
	await _tap(&"inventory")
	assert_bool(_screen.is_open()).is_false()
	assert_bool(get_tree().paused).is_false()


func test_cancel_closes_it() -> void:
	_screen.open()
	await get_tree().process_frame
	await get_tree().process_frame
	await _tap(&"ui_cancel")
	assert_bool(_screen.is_open()).is_false()
	assert_bool(get_tree().paused).is_false()


# --- When it won't open -------------------------------------------------------

func test_refuses_while_the_tree_is_already_paused() -> void:
	get_tree().paused = true
	_screen.open()
	assert_bool(_screen.is_open()).is_false()


func test_refuses_while_the_player_cannot_act() -> void:
	# Conversations, cutscenes, books and chopping all switch the controls off.
	_player.controls_enabled = false
	_screen.open()
	assert_bool(_screen.is_open()).is_false()


func test_refuses_over_an_open_book() -> void:
	var books: BookView = BookView.find(_screen)
	var book: Book = load("res://data/books/fire_spirits.tres") as Book
	assert_bool(books.open(book)).is_true()
	_screen.open()
	assert_bool(_screen.is_open()).is_false()


# --- The press that ends something else ---------------------------------------

func test_the_cancel_that_closes_a_container_does_not_open_it() -> void:
	var panel: ContainerPanel = (load("res://ui/container_panel.tscn") as PackedScene) \
			.instantiate() as ContainerPanel
	_player.get_parent().add_child(panel)
	panel.open("Fridge", StorageContents.new(Item.StorageKind.FRIDGE, 12), _player.toolbar)
	await get_tree().process_frame
	await get_tree().process_frame
	await _tap(&"ui_cancel")
	assert_bool(panel.is_open()).is_false()
	assert_bool(_screen.is_open()).is_false()


func test_the_cancel_that_stops_chopping_does_not_open_it() -> void:
	var counter: Counter3D = (load("res://scenes/prototype/props/counter.tscn") as PackedScene) \
			.instantiate() as Counter3D
	counter.start_item = Catalog.load_default().find_item(&"chopping_board")
	_player.get_parent().add_child(counter)
	counter.slot.get_item().contents.add_item(_piece(&"tomato"))
	await physics_ticks(_runner, 2)
	var knife: HandTool = load("res://data/tools/chefs_knife.tres") as HandTool
	assert_bool(counter.start_chopping(_player, knife)).is_true()
	await _tap(&"ui_cancel")
	assert_bool(counter.is_chopping()).is_false()
	assert_bool(_screen.is_open()).is_false()


# --- The boxes ----------------------------------------------------------------

func test_the_first_row_mirrors_the_toolbar_in_slot_order() -> void:
	# The player starts with the knife in the first slot.
	var knife: HandTool = load("res://data/tools/chefs_knife.tres") as HandTool
	_player.toolbar.add_tool(knife)
	_player.toolbar.add(_piece(&"tomato"))
	_player.toolbar.add(_piece(&"plate"))
	# The hands swap what they hold; let the old one be freed.
	await physics_ticks(_runner, 1)
	_screen.open()
	var titles: Array[String] = []
	for i: int in 3:
		titles.append(_things.get_slots()[i].note.title)
	assert_array(titles).contains_exactly(
			["Grandad's Knife", "Tomato", "Plate"])
	assert_object(_things.get_slots()[3].note).is_null()


func test_the_other_rows_are_locked() -> void:
	_screen.open()
	var slots: Array[InventorySlot] = _things.get_slots()
	assert_int(slots.size()).is_equal(InventoryScreen.COLUMNS * InventoryScreen.ROWS)
	for i: int in range(InventoryScreen.COLUMNS, slots.size()):
		assert_bool(slots[i].disabled).is_true()
		assert_int(slots[i].focus_mode).is_equal(Control.FOCUS_NONE)


func test_the_box_you_hold_has_focus_and_no_card_shows_yet() -> void:
	_player.toolbar.add(_piece(&"tomato"))
	_screen.open()
	assert_bool(_things.get_slots()[_player.toolbar.selected_index].has_focus()).is_true()
	assert_object(_card().note()).is_null()


func test_picking_a_box_shows_its_card() -> void:
	_player.toolbar.add(_piece(&"tomato"))
	_player.toolbar.add(_piece(&"onion"))
	await physics_ticks(_runner, 1)
	_screen.open()
	_things.get_slots()[1].grab_focus()
	assert_str(_card().note().title).is_equal("Tomato")
	_things.get_slots()[2].grab_focus()
	assert_str(_card().note().title).is_equal("Onion")
	assert_str(_card().note().lore).is_not_empty()
	_things.get_slots()[5].grab_focus()
	assert_object(_card().note()).is_null()


func test_pressing_the_box_already_held_shows_its_card() -> void:
	_screen.open()
	var held: InventorySlot = _things.get_slots()[_player.toolbar.selected_index]
	held.pressed.emit()
	assert_str(_card().note().title).is_equal("Grandad's Knife")


func test_picking_the_same_box_again_puts_its_card_away() -> void:
	_screen.open()
	var held: InventorySlot = _things.get_slots()[_player.toolbar.selected_index]
	held.pressed.emit()
	assert_bool(_card().visible).is_true()
	held.pressed.emit()
	assert_bool(_card().visible).is_false()
	held.pressed.emit()
	assert_bool(_card().visible).is_true()


func test_accepting_on_a_focused_frame_shows_its_card_again() -> void:
	_screen.open()
	var frame: InventoryFrame = _frame("OffHandFrame")
	frame.grab_focus()
	_card().hide()
	var accept: InputEventAction = InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	frame.gui_input.emit(accept)
	assert_str(_card().note().title).is_equal("Off hand")


func test_the_figure_stands_still_until_the_screen_opens() -> void:
	var doll: InventoryDoll = _screen.find_child("Doll", true, false) as InventoryDoll
	assert_int(doll.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_screen.open()
	assert_int(doll.process_mode).is_not_equal(Node.PROCESS_MODE_DISABLED)
	_screen.close()
	assert_int(doll.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)


func test_refuses_while_a_book_is_still_fading_shut() -> void:
	var books: BookView = BookView.find(_screen)
	books.open(load("res://data/books/fire_spirits.tres") as Book)
	books.close()
	_screen.open()
	assert_bool(_screen.is_open()).is_false()


# --- The frames ---------------------------------------------------------------

func test_the_off_hand_holds_the_pan_you_carry() -> void:
	_screen.open()
	assert_bool(_frame("OffHandFrame").filled).is_false()
	_screen.close()
	_player.toolbar.add(_piece(&"frying_pan"))
	_screen.open()
	assert_bool(_frame("OffHandFrame").filled).is_true()
	assert_str(_frame("OffHandFrame").note.title).is_equal("Frying Pan")


func test_the_keepsake_frame_shows_the_latest_and_names_the_others() -> void:
	Game.pockets.keep(&"shell")
	Game.pockets.keep(&"brass_cap")
	_screen.open()
	var note: InventoryNote = _frame("KeepsakeFrame").note
	assert_str(note.title).is_equal("Brass lantern cap")
	assert_array(Array(note.stats)).contains(["Also: Rock pool shell"])


func test_every_keepsake_in_the_world_is_written_up() -> void:
	for id: StringName in [&"shell", &"brass_cap", &"twins_flag"]:
		var kept: Keepsake = InventoryFacts.keepsake(id)
		assert_object(kept).is_not_null()
		assert_str(kept.lore).is_not_empty()
		assert_object(kept.model).is_not_null()


func test_the_worn_frames_name_the_clothes_for_each_look_and_outfit() -> void:
	for look: PlayerLook.Body in [PlayerLook.Body.BOY, PlayerLook.Body.GIRL]:
		var everyday: CharacterOutfit = InventoryFacts.worn(null, false, look)
		assert_str(InventoryFacts.for_outfit(everyday).title).is_equal("Everyday clothes")
		assert_str(InventoryFacts.for_boots(everyday).title).is_equal("Everyday boots")
	assert_str(InventoryFacts.for_outfit(InventoryFacts.worn(
			null, true, PlayerLook.Body.BOY)).title).is_equal(InventoryFacts.UNDRESSED_TITLE)
	for path: String in ["res://data/art/outfits/kid_boy_sea.tres",
			"res://data/art/outfits/kid_girl_sea.tres"]:
		var sea: CharacterOutfit = load(path) as CharacterOutfit
		assert_str(InventoryFacts.for_outfit(sea).title).is_equal("Sea coat")


func test_the_d_pad_crosses_between_the_frames_and_the_boxes() -> void:
	_screen.open()
	var keepsake: InventoryFrame = _frame("KeepsakeFrame")
	var off_hand: InventoryFrame = _frame("OffHandFrame")
	var slots: Array[InventorySlot] = _things.get_slots()
	assert_object(keepsake.find_valid_focus_neighbor(SIDE_RIGHT)).is_same(off_hand)
	assert_object(off_hand.find_valid_focus_neighbor(SIDE_LEFT)).is_same(_frame("BootsFrame"))
	assert_object(keepsake.find_valid_focus_neighbor(SIDE_BOTTOM)).is_same(slots[0])
	assert_object(slots[0].find_valid_focus_neighbor(SIDE_TOP)).is_same(keepsake)
	assert_object(slots[11].find_valid_focus_neighbor(SIDE_TOP)).is_same(off_hand)


# --- The figure ---------------------------------------------------------------

func test_dragging_turns_the_figure() -> void:
	_screen.open()
	var doll: InventoryDoll = _screen.find_child("Doll", true, false) as InventoryDoll
	var before: float = doll.turned()
	var press_down: InputEventMouseButton = InputEventMouseButton.new()
	press_down.button_index = MOUSE_BUTTON_LEFT
	press_down.pressed = true
	var drag: InputEventMouseMotion = InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(20, 0)
	doll._gui_input(press_down)
	doll._gui_input(drag)
	assert_float(doll.turned()).is_not_equal(before)


# --- Helpers ------------------------------------------------------------------

func _tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _piece(id: StringName) -> ItemInstance:
	return ItemInstance.new(Catalog.load_default().find_item(id))


func _card() -> InventoryCard:
	return _screen.find_child("Card", true, false) as InventoryCard


func _frame(called: String) -> InventoryFrame:
	return _screen.find_child(called, true, false) as InventoryFrame
