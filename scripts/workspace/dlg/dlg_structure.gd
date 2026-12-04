@tool
class_name DlgStructure
extends RefCounted
## The lines and sections of a [code].dlg[/code] file, worked out from its stored lines.
## Used by [DlgDocument]; nothing else needs it.

var lines: Array[DlgLine] = []
var sections: Array[DlgSection] = []

# The numbers of the lines the game makes a step of. One it drops starts no section and
# parts no menu.
var _steps: Dictionary[int, bool] = {}


## A stored line without its ending.
static func content_of(stored: String) -> String:
	if stored.ends_with("\r\n"):
		return stored.left(-2)
	if stored.ends_with("\n"):
		return stored.left(-1)
	return stored


## Reads [param stored] (each line with its ending), whose ids are [param ids] and which the
## game reads as [param tree].
static func read(stored: PackedStringArray, ids: PackedInt32Array,
		tree: DialogueTree) -> DlgStructure:
	var found: DlgStructure = DlgStructure.new()
	for step: DialogueStep in tree.steps:
		found._steps[step.line_number] = true
	for index: int in stored.size():
		var line: DlgLine = DlgLine.classify(content_of(stored[index]))
		line.number = index + 1
		line.id = ids[index]
		found.lines.append(line)
	found._group()
	found._measure()
	return found


## The section called [param name], or null.
func section_named(name: StringName) -> DlgSection:
	for section: DlgSection in sections:
		if section.name == name:
			return section
	return null


## For each statement and [code]~[/code] line, by id: x is the [code]~[/code] line it's under
## (0 for none), y the [code]?[/code] line waiting on it (0 for none).
func places() -> Dictionary[int, Vector2i]:
	var found: Dictionary[int, Vector2i] = {}
	var header: int = 0
	var waiting: int = 0
	for line: DlgLine in lines:
		if line.kind == DlgLine.Kind.GUARD:
			waiting = line.id
		elif line.kind == DlgLine.Kind.SECTION or line.is_statement():
			if line.kind == DlgLine.Kind.SECTION:
				header = line.id
			found[line.id] = Vector2i(header, waiting)
			waiting = 0
	return found


# Sorts the statements into sections and gives each its guard.
func _group() -> void:
	var current: DlgSection = null
	var guards: Array[DlgLine] = []
	for line: DlgLine in lines:
		# The game won't start a second section of the same name.
		if line.kind == DlgLine.Kind.SECTION and section_named(line.name) != null:
			line.kind = DlgLine.Kind.OTHER
		if line.kind == DlgLine.Kind.GUARD:
			guards.append(line)
		elif line.kind == DlgLine.Kind.SECTION:
			current = DlgSection.new()
			current.name = line.name
			current.header_number = line.number
			current.tags = line.tags
			if not guards.is_empty():
				current.guard = guards[-1].condition
			guards.clear()
			sections.append(current)
		elif line.is_statement():
			if current == null and _steps.has(line.number):
				current = DlgSection.new()
				current.name = DialogueTree.START
				sections.append(current)
			if not guards.is_empty():
				line.is_else = guards[-1].condition == "else"
				line.guard = "" if line.is_else else guards[-1].condition
				line.guard_number = guards[0].number
				guards.clear()
			if current != null:
				current.statements.append(line)
		if current != null:
			line.section = current.name
	for section: DlgSection in sections:
		_number_menus(section)


func _number_menus(section: DlgSection) -> void:
	var first: int = 0
	for statement: DlgLine in section.statements:
		if statement.kind == DlgLine.Kind.REPLY:
			if first == 0:
				first = statement.number
			statement.choice_number = first
		# One the game drops doesn't come between two replies.
		elif _steps.has(statement.number):
			first = 0


# Finds the first and last lines that belong to each section.
func _measure() -> void:
	for section: DlgSection in sections:
		section.first_number = _first_of(section)
	for index: int in sections.size():
		var section: DlgSection = sections[index]
		var next_first: int = lines.size() + 1
		if index + 1 < sections.size():
			next_first = sections[index + 1].first_number
		var last: int = section.header_number
		if not section.statements.is_empty():
			last = section.statements[-1].number
		# lines[last] is the line after line number `last`.
		while last + 1 < next_first and lines[last].kind == DlgLine.Kind.COMMENT:
			last += 1
		section.last_number = last
		# Its comments and ? above the ~ line are its own, not the section before's.
		for number: int in range(section.first_number, last + 1):
			lines[number - 1].section = section.name


func _first_of(section: DlgSection) -> int:
	if section.header_number == 0:
		var statement: DlgLine = section.statements[0]
		return statement.guard_number if statement.guard_number > 0 else statement.number
	var first: int = section.header_number - 1
	# Every ? waiting on the ~ line is the section's, past comments and blank lines.
	var look: int = first - 1
	while look >= 0 and (lines[look].kind == DlgLine.Kind.BLANK
			or lines[look].kind == DlgLine.Kind.COMMENT
			or lines[look].kind == DlgLine.Kind.GUARD):
		if lines[look].kind == DlgLine.Kind.GUARD:
			first = look
		look -= 1
	# Comments right above are about the section, except the ones heading the file.
	var top: int = first
	while top > 0 and lines[top - 1].kind == DlgLine.Kind.COMMENT:
		top -= 1
	if top > 0:
		first = top
	return first + 1
