extends GameTestSuite
## Seeded random runs of edits, good and bad, on every file. Each refused one changes
## nothing; each accepted one keeps the file's shape and brings no new mistake; and undoing
## them all gives back the very bytes it started with.

const SEED: int = 20261204
const STEPS: int = 30
const WORDS: Array[String] = ["Hm.", "Two: words -> here", "x [tag]", "  padded  ", "",
		"# not a comment", "’ é — ✓", "line\nbreak", "? maybe", "-> END", "[sound]"]


func test_random_edits_undo_to_the_same_bytes() -> void:
	var accepted: int = 0
	var refused: int = 0
	for path: String in DlgTestFiles.every_file():
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = SEED + path.get_file().hash()
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		var mistakes: int = document.errors().size()
		var undos: Array[DlgEdit] = []
		var states: PackedStringArray = PackedStringArray([original])
		for step: int in STEPS:
			var before: String = document.text()
			var version: int = document.version
			var undo: DlgEdit = _random_edit(document, random)
			var where: String = "%s step %d" % [path, step]
			if undo == null:
				refused += 1
				assert_str(document.last_error).override_failure_message(where).is_not_empty()
				assert_str(document.text()).override_failure_message(where).is_equal(before)
				assert_int(document.version).override_failure_message(where).is_equal(version)
			elif undo.is_empty():
				assert_str(document.text()).override_failure_message(where).is_equal(before)
			else:
				accepted += 1
				undos.append(undo)
				states.append(document.text())
				assert_int(document.errors().size()).override_failure_message(where) \
						.is_less_equal(mistakes)
				assert_str(DlgTestFiles.shape_broken(before, document.text())) \
						.override_failure_message(where).is_empty()
				if mistakes == 0:
					assert_array(DlgTestFiles.differences_from_parser(document)) \
							.override_failure_message(where).is_empty()

		var redos: Array[DlgEdit] = []
		for index: int in range(undos.size() - 1, -1, -1):
			redos.append(document.apply(undos[index]))
			assert_str(document.text()).override_failure_message("%s undo %d" % [path, index]) \
					.is_equal(states[index])
		assert_bool(document.to_bytes() == FileAccess.get_file_as_bytes(path)) \
				.override_failure_message(path).is_true()
		assert_bool(document.is_dirty).is_false()
		for index: int in range(redos.size() - 1, -1, -1):
			document.apply(redos[index])
		assert_str(document.text()).override_failure_message(path) \
				.is_equal(states[states.size() - 1])
	assert_int(accepted).is_greater(400)
	assert_int(refused).is_greater(50)


# One edit of any kind, on anything in the file, sometimes with arguments it should refuse.
func _random_edit(document: DlgDocument, random: RandomNumberGenerator) -> DlgEdit:
	var names: Array[StringName] = []
	for section: DlgSection in document.sections():
		names.append(section.name)
	var targets: Array[StringName] = names.duplicate()
	targets.append_array([&"END", &"nowhere"])
	var new_names: Array[StringName] = [&"zz_one", &"zz_two", &"zz_three", &"Bad Name", &"END"]
	new_names.append_array(names)
	var speakers: Array[StringName] = [&"twin", &"heron", &"narrator", &"", &"Bad Name"]
	var words: String = WORDS[random.randi() % WORDS.size()]
	var section_name: StringName = _pick_name(names, random)
	var section: DlgSection = document.section_named(section_name)
	var index: int = random.randi_range(0, section.statements.size() + 1) if section else 0
	match random.randi_range(0, 12):
		0:
			var line: DlgLine = _pick(document, DlgLine.Kind.SPOKEN, random)
			if line != null:
				return document.set_speaker(line.number, _pick_name(speakers, random))
		1:
			var line: DlgLine = _pick(document, DlgLine.Kind.SPOKEN, random)
			if line != null:
				return document.set_words(line.number, words)
		2:
			var line: DlgLine = _pick(document, DlgLine.Kind.REPLY, random)
			if line != null:
				return document.set_reply_text(line.number, words)
		3:
			var line: DlgLine = _pick(document, DlgLine.Kind.REPLY, random)
			if line != null:
				return document.set_reply_target(line.number, _pick_name(targets, random))
			line = _pick(document, DlgLine.Kind.JUMP, random)
			if line != null:
				return document.set_jump_target(line.number, _pick_name(targets, random))
		4:
			var line: DlgLine = _pick(document, DlgLine.Kind.CUE, random)
			if line != null:
				var choices: Array[PackedStringArray] = [PackedStringArray(["1.5"]),
						PackedStringArray(), PackedStringArray(["player", "mark"]),
						PackedStringArray(["a b"]), line.args + PackedStringArray(["cut"])]
				return document.set_cue_args(line.number, choices[random.randi() % choices.size()])
		5:
			return document.insert_line(section_name, index, _pick_name(speakers, random), words)
		6:
			match random.randi_range(0, 4):
				0:
					return document.insert_reply(section_name, index, words,
							_pick_name(targets, random))
				1:
					return document.insert_jump(section_name, index, _pick_name(targets, random))
				2:
					return document.insert_cue(section_name, index, &"wait", ["0.5"])
				3:
					return document.insert_set(section_name, index, &"home_new_flag")
				4:
					return document.insert_clear(section_name, index, &"home_new_flag")
		7, 8:
			var line: DlgLine = _pick_statement(document, random)
			if line != null:
				return document.remove_statement(line.number)
		9:
			var line: DlgLine = _pick_statement(document, random)
			if line != null and document.section_named(line.section) != null:
				var size: int = document.section_named(line.section).statements.size()
				return document.move_statement(line.number, random.randi_range(0, size))
		10:
			return document.add_section(_pick_name(new_names, random),
					_pick_name(names, random) if random.randf() < 0.7 else &"")
		11:
			return document.rename_section(section_name, _pick_name(new_names, random))
		12:
			return document.remove_section(section_name)
	return DlgEdit.new()


func _pick_name(names: Array[StringName], random: RandomNumberGenerator) -> StringName:
	return names[random.randi() % names.size()] if not names.is_empty() else &"start"


func _pick(document: DlgDocument, kind: DlgLine.Kind,
		random: RandomNumberGenerator) -> DlgLine:
	var found: Array[DlgLine] = []
	for line: DlgLine in document.all_lines():
		if line.kind == kind:
			found.append(line)
	return found[random.randi() % found.size()] if not found.is_empty() else null


func _pick_statement(document: DlgDocument, random: RandomNumberGenerator) -> DlgLine:
	var found: Array[DlgLine] = []
	for line: DlgLine in document.all_lines():
		if line.is_statement():
			found.append(line)
	return found[random.randi() % found.size()] if not found.is_empty() else null
