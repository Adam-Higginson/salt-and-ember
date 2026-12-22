@tool
class_name DlgDocument
extends RefCounted
## A [code].dlg[/code] file open for editing without ever damaging it. It keeps every line
## exactly as written, ending included, so a file you haven't changed saves byte for byte,
## and a change rewrites only the lines it's about: comments, spacing, CRLF or LF, a BOM and
## the last line's ending all stay.
##
## Lines are numbered from 1, as in the parser's errors and [member DialogueStep.line_number].
## A section's statements are counted from 0.
##
## Each edit method returns the [DlgEdit] that undoes it, and [method apply] returns the one
## that redoes it:
## [codeblock]
## var undo: DlgEdit = document.set_words(7, "Hm.")
## var redo: DlgEdit = document.apply(undo)
## [/codeblock]
## An edit that would break the file returns null, changes nothing and says why in
## [member last_error]: the game's own parser would report a new mistake, or a
## [code]? else[/code] would come to answer a different [code]?[/code]. An edit that
## changes nothing returns one whose [method DlgEdit.is_empty] is true.
##
## Renaming or removing a section looks only in this file. Quests, triggers, moments and
## scripts also name sections: check those before offering either.
##
## It doesn't write files. Save [method to_bytes], then call [method mark_saved].

## Emitted after every change, including an undo and a reload.
signal changed

const _SPEAKER_WORDS: String = "A speaker is a short lower-case name, like 'heron'."
const _KIND_WORDS: Dictionary[DlgLine.Kind, String] = {
	DlgLine.Kind.SPOKEN: "something said",
	DlgLine.Kind.REPLY: "a reply",
	DlgLine.Kind.JUMP: "a jump",
	DlgLine.Kind.CUE: "a cue",
}

## Whether it's a file of remarks (see [method DialogueLibrary.is_remarks]).
var is_remarks: bool = false
## Counts changes, so a view knows when to read again.
var version: int = 0
## Why this file can't be changed, or "".
var read_only_reason: String = ""
## Why the last edit was refused, in words to show, or "".
var last_error: String = ""
## The [member DlgLine.id] to show after the last change, or 0.
var focus_id: int = 0
## The hash of the file as last read or saved, as [method FileAccess.get_sha256] gives it.
var saved_hash: String = ""
## Whether it differs from what was last read or saved.
var is_dirty: bool:
	get:
		return text_hash() != saved_hash

# Each line with its ending, so joining them gives the file back.
var _lines: PackedStringArray = PackedStringArray()
var _ids: PackedInt32Array = PackedInt32Array()
var _next_id: int = 1
var _has_bom: bool = false
var _loaded_bytes: PackedByteArray = PackedByteArray()
# Worked out when first asked for, and forgotten at each change.
var _structure: DlgStructure = null
var _tree: DialogueTree = null
var _hash: String = ""


## A document holding [param bytes], a [code].dlg[/code] file as read from disk.
static func from_bytes(bytes: PackedByteArray, remarks: bool = false) -> DlgDocument:
	var document: DlgDocument = DlgDocument.new()
	document.is_remarks = remarks
	document.load_bytes(bytes)
	return document


## A document holding [param source].
static func from_text(source: String, remarks: bool = false) -> DlgDocument:
	return from_bytes(source.to_utf8_buffer(), remarks)


## The document for the file at [param path], or null if there isn't one. Reads bytes:
## [method FileAccess.get_file_as_string] would lose a BOM.
static func load_file(path: String) -> DlgDocument:
	if not FileAccess.file_exists(path):
		return null
	var id: StringName = StringName(path.get_file().trim_suffix(DialogueLibrary.ENDING))
	return from_bytes(FileAccess.get_file_as_bytes(path), DialogueLibrary.is_remarks(id))


