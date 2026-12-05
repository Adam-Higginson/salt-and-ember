@tool
class_name ScriptEdits
extends RefCounted
## What the Script panel can do to a [DlgDocument], each as one [ScriptStep] that
## undoes and redoes as one. Every change goes through the document's own edits,
## so nothing it didn't mean to change is touched, and a change the game would
## read as a mistake is refused. Lines are named by [member DlgLine.id].

## The words a new line or reply starts with, ready to be typed over.
const NEW_WORDS: String = "…"
## How long a new pause waits.
const PAUSE_SECONDS: String = "1.0"


## Changes what the line or reply [param id] says.
static func words(document: DlgDocument, id: int, text: String) -> ScriptStep:
	var line: DlgLine = document.line_by_id(id)
	var step: ScriptStep = ScriptStep.new("Change words")
	if line == null:
		return step.refuse(document, "That line is gone.")
	if line.kind == DlgLine.Kind.REPLY:
		step.take(document.set_reply_text(line.number, text), document)
	else:
		step.take(document.set_words(line.number, text), document)
	step.focus_id = id
	return step


## Changes who says the line [param id] (&"" or [code]narrator[/code] for no one).
static func speaker(document: DlgDocument, id: int, who: StringName) -> ScriptStep:
	var line: DlgLine = document.line_by_id(id)
	var step: ScriptStep = ScriptStep.new("Change speaker")
	if line == null:
		return step.refuse(document, "That line is gone.")
	step.take(document.set_speaker(line.number, who), document)
	step.focus_id = id
	return step


## A new line by [param who] after [param after] (at the end of the section if
## it's null or leaves the conversation).
static func add_line(document: DlgDocument, section: StringName, after: ScriptView.Card,
		who: StringName, text: String = NEW_WORDS) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add line")
	var index: int = _insert_index(document, section, after)
	if step.take(document.insert_line(section, index, who, text), document):
		step.focus_id = document.focus_id
	return step


## A new cue ([code]@verb args[/code]) happening as [param card] comes up: before
## its words, after its other cues. With no card, after everything.
static func add_cue(document: DlgDocument, section: StringName, card: ScriptView.Card,
		verb: StringName, args: PackedStringArray) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add %s" % ("a pause" if verb == &"wait" else "cue"))
	var index: int = _cue_index(document, section, card)
	if step.take(document.insert_cue(section, index, verb, args), document):
		# The card stays the one in hand; a card made of the new cue alone takes it.
		step.focus_id = card.id if card != null else document.focus_id
	return step


## [code]set flag[/code] or [code]clear flag[/code] as [param card] comes up.
static func add_flag(document: DlgDocument, section: StringName, card: ScriptView.Card,
		flag: StringName, clears: bool = false) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Clear a flag" if clears else "Set a flag")
	var index: int = _cue_index(document, section, card)
	var undo: DlgEdit = document.insert_clear(section, index, flag) if clears \
			else document.insert_set(section, index, flag)
	if step.take(undo, document):
		step.focus_id = card.id if card != null else document.focus_id
	return step


## A jump to [param target] after [param card].
static func add_jump(document: DlgDocument, section: StringName, card: ScriptView.Card,
		target: StringName) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add jump")
	var index: int = _insert_index(document, section, card)
	if step.take(document.insert_jump(section, index, target), document):
		step.focus_id = document.focus_id
	return step


## Changes the words after the verb of the cue [param id].
static func cue_args(document: DlgDocument, id: int, args: PackedStringArray) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Change cue")
	var line: DlgLine = document.line_by_id(id)
	if line == null:
		return step.refuse(document, "That's gone.")
	step.take(document.set_cue_args(line.number, args), document)
	step.focus_id = id
	return step


## The words of a [code]@music[/code] with [param track] (or "stop") for the one they
## name: whether it crossfades, and over how many seconds, stay.
static func music_args(args: PackedStringArray, track: String) -> PackedStringArray:
	var crossing: bool = args.size() > 1 and args[0] == "crossfade"
	var seconds_at: int = 2 if crossing else 1
	var changed: PackedStringArray = PackedStringArray()
	# There's no "crossfade stop".
	if crossing and track != "stop":
		changed.append("crossfade")
	changed.append(track)
	if args.size() > seconds_at:
		changed.append(args[seconds_at])
	return changed


