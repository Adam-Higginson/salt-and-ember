extends GameTestSuite
## On every conversation and fixture, each kind of single edit changes exactly the lines it
## should and nothing else, brings no new mistake, and undoes to the same bytes. What each
## edit should give is worked out here from the raw text, not from the model.

const WORDS: String = "A new line."
## What each new statement should look like, in the files' own spacing.
const NEW_STATEMENTS: Array[String] = ["someone: A new line.", "- A new reply -> END", "-> END",
		"@wait 0.5", "set home_new_flag", "clear home_new_flag"]


func test_changing_words_speakers_and_replies_changes_one_line() -> void:
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		for line: DlgLine in _some(document, DlgLine.Kind.SPOKEN):
			var content: String = _content(document, line.number)
			var at: int = content.find(line.text, content.find(":"))
			var words: String = content.left(at) + WORDS + content.substr(at + line.text.length())
			_one_line(path, document, document.set_words(line.number, WORDS), line.number, words)

			var indent: int = content.length() - content.strip_edges(true, false).length()
			var named: String = content.left(indent) + "someone" \
					+ content.substr(indent + String(line.speaker).length())
			_one_line(path, document, document.set_speaker(line.number, &"someone"), line.number,
					named)
		for line: DlgLine in _some(document, DlgLine.Kind.REPLY):
			var content: String = _content(document, line.number)
			var at: int = content.find(line.text)
			var said: String = content.left(at) + "Say this" \
					+ content.substr(at + line.text.length())
			_one_line(path, document, document.set_reply_text(line.number, "Say this"),
					line.number, said)


func test_changing_where_something_goes_changes_one_line() -> void:
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		for kind: DlgLine.Kind in [DlgLine.Kind.REPLY, DlgLine.Kind.JUMP]:
			for line: DlgLine in _some(document, kind):
				var target: StringName = &"END"
				if line.target == &"END":
					target = document.sections()[0].name
				var content: String = _content(document, line.number)
				var at: int = content.rfind(line.target)
				var expected: String = content.left(at) + target \
						+ content.substr(at + String(line.target).length())
				var undo: DlgEdit = document.set_reply_target(line.number, target) \
						if kind == DlgLine.Kind.REPLY \
						else document.set_jump_target(line.number, target)
				_one_line(path, document, undo, line.number, expected)


func test_changing_a_cues_arguments_changes_one_line() -> void:
	var checked: int = 0
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		for line: DlgLine in _one_of_each_verb(document):
			var args: PackedStringArray = _other_args(line)
			var plain: String = " ".join(PackedStringArray(["@%s" % line.verb]) + line.args)
			if args.is_empty() or _content(document, line.number) != plain:
				continue
			var expected: String = " ".join(PackedStringArray(["@%s" % line.verb]) + args)
			_one_line(path, document, document.set_cue_args(line.number, args), line.number,
					expected)
			checked += 1
	assert_int(checked).is_greater(40)


func test_adding_a_statement_adds_one_line_where_asked() -> void:
	for path: String in DlgTestFiles.every_file():
		# A new line copies its neighbours' spacing; the awkward one's is tested on its own.
		if path.ends_with("awkward.dlg"):
			continue
		var document: DlgDocument = DlgDocument.load_file(path)
		# The start, middle and end of the first, middle and last sections.
		var places: Array[Array] = []
		for section_name: StringName in _some_sections(document):
			var size: int = document.section_named(section_name).statements.size()
			for index: int in _unique([0, size / 2, size]):
				places.append([section_name, index])
		# Every kind at least once in every file, and something at every place.
		for turn: int in maxi(places.size(), NEW_STATEMENTS.size()):
			var place: Array = places[turn % places.size()]
			var section_name: StringName = place[0]
			var index: int = place[1]
			_insert(path, document, section_name, index, turn % NEW_STATEMENTS.size())


func test_removing_a_statement_removes_it_and_its_guard_only() -> void:
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		var lines: PackedStringArray = DlgTestFiles.lines_of(original)
		for kind: DlgLine.Kind in [DlgLine.Kind.SPOKEN, DlgLine.Kind.REPLY, DlgLine.Kind.JUMP,
				DlgLine.Kind.CUE, DlgLine.Kind.SET, DlgLine.Kind.OTHER]:
			for line: DlgLine in _some(document, kind):
				var number: int = line.number
				var undo: DlgEdit = document.remove_statement(number)
				if undo == null:
					assert_str(document.last_error).contains("? else")
					assert_str(document.text()).is_equal(original)
					continue
				var first: int = number - 1
				if first > 0 and lines[first - 1].strip_edges().begins_with("?"):
					first -= 1
				var expected: PackedStringArray = lines.slice(0, first)
				expected.append_array(lines.slice(number))
				_check_contents(path, document, expected)
				_undo_and_redo(path, document, undo, original)


