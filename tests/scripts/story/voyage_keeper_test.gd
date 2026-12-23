extends GameTestSuite
## Saving and loading while you play (#878): only where the place lets you, by itself
## when it's time, and never over a voyage that isn't being played.

var _place: Place
var _keeper: VoyageKeeper
var _went_to: Array[String] = []


func before_test() -> void:
	use_test_saves()
	erase_test_save()
	Game.new_game()
	Game.set_hero_name("Ola")
	VoyageSlots.begin(1)
	_place = auto_free(Place.new())
	add_child(_place)
	_keeper = auto_free(VoyageKeeper.new())
	_went_to = []
	_keeper.changer = func(path: String) -> void: _went_to.append(path)
	add_child(_keeper)
	_keeper.set_process(false)


func after_test() -> void:
	OpeningFlow.straight_back = false
	VoyageSlots.being_played = false
	use_test_saves()
	erase_test_save()
	Game.new_game()


func test_it_saves_only_where_the_place_lets_you() -> void:
	_place.problem = "Not now."
	assert_bool(_keeper.save(VoyageSlots.Kind.QUICK)).is_false()
	assert_bool(VoyageKeeper.has_quick_save()).is_false()
	_place.problem = ""
	assert_bool(_keeper.save(VoyageSlots.Kind.QUICK)).is_true()
	assert_bool(VoyageKeeper.has_quick_save()).is_true()
	assert_bool(_keeper.would_lose_something()).is_false()


func test_it_says_how_long_ago_the_last_save_was() -> void:
	_keeper.save(VoyageSlots.Kind.QUICK)
	assert_str(VoyageKeeper.last_save_words()).is_equal(
			"Your last save was less than a minute ago.")
	assert_str(VoyageKeeper.how_long(65.0)).is_equal("1 minute")
	assert_str(VoyageKeeper.how_long(60.0 * 59.0)).is_equal("59 minutes")
	assert_str(VoyageKeeper.how_long(3600.0 * 2.5)).is_equal("2 hours")
	assert_str(VoyageKeeper.how_long(3600.0 * 24.0)).is_equal("1 day")


func test_after_a_save_that_failed_there_is_still_something_to_lose() -> void:
	_play(130.0)
	VoyageSlots.prefix = "user://no_such_folder/voyage"
	assert_bool(_keeper.save(VoyageSlots.Kind.QUICK)).is_false()
	assert_bool(_keeper.would_lose_something()).is_true()


func test_nothing_is_saved_when_no_voyage_is_being_played() -> void:
	VoyageSlots.being_played = false
	assert_bool(_keeper.save(VoyageSlots.Kind.QUICK)).is_false()
	_play(VoyageKeeper.AUTO_SECONDS * 2.0)
	assert_int(_autosaves()).is_equal(0)


func test_it_saves_by_itself_every_so_often_once_it_can() -> void:
	_place.problem = "Not now."
	_play(VoyageKeeper.AUTO_SECONDS + 1.0)
	assert_int(_autosaves()).is_equal(0)
	_place.problem = ""
	_play(1.0)
	assert_int(_autosaves()).is_equal(1)
	_play(VoyageKeeper.AUTO_SECONDS - 5.0)
	assert_int(_autosaves()).is_equal(1)


func test_it_saves_on_getting_somewhere_but_not_twice_running() -> void:
	_play(VoyageKeeper.AUTO_GAP + 1.0)
	_place.reached.emit()
	_play(0.1)
	assert_int(_autosaves()).is_equal(1)
	_place.reached.emit()
	_play(0.1)
	assert_int(_autosaves()).is_equal(1)
	_play(VoyageKeeper.AUTO_GAP)
	assert_int(_autosaves()).is_equal(2)


func test_loading_goes_back_to_that_save_and_stops_saving_here() -> void:
	_place.at = 1
	_keeper.save(VoyageSlots.Kind.MANUAL, 4)
	_place.at = 2
	_keeper.save(VoyageSlots.Kind.QUICK)
	assert_int(_at_now()).is_equal(2)
	assert_bool(_keeper.load_from(
			VoyageSlots.file_of(1, VoyageSlots.Kind.MANUAL, 4))).is_true()
	assert_int(_at_now()).is_equal(1)
	assert_array(_went_to).is_equal([OpeningFlow.FLOW_SCENE])
	assert_bool(OpeningFlow.straight_back).is_true()
	assert_bool(_keeper.save(VoyageSlots.Kind.QUICK)).is_false()


func test_a_save_that_cannot_be_read_changes_nothing() -> void:
	_keeper.save(VoyageSlots.Kind.QUICK)
	assert_bool(_keeper.load_from(
			VoyageSlots.file_of(1, VoyageSlots.Kind.MANUAL, 9))).is_false()
	assert_array(_went_to).is_empty()
	assert_bool(VoyageSlots.being_played).is_true()


func _play(seconds: float) -> void:
	_keeper._process(seconds)


func _autosaves() -> int:
	var count: int = 0
	for number: int in range(1, VoyageSlots.HOLDS[VoyageSlots.Kind.AUTO] + 1):
		if SaveGame.state(VoyageSlots.file_of(1, VoyageSlots.Kind.AUTO, number)) \
				== SaveGame.State.READY:
			count += 1
	return count


func _at_now() -> int:
	return str(SaveGame.read().get("at", 0)).to_int()


class Place:
	extends Node

	signal reached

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

	func unused() -> void:
		reached.emit()
