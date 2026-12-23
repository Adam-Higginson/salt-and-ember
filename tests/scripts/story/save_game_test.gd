extends GameTestSuite
## Tests for keeping the voyage: what's saved, reading it back, nothing (not a
## crash) when there's no save or it's garbled, sleeping saves, and starting
## again picks up where you left off.


func before_test() -> void:
	SaveGame.erase()


func after_test() -> void:
	SaveGame.erase()
	Game.set_look(PlayerLook.Body.BOY)


func test_a_voyage_saves_and_reads_back() -> void:
	var time: TimeOfDay = TimeOfDay.new()
	auto_free(time)
	time.day = 4

	assert_bool(SaveGame.write(SaveGame.capture(time, 0.6))).is_true()
	var data: Dictionary = SaveGame.read()

	assert_bool(data.has("memories")).is_false()
	var day: int = data["day"]
	var morning: bool = data["morning"]
	var warmth: float = data["warmth"]
	assert_int(day).is_equal(4)
	assert_bool(morning).is_false()
	assert_float(warmth).is_equal_approx(0.6, 0.001)


func test_no_save_or_a_garbled_one_reads_as_nothing() -> void:
	assert_bool(SaveGame.exists()).is_false()

	var file: FileAccess = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string("not a voyage {")
	file.close()

	assert_dict(SaveGame.read()).is_empty()


func test_a_save_with_memories_of_home_in_it_still_restores() -> void:
	var time: TimeOfDay = TimeOfDay.new()
	auto_free(time)

	SaveGame.restore({"memories": ["first_catch"], "day": 3, "morning": true}, time, null)

	assert_int(time.day).is_equal(3)
	assert_bool(time.is_morning()).is_true()


func test_sleeping_saves_the_voyage() -> void:
	var rig: Array[Node3D] = new_moored_ship_with_player(Vector3(4.0, 1.05, 13.95))
	var ship: Ship = rig[0] as Ship
	var time: TimeOfDay = TimeOfDay.new()
	ship.get_parent().add_child(time)
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())
	var bedside: Bedside = ship.get_node("BunkRoom/Bedside") as Bedside
	(bedside.get_node("ScreenFade") as ScreenFade).fade_seconds = 0.05
	bedside.sleep_seconds = 0.05
	await physics_ticks(runner, 2)

	await bedside.sleep(rig[1] as Player3D)

	var data: Dictionary = SaveGame.read()
	var morning: bool = data["morning"]
	var day: int = data["day"]
	assert_bool(morning).is_true()
	assert_int(day).is_equal(2)


func test_starting_again_carries_on_the_voyage() -> void:
	SaveGame.write({"version": SaveGame.VERSION, "memories": ["first_catch"], "day": 5,
			"morning": true, "warmth": 0.5})
	var rig: Array[Node3D] = new_moored_ship_with_player(Vector3(0, 5.35, 7.5))
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var time: TimeOfDay = TimeOfDay.new()
	ship.get_parent().add_child(time)
	var opening: Opening = Opening.new()
	opening.player = player
	opening.ship = ship
	opening.title_seconds = 0.1
	var fade: ScreenFade = (load("res://ui/screen_fade.tscn") as PackedScene).instantiate() \
			as ScreenFade
	fade.name = "ScreenFade"
	fade.fade_seconds = 0.1
	opening.add_child(fade)
	ship.get_parent().add_child(opening)
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())

	await physics_ticks(runner, 40)

	assert_int(time.day).is_equal(5)
	assert_bool(time.is_morning()).is_true()
	var spirit: LanternSpirit = player.get_node("LanternSpirit") as LanternSpirit
	assert_float(spirit.warmth).is_less(0.6)
	assert_bool(spirit.saying() in moment_lines(&"returned")).is_true()


func test_what_conversations_remember_is_saved_and_comes_back() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"ship_met_heron")
	state.add(&"talked.heron", 3)

	assert_bool(SaveGame.write(SaveGame.capture(null, 1.0, state))).is_true()
	var other: DialogueState = DialogueState.new()
	other.set_flag(&"stale")
	SaveGame.restore(SaveGame.read(), null, null, other)

	assert_bool(other.is_set(&"ship_met_heron")).is_true()
	assert_int(other.value(&"talked.heron")).is_equal(3)
	assert_bool(other.is_set(&"stale")).is_false()


func test_a_save_from_before_conversations_still_loads() -> void:
	var old: Dictionary = SaveGame.capture(null, 0.7)
	old.erase("flags")
	assert_bool(SaveGame.write(old)).is_true()
	var state: DialogueState = DialogueState.new()

	var data: Dictionary = SaveGame.read()
	SaveGame.restore(data, null, null, state)

	assert_bool(data.is_empty()).is_false()
	assert_dict(state.to_dict()).is_empty()