func test_moving_a_statement_moves_only_its_own_lines() -> void:
	var moved: int = 0
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		for section_name: StringName in _some_sections(document):
			var size: int = document.section_named(section_name).statements.size()
			if size < 2:
				continue
			for ends: Vector2i in [Vector2i(0, size - 1), Vector2i(size - 1, 0),
					Vector2i(size / 2, 0)]:
				if ends.x == ends.y:
					continue
				var line: DlgLine = document.section_named(section_name).statements[ends.x]
				var steps: PackedStringArray = _signatures(document, section_name)
				var length: int = 1 if line.guard_number == 0 else line.number - line.guard_number + 1
				var before: PackedStringArray = DlgTestFiles.contents(
						DlgTestFiles.lines_of(original))
				var first: int = line.number - length
				var unit: PackedStringArray = before.slice(first, line.number)
				var id: int = line.id

				var undo: DlgEdit = document.move_statement(line.number, ends.y)

				if undo == null:
					assert_str(document.last_error).contains("? else")
					assert_str(document.text()).is_equal(original)
					continue
				moved += 1
				# Taking the moved lines out of both leaves the same file.
				var after: PackedStringArray = DlgTestFiles.contents(
						DlgTestFiles.lines_of(document.text()))
				var landed: int = document.line_by_id(id).number - length
				assert_array(after.slice(landed, landed + length)).is_equal(unit)
				var rest: PackedStringArray = after.slice(0, landed)
				rest.append_array(after.slice(landed + length))
				var rest_before: PackedStringArray = before.slice(0, first)
				rest_before.append_array(before.slice(first + length))
				assert_array(rest).override_failure_message(path).is_equal(rest_before)
				# And the game reads the section's statements in the new order.
				var wanted: PackedStringArray = steps.duplicate()
				var step: String = wanted[ends.x]
				wanted.remove_at(ends.x)
				wanted.insert(ends.y, step)
				assert_array(_signatures(document, section_name)).override_failure_message(path) \
						.is_equal(wanted)
				_undo_and_redo(path, document, undo, original)
	assert_int(moved).is_greater(50)


func test_adding_a_section_adds_a_header_and_blank_lines_only() -> void:
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		var afters: Array[StringName] = _some_sections(document)
		afters.append(&"")
		for after: StringName in afters:
			var undo: DlgEdit = document.add_section(&"zz_added", after)
			assert_object(undo).override_failure_message("%s: %s" % [path, document.last_error]) \
					.is_not_null()
			var added: PackedStringArray = _inserted(original, document.text())
			assert_int(added.count("~ zz_added")).is_equal(1)
			assert_int(added.count("~ zz_added") + added.count("")).is_equal(added.size())
			assert_int(document.errors().size()).override_failure_message(path).is_equal(
					DlgDocument.from_text(original, document.is_remarks).errors().size())
			_undo_and_redo(path, document, undo, original)


func test_renaming_a_section_changes_its_header_and_its_jumps() -> void:
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		var lines: PackedStringArray = DlgTestFiles.lines_of(original)
		for section: DlgSection in document.sections():
			var name: StringName = section.name
			var undo: DlgEdit = document.rename_section(name, &"zz_renamed")
			if name == &"start" and not document.is_remarks:
				assert_object(undo).is_null()
				assert_str(document.text()).is_equal(original)
				continue
			var expected: PackedStringArray = PackedStringArray()
			var header: RegEx = RegEx.create_from_string("^(\\s*~\\s*)%s(?![a-z0-9_.])" % name)
			var jump: RegEx = RegEx.create_from_string("(->\\s*|@skip_to\\s+)%s(\\s*)$" % name)
			for line: String in DlgTestFiles.contents(lines):
				var rewritten: String = line
				if header.search(line) != null:
					rewritten = header.sub(line, "$1zz_renamed")
				elif not line.strip_edges().begins_with("#") and jump.search(line) != null:
					rewritten = jump.sub(line, "$1zz_renamed$2")
				expected.append(rewritten)
			assert_array(DlgTestFiles.contents(DlgTestFiles.lines_of(document.text()))) \
					.override_failure_message("%s: %s %s" % [path, name, document.last_error]) \
					.is_equal(expected)
			assert_str(DlgTestFiles.shape_broken(original, document.text())).is_empty()
			_undo_and_redo(path, document, undo, original)


