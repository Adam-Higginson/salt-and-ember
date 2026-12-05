@tool
class_name ScriptUses
extends RefCounted
## Where conversations use a shot, a mark or a move by name, for the selection
## card: "used in Workshop, line 4". Read from the [code].dlg[/code] files' text.
## A line number counts what's said, so "line 4" is the fourth thing said.

## The cues that name a shot, a move and a mark, and which of their words does.
const SHOT_CUES: Dictionary[StringName, int] = {&"shot": 0}
const MOVE_CUES: Dictionary[StringName, int] = {&"play": 0, &"start": 0, &"queue": 0}
const MARK_CUES: Dictionary[StringName, int] = {
	&"place": 1, &"walk": 1, &"send": 1, &"go": 1, &"face": 1,
}


## One place a name is used.
class Use extends RefCounted:
	## The conversation's id (its file's name).
	var conversation: StringName
	## The number of the thing said it comes with, from 1 (0 if nothing's said).
	var line: int
	## The file's line, from 1, for opening it there.
	var number: int


## Where [param text] (the file [param conversation]) uses [param name] with one
## of [param cues].
static func in_text(conversation: StringName, text: String, cues: Dictionary[StringName, int],
		name: String) -> Array[Use]:
	var found: Array[Use] = []
	var said: int = 0
	var waiting: Array[Use] = []
	var number: int = 0
	for raw: String in text.split("\n"):
		number += 1
		var line: DlgLine = DlgLine.classify(raw.trim_suffix("\r"))
		if line.kind == DlgLine.Kind.SPOKEN:
			said += 1
			for use: Use in waiting:
				use.line = said
			waiting.clear()
		elif line.kind == DlgLine.Kind.CUE and cues.has(line.verb) \
				and line.args.size() > cues[line.verb] and line.args[cues[line.verb]] == name:
			var use: Use = Use.new()
			use.conversation = conversation
			use.number = number
			found.append(use)
			waiting.append(use)
	# A cue after everything said comes with the last of it.
	for use: Use in waiting:
		use.line = said
	return found


## The shots [param text] asks for, so a conversation can be matched to the
## location it plays in.
static func shot_names(text: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for raw: String in text.split("\n"):
		var line: DlgLine = DlgLine.classify(raw.trim_suffix("\r"))
		if line.kind == DlgLine.Kind.CUE and line.verb == &"shot" and not line.args.is_empty() \
				and line.args[0] != "free" and not names.has(line.args[0]):
			names.append(line.args[0])
	return names