## Turns the cue [param id] into another verb (a move that waits into one that
## plays under, say), where it is.
static func cue_verb(document: DlgDocument, id: int, verb: StringName,
		args: PackedStringArray) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Change cue")
	var line: DlgLine = document.line_by_id(id)
	if line == null or line.kind != DlgLine.Kind.CUE:
		return step.refuse(document, "That's gone.")
	if line.verb == verb:
		return cue_args(document, id, args)
	if not line.guard.is_empty() or line.is_else:
		return step.refuse(document,
				"It only happens when something is true, so change it in the file.")
	var section: DlgSection = document.section_named(line.section)
	var index: int = section.index_of(line.number)
	if not step.take(document.insert_cue(line.section, index, verb, args), document):
		return step
	var added: int = document.focus_id
	var old: DlgLine = document.line_by_id(id)
	if step.take(document.remove_statement(old.number), document):
		step.focus_id = added
	return step


## Removes the one statement [param id] (a cue, a set, a reply).
static func remove_statement(document: DlgDocument, id: int) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Remove")
	var line: DlgLine = document.line_by_id(id)
	if line == null:
		return step.refuse(document, "That's gone already.")
	if step.take(document.remove_statement(line.number), document):
		step.focus_id = document.focus_id
	return step


## Removes [param card] with the cues that happen as it comes up.
static func remove_card(document: DlgDocument, card: ScriptView.Card) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Remove")
	var ids: PackedInt32Array = card.statement_ids()
	ids.reverse()
	for id: int in ids:
		var line: DlgLine = document.line_by_id(id)
		if line == null:
			return step.refuse(document, "That's gone already.")
		if not step.take(document.remove_statement(line.number), document):
			return step
	step.focus_id = document.focus_id
	return step


## Moves the card at [param at] of [param section] one up ([param delta] -1) or
## down (1), its cues with it. Nothing to do at either end.
static func move_card(document: DlgDocument, section: StringName, at: int,
		delta: int) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Move up" if delta < 0 else "Move down")
	var found: Array[ScriptView.Card] = ScriptView.cards(document, section)
	if at < 0 or at >= found.size() or at + delta < 0 or at + delta >= found.size():
		return step
	# Moving down is moving the one below up.
	var moving: ScriptView.Card = found[at] if delta < 0 else found[at + 1]
	var past: ScriptView.Card = found[at - 1] if delta < 0 else found[at]
	var ids: PackedInt32Array = moving.statement_ids()
	for offset: int in ids.size():
		var line: DlgLine = document.line_by_id(ids[offset])
		if not step.take(document.move_statement(line.number, past.first_index + offset),
				document):
			return step
	step.focus_id = found[at].id
	return step


## Moves the cue [param cue_id] one earlier (-1) or later (1) among its card's.
static func move_cue(document: DlgDocument, section: StringName, card: ScriptView.Card,
		cue_id: int, delta: int) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Move cue")
	var at: int = card.cue_ids.find(cue_id)
	if at < 0 or at + delta < 0 or at + delta >= card.cue_ids.size():
		return step
	var line: DlgLine = document.line_by_id(cue_id)
	if step.take(document.move_statement(line.number, card.first_index + at + delta), document):
		step.focus_id = card.id
	# A section's first cue is the card's own id when the card is all cues.
	if card.kind == ScriptView.Kind.EFFECTS:
		var found: Array[ScriptView.Card] = ScriptView.cards(document, section)
		if not found.is_empty():
			step.focus_id = found[-1].id
	return step


## A choice after [param after]: a reply for each of [param texts], going to the
## same place in [param targets] (a section or END).
static func add_choice(document: DlgDocument, section: StringName, after: ScriptView.Card,
		texts: PackedStringArray = PackedStringArray([NEW_WORDS, NEW_WORDS]),
		targets: PackedStringArray = PackedStringArray(["END", "END"])) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add choice")
	if after != null and after.kind == ScriptView.Kind.CHOICE:
		return step.refuse(document, "There's already a choice there: add a reply to it.")
	var index: int = _insert_index(document, section, after)
	var found: DlgSection = document.section_named(section)
	if found != null and index < found.statements.size() \
			and found.statements[index].kind == DlgLine.Kind.REPLY:
		return step.refuse(document, "There's already a choice there: add a reply to it.")
	var first: int = 0
	for which: int in texts.size():
		if not step.take(document.insert_reply(section, index + which, texts[which],
				StringName(targets[which])), document):
			return step
		if which == 0:
			first = document.focus_id
	step.focus_id = first
	return step


