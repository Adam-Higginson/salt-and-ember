extends GameTestSuite

const Logbook = preload("res://scripts/first_voyage/logbook.gd")


func test_every_material_can_be_first_and_cannot_duplicate() -> void:
	for first: String in Logbook.MATERIALS:
		var book: Logbook = Logbook.new()
		assert_bool(book.collect(first)).is_true()
		assert_bool(book.collect(first)).is_false()
		assert_bool(book.collect("rope")).is_false()
		for other: String in Logbook.MATERIALS:
			book.collect(other)
		assert_int(book.stores.size()).is_equal(Logbook.MATERIALS.size())
		assert_bool(book.unread).is_false()


func test_isolated_checkpoint_preserves_first_row_and_unread_revision() -> void:
	var book: Logbook = Logbook.new()
	book.prefix = "user://test_m1_%d" % OS.get_process_id()
	var campaign: String = VoyageSlots.prefix
	book.collect("wax")
	book.take_oars()
	assert_bool(book.keep({"done": true}, {"aboard": true}, Vector3.UP)).is_true()
	assert_str(VoyageSlots.prefix).is_equal(campaign)
	var fresh: Logbook = Logbook.new()
	fresh.prefix = book.prefix
	var data: Dictionary = fresh.resume()
	assert_bool(data["rowing"]["aboard"]).is_true()
	assert_bool(fresh.unread).is_true()
	assert_bool(fresh.stores.has("wax")).is_true()
	fresh.unread = false
	fresh.take_oars()
	assert_bool(fresh.unread).is_false()
	for path: String in ["%s_%d.save", "%s_%d_quick_1.save"]:
		var file: String = path % [book.prefix, VoyageSlots.current]
		SaveGame.erase(file)
		SaveGame.erase_backup(file)
