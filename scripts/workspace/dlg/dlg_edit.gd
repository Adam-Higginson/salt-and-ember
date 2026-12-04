@tool
class_name DlgEdit
extends RefCounted
## One change to a [DlgDocument]: a stretch of its lines and what replaces it. Every edit
## method returns the edit that undoes it, and [method DlgDocument.apply] returns the one
## that redoes it. It applies only to the very text it was made from.

## What it did, for an undo menu: "Change words".
var label: String = ""
## The index (from 0) of the first line replaced.
var at: int = 0
var old_lines: PackedStringArray = PackedStringArray()
var old_ids: PackedInt32Array = PackedInt32Array()
var new_lines: PackedStringArray = PackedStringArray()
var new_ids: PackedInt32Array = PackedInt32Array()
## The document's hash before this edit is applied, and after.
var before_hash: String = ""
var after_hash: String = ""
## The [member DlgLine.id] to show once it's applied, and once it's undone again.
var focus_id: int = 0
var back_focus_id: int = 0


## Whether it changes nothing, so there's nothing to keep for undo.
func is_empty() -> bool:
	return old_lines.is_empty() and new_lines.is_empty()


## The edit that puts back what this one changes.
func inverse() -> DlgEdit:
	var back: DlgEdit = DlgEdit.new()
	back.label = label
	back.at = at
	back.old_lines = new_lines
	back.old_ids = new_ids
	back.new_lines = old_lines
	back.new_ids = old_ids
	back.before_hash = after_hash
	back.after_hash = before_hash
	back.focus_id = back_focus_id
	back.back_focus_id = focus_id
	return back
