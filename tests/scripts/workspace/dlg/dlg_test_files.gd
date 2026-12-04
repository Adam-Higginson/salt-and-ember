class_name DlgTestFiles
extends RefCounted
## What the dialogue model's tests share: every conversation and fixture, and checks that
## don't lean on the model's own reading of a file.

const FIXTURES: String = "res://tests/scripts/workspace/dlg/fixtures"


## Every [code].dlg[/code] file the game has.
static func game_files() -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	for id: StringName in DialogueLibrary.all_ids():
		paths.append("%s/%s%s" % [DialogueLibrary.FOLDER, id, DialogueLibrary.ENDING])
	return paths


## Files with CRLF, a BOM, no final newline, and all of that at once.
static func fixture_files() -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(FIXTURES):
		if file.ends_with(".dlg"):
			paths.append("%s/%s" % [FIXTURES, file])
	return paths


static func every_file() -> PackedStringArray:
	var paths: PackedStringArray = game_files()
	paths.append_array(fixture_files())
	return paths


## The lines of [param text], each with its ending.
static func lines_of(text: String) -> PackedStringArray:
	var parts: PackedStringArray = text.split("\n")
	var lines: PackedStringArray = PackedStringArray()
	for index: int in parts.size() - 1:
		lines.append(parts[index] + "\n")
	if not parts[parts.size() - 1].is_empty():
		lines.append(parts[parts.size() - 1])
	return lines


## [param lines] without their endings.
static func contents(lines: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for line: String in lines:
		found.append(line.trim_suffix("\n").trim_suffix("\r"))
	return found


## What an edit must never change about a file's shape, or "" if it's kept: the BOM, the
## final newline or its absence, a newline on every other line, and CRLF all through if the
## file was.
static func shape_broken(before: String, after: String) -> String:
	if after.is_empty():
		return ""
	if (before.unicode_at(0) == 0xFEFF) != (after.unicode_at(0) == 0xFEFF):
		return "the BOM changed"
	if before.ends_with("\n") != after.ends_with("\n"):
		return "the final newline changed"
	var all_crlf: bool = before.count("\r\n") == before.count("\n")
	if all_crlf and before.contains("\r\n") and after.count("\r\n") != after.count("\n"):
		return "a line lost its CRLF"
	return ""


## How many mistakes the game's parser finds in [param text].
static func mistakes(text: String, remarks: bool) -> int:
	return DialogueScript.parse(text.trim_prefix(String.chr(0xFEFF)), &"", remarks).errors.size()


## Where [param document]'s sections and statements differ from what the game's parser
## reads in the same text. Empty when they agree. Only for a file with no mistakes.
static func differences_from_parser(document: DlgDocument) -> PackedStringArray:
	var wrong: PackedStringArray = PackedStringArray()
	var tree: DialogueTree = DialogueScript.parse(document.text().trim_prefix(String.chr(0xFEFF)),
			&"", document.is_remarks)
	var names: Array[StringName] = []
	for section: DlgSection in document.sections():
		names.append(section.name)
	if names != tree.sections.keys():
		wrong.append("sections %s, the game has %s" % [names, tree.sections.keys()])
		return wrong
	for section: DlgSection in document.sections():
		var guard: String = tree.section_guards.get(section.name, "")
		if document.is_remarks and section.guard != guard:
			wrong.append("~ %s is guarded by '%s', not '%s'" % [section.name, guard, section.guard])
		var steps: Array[DialogueStep] = steps_in(tree, section.name)
		# An empty first section shares its place with the one after it.
		if section.statements.is_empty():
			continue
		if steps.size() != section.statements.size():
			wrong.append("~ %s has %d statements, the game reads %d"
					% [section.name, section.statements.size(), steps.size()])
			continue
		for index: int in steps.size():
			var step: DialogueStep = steps[index]
			var line: DlgLine = section.statements[index]
			var mine: String = signature_of_line(line)
			var theirs: String = signature_of_step(step)
			if line.number != step.line_number or mine != theirs:
				wrong.append("line %d: %s, the game reads line %d: %s"
						% [line.number, mine, step.line_number, theirs])
	return wrong


## The steps written in [param section], without the end the parser adds.
static func steps_in(tree: DialogueTree, section: StringName) -> Array[DialogueStep]:
	var found: Array[DialogueStep] = []
	for step: DialogueStep in Remark.steps_of(tree, section):
		if step.line_number > 0:
			found.append(step)
	return found


## A step as one string, everything but where it is.
static func signature_of_step(step: DialogueStep) -> String:
	var guard: String = "else" if step.is_else else step.guard
	match step.kind:
		DialogueStep.Kind.LINE:
			return "%s|say|%s|%s|%s" % [guard, step.speaker, step.text, step.tag]
		DialogueStep.Kind.CHOICE:
			return "%s|reply|%s|%s" % [guard, step.text, step.target]
		DialogueStep.Kind.JUMP:
			return "%s|jump|%s" % [guard, step.target]
		DialogueStep.Kind.CUE:
			return "%s|cue|%s|%s" % [guard, step.cue, step.args]
	return "%s|flag|%s" % [guard, step.flag]


static func signature_of_line(line: DlgLine) -> String:
	var guard: String = "else" if line.is_else else line.guard
	match line.kind:
		DlgLine.Kind.SPOKEN:
			var speaker: StringName = &"" if line.speaker == DialogueStep.NARRATOR else line.speaker
			return "%s|say|%s|%s|%s" % [guard, speaker, line.text, line.tag]
		DlgLine.Kind.REPLY:
			return "%s|reply|%s|%s" % [guard, line.text, line.target]
		DlgLine.Kind.JUMP:
			return "%s|jump|%s" % [guard, line.target]
		DlgLine.Kind.CUE:
			return "%s|cue|%s|%s" % [guard, line.verb, line.args]
		DlgLine.Kind.SET:
			return "%s|flag|%s" % [guard, line.flag]
	return "%s|other|%s" % [guard, line.raw]