func test_removing_a_section_removes_one_block() -> void:
	var removed: int = 0
	for path: String in DlgTestFiles.every_file():
		var document: DlgDocument = DlgDocument.load_file(path)
		var original: String = document.text()
		var before: PackedStringArray = DlgTestFiles.contents(DlgTestFiles.lines_of(original))
		var names: Array[StringName] = []
		for section: DlgSection in document.sections():
			names.append(section.name)
		for name: StringName in names:
			var undo: DlgEdit = document.remove_section(name)
			if undo == null:
				assert_str(document.text()).is_equal(original)
				assert_bool(document.last_error.contains("jumped to")
						or document.last_error.contains("stays")).is_true()
				continue
			removed += 1
			var after: PackedStringArray = DlgTestFiles.contents(
					DlgTestFiles.lines_of(document.text()))
			var gone: PackedStringArray = _removed(before, after)
			var headers: int = 0
			for line: String in gone:
				if line.strip_edges().begins_with("~"):
					headers += 1
			assert_int(headers).override_failure_message("%s: %s" % [path, name]).is_equal(1)
			assert_int(gone.size() + after.size()).is_equal(before.size())
			var left: Array[StringName] = names.duplicate()
			left.erase(name)
			assert_array(document.sections().map(func(section: DlgSection) -> StringName:
				return section.name)).is_equal(left)
			assert_str(DlgTestFiles.shape_broken(original, document.text())).is_empty()
			_undo_and_redo(path, document, undo, original)
	assert_int(removed).is_greater(20)


# Inserts one kind of statement as number [param index] of a section.
func _insert(path: String, document: DlgDocument, section_name: StringName, index: int,
		kind: int) -> void:
	var original: String = document.text()
	var wanted: String = NEW_STATEMENTS[kind]
	var undo: DlgEdit = null
	match kind:
		0:
			undo = document.insert_line(section_name, index, &"someone", WORDS)
		1:
			undo = document.insert_reply(section_name, index, "A new reply", &"END")
		2:
			undo = document.insert_jump(section_name, index, &"END")
		3:
			undo = document.insert_cue(section_name, index, &"wait", ["0.5"])
		4:
			undo = document.insert_set(section_name, index, &"home_new_flag")
		5:
			undo = document.insert_clear(section_name, index, &"home_new_flag")
	# A remark can't offer choices or cue the scene.
	if document.is_remarks and (kind == 1 or kind == 3):
		assert_object(undo).is_null()
		assert_str(document.text()).is_equal(original)
		return
	var where: String = "%s ~ %s %d: %s" % [path, section_name, index, document.last_error]
	assert_object(undo).override_failure_message(where).is_not_null()
	assert_array(_inserted(original, document.text())).override_failure_message(where) \
			.is_equal(PackedStringArray([wanted]))
	assert_str(document.section_named(section_name).statements[index].raw) \
			.override_failure_message(where).is_equal(wanted)
	assert_str(DlgTestFiles.shape_broken(original, document.text())).is_empty()
	if document.errors().is_empty():
		assert_array(DlgTestFiles.differences_from_parser(document)) \
				.override_failure_message(where).is_empty()
	_undo_and_redo(path, document, undo, original)


# One line changed to [param expected], every other byte as it was, and undo, redo and undo
# again all exact.
func _one_line(path: String, document: DlgDocument, undo: DlgEdit, number: int,
		expected: String) -> void:
	assert_object(undo).override_failure_message("%s line %d: %s"
			% [path, number, document.last_error]).is_not_null()
	var after: String = document.text()
	var redo: DlgEdit = document.apply(undo)
	var original: String = document.text()
	_no_new_mistakes(path, document.is_remarks, original, after)
	assert_bool(document.to_bytes() == FileAccess.get_file_as_bytes(path)) \
			.override_failure_message(path).is_true()
	var lines: PackedStringArray = DlgTestFiles.lines_of(original)
	var ending: String = lines[number - 1].substr(DlgTestFiles.contents(lines)[number - 1].length())
	lines[number - 1] = expected + ending
	assert_str(after).override_failure_message("%s line %d" % [path, number]) \
			.is_equal("".join(lines))
	var undo_again: DlgEdit = document.apply(redo)
	assert_str(document.text()).is_equal(after)
	document.apply(undo_again)
	assert_str(document.text()).is_equal(original)


