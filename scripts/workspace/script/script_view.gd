@tool
class_name ScriptView
extends RefCounted
## A section of a conversation as the cards the Script panel shows: who says what,
## with the cues that happen as it comes up, the choices, the jumps and anything
## else. It only reads a [DlgDocument]; [ScriptEdits] changes it.

enum Kind {
	## Something said, with the cues before it.
	LINE,
	## Replies to pick from, with the cues before them.
	CHOICE,
	## Carrying on somewhere else, or finishing.
	JUMP,
	## Cues with nothing said after them (the end of a section).
	EFFECTS,
	## Something the workspace can't read, shown as written.
	OTHER,
}


## One card. It holds ids, not lines, which go stale on every change.
class Card extends RefCounted:
	var kind: Kind = Kind.LINE
	## The [member DlgLine.id] of the card's own statement: the words, the first
	## reply, the jump, or the first cue of [constant Kind.EFFECTS].
	var id: int = 0
	## The cues and sets before it, in order.
	var cue_ids: PackedInt32Array = PackedInt32Array()
	## A [constant Kind.CHOICE]'s replies, in order.
	var reply_ids: PackedInt32Array = PackedInt32Array()
	## Comments just above it, without their [code]#[/code].
	var comments: PackedStringArray = PackedStringArray()
	## Which statements of the section it holds, counted from 0.
	var first_index: int = 0
	var last_index: int = 0

	## Its own statement's place in the section (after its cues).
	func main_index() -> int:
		return first_index + cue_ids.size()

	## Every statement it holds, in order.
	func statement_ids() -> PackedInt32Array:
		var found: PackedInt32Array = cue_ids.duplicate()
		match kind:
			Kind.CHOICE:
				found.append_array(reply_ids)
			Kind.EFFECTS:
				pass
			_:
				found.append(id)
		return found

	## Whether [param line_id] is anywhere in it.
	func has_line(line_id: int) -> bool:
		return line_id == id or cue_ids.has(line_id) or reply_ids.has(line_id)


## The cards of the section [param section_name], or none if there isn't one.
static func cards(document: DlgDocument, section_name: StringName) -> Array[Card]:
	var found: Array[Card] = []
	var section: DlgSection = document.section_named(section_name)
	if section == null:
		return found
	var pending: Array[DlgLine] = []
	var pending_from: int = -1
	var after_line: int = section.first_number - 1
	for index: int in section.statements.size():
		var line: DlgLine = section.statements[index]
		if line.kind == DlgLine.Kind.CUE or line.kind == DlgLine.Kind.SET:
			if pending.is_empty():
				pending_from = index
			pending.append(line)
			continue
		if line.kind == DlgLine.Kind.REPLY and pending.is_empty() \
				and _continues(found, document, line):
			var menu: Card = found[-1]
			menu.reply_ids.append(line.id)
			menu.last_index = index
			after_line = line.number
			continue
		var card: Card = Card.new()
		match line.kind:
			DlgLine.Kind.SPOKEN:
				card.kind = Kind.LINE
			DlgLine.Kind.REPLY:
				card.kind = Kind.CHOICE
				card.reply_ids.append(line.id)
			DlgLine.Kind.JUMP:
				card.kind = Kind.JUMP
			_:
				card.kind = Kind.OTHER
		card.id = line.id
		card.first_index = pending_from if not pending.is_empty() else index
		card.last_index = index
		for cue: DlgLine in pending:
			card.cue_ids.append(cue.id)
		var head: DlgLine = pending[0] if not pending.is_empty() else line
		card.comments = _comments(document, after_line, head.number)
		after_line = line.number
		pending.clear()
		found.append(card)
	if not pending.is_empty():
		var trailing: Card = Card.new()
		trailing.kind = Kind.EFFECTS
		trailing.id = pending[0].id
		trailing.first_index = pending_from
		trailing.last_index = section.statements.size() - 1
		for cue: DlgLine in pending:
			trailing.cue_ids.append(cue.id)
		trailing.comments = _comments(document, after_line, pending[0].number)
		found.append(trailing)
	return found


