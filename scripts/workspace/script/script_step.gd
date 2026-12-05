@tool
class_name ScriptStep
extends RefCounted
## One thing the user did in the Script panel, kept as the [DlgEdit]s that undo
## it, so that several edits (a new choice with its two branches) undo as one.

## What it did, for tooltips: "Add choice".
var label: String = ""
## The edits that undo it, in the order they were made.
var edits: Array[DlgEdit] = []
## The [member DlgLine.id] to show once it's done, or 0.
var focus_id: int = 0
## Why it couldn't be done, in words to show, or "".
var error: String = ""


func _init(step_label: String = "") -> void:
	label = step_label


## Whether it changed anything.
func is_empty() -> bool:
	return edits.is_empty()


## Whether it was refused.
func failed() -> bool:
	return not error.is_empty()


## Adds what an edit just made on [param document] returned ([param undo]). Returns
## whether it worked. When it didn't, [member error] says why and everything made
## so far in this step is undone.
func take(undo: DlgEdit, document: DlgDocument) -> bool:
	if failed():
		return false
	if undo == null:
		var why: String = document.last_error
		_rewind(document)
		error = why if not why.is_empty() else "That can't be done."
		return false
	if not undo.is_empty():
		edits.append(undo)
	return true


## Fails the step for a reason of the caller's own, undoing what was made so far.
func refuse(document: DlgDocument, why: String) -> ScriptStep:
	_rewind(document)
	error = why
	return self


## Undoes (or redoes) this step on [param document] and returns the opposite step,
## or null (with [member error]) if the text has changed since.
func apply(document: DlgDocument) -> ScriptStep:
	error = ""
	var back: ScriptStep = ScriptStep.new(label)
	for index: int in range(edits.size() - 1, -1, -1):
		var opposite: DlgEdit = document.apply(edits[index])
		if opposite == null:
			error = document.last_error
			back._rewind(document)
			return null
		back.edits.append(opposite)
	back.focus_id = document.focus_id
	return back


# Takes back every edit made so far.
func _rewind(document: DlgDocument) -> void:
	for index: int in range(edits.size() - 1, -1, -1):
		document.apply(edits[index])
	edits.clear()
