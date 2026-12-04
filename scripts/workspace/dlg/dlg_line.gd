@tool
class_name DlgLine
extends RefCounted
## One line of a [code].dlg[/code] file as the workspace sees it: its kind, what it says, and
## where each part sits in the text, so an edit can replace just that part. Lines are read
## the way [DialogueScript] reads them.
##
## [DlgDocument] makes these afresh after every change. Read them; don't set them.

enum Kind {
	## An empty line.
	BLANK,
	## [code]# ...[/code]
	COMMENT,
	## [code]~ name[/code], with a remark's [code][tags][/code] after it.
	SECTION,
	## [code]who: words [tag][/code]
	SPOKEN,
	## [code]- text -> target[/code]
	REPLY,
	## [code]-> target[/code]
	JUMP,
	## [code]? condition[/code]: it guards only the next statement.
	GUARD,
	## [code]@verb args[/code]
	CUE,
	## [code]set flag[/code] or [code]clear flag[/code]
	SET,
	## Anything that can't be read, kept exactly as written.
	OTHER,
}

## The kinds that are statements: what a [code]?[/code] can guard and a section holds.
const STATEMENTS: Array[Kind] = [Kind.SPOKEN, Kind.REPLY, Kind.JUMP, Kind.CUE, Kind.SET,
		Kind.OTHER]

var kind: Kind = Kind.OTHER
## Counted from 1, as in [member DialogueStep.line_number] and the parser's errors.
var number: int = 0
## Stays with a line through edits, so a selection can follow it.
var id: int = 0
## The line without its ending.
var raw: String = ""
## SPOKEN: the speaker as written, "narrator" included, or &"" if none is.
var speaker: StringName = &""
## SPOKEN's words, or a REPLY's text.
var text: String = ""
## SPOKEN: the word in square brackets at the end, or &"".
var tag: StringName = &""
## REPLY and JUMP: the section it goes to, or END.
var target: StringName = &""
## CUE: the word after the @.
var verb: StringName = &""
## CUE: the words after the verb.
var args: PackedStringArray = PackedStringArray()
## SET: the flag it changes.
var flag: StringName = &""
## SET: true for [code]clear[/code].
var clears: bool = false
## GUARD: what follows the ?, such as "else".
var condition: String = ""
## SECTION: its name.
var name: StringName = &""
## SECTION: the [code][tags][/code] after its name, as written.
var tags: String = ""

## The section it's in ([member DlgSection.name]), or &"" before the first.
var section: StringName = &""
## A statement's condition, as [member DialogueStep.guard]: "" if none, and for ? else.
var guard: String = ""
## Whether the statement is guarded by [code]? else[/code].
var is_else: bool = false
## The line number of the statement's first [code]?[/code] line, or 0.
var guard_number: int = 0
## REPLY: the line number of the first reply in its menu.
var choice_number: int = 0

## Where the parts are in [member raw], each as (start, end).
var speaker_span: Vector2i = Vector2i.ZERO
var text_span: Vector2i = Vector2i.ZERO
var target_span: Vector2i = Vector2i.ZERO
var name_span: Vector2i = Vector2i.ZERO
var verb_span: Vector2i = Vector2i.ZERO
var arg_spans: Array[Vector2i] = []


## Reads [param line] (without its ending), with nothing about what's around it.
static func classify(line: String) -> DlgLine:
	var read: DlgLine = DlgLine.new()
	read.raw = line
	var stripped: String = line.strip_edges()
	var indent: int = line.length() - line.strip_edges(true, false).length()
	# The same order of tests as DialogueScript.parse.
	if stripped.is_empty():
		read.kind = Kind.BLANK
	elif stripped.begins_with("#"):
		read.kind = Kind.COMMENT
	elif stripped.begins_with("?"):
		read.kind = Kind.GUARD
		read.condition = stripped.substr(1).strip_edges()
	elif stripped.begins_with("~"):
		read._read_header(stripped, indent)
	elif stripped.begins_with("->"):
		read._read_jump(stripped, indent)
	elif stripped.begins_with("-"):
		read._read_reply(stripped, indent)
	elif stripped.begins_with("@"):
		read._read_cue(stripped, indent)
	elif stripped.begins_with("set ") or stripped == "set":
		read._read_set(stripped)
	elif stripped.begins_with("clear ") or stripped == "clear":
		read._read_clear(stripped)
	else:
		read._read_spoken(stripped, indent)
	return read