## The card of [param section_name] that holds the statement [param line_id], or null.
static func card_with(found: Array[Card], line_id: int) -> Card:
	for card: Card in found:
		if card.has_line(line_id):
			return card
	return null


## Which of [param found] a running game says it is playing: it names line
## [param number] of the file it read, and the words [param text] on screen (""
## while a cue works). Edits since may have moved that line, so the words count
## for more than the number. 0 when it can't be told.
static func card_playing(found: Array[Card], document: DlgDocument, number: int,
		text: String) -> int:
	var at: DlgLine = document.line_at(number)
	# A cue has no words, so with none said only a line without any will do.
	if at != null and at.text == text:
		var there: Card = card_with(found, at.id)
		if there != null:
			return there.id
	if text.is_empty():
		return 0
	var saying: PackedInt32Array = PackedInt32Array()
	for card: Card in found:
		for line_id: int in card.statement_ids():
			var line: DlgLine = document.line_by_id(line_id)
			if line != null and line.text == text:
				saying.append(card.id)
				break
	return saying[0] if saying.size() == 1 else 0


## Where in [param found] the card holding [param line_id] is, or -1.
static func index_of(found: Array[Card], line_id: int) -> int:
	for index: int in found.size():
		if found[index].has_line(line_id):
			return index
	return -1


## Whether the conversation always goes somewhere else at [param card], so that
## nothing after it is reached: a jump with no [code]?[/code], or a choice that is
## always offered, having a reply with no condition (or a "? else" one after a
## conditional one). The game offers a menu if any of its replies passes.
static func leaves(document: DlgDocument, card: Card) -> bool:
	if card.kind == Kind.JUMP:
		var jump: DlgLine = document.line_by_id(card.id)
		return jump != null and jump.guard.is_empty() and not jump.is_else
	if card.kind != Kind.CHOICE:
		return false
	var conditional: bool = false
	for reply_id: int in card.reply_ids:
		var reply: DlgLine = document.line_by_id(reply_id)
		if reply == null:
			continue
		if reply.is_else:
			if conditional:
				return true
		elif reply.guard.is_empty():
			return true
		else:
			conditional = true
	return false


## The shot showing when the statement [param line_id] comes up: the last
## [code]@shot[/code] at or before it in its section, as its name, or "".
static func shot_at(document: DlgDocument, line_id: int) -> String:
	var line: DlgLine = document.line_by_id(line_id)
	if line == null:
		return ""
	var section: DlgSection = document.section_named(line.section)
	if section == null:
		return ""
	var shown: String = ""
	for statement: DlgLine in section.statements:
		if statement.number > line.number:
			break
		if statement.kind == DlgLine.Kind.CUE and statement.verb == &"shot" \
				and not statement.args.is_empty():
			shown = statement.args[0]
	return shown


## The shot [param card] is seen from, as [method shot_at], counting every cut
## it holds. A card of doings alone that ends by letting the camera go is seen
## from the shot it held on the way.
static func shot_for(document: DlgDocument, card: Card) -> String:
	var held: PackedInt32Array = card.statement_ids()
	if held.is_empty():
		return ""
	var last: String = shot_at(document, held[held.size() - 1])
	if last != "free" or card.kind == Kind.LINE or card.kind == Kind.CHOICE:
		return last
	for index: int in range(held.size() - 2, -1, -1):
		var before: String = shot_at(document, held[index])
		if not before.is_empty() and before != "free":
			return before
	return last


# Whether the reply [param line] is part of the menu of the last card.
static func _continues(found: Array[Card], document: DlgDocument, line: DlgLine) -> bool:
	if found.is_empty() or found[-1].kind != Kind.CHOICE:
		return false
	var first: DlgLine = document.line_by_id(found[-1].id)
	return first != null and first.choice_number == line.choice_number


# The comments after line [param after] and before line [param before].
static func _comments(document: DlgDocument, after: int, before: int) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for number: int in range(after + 1, before):
		var line: DlgLine = document.line_at(number)
		if line != null and line.kind == DlgLine.Kind.COMMENT:
			found.append(line.raw.strip_edges().trim_prefix("#").strip_edges())
	return found