func test_who_you_are_is_saved_and_read_back() -> void:
	assert_bool(SaveGame.write(SaveGame.capture(null, 1.0, null,
			PlayerLook.Body.GIRL))).is_true()

	assert_int(SaveGame.look_of(SaveGame.read())).is_equal(PlayerLook.Body.GIRL)


func test_your_name_is_saved_and_read_back() -> void:
	assert_bool(SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY,
			null, null, null, "Zoë"))).is_true()

	assert_str(SaveGame.name_of(SaveGame.read())).is_equal("Zoë")


func test_a_save_with_no_usable_name_has_the_default() -> void:
	for data: Dictionary in [{}, {"name": ""}, {"name": "{42}"}]:
		assert_str(SaveGame.name_of(data)).is_equal(PlayerName.DEFAULT)


func test_a_save_from_before_looks_were_chosen_is_a_boy() -> void:
	var old: Dictionary = SaveGame.capture(null, 0.7)
	old.erase("look")

	assert_int(SaveGame.look_of(old)).is_equal(PlayerLook.Body.BOY)


func test_starting_again_you_are_who_you_were() -> void:
	SaveGame.write({"version": SaveGame.VERSION, "memories": [], "day": 2,
			"morning": true, "warmth": 1.0, "look": "girl"})
	var rig: Array[Node3D] = new_moored_ship_with_player(Vector3(0, 5.35, 7.5))
	var ship: Ship = rig[0] as Ship
	var player: Player3D = rig[1] as Player3D
	var opening: Opening = Opening.new()
	opening.player = player
	opening.ship = ship
	opening.title_seconds = 0.1
	var fade: ScreenFade = (load("res://ui/screen_fade.tscn") as PackedScene).instantiate() \
			as ScreenFade
	fade.name = "ScreenFade"
	fade.fade_seconds = 0.1
	opening.add_child(fade)
	ship.get_parent().add_child(opening)
	var runner: GdUnitSceneRunner = scene_runner(ship.get_parent())

	await physics_ticks(runner, 10)

	assert_int(Game.look).is_equal(PlayerLook.Body.GIRL)


func test_a_save_from_the_old_opening_counts_as_no_save() -> void:
	# Before #232 saves were version 1: the new opening starts instead.
	SaveGame.write({"version": 1, "day": 5, "morning": true, "warmth": 1.0, "flags": {}})
	assert_dict(SaveGame.read()).is_empty()
	assert_bool(SaveGame.exists()).is_false()
	assert_int(SaveGame.VERSION).is_greater(1)
	SaveGame.write(SaveGame.capture(null, 1.0))
	assert_bool(SaveGame.exists()).is_true()


func test_a_damaged_save_falls_back_to_the_one_before() -> void:
	SaveGame.write(SaveGame.capture(null, 0.25))
	SaveGame.write(SaveGame.capture(null, 0.75))
	_scribble(SaveGame.path)
	assert_float(_warmth()).is_equal_approx(0.25, 0.001)
	assert_int(SaveGame.state()).is_equal(SaveGame.State.READY)

	# Saving over the damaged one mustn't cost the good one behind it.
	SaveGame.write(SaveGame.capture(null, 0.5))
	assert_float(_warmth()).is_equal_approx(0.5, 0.001)
	_scribble(SaveGame.path)
	assert_float(_warmth()).is_equal_approx(0.25, 0.001)


func test_a_file_says_what_is_wrong_with_it() -> void:
	assert_int(SaveGame.state()).is_equal(SaveGame.State.EMPTY)
	_scribble(SaveGame.path)
	assert_int(SaveGame.state()).is_equal(SaveGame.State.DAMAGED)
	SaveGame.write({"version": SaveGame.VERSION - 1})
	assert_int(SaveGame.state()).is_equal(SaveGame.State.OTHER_VERSION)
	SaveGame.write({"version": SaveGame.VERSION})
	assert_int(SaveGame.state()).is_equal(SaveGame.State.READY)


func test_a_save_that_cannot_be_written_leaves_the_old_one_alone() -> void:
	SaveGame.write(SaveGame.capture(null, 0.25))
	# A folder where the new save is first written stops it.
	var blocked: String = SaveGame.path + ".tmp"
	DirAccess.make_dir_absolute(blocked)
	assert_bool(SaveGame.write(SaveGame.capture(null, 0.75))).is_false()
	DirAccess.remove_absolute(blocked)
	assert_float(_warmth()).is_equal_approx(0.25, 0.001)


func _warmth() -> float:
	return SaveGame.read().get("warmth", -1.0)


func _scribble(at: String) -> void:
	var file: FileAccess = FileAccess.open(at, FileAccess.WRITE)
	file.store_string("not a voyage {")
	file.close()