## Whether it's a statement (see [constant STATEMENTS]).
func is_statement() -> bool:
	return STATEMENTS.has(kind)


## Whether [param other] says the same as this, whatever its spacing.
func same_fields(other: DlgLine) -> bool:
	return kind == other.kind and speaker == other.speaker and text == other.text \
			and tag == other.tag and target == other.target and verb == other.verb \
			and args == other.args and flag == other.flag and clears == other.clears \
			and name == other.name


func _read_header(stripped: String, indent: int) -> void:
	var header: String = stripped.substr(1).strip_edges()
	var written: String = header
	var tags_at: int = header.find("[")
	if tags_at >= 0:
		written = header.substr(0, tags_at).strip_edges()
	if DialogueScript.name_pattern.search(written) == null:
		return
	kind = Kind.SECTION
	name = StringName(written)
	var start: int = raw.find(written, indent + 1)
	name_span = Vector2i(start, start + written.length())
	if tags_at >= 0:
		tags = header.substr(tags_at)


func _read_jump(stripped: String, indent: int) -> void:
	var written: String = stripped.substr(2).strip_edges()
	if written.is_empty():
		return
	kind = Kind.JUMP
	target = StringName(written)
	var start: int = raw.find(written, indent + 2)
	target_span = Vector2i(start, start + written.length())


func _read_reply(stripped: String, indent: int) -> void:
	var found: RegExMatch = DialogueScript.choice_pattern.search(stripped)
	if found == null:
		return
	kind = Kind.REPLY
	text = found.get_string(1)
	target = StringName(found.get_string(2))
	text_span = Vector2i(indent + found.get_start(1), indent + found.get_end(1))
	target_span = Vector2i(indent + found.get_start(2), indent + found.get_end(2))


func _read_cue(stripped: String, indent: int) -> void:
	var words: PackedStringArray = stripped.substr(1).split(" ", false)
	if words.is_empty():
		return
	kind = Kind.CUE
	verb = StringName(words[0])
	args = words.slice(1)
	var from: int = indent + 1
	var spans: Array[Vector2i] = []
	for word: String in words:
		var start: int = raw.find(word, from)
		from = start + word.length()
		spans.append(Vector2i(start, from))
	verb_span = spans[0]
	arg_spans = spans.slice(1)


func _read_set(stripped: String) -> void:
	var found: RegExMatch = DialogueScript.set_pattern.search(stripped)
	if found == null:
		return
	kind = Kind.SET
	flag = StringName(found.get_string(1))


func _read_clear(stripped: String) -> void:
	var written: String = stripped.substr(5).strip_edges()
	if DialogueScript.name_pattern.search(written) == null:
		return
	kind = Kind.SET
	flag = StringName(written)
	clears = true


func _read_spoken(stripped: String, indent: int) -> void:
	var found: RegExMatch = DialogueScript.line_pattern.search(stripped)
	if found == null or found.get_string(2).is_empty():
		return
	kind = Kind.SPOKEN
	speaker = StringName(found.get_string(1))
	text = found.get_string(2)
	tag = StringName(found.get_string(3))
	# With no speaker written, one would go at the start.
	speaker_span = Vector2i(indent, indent)
	if found.get_start(1) >= 0:
		speaker_span = Vector2i(indent + found.get_start(1), indent + found.get_end(1))
	text_span = Vector2i(indent + found.get_start(2), indent + found.get_end(2))