func _undo_and_redo(path: String, document: DlgDocument, undo: DlgEdit,
		original: String) -> void:
	var after: String = document.text()
	_no_new_mistakes(path, document.is_remarks, original, after)
	var redo: DlgEdit = document.apply(undo)
	assert_str(document.text()).override_failure_message(path).is_equal(original)
	assert_bool(document.is_dirty).is_false()
	var undo_again: DlgEdit = document.apply(redo)
	assert_str(document.text()).override_failure_message(path).is_equal(after)
	document.apply(undo_again)
	assert_str(document.text()).override_failure_message(path).is_equal(original)


# Asks the game's own parser, not the model.
func _no_new_mistakes(path: String, remarks: bool, before: String, after: String) -> void:
	assert_int(DlgTestFiles.mistakes(after, remarks)).override_failure_message(path) \
			.is_less_equal(DlgTestFiles.mistakes(before, remarks))


func _check_contents(path: String, document: DlgDocument, expected: PackedStringArray) -> void:
	var after: String = document.text()
	assert_array(DlgTestFiles.contents(DlgTestFiles.lines_of(after))) \
			.override_failure_message(path).is_equal(DlgTestFiles.contents(expected))


# The lines in [param after] that [param before] didn't have, when one block was inserted.
func _inserted(before: String, after: String) -> PackedStringArray:
	var old: PackedStringArray = DlgTestFiles.contents(DlgTestFiles.lines_of(before))
	var now: PackedStringArray = DlgTestFiles.contents(DlgTestFiles.lines_of(after))
	var found: PackedStringArray = _removed(now, old)
	assert_int(found.size() + old.size()).override_failure_message(
			"more than one block changed:\n%s" % after).is_equal(now.size())
	return found


# The block cut out of [param longer] to leave [param shorter]; empty if it isn't one block.
func _removed(longer: PackedStringArray, shorter: PackedStringArray) -> PackedStringArray:
	var size: int = longer.size() - shorter.size()
	var top: int = 0
	while top < shorter.size() and longer[top] == shorter[top]:
		top += 1
	for start: int in range(top, -1, -1):
		var rest: PackedStringArray = longer.slice(0, start)
		rest.append_array(longer.slice(start + size))
		if rest == shorter:
			return longer.slice(start, start + size)
	return PackedStringArray()


func _signatures(document: DlgDocument, section_name: StringName) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: DlgLine in document.section_named(section_name).statements:
		found.append(DlgTestFiles.signature_of_line(line))
	return found


func _content(document: DlgDocument, number: int) -> String:
	return document.line_at(number).raw


func _one_of_each_verb(document: DlgDocument) -> Array[DlgLine]:
	var found: Array[DlgLine] = []
	var seen: Array[StringName] = []
	for line: DlgLine in _every(document, DlgLine.Kind.CUE):
		if not seen.has(line.verb):
			seen.append(line.verb)
			found.append(line)
	return found


func _every(document: DlgDocument, kind: DlgLine.Kind) -> Array[DlgLine]:
	var found: Array[DlgLine] = []
	for line: DlgLine in document.all_lines():
		if line.kind == kind:
			found.append(line)
	return found


# The first, middle and last line of a kind.
func _some(document: DlgDocument, kind: DlgLine.Kind) -> Array[DlgLine]:
	var all: Array[DlgLine] = _every(document, kind)
	var found: Array[DlgLine] = []
	if all.is_empty():
		return found
	for index: int in _unique([0, all.size() / 2, all.size() - 1]):
		found.append(all[index])
	return found


func _some_sections(document: DlgDocument) -> Array[StringName]:
	var found: Array[StringName] = []
	var all: Array[DlgSection] = document.sections()
	for index: int in _unique([0, all.size() / 2, all.size() - 1]):
		found.append(all[index].name)
	return found


func _unique(values: Array[int]) -> Array[int]:
	var found: Array[int] = []
	for value: int in values:
		if not found.has(value):
			found.append(value)
	return found


# Different arguments that are still good for the cue, or none if this test has none.
func _other_args(line: DlgLine) -> PackedStringArray:
	var args: PackedStringArray = line.args.duplicate()
	match line.verb:
		&"wait":
			return PackedStringArray(["9.5"])
		&"shot", &"play", &"start", &"queue", &"sound", &"hide", &"show":
			args[0] = args[0] + "_x"
		&"place", &"face", &"go", &"walk", &"send", &"anim":
			args[1] = args[1] + "_x"
		&"say", &"title":
			args.append("more")
		&"fade":
			return PackedStringArray(["out", "4.5"])
		_:
			return PackedStringArray()
	return args