## The SHA-256 of [param bytes], as [method FileAccess.get_sha256] writes it.
static func hash_of(bytes: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		context.update(bytes)
	return context.finish().hex_encode()


## Replaces everything with [param bytes], as after the file changed on disk.
func load_bytes(bytes: PackedByteArray) -> void:
	_loaded_bytes = bytes.duplicate()
	_has_bom = bytes.size() >= 3 and bytes[0] == 0xEF and bytes[1] == 0xBB and bytes[2] == 0xBF
	var body: PackedByteArray = bytes.slice(3) if _has_bom else bytes
	var source: String = body.get_string_from_utf8()
	# If it can't be written back exactly as read, don't write it at all.
	read_only_reason = ""
	if source.to_utf8_buffer() != body:
		read_only_reason = "This file isn't plain UTF-8 text, so it can't be changed here."
	var stored: PackedStringArray = _split(source)
	var ids: PackedInt32Array = PackedInt32Array()
	for index: int in stored.size():
		ids.append(_take_id())
	last_error = ""
	focus_id = 0
	_replace_all(stored, ids)
	saved_hash = text_hash()
	changed.emit()


## The whole file as text, starting with the BOM character if the file has one.
func text() -> String:
	return _bom() + "".join(_lines)


## The whole file as it should be saved.
func to_bytes() -> PackedByteArray:
	if not read_only_reason.is_empty():
		return _loaded_bytes.duplicate()
	return text().to_utf8_buffer()


## The SHA-256 of [method to_bytes].
func text_hash() -> String:
	if _hash.is_empty():
		_hash = hash_of(to_bytes())
	return _hash


## Call after saving: what's here now is what's on disk.
func mark_saved() -> void:
	saved_hash = text_hash()


## Every line, in order.
func all_lines() -> Array[DlgLine]:
	return _built().lines


## The line numbered [param number], or null.
func line_at(number: int) -> DlgLine:
	if number < 1 or number > _lines.size():
		return null
	return _built().lines[number - 1]


## The line with [member DlgLine.id] [param id], or null if it's gone.
func line_by_id(id: int) -> DlgLine:
	var index: int = _ids.find(id)
	return line_at(index + 1) if index >= 0 else null


## The sections, in the order written.
func sections() -> Array[DlgSection]:
	return _built().sections


## The section called [param section_name], or null.
func section_named(section_name: StringName) -> DlgSection:
	return _built().section_named(section_name)


## Everyone written as saying something, "narrator" included, in order of appearance.
func speakers() -> Array[StringName]:
	var found: Array[StringName] = []
	for line: DlgLine in all_lines():
		if line.kind == DlgLine.Kind.SPOKEN and line.speaker != &"" \
				and not found.has(line.speaker):
			found.append(line.speaker)
	return found


## Every cue verb used, in order of appearance.
func cue_verbs() -> Array[StringName]:
	var found: Array[StringName] = []
	for line: DlgLine in all_lines():
		if line.kind == DlgLine.Kind.CUE and not found.has(line.verb):
			found.append(line.verb)
	return found


## The jumps and replies that go to [param section_name] ([member DlgLine.section] says
## where each one is).
func jumps_to(section_name: StringName) -> Array[DlgLine]:
	var found: Array[DlgLine] = []
	for line: DlgLine in all_lines():
		if (line.kind == DlgLine.Kind.JUMP or line.kind == DlgLine.Kind.REPLY) \
				and line.target == section_name:
			found.append(line)
	return found


## The [code]@skip_to[/code] cues that name [param section_name].
func skips_to(section_name: StringName) -> Array[DlgLine]:
	var found: Array[DlgLine] = []
	for line: DlgLine in all_lines():
		if line.kind == DlgLine.Kind.CUE and line.verb == Conversation.SKIP_TO_CUE \
				and line.args.size() == 1 and line.args[0] == String(section_name):
			found.append(line)
	return found


## The mistakes the game's parser finds, as [member DialogueTree.errors].
func errors() -> PackedStringArray:
	return _parsed().errors


## Applies an edit this document returned, to undo or redo, and returns its opposite. Null if
## the text isn't the one the edit was made from.
func apply(edit: DlgEdit) -> DlgEdit:
	last_error = ""
	if edit == null:
		return _refuse("There's nothing to undo.")
	if edit.is_empty():
		return edit.inverse()
	if not _can_edit():
		return null
	var stop: int = edit.at + edit.old_lines.size()
	if text_hash() != edit.before_hash or stop > _lines.size() \
			or _lines.slice(edit.at, stop) != edit.old_lines:
		return _refuse("The conversation has changed since then, so that step can't be taken.")
	var stored: PackedStringArray = _lines.slice(0, edit.at)
	stored.append_array(edit.new_lines)
	stored.append_array(_lines.slice(stop))
	var ids: PackedInt32Array = _ids.slice(0, edit.at)
	ids.append_array(edit.new_ids)
	ids.append_array(_ids.slice(stop))
	_replace_all(stored, ids)
	focus_id = edit.focus_id
	changed.emit()
	return edit.inverse()


## Changes who says line [param number]. &"" means the narrator.
func set_speaker(number: int, speaker: StringName) -> DlgEdit:
	var line: DlgLine = _expect(number, DlgLine.Kind.SPOKEN)
	if line == null:
		return null
	if speaker == &"" and line.speaker == &"":
		return _nothing()
	var written: String = String(speaker if speaker != &"" else DialogueStep.NARRATOR)
	if DialogueScript.name_pattern.search(written) == null:
		return _refuse(_SPEAKER_WORDS)
	var wanted: DlgLine = DlgLine.classify(line.raw)
	wanted.speaker = StringName(written)
	return _rewrite(line, _replaced(line.raw, line.speaker_span, written), wanted,
			"Change speaker", _SPEAKER_WORDS)


## Changes the words of line [param number], keeping its tag.
func set_words(number: int, words: String) -> DlgEdit:
	var line: DlgLine = _expect(number, DlgLine.Kind.SPOKEN)
	if line == null:
		return null
	var clean: String = words.strip_edges()
	if clean.is_empty() or _has_break(clean):
		return _refuse("A line needs some words, all on one line.")
	var wanted: DlgLine = DlgLine.classify(line.raw)
	wanted.text = clean
	return _rewrite(line, _replaced(line.raw, line.text_span, clean), wanted, "Change words",
			"Words ending in [something] would be read as a tag. Put a full stop after it.")


## Changes what the reply on line [param number] says.
func set_reply_text(number: int, reply: String) -> DlgEdit:
	var line: DlgLine = _expect(number, DlgLine.Kind.REPLY)
	if line == null:
		return null
	var clean: String = reply.strip_edges()
	if clean.is_empty() or _has_break(clean):
		return _refuse("A reply needs some words, all on one line.")
	var wanted: DlgLine = DlgLine.classify(line.raw)
	wanted.text = clean
	return _rewrite(line, _replaced(line.raw, line.text_span, clean), wanted, "Change reply",
			"A reply can't be written with those words.")


## Changes where the reply on line [param number] goes: a section, or END.
func set_reply_target(number: int, target: StringName) -> DlgEdit:
	return _set_target(number, DlgLine.Kind.REPLY, target)


## Changes where the jump on line [param number] goes: a section, or END.
func set_jump_target(number: int, target: StringName) -> DlgEdit:
	return _set_target(number, DlgLine.Kind.JUMP, target)


## Changes the words after the verb of the cue on line [param number].
func set_cue_args(number: int, args: PackedStringArray) -> DlgEdit:
	var line: DlgLine = _expect(number, DlgLine.Kind.CUE)
	if line == null:
		return null
	if args == line.args:
		return _nothing()
	for word: String in args:
		if not _is_word(word):
			return _refuse("Each part of a cue is one word.")
	var wanted: DlgLine = DlgLine.classify(line.raw)
	wanted.args = args
	return _rewrite(line, _with_args(line, args), wanted, "Change cue",
			"A cue can't be written like that.")


## Adds something said, as statement [param index] of [param section_name]. A new statement
## goes straight under the one before it, so comments stay with what's below them.
func insert_line(section_name: StringName, index: int, speaker: StringName,
		words: String) -> DlgEdit:
	if not _can_edit():
		return null
	var clean: String = words.strip_edges()
	if clean.is_empty() or _has_break(clean):
		return _refuse("A line needs some words, all on one line.")
	var written: String = String(speaker if speaker != &"" else DialogueStep.NARRATOR)
	if DialogueScript.name_pattern.search(written) == null:
		return _refuse(_SPEAKER_WORDS)
	var separator: String = ": "
	var like: DlgLine = _nearest(DlgLine.Kind.SPOKEN, section_name, index)
	if like != null:
		separator = like.raw.substr(like.speaker_span.y,
				like.text_span.x - like.speaker_span.y)
	var wanted: DlgLine = _new_line(DlgLine.Kind.SPOKEN)
	wanted.speaker = StringName(written)
	wanted.text = clean
	return _insert(section_name, index, written + separator + clean, wanted, "Add line",
			"Words ending in [something] would be read as a tag. Put a full stop after it.")


## Adds a reply to pick, as statement [param index] of [param section_name].
func insert_reply(section_name: StringName, index: int, reply: String,
		target: StringName) -> DlgEdit:
	if not _can_edit():
		return null
	var clean: String = reply.strip_edges()
	if clean.is_empty() or _has_break(clean):
		return _refuse("A reply needs some words, all on one line.")
	var opening: String = "- "
	var arrow: String = " -> "
	var like: DlgLine = _nearest(DlgLine.Kind.REPLY, section_name, index)
	if like != null:
		var indent: int = _indent_of(like.raw).length()
		opening = like.raw.substr(indent, like.text_span.x - indent)
		arrow = like.raw.substr(like.text_span.y, like.target_span.x - like.text_span.y)
	var wanted: DlgLine = _new_line(DlgLine.Kind.REPLY)
	wanted.text = clean
	wanted.target = target
	return _insert(section_name, index, opening + clean + arrow + String(target), wanted,
			"Add reply", "A reply goes to a section's name, or END.")


## Adds a jump, as statement [param index] of [param section_name].
func insert_jump(section_name: StringName, index: int, target: StringName) -> DlgEdit:
	if not _can_edit():
		return null
	var arrow: String = "-> "
	var like: DlgLine = _nearest(DlgLine.Kind.JUMP, section_name, index)
	if like != null:
		var indent: int = _indent_of(like.raw).length()
		arrow = like.raw.substr(indent, like.target_span.x - indent)
	var wanted: DlgLine = _new_line(DlgLine.Kind.JUMP)
	wanted.target = target
	return _insert(section_name, index, arrow + String(target), wanted, "Add jump",
			"A jump goes to a section's name, or END.")


## Adds a cue ([code]@verb args[/code]), as statement [param index] of
## [param section_name].
func insert_cue(section_name: StringName, index: int, verb: StringName,
		args: PackedStringArray = PackedStringArray()) -> DlgEdit:
	if not _can_edit():
		return null
	var body: String = "@%s" % verb
	for word: String in args:
		if not _is_word(word):
			return _refuse("Each part of a cue is one word.")
		body += " " + word
	var wanted: DlgLine = _new_line(DlgLine.Kind.CUE)
	wanted.verb = verb
	wanted.args = args
	return _insert(section_name, index, body, wanted, "Add cue",
			"A cue can't be written like that.")


## Adds [code]set flag[/code], as statement [param index] of [param section_name].
func insert_set(section_name: StringName, index: int, flag: StringName) -> DlgEdit:
	return _insert_flag(section_name, index, flag, false)


## Adds [code]clear flag[/code], as statement [param index] of [param section_name].
func insert_clear(section_name: StringName, index: int, flag: StringName) -> DlgEdit:
	return _insert_flag(section_name, index, flag, true)


## Removes the statement on line [param number] along with its [code]?[/code] line.
## Comments stay.
func remove_statement(number: int) -> DlgEdit:
	if not _can_edit():
		return null
	var line: DlgLine = line_at(number)
	if line == null or not line.is_statement():
		return _refuse("There's nothing to remove on line %d." % number)
	var stored: PackedStringArray = PackedStringArray()
	var ids: PackedInt32Array = PackedInt32Array()
	for index: int in _lines.size():
		var guards_it: bool = line.guard_number > 0 and index + 1 >= line.guard_number \
				and index + 1 < number and all_lines()[index].kind == DlgLine.Kind.GUARD
		if index + 1 != number and not guards_it:
			stored.append(_lines[index])
			ids.append(_ids[index])
	var next_focus: int = 0
	var section: DlgSection = section_named(line.section)
	if section != null:
		var at: int = section.index_of(number)
		if at >= 0 and at + 1 < section.statements.size():
			next_focus = section.statements[at + 1].id
		elif at > 0:
			next_focus = section.statements[at - 1].id
	return _commit(stored, ids, "Remove", next_focus, line.id)


## Moves the statement on line [param number] so it's statement [param to_index] of its
## section. Its [code]?[/code] line goes with it.
func move_statement(number: int, to_index: int) -> DlgEdit:
	if not _can_edit():
		return null
	var line: DlgLine = line_at(number)
	var section: DlgSection = section_named(line.section) if line != null else null
	var from: int = section.index_of(number) if section != null else -1
	if from < 0:
		return _refuse("There's nothing to move on line %d." % number)
	if to_index < 0 or to_index >= section.statements.size():
		return _refuse("That isn't a place in '%s'." % section.name)
	if to_index == from:
		return _nothing()
	var start: int = (line.guard_number if line.guard_number > 0 else number) - 1
	var stored: PackedStringArray = _lines.slice(0, start)
	stored.append_array(_lines.slice(number))
	var ids: PackedInt32Array = _ids.slice(0, start)
	ids.append_array(_ids.slice(number))
	var without: DlgSection = DlgStructure.read(stored, ids, _parse(stored)) \
			.section_named(section.name)
	if without == null:
		return _refuse("'%s' can't be rearranged until its mistakes are fixed." % section.name)
	var at: int = _insert_index(without, to_index)
	var moved: PackedStringArray = stored.slice(0, at)
	moved.append_array(_lines.slice(start, number))
	moved.append_array(stored.slice(at))
	var moved_ids: PackedInt32Array = ids.slice(0, at)
	moved_ids.append_array(_ids.slice(start, number))
	moved_ids.append_array(ids.slice(at))
	return _commit(moved, moved_ids, "Move", line.id, line.id)


## Adds an empty section after [param after], or at the end of the file.
func add_section(section_name: StringName, after: StringName = &"") -> DlgEdit:
	if not _can_edit():
		return null
	var wrong: String = _name_error(section_name)
	if not wrong.is_empty():
		return _refuse(wrong)
	var built: Array[DlgLine] = all_lines()
	var at: int = built.size()
	if after == &"":
		while at > 0 and built[at - 1].kind == DlgLine.Kind.BLANK:
			at -= 1
	else:
		var previous: DlgSection = section_named(after)
		if previous == null:
			return _refuse("There's no section called '%s'." % after)
		at = previous.last_number
	var newline: String = _newline()
	var added: PackedStringArray = PackedStringArray()
	var added_ids: PackedInt32Array = PackedInt32Array()
	if at > 0 and built[at - 1].kind != DlgLine.Kind.BLANK:
		added.append(newline)
		added_ids.append(_take_id())
	var header_id: int = _take_id()
	added.append("~ %s%s" % [section_name, newline])
	added_ids.append(header_id)
	if at < built.size() and built[at].kind != DlgLine.Kind.BLANK:
		added.append(newline)
		added_ids.append(_take_id())
	var stored: PackedStringArray = _lines.slice(0, at)
	stored.append_array(added)
	stored.append_array(_lines.slice(at))
	var ids: PackedInt32Array = _ids.slice(0, at)
	ids.append_array(added_ids)
	ids.append_array(_ids.slice(at))
	return _commit(stored, ids, "Add section", header_id, 0)


## Renames a section, and every jump and reply in this file that goes to it.
func rename_section(from: StringName, to: StringName) -> DlgEdit:
	if not _can_edit():
		return null
	var section: DlgSection = section_named(from)
	var wrong: String = _headed_error(section, from)
	if not wrong.is_empty():
		return _refuse(wrong)
	if to == from:
		return _nothing()
	wrong = _name_error(to)
	if not wrong.is_empty():
		return _refuse(wrong)
	var stored: PackedStringArray = _lines.duplicate()
	var header: DlgLine = line_at(section.header_number)
	stored[header.number - 1] = _replaced(header.raw, header.name_span, String(to)) \
			+ _ending_of(header)
	for jump: DlgLine in jumps_to(from):
		stored[jump.number - 1] = _replaced(jump.raw, jump.target_span, String(to)) \
				+ _ending_of(jump)
	for cue: DlgLine in skips_to(from):
		stored[cue.number - 1] = _replaced(cue.raw, cue.arg_spans[0], String(to)) \
				+ _ending_of(cue)
	return _commit(stored, _ids, "Rename section", header.id, header.id)


## Removes a section and everything in it, with the comments just above its
## [code]~[/code] line. Refused while something outside it still jumps there.
func remove_section(section_name: StringName) -> DlgEdit:
	if not _can_edit():
		return null
	var section: DlgSection = section_named(section_name)
	var wrong: String = _headed_error(section, section_name)
	if not wrong.is_empty():
		return _refuse(wrong)
	var inbound: PackedStringArray = PackedStringArray()
	for jump: DlgLine in jumps_to(section_name) + skips_to(section_name):
		if jump.number < section.first_number or jump.number > section.last_number:
			inbound.append(str(jump.number))
	if not inbound.is_empty():
		return _refuse("'%s' is still jumped to from line %s. Change those first."
				% [section_name, ", ".join(inbound)])
	var built: Array[DlgLine] = all_lines()
	var first: int = section.first_number - 1
	var stop: int = section.last_number
	var is_last: bool = true
	for index: int in range(stop, built.size()):
		if built[index].kind != DlgLine.Kind.BLANK:
			is_last = false
	# Leave one gap where there'd be two, and none trailing at the end of the file.
	if is_last:
		stop = built.size()
		while first > 0 and built[first - 1].kind == DlgLine.Kind.BLANK:
			first -= 1
	elif first == 0 or built[first - 1].kind == DlgLine.Kind.BLANK:
		while stop < built.size() and built[stop].kind == DlgLine.Kind.BLANK:
			stop += 1
	var stored: PackedStringArray = _lines.slice(0, first)
	stored.append_array(_lines.slice(stop))
	var ids: PackedInt32Array = _ids.slice(0, first)
	ids.append_array(_ids.slice(stop))
	return _commit(stored, ids, "Remove section", 0, _ids[section.header_number - 1])


func _set_target(number: int, kind: DlgLine.Kind, target: StringName) -> DlgEdit:
	var line: DlgLine = _expect(number, kind)
	if line == null:
		return null
	var wanted: DlgLine = DlgLine.classify(line.raw)
	wanted.target = target
	if not _is_word(String(target)):
		return _refuse("Choose a section's name, or END.")
	return _rewrite(line, _replaced(line.raw, line.target_span, String(target)), wanted,
			"Change where it goes", "Choose a section's name, or END.")


func _insert_flag(section_name: StringName, index: int, flag: StringName,
		clears: bool) -> DlgEdit:
	if not _can_edit():
		return null
	var wanted: DlgLine = _new_line(DlgLine.Kind.SET)
	wanted.flag = flag
	wanted.clears = clears
	return _insert(section_name, index, "%s %s" % ["clear" if clears else "set", flag], wanted,
			"Clear a flag" if clears else "Set a flag", "That isn't a flag's name.")


# Puts a new statement in a section, if its text reads back as what was asked.
func _insert(section_name: StringName, index: int, body: String, wanted: DlgLine,
		label: String, unreadable: String) -> DlgEdit:
	var section: DlgSection = section_named(section_name)
	if section == null:
		return _refuse("There's no section called '%s'." % section_name)
	if index < 0 or index > section.statements.size():
		return _refuse("That isn't a place in '%s'." % section_name)
	var indent: String = ""
	if not section.statements.is_empty():
		indent = _indent_of(section.statements[maxi(index - 1, 0)].raw)
	var raw: String = indent + body
	if _has_break(raw) or not DlgLine.classify(raw).same_fields(wanted):
		return _refuse(unreadable)
	var at: int = _insert_index(section, index)
	var id: int = _take_id()
	var stored: PackedStringArray = _lines.duplicate()
	stored.insert(at, raw + _newline())
	var ids: PackedInt32Array = _ids.duplicate()
	ids.insert(at, id)
	return _commit(stored, ids, label, id, 0)


# The index (from 0) a statement goes at to be number [param index] of [param section]:
# straight under the one before it, or under the ~ line.
func _insert_index(section: DlgSection, index: int) -> int:
	if index > 0:
		return section.statements[index - 1].number
	if section.header_number > 0:
		return section.header_number
	return section.first_number - 1


# The line of this kind closest to where a new one is going, to copy its spacing.
func _nearest(kind: DlgLine.Kind, section_name: StringName, index: int) -> DlgLine:
	var section: DlgSection = section_named(section_name)
	if section == null or index < 0 or index > section.statements.size():
		return null
	var at: int = _insert_index(section, index)
	var built: Array[DlgLine] = all_lines()
	for distance: int in built.size():
		for look: int in [at - 1 - distance, at + distance]:
			if look >= 0 and look < built.size() and built[look].kind == kind:
				return built[look]
	return null


# Replaces one line's text, if it reads back as just what was asked.
func _rewrite(line: DlgLine, raw: String, wanted: DlgLine, label: String,
		unreadable: String) -> DlgEdit:
	if raw == line.raw:
		return _nothing()
	if not DlgLine.classify(raw).same_fields(wanted):
		return _refuse(unreadable)
	var stored: PackedStringArray = _lines.duplicate()
	stored[line.number - 1] = raw + _ending_of(line)
	return _commit(stored, _ids, label, line.id, line.id)


# Makes [param stored] the document, if that breaks nothing, and returns the way back.
func _commit(stored: PackedStringArray, ids: PackedInt32Array, label: String, next_focus: int,
		back_focus: int) -> DlgEdit:
	stored = _with_endings(stored)
	if stored == _lines and ids == _ids:
		return _nothing()
	# One entry is one line, as the parser counts them, or every number after it would be wrong.
	for entry: String in stored:
		if DlgStructure.content_of(entry).contains("\n"):
			return _refuse("That would put a line break in the middle of a line.")
	var after: DialogueTree = _parse(stored)
	var added: String = _first_new_error(errors(), after.errors)
	if not added.is_empty():
		return _refuse(added.left(1).to_upper() + added.substr(1))
	if _moves_an_else(_else_answers(_parsed(), _ids), _else_answers(after, ids)):
		return _refuse("That would make a '? else' answer a different '?'. Change the "
				+ "'? else' line's statement first.")
	if _moves_a_line(_built().places(), DlgStructure.read(stored, ids, after).places()):
		return _refuse("That would put another line in a different section or under a "
				+ "different '?'. Fix the file's mistakes first.")
	# Only the stretch that differs goes in the edit.
	var limit: int = mini(_lines.size(), stored.size())
	var top: int = 0
	while top < limit and _lines[top] == stored[top] and _ids[top] == ids[top]:
		top += 1
	var end: int = 0
	while end < limit - top \
			and _lines[_lines.size() - 1 - end] == stored[stored.size() - 1 - end] \
			and _ids[_ids.size() - 1 - end] == ids[ids.size() - 1 - end]:
		end += 1
	var edit: DlgEdit = DlgEdit.new()
	edit.label = label
	edit.at = top
	edit.old_lines = _lines.slice(top, _lines.size() - end)
	edit.old_ids = _ids.slice(top, _ids.size() - end)
	edit.new_lines = stored.slice(top, stored.size() - end)
	edit.new_ids = ids.slice(top, ids.size() - end)
	edit.focus_id = next_focus
	edit.back_focus_id = back_focus
	edit.before_hash = text_hash()
	_replace_all(stored, ids)
	_tree = after
	edit.after_hash = text_hash()
	focus_id = next_focus
	changed.emit()
	return edit.inverse()


func _replace_all(stored: PackedStringArray, ids: PackedInt32Array) -> void:
	_lines = stored.duplicate()
	_ids = ids.duplicate()
	_structure = null
	_tree = null
	_hash = ""
	version += 1


func _built() -> DlgStructure:
	if _structure == null:
		_structure = DlgStructure.read(_lines, _ids, _parsed())
	return _structure


# Every line but the last ends with a newline; the last one does if it did before.
func _with_endings(stored: PackedStringArray) -> PackedStringArray:
	var fixed: PackedStringArray = stored.duplicate()
	if fixed.is_empty():
		return fixed
	var ends_with_newline: bool = _lines.is_empty() or _lines[_lines.size() - 1].ends_with("\n")
	var newline: String = _newline()
	for index: int in fixed.size() - 1:
		if not fixed[index].ends_with("\n"):
			fixed[index] += newline
	var last: int = fixed.size() - 1
	if not ends_with_newline:
		fixed[last] = DlgStructure.content_of(fixed[last])
	elif not fixed[last].ends_with("\n"):
		fixed[last] += newline
	return fixed


# The ending most of the file's lines have.
func _newline() -> String:
	var windows: int = 0
	var unix: int = 0
	for stored: String in _lines:
		if stored.ends_with("\r\n"):
			windows += 1
		elif stored.ends_with("\n"):
			unix += 1
	return "\r\n" if windows > unix else "\n"


func _ending_of(line: DlgLine) -> String:
	return _lines[line.number - 1].substr(line.raw.length())


func _bom() -> String:
	return String.chr(0xFEFF) if _has_bom else ""


func _take_id() -> int:
	_next_id += 1
	return _next_id - 1


# What the game would make of [param stored].
func _parse(stored: PackedStringArray) -> DialogueTree:
	return DialogueScript.parse("".join(stored), &"", is_remarks)


func _parsed() -> DialogueTree:
	if _tree == null:
		_tree = _parse(_lines)
	return _tree


func _can_edit() -> bool:
	last_error = read_only_reason
	return read_only_reason.is_empty()


# The line numbered [param number] if it's of [param kind], or null with the reason noted.
func _expect(number: int, kind: DlgLine.Kind) -> DlgLine:
	if not _can_edit():
		return null
	var line: DlgLine = line_at(number)
	if line == null or line.kind != kind:
		last_error = "Line %d isn't %s." % [number, _KIND_WORDS[kind]]
		return null
	return line


func _name_error(section_name: StringName) -> String:
	# The pattern's "$" also matches before a last line break.
	if _has_break(String(section_name)) \
			or DialogueScript.name_pattern.search(String(section_name)) == null:
		return "A section's name is in lower case, like 'at_the_wheel'."
	if section_named(section_name) != null:
		return "There's already a section called '%s'." % section_name
	return ""


# Why a section can't be renamed or removed, or "".
func _headed_error(section: DlgSection, section_name: StringName) -> String:
	if section == null:
		return "There's no section called '%s'." % section_name
	if section.header_number == 0:
		return "These lines have no '~ %s' line above them to change." % section_name
	if section_name == DialogueTree.START and not is_remarks:
		return "'start' is where the conversation begins, so it stays."
	return ""


func _refuse(reason: String) -> DlgEdit:
	last_error = reason
	return null


func _nothing() -> DlgEdit:
	var edit: DlgEdit = DlgEdit.new()
	edit.before_hash = text_hash()
	edit.after_hash = edit.before_hash
	return edit


static func _new_line(kind: DlgLine.Kind) -> DlgLine:
	var line: DlgLine = DlgLine.new()
	line.kind = kind
	return line


static func _split(source: String) -> PackedStringArray:
	var stored: PackedStringArray = PackedStringArray()
	var start: int = 0
	while start < source.length():
		var stop: int = source.find("\n", start)
		if stop < 0:
			stored.append(source.substr(start))
			break
		stored.append(source.substr(start, stop - start + 1))
		start = stop + 1
	return stored


static func _replaced(raw: String, span: Vector2i, with: String) -> String:
	return raw.substr(0, span.x) + with + raw.substr(span.y)


# The cue's line with new words after its verb, keeping the spacing of what stays.
static func _with_args(line: DlgLine, args: PackedStringArray) -> String:
	var raw: String = line.raw
	if args.size() == line.args.size():
		# From the right, so the earlier positions still hold.
		for index: int in range(args.size() - 1, -1, -1):
			if args[index] != line.args[index]:
				raw = _replaced(raw, line.arg_spans[index], args[index])
		return raw
	var kept: int = 0
	while kept < mini(args.size(), line.args.size()) and args[kept] == line.args[kept]:
		kept += 1
	var start: int = line.arg_spans[kept - 1].y if kept > 0 else line.verb_span.y
	var stop: int = line.arg_spans[-1].y if not line.args.is_empty() else line.verb_span.y
	var added: String = ""
	for index: int in range(kept, args.size()):
		added += " " + args[index]
	return _replaced(raw, Vector2i(start, stop), added)


static func _indent_of(raw: String) -> String:
	return raw.left(raw.length() - raw.strip_edges(true, false).length())


static func _has_break(words: String) -> bool:
	return words.contains("\n") or words.contains("\r")


# One word: not empty, with no spaces, tabs or line breaks.
static func _is_word(word: String) -> bool:
	if word.is_empty():
		return false
	for letter: String in word:
		if letter.unicode_at(0) <= 32:
			return false
	return true


# The first mistake in [param after] that wasn't already there, without its line number
# (adding a line shifts the others), or "".
static func _first_new_error(before: PackedStringArray, after: PackedStringArray) -> String:
	var known: Dictionary[String, int] = {}
	for message: String in before:
		var key: String = _without_number(message)
		var count: int = known.get(key, 0)
		known[key] = count + 1
	for message: String in after:
		var key: String = _without_number(message)
		var count: int = known.get(key, 0)
		if count == 0:
			return key
		known[key] = count - 1
	return ""


static func _without_number(message: String) -> String:
	if message.begins_with("line "):
		return message.substr(message.find(": ") + 2)
	return message


# Whether a line that stays would end up under another "~" or "?" line, or a new one would
# pick up a "?" already there (see [method DlgStructure.places]). No edit means to.
static func _moves_a_line(was: Dictionary[int, Vector2i],
		now: Dictionary[int, Vector2i]) -> bool:
	for id: int in now:
		if was.has(id):
			if was[id] != now[id]:
				return true
		elif now[id].y != 0:
			return true
	return false


# Whether a "? else" that stays would answer a different "?" than before.
static func _moves_an_else(was: Dictionary[int, int], now: Dictionary[int, int]) -> bool:
	for id: int in now:
		if was.has(id) and was[id] != now[id]:
			return true
	return false


# For each "? else" statement, the id of the guarded statement before it in its section
# (0 for none). Read from the parser's steps, which leave out a statement the game can't
# read, and its "?" with it.
static func _else_answers(tree: DialogueTree, ids: PackedInt32Array) -> Dictionary[int, int]:
	var answers: Dictionary[int, int] = {}
	var guarded: int = 0
	for step: DialogueStep in tree.steps:
		if step.line_number == 0:
			# The end the parser puts after each section.
			guarded = 0
		elif step.is_else:
			answers[ids[step.line_number - 1]] = guarded
		elif not step.guard.is_empty():
			guarded = ids[step.line_number - 1]
	return answers
