extends GameTestSuite
## Opening a file and saving it unchanged gives the same bytes, and the model reads it as
## the game does.


func test_every_conversation_saves_byte_for_byte() -> void:
	var paths: PackedStringArray = DlgTestFiles.game_files()
	assert_int(paths.size()).is_greater_equal(27)
	assert_int(DlgTestFiles.fixture_files().size()).is_equal(4)

	for path: String in DlgTestFiles.every_file():
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var document: DlgDocument = DlgDocument.load_file(path)

		assert_bool(document.to_bytes() == bytes).override_failure_message(path).is_true()
		assert_bool(document.text().to_utf8_buffer() == bytes).override_failure_message(path) \
				.is_true()
		assert_str(document.text_hash()).is_equal(FileAccess.get_sha256(path))
		assert_str(document.saved_hash).is_equal(document.text_hash())
		assert_bool(document.is_dirty).is_false()
		assert_str(document.read_only_reason).is_empty()


func test_the_model_reads_every_conversation_as_the_game_does() -> void:
	for path: String in DlgTestFiles.game_files():
		var document: DlgDocument = DlgDocument.load_file(path)

		assert_array(document.errors()).override_failure_message(path).is_empty()
		assert_array(DlgTestFiles.differences_from_parser(document)) \
				.override_failure_message("%s: %s"
				% [path, DlgTestFiles.differences_from_parser(document)]).is_empty()


func test_remark_files_are_known_by_their_name() -> void:
	var ambient: DlgDocument = DlgDocument.load_file("res://data/dialogue/ambient.dlg")
	var heron: DlgDocument = DlgDocument.load_file("res://data/dialogue/heron.dlg")

	assert_bool(ambient.is_remarks).is_true()
	assert_bool(heron.is_remarks).is_false()
	assert_object(DlgDocument.load_file("res://data/dialogue/nobody.dlg")).is_null()


func test_the_fixtures_still_have_what_they_test() -> void:
	var crlf: String = _text_of("crlf")
	assert_int(crlf.count("\r\n")).is_equal(crlf.count("\n"))
	assert_int(crlf.count("\r\n")).is_greater(10)

	var bom: PackedByteArray = FileAccess.get_file_as_bytes(_path_of("bom"))
	assert_array(Array(bom.slice(0, 3))).is_equal([0xEF, 0xBB, 0xBF])
	assert_bool(_text_of("bom").contains("\r")).is_false()

	assert_bool(_text_of("no_final_newline").ends_with("\n")).is_false()

	var awkward: String = _text_of("awkward")
	assert_bool(awkward.contains("\t")).is_true()
	assert_bool(awkward.contains("comment\n")).is_true()
	assert_bool(awkward.ends_with("END")).is_true()


func test_the_model_reads_the_fixtures_as_the_game_does() -> void:
	for name: String in ["crlf", "bom", "no_final_newline"]:
		var document: DlgDocument = DlgDocument.load_file(_path_of(name))

		assert_array(document.errors()).override_failure_message(name).is_empty()
		assert_array(DlgTestFiles.differences_from_parser(document)) \
				.override_failure_message(name).is_empty()


func test_one_change_to_an_awkward_file_keeps_its_spacing() -> void:
	var document: DlgDocument = DlgDocument.load_file(_path_of("awkward"))
	var before: String = document.text()

	var line: DlgLine = document.line_at(5)
	assert_str(line.text).is_equal("Spaced out, with an ’ and a é.")
	var undo: DlgEdit = document.set_words(5, "Closer.")

	assert_object(undo).is_not_null()
	assert_str(document.text()).is_equal(
			before.replace("Spaced out, with an ’ and a é.", "Closer."))
	document.apply(undo)
	assert_str(document.text()).is_equal(before)


func test_a_file_that_isnt_utf8_is_only_ever_read() -> void:
	var bytes: PackedByteArray = "~ start\ntwin: Hm.\n".to_utf8_buffer()
	bytes.append(0xFF)
	var document: DlgDocument = DlgDocument.from_bytes(bytes)

	assert_str(document.read_only_reason).is_not_empty()
	assert_object(document.set_words(2, "No.")).is_null()
	assert_str(document.last_error).is_equal(document.read_only_reason)
	assert_object(document.add_section(&"more")).is_null()
	assert_bool(document.to_bytes() == bytes).is_true()
	assert_bool(document.is_dirty).is_false()


func _path_of(name: String) -> String:
	return "%s/%s.dlg" % [DlgTestFiles.FIXTURES, name]


func _text_of(name: String) -> String:
	return DlgDocument.load_file(_path_of(name)).text()
