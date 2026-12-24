extends GameTestSuite
## Continue brings back the storm night (#811): the newest save wins, a save
## from before the shrine or another version is no save, and the title screen
## leads back to the shore.

const Checkpoint = preload("res://scripts/night/night_checkpoint.gd")
const Night = preload("res://scripts/night/night.gd")

var _pockets: Dictionary


func before_test() -> void:
	_pockets = Game.pockets.to_dict()
	Game.dialogue.reset()
	_forget()


func after_test() -> void:
	Checkpoint.continuing = false
	Game.set_hero_name("")
	Game.dialogue.reset()
	Game.pockets.restore(_pockets)
	_forget()


func test_there_is_nothing_to_continue_without_a_night() -> void:
	assert_bool(Checkpoint.is_latest()).is_false()


func test_a_night_kept_before_the_lantern_wakes_leaves_the_save_alone() -> void:
	SaveGame.write(SaveGame.capture(null, 0.5), SaveGame.HOME)
	Checkpoint.keep()
	assert_bool(Checkpoint.is_latest()).is_false()
	assert_str(String(SaveGame.where_of(SaveGame.read()))).is_equal("home")


func test_the_night_is_the_latest_until_you_sleep_aboard() -> void:
	Game.dialogue.set_flag(&"home_night_rescue")
	Checkpoint.keep()
	assert_bool(Checkpoint.is_latest()).is_true()
	assert_bool(SaveGame.write(SaveGame.capture(null, 0.5), SaveGame.SHIP)).is_true()
	assert_bool(Checkpoint.is_latest()).is_false()


func test_continue_goes_back_to_the_shore_with_the_night_so_far() -> void:
	for flag: StringName in [&"home_first_watch", &"home_night_rescue", &"home_night_beacon",
			&"home_night_door", &"home_night_quay"]:
		Game.dialogue.set_flag(flag)
	Game.set_hero_name("Ola")
	Checkpoint.keep()
	Game.set_hero_name("")
	Game.dialogue.reset()
	var flow: OpeningFlow = OpeningFlow.new()
	auto_free(flow)
	flow.auto_begin = false
	add_child(flow)
	flow.begin()
	await _until(func() -> bool: return flow.current == &"title")
	var menu: VoyageMenu = (flow.scene as TitleWaters).title.voyage_menu
	assert_bool(menu.has_save).is_true()
	(menu.find_child("Continue", true, false) as Button).pressed.emit()
	await _until(func() -> bool: return flow.current == &"home_waters")
	assert_array(flow.played).is_equal([&"title", &"home_waters"])
	assert_str(Game.hero_name).is_equal("Ola")
	var shore: HomeWaters = flow.scene as HomeWaters
	var night: Night = shore.get_node(^"Night") as Night
	for i: int in 600:
		if night.part == Night.Part.PIER:
			break
		await get_tree().physics_frame
	assert_int(night.part).is_equal(Night.Part.PIER)
	assert_bool(Game.dialogue.is_set(&"home_night_quay")).is_true()
	assert_bool(shore.walk.player.controls_enabled).is_true()
	assert_bool(Checkpoint.continuing).is_false()
	# Clem is there too, at your side and on the same ground.
	var clem: Crewmate = shore.get_node(^"Islanders/Twin") as Crewmate
	assert_bool(clem.is_present()).is_true()
	var apart: Vector3 = clem.global_position - shore.walk.player.global_position
	assert_float(Vector2(apart.x, apart.z).length()).is_between(0.6, 3.0)
	assert_float(absf(apart.y)).is_less(0.5)


func _forget() -> void:
	SaveGame.erase()


func test_trying_a_moment_never_touches_the_players_own_voyage() -> void:
	SaveGame.write(SaveGame.capture(null, 0.5), SaveGame.SHIP)
	var own: String = FileAccess.get_file_as_string(SaveGame.path)
	Game.dialogue.set_flag(&"home_night_rescue")
	Checkpoint.trying = &"cellar"
	Checkpoint.keep_a_copy()
	assert_str(String(Checkpoint.house_beat())).is_empty()
	Checkpoint.keep()
	assert_bool(Checkpoint.is_latest()).is_true()
	assert_str(FileAccess.get_file_as_string(SaveGame.path)).is_equal(own)
	Checkpoint.stop_trying()
	assert_str(Checkpoint.file()).is_equal(SaveGame.path)
	assert_bool(Checkpoint.is_latest()).is_false()


func test_a_night_quit_before_it_opened_does_not_skip_the_title_or_touch_a_voyage() -> void:
	SaveGame.write(SaveGame.capture(null, 0.5), SaveGame.SHIP)
	var own: String = FileAccess.get_file_as_string(SaveGame.path)
	Checkpoint.continuing = true
	var flow: OpeningFlow = OpeningFlow.new()
	auto_free(flow)
	flow.auto_begin = false
	add_child(flow)
	flow.begin()
	await _until(func() -> bool: return flow.current == &"title")
	var title: HomeTitle = (flow.scene as TitleWaters).title
	assert_int(title.phase).is_equal(HomeTitle.Phase.HELD)
	# However it comes to be passed over, a title nobody answered takes no slot.
	title.skip()
	await _until(func() -> bool: return flow.current == &"home_waters")
	flow.overture.skip()
	var home: HomeWaters = flow.scene as HomeWaters
	await _until(func() -> bool: return home.walk.conversation.is_active())
	assert_str(FileAccess.get_file_as_string(SaveGame.path)).is_equal(own)
	home.walk.conversation.stop()


# By the clock: files are read on other threads, however fast the frames go by.
func _until(so: Callable) -> void:
	var latest: int = Time.get_ticks_msec() + 60000
	while not so.call() and Time.get_ticks_msec() < latest:
		OS.delay_msec(4)
		await get_tree().physics_frame
	assert_bool(so.call()).override_failure_message("waited a minute for it").is_true()
