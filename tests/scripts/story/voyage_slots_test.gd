extends GameTestSuite
## Tests for the voyage slots (#877): each player's voyage is kept apart, the
## newest is found, a new one only replaces an old one once it has begun, and
## copies protect the real ones.


func before_test() -> void:
	use_test_saves()
	erase_test_save()


func after_test() -> void:
	use_test_saves()
	erase_test_save()
	Game.set_hero_name("")
	Game.set_look(PlayerLook.Body.BOY)


func test_voyages_do_not_touch_each_other() -> void:
	for slot: int in range(1, VoyageSlots.COUNT + 1):
		_begin(slot, "Ola" + "abc"[slot - 1])
	VoyageSlots.resume(2)
	SaveGame.write(SaveGame.capture(null, 0.5, null, PlayerLook.Body.GIRL, null, null, null,
			"Bea"), SaveGame.SHIP)
	VoyageSlots.erase(3)

	assert_str(VoyageSlots.summary(1).hero_name).is_equal("Olaa")
	assert_str(VoyageSlots.summary(2).hero_name).is_equal("Bea")
	assert_bool(VoyageSlots.summary(3).is_empty()).is_true()


func test_the_last_played_is_the_one_opened_last_even_with_nothing_kept_since() -> void:
	assert_int(VoyageSlots.last_played()).is_equal(0)
	_begin(1, "Ola")
	_begin(2, "Bea")
	assert_int(VoyageSlots.last_played()).is_equal(2)
	VoyageSlots.resume(1)
	assert_int(VoyageSlots.last_played()).is_equal(1)
	VoyageSlots.erase(1)
	assert_int(VoyageSlots.last_played()).is_equal(2)


func test_a_new_voyage_that_cannot_be_written_leaves_no_trace_of_the_old_player() -> void:
	_begin(1, "Ola")
	var blocked: String = VoyageSlots.path_of(1) + ".tmp"
	DirAccess.make_dir_absolute(blocked)
	_begin(1, "Bea")
	DirAccess.remove_absolute(blocked)
	assert_bool(VoyageSlots.summary(1).is_empty()).is_true()


func test_a_voyage_that_cannot_be_read_is_not_offered_but_keeps_its_slot() -> void:
	_scribble(1)
	assert_int(VoyageSlots.last_played()).is_equal(0)
	assert_int(VoyageSlots.first_empty()).is_equal(2)
	assert_bool(VoyageSlots.summary(1).can_continue()).is_false()
	_begin(2, "Ola")
	_begin(3, "Bea")
	assert_int(VoyageSlots.first_empty()).is_equal(0)


func test_beginning_over_a_voyage_leaves_nothing_of_the_old_one() -> void:
	_begin(1, "Ola")
	SaveGame.write(SaveGame.capture(null, 1.0, null, PlayerLook.Body.BOY, null, null, null,
			"Ola"), SaveGame.SHIP)
	_begin(1, "Bea")
	assert_str(VoyageSlots.summary(1).hero_name).is_equal("Bea")
	# Damaged later, it mustn't fall back to the old player's.
	_scribble(1)
	assert_int(SaveGame.state()).is_equal(SaveGame.State.DAMAGED)


func test_time_played_carries_on_from_the_save() -> void:
	VoyageSlots.use(1, 4000.0)
	SaveGame.write(SaveGame.capture(null, 1.0), SaveGame.SHIP)
	VoyageSlots.use(2)
	VoyageSlots.resume(1)
	assert_float(VoyageSlots.seconds_played()).is_between(4000.0, 4060.0)
	assert_str(VoyageSlots.summary(1).play_time()).is_equal("1 h 6 min")


func test_copies_start_the_same_and_protect_every_real_voyage() -> void:
	_begin(1, "Ola")
	_begin(2, "Bea")
	var real: Array[String] = [VoyageSlots.path_of(1), VoyageSlots.path_of(2)]
	var before: Array[String] = [_text(real[0]), _text(real[1])]

	assert_bool(VoyageSlots.use_copies()).is_true()
	assert_str(VoyageSlots.summary(1).hero_name).is_equal("Ola")
	assert_int(VoyageSlots.current).is_equal(2)
	for slot: int in range(1, VoyageSlots.COUNT + 1):
		_begin(slot, "Tom")
		VoyageSlots.erase(slot)

	assert_bool(VoyageSlots.use_copies()).is_false()
	assert_array([_text(real[0]), _text(real[1])]).is_equal(before)


func _begin(slot: int, called: String) -> void:
	Game.set_hero_name(called)
	VoyageSlots.begin(slot)


func _scribble(slot: int) -> void:
	var file: FileAccess = FileAccess.open(VoyageSlots.path_of(slot), FileAccess.WRITE)
	file.store_string("not a voyage {")
	file.close()


func _text(at: String) -> String:
	return FileAccess.get_file_as_string(at)