## Another reply to the choice [param card].
static func add_reply(document: DlgDocument, section: StringName, card: ScriptView.Card,
		text: String = NEW_WORDS, target: StringName = &"END") -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add reply")
	if card == null or card.kind != ScriptView.Kind.CHOICE:
		return step.refuse(document, "Pick a choice to add a reply to.")
	if step.take(document.insert_reply(section, card.last_index + 1, text, target), document):
		step.focus_id = document.focus_id
	return step


## Changes where the reply or jump [param id] goes: a section, or END.
static func target(document: DlgDocument, id: int, to: StringName) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Change where it goes")
	var line: DlgLine = document.line_by_id(id)
	if line == null:
		return step.refuse(document, "That's gone.")
	if line.kind == DlgLine.Kind.JUMP:
		step.take(document.set_jump_target(line.number, to), document)
	else:
		step.take(document.set_reply_target(line.number, to), document)
	step.focus_id = id
	return step


## A new section named from [param title], at the end of the file, starting with a
## line by [param who] to type over (an empty section would run into the next).
static func new_section(document: DlgDocument, title: String, who: StringName,
		text: String = NEW_WORDS) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add section")
	var name: StringName = section_name(document, title)
	if not step.take(document.add_section(name), document):
		return step
	if step.take(document.insert_line(name, 0, who, text), document):
		step.focus_id = document.focus_id
	return step


## Makes a section named from [param title] and sends the reply or jump
## [param id] to it, as one step. Returns the step; the section's name is
## [method section_name].
static func branch_to_new_section(document: DlgDocument, id: int, title: String,
		who: StringName) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Add branch")
	var name: StringName = section_name(document, title)
	if not step.take(document.add_section(name), document):
		return step
	if not step.take(document.insert_line(name, 0, who, NEW_WORDS), document):
		return step
	var line: DlgLine = document.line_by_id(id)
	if line == null:
		return step.refuse(document, "That's gone.")
	var undo: DlgEdit = document.set_jump_target(line.number, name) \
			if line.kind == DlgLine.Kind.JUMP else document.set_reply_target(line.number, name)
	if step.take(undo, document):
		step.focus_id = id
	return step


static func rename_section(document: DlgDocument, from: StringName, title: String) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Rename section")
	var name: StringName = section_name(document, title, from)
	if step.take(document.rename_section(from, name), document):
		step.focus_id = document.focus_id
	return step


static func remove_section(document: DlgDocument, section: StringName) -> ScriptStep:
	var step: ScriptStep = ScriptStep.new("Remove section")
	step.take(document.remove_section(section), document)
	return step


## [param title] as a section's name ("You ring" is [code]you_ring[/code]), not one
## already used (other than [param keeping]).
static func section_name(document: DlgDocument, title: String,
		keeping: StringName = &"") -> StringName:
	var made: String = ""
	for letter: String in title.to_lower():
		var code: int = letter.unicode_at(0)
		var plain: bool = (code >= 0x61 and code <= 0x7a) or (code >= 0x30 and code <= 0x39)
		if plain:
			made += letter
		elif letter == "'" or letter == "’":
			continue
		elif not made.ends_with("_"):
			made += "_"
	made = made.lstrip("_").rstrip("_")
	if made.length() > 24:
		made = made.left(24).rstrip("_")
	if made.is_empty():
		made = "part"
	if made[0].is_valid_int():
		made = "part_" + made
	var name: String = made
	var count: int = 2
	while document.section_named(StringName(name)) != null and StringName(name) != keeping:
		name = "%s_%d" % [made, count]
		count += 1
	return StringName(name)


# Where a new statement goes to come after [param after]: before it if the
# conversation leaves there, and by default after everything that's reached.
static func _insert_index(document: DlgDocument, section: StringName,
		after: ScriptView.Card) -> int:
	if after != null:
		return after.first_index if ScriptView.leaves(document, after) else after.last_index + 1
	var found: Array[ScriptView.Card] = ScriptView.cards(document, section)
	if found.is_empty():
		return 0
	var last: ScriptView.Card = found[-1]
	return last.first_index if ScriptView.leaves(document, last) else last.last_index + 1


# Where a cue goes to happen as [param card] comes up.
static func _cue_index(document: DlgDocument, section: StringName,
		card: ScriptView.Card) -> int:
	if card == null:
		var found: Array[ScriptView.Card] = ScriptView.cards(document, section)
		if found.is_empty():
			return 0
		return found[-1].last_index + 1
	return card.last_index + 1 if card.kind == ScriptView.Kind.EFFECTS else card.main_index()
