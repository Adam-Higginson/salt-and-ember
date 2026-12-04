@tool
class_name WorkspaceCondition
extends RefCounted
## A "complete when" or "starts when" condition as the rows the editor shows:
## talked to someone, heard a part, holding an item, a flag. It reads the text
## a [DialogueCondition] reads and writes the same text back, so a condition
## made by hand (or by these rows) survives a round trip. A check it has no
## row for, such as a comparison, is kept as typed ([constant OTHER]) and shown
## under Advanced.

## A conversation was finished: [code]talked.heron[/code].
const TALKED: StringName = &"talked"
## A part of a conversation was heard: [code]talked.heron.news[/code].
const SECTION: StringName = &"section"
## An item is on the toolbar: [code]holds.herbs[/code].
const HOLDS: StringName = &"holds"
## A flag or fact is set.
const SET: StringName = &"set"
## A flag or fact is not set: [code]not night[/code].
const NOT: StringName = &"not"
## Anything else, kept as typed.
const OTHER: StringName = &"other"


## One check.
class Part extends RefCounted:
	var kind: StringName = OTHER
	## The conversation, item or flag; for [code]OTHER[/code] the text itself.
	var name: String = ""
	## The conversation's section, for [code]SECTION[/code].
	var section: String = ""

	## The text a [DialogueCondition] reads.
	func text() -> String:
		match kind:
			WorkspaceCondition.TALKED:
				return "talked.%s" % name
			WorkspaceCondition.SECTION:
				return "talked.%s.%s" % [name, section]
			WorkspaceCondition.HOLDS:
				return "holds.%s" % name
			WorkspaceCondition.NOT:
				return "not %s" % name
		return name

	## The flag or fact the check asks about, or "" for text with none.
	func asks_about() -> StringName:
		if kind == WorkspaceCondition.OTHER:
			var names: Array[StringName] = DialogueCondition.names_in(name)
			return names[0] if not names.is_empty() else &""
		return StringName(text().trim_prefix("not "))


static func part(kind: StringName, name: String, section: String = "") -> Part:
	var made: Part = Part.new()
	made.kind = kind
	made.name = name
	made.section = section
	return made


## The checks [param condition] is made of. An empty condition has none; one
## that can't be read is one [constant OTHER] part holding all of it.
static func parse(condition: String) -> Array[Part]:
	var found: Array[Part] = []
	var text: String = condition.strip_edges()
	if text.is_empty():
		return found
	if not DialogueCondition.error_in(text).is_empty():
		found.append(part(OTHER, text))
		return found
	for check: String in DialogueCondition.checks_of(text):
		found.append(_read(check))
	return found


## The condition [param parts] make: joined by [code]and[/code], or "".
static func compose(parts: Array[Part]) -> String:
	var texts: PackedStringArray = PackedStringArray()
	for each: Part in parts:
		var text: String = each.text().strip_edges()
		if not text.is_empty():
			texts.append(text)
	return " and ".join(texts)


## [param condition] with [param added] joined on, unless it asks that already.
static func with_part(condition: String, added: Part) -> String:
	var parts: Array[Part] = parse(condition)
	for each: Part in parts:
		if each.text() == added.text():
			return condition
	parts.append(added)
	return compose(parts)


## [param condition] without the check at [param index].
static func without(condition: String, index: int) -> String:
	var parts: Array[Part] = parse(condition)
	if index >= 0 and index < parts.size():
		parts.remove_at(index)
	return compose(parts)


static func _read(check: String) -> Part:
	var words: PackedStringArray = check.split(" ", false)
	if words.size() == 1:
		return _named(words[0])
	if words.size() == 2 and words[0] == "not":
		return part(NOT, words[1])
	return part(OTHER, check)


static func _named(name: String) -> Part:
	var pieces: PackedStringArray = name.split(".")
	if pieces[0] == "talked" and pieces.size() == 2:
		return part(TALKED, pieces[1])
	if pieces[0] == "talked" and pieces.size() == 3:
		return part(SECTION, pieces[1], pieces[2])
	if pieces[0] == "holds" and pieces.size() == 2:
		return part(HOLDS, pieces[1])
	return part(SET, name)
