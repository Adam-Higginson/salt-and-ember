@tool
class_name DlgSection
extends RefCounted
## A [code]~ name[/code] part of a conversation, as [DlgDocument] sees it. Read it; don't
## set it.

var name: StringName = &""
## The line number of its [code]~[/code] line, or 0 for statements written before the first
## one, which the game reads as [code]start[/code].
var header_number: int = 0
## The first line that belongs to it: a comment or [code]?[/code] just above its
## [code]~[/code] line, or that line itself.
var first_number: int = 0
## The last line that belongs to it: its last statement, with any comments right under it.
var last_number: int = 0
## A remark's [code][tags][/code], as written.
var tags: String = ""
## A remark's guard, from the [code]?[/code] line before its [code]~[/code] line.
var guard: String = ""
## Its statements, in order (see [constant DlgLine.STATEMENTS]).
var statements: Array[DlgLine] = []


## Where the statement on line [param number] is among [member statements], or -1.
func index_of(number: int) -> int:
	for index: int in statements.size():
		if statements[index].number == number:
			return index
	return -1


## The replies offered together with the one on line [param number]. Replies in a row are
## one choice.
func menu_at(number: int) -> Array[DlgLine]:
	var found: Array[DlgLine] = []
	var at: int = index_of(number)
	if at < 0 or statements[at].kind != DlgLine.Kind.REPLY:
		return found
	var first: int = statements[at].choice_number
	for statement: DlgLine in statements:
		if statement.kind == DlgLine.Kind.REPLY and statement.choice_number == first:
			found.append(statement)
	return found
