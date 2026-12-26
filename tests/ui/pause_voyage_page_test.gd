extends GameTestSuite
## The pause screen's Voyage page and the quick keys (#878): save in a place of your
## own, go back to any save, and be asked before anything is lost.

var _runner: GdUnitSceneRunner
var _screen: PauseScreen
var _place: Place
var _went_to: Array[String] = []


func before_test() -> void:
	use_test_saves()
	erase_test_save()
	Game.new_game()
	Game.set_hero_name("Ola")
	VoyageSlots.begin(1)
	var player: Player3D = new_player_3d_on_floor()
	new_conversation(player)
	var hud: Hud3D = new_hud_3d(player)
	_place = Place.new()
	player.get_parent().add_child(_place)
	_screen = hud.find_child("PauseScreen", true, false) as PauseScreen
	_went_to = []
	_screen.changer = func(path: String) -> void: _went_to.append(path)
	_runner = scene_runner(player.get_parent())
	await physics_ticks(_runner, 10)


func after_test() -> void:
	get_tree().paused = false
	OpeningFlow.straight_back = false
	VoyageSlots.being_played = false
	use_test_saves()
	erase_test_save()
	Game.new_game()
	# The rows listed again are freed at the end of the frame.
	await get_tree().process_frame


func test_a_save_of_your_own_goes_where_you_choose_and_asks_before_writing_over_it() -> void:
	_screen.open(PauseScreen.Page.VOYAGE)
	_place.at = 1
	_row(3).pressed.emit()
	assert_int(_kept(VoyageSlots.Kind.MANUAL, 3)).is_equal(1)
	_place.at = 2
	_row(3).pressed.emit()
	_answer(false)
	assert_int(_kept(VoyageSlots.Kind.MANUAL, 3)).is_equal(1)
	assert_bool(get_tree().paused).is_true()
	_row(3).pressed.emit()
	_answer(true)
	assert_int(_kept(VoyageSlots.Kind.MANUAL, 3)).is_equal(2)
	assert_bool(_screen.is_open()).is_true()
	assert_bool(get_tree().paused).is_true()


func test_where_you_cannot_save_you_can_still_load() -> void:
	_screen.open(PauseScreen.Page.VOYAGE)
	(_node("QuickSave") as Button).pressed.emit()
	_screen.close()
	_place.problem = "Not now."
	_screen.open(PauseScreen.Page.VOYAGE)
	assert_bool((_node("QuickSave") as Button).disabled).is_true()
	assert_bool((_node("QuickLoad") as Button).disabled).is_false()
	(_node("SaveTab") as Button).pressed.emit()
	for row: Button in _rows():
		assert_bool(row.disabled).is_true()


func test_the_quick_keys_save_and_go_back() -> void:
	_place.at = 5
	await _key(KEY_F5)
	assert_int(_kept(VoyageSlots.Kind.QUICK)).is_equal(5)
	assert_bool(_screen.is_open()).is_false()
	_keeper()._since_saved = 60.0
	await _key(KEY_F9)
	# No, and you're playing again.
	_answer(false)
	assert_bool(_screen.is_open()).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_array(_went_to).is_empty()
	await _key(KEY_F9)
	_answer(true)
	assert_array(_went_to).is_equal([OpeningFlow.FLOW_SCENE])
	assert_bool(get_tree().paused).is_false()


func test_the_quick_buttons_name_their_keys_only_at_the_keyboard() -> void:
	_screen.open(PauseScreen.Page.VOYAGE)
	var quick: Button = _node("QuickSave") as Button
	assert_str(InputGlyphs.spoken(quick.text)).is_equal("Quick save F5")

	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.pressed = true
	InputGlyphs.note(press)
	await get_tree().process_frame

	assert_str(quick.text).is_equal("Quick save")


func test_loading_with_no_quick_save_does_nothing() -> void:
	await _key(KEY_F9)
	assert_bool(_screen.is_open()).is_false()
	assert_array(_went_to).is_empty()


func test_the_load_list_has_every_save_newest_first() -> void:
	for kind: VoyageSlots.Kind in [VoyageSlots.Kind.MANUAL, VoyageSlots.Kind.AUTO,
			VoyageSlots.Kind.QUICK]:
		_keeper().save(kind)
	_screen.open(PauseScreen.Page.VOYAGE)
	(_node("LoadTab") as Button).pressed.emit()
	var names: Array[String] = []
	for row: Button in _rows():
		names.append((row.get_node(^"Name") as Label).text)
	assert_array(names).is_equal(["Quick save", "Autosave", "Save 1"])


func _keeper() -> VoyageKeeper:
	return _screen.find_children("*", "VoyageKeeper", false, false)[0] as VoyageKeeper


func _node(called: String) -> Node:
	return _screen.find_child(called, true, false)


func _rows() -> Array[Button]:
	return (_screen.find_children("*", "SaveList", true, false)[0] as SaveList).rows()


func _row(number: int) -> Button:
	return _rows()[number - 1]


func _answer(yes: bool) -> void:
	(_node("YesButton" if yes else "NoButton") as Button).pressed.emit()


func _kept(kind: VoyageSlots.Kind, number: int = 1) -> int:
	return str(SaveGame.read(VoyageSlots.file_of(1, kind, number)).get("at", 0)).to_int()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


class Place:
	extends Node

	var problem: String = ""
	var at: int = 0

	func _init() -> void:
		add_to_group(HomeKeeper.GROUP)

	func why_not() -> String:
		return problem

	func where() -> StringName:
		return SaveGame.EVENING

	func capture() -> Dictionary:
		var data: Dictionary = SaveGame.capture(null, 1.0)
		data["at"] = at
		return data
