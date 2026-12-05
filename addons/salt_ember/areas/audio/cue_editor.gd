@tool
class_name SeCueEditor
extends RefCounted
## Puts audio cues into conversations, through the lossless dialogue model, and
## takes them back. Each cue added is one step of undo; the file is saved as the
## cue goes in, so Play hears it straight away.
##
## It only writes a file that is still as it was read, and only undoes over its
## own change.

## A line can be chosen with this to mean "after the last line".
const END_ID: int = -1


## A place in a conversation a cue can go before.
class Spot extends RefCounted:
	var section: StringName
	## The line's [member DlgLine.id], or [constant END_ID].
	var id: int
	## The line as written, to notice a file that changed under us.
	var raw: String
	## The line in words, and its section.
	var label: String
	var detail: String
	## Whether a [code]?[/code] can skip the line, which the cue won't share.
	var guarded: bool = false
	## Whether someone says it.
	var spoken: bool = false


## One cue that was put in.
class Added extends RefCounted:
	var path: String
	var words: String
	var line_label: String
	var guarded: bool = false
	var document: DlgDocument
	## Takes it out again, and puts it back.
	var undo_edit: DlgEdit
	var redo_edit: DlgEdit
	var applied: bool = true


## Something was added, taken back or put back.
signal changed

## Names the people in a conversation (the Story catalog's), or empty.
var person_name: Callable

var _documents: Dictionary[String, DlgDocument] = {}
## Why the last request was refused, in words, or "".
var last_error: String = ""
## The last cue added that is still in.
var last_added: Added = null
## The conversation last written to, or "".
var last_path: String = ""


## The document of the file [param path], read again if it changed on disk, or
## null if it isn't there.
func open(path: String) -> DlgDocument:
	if not FileAccess.file_exists(path):
		_documents.erase(path)
		return null
	var held: DlgDocument = _documents.get(path)
	if held == null:
		held = DlgDocument.load_file(path)
		_documents[path] = held
	elif held.saved_hash != FileAccess.get_sha256(path):
		held.load_bytes(FileAccess.get_file_as_bytes(path))
	return held


## Where a cue can go in the conversation at [param path], in order.
func spots(path: String) -> Array[Spot]:
	var found: Array[Spot] = []
	var document: DlgDocument = open(path)
	if document == null:
		return found
	for section: DlgSection in document.sections():
		for line: DlgLine in section.statements:
			var spot: Spot = Spot.new()
			spot.section = section.name
			spot.id = line.id
			spot.raw = line.raw
			spot.label = describe_line(line)
			spot.detail = "line %d" % line.number
			spot.guarded = not line.guard.is_empty() or line.is_else
			spot.spoken = line.kind == DlgLine.Kind.SPOKEN
			found.append(spot)
		if _can_add_at_end(section):
			var end: Spot = Spot.new()
			end.section = section.name
			end.id = END_ID
			end.label = "After the last line"
			end.detail = "end"
			found.append(end)
	return found


## [param line] in plain words.
func describe_line(line: DlgLine) -> String:
	match line.kind:
		DlgLine.Kind.SPOKEN:
			return "%s: %s" % [_name_of(line.speaker), line.text]
		DlgLine.Kind.REPLY:
			return "Choice: %s" % line.text
		DlgLine.Kind.JUMP:
			return "Go to %s" % line.target
		DlgLine.Kind.CUE:
			if line.verb == WorkspaceAudioCues.MUSIC or line.verb == WorkspaceAudioCues.SOUND:
				return WorkspaceAudioCues.describe(line.verb, line.args)
	return line.raw.strip_edges()


## Puts the cue [param verb] [param args] before the line of [param spot] in
## the conversation at [param path], saves it, and records one step with
## [param undo] (the editor's, so Ctrl+Z takes it out). Returns what was
## added, or null with [member last_error] saying why not.
func add(path: String, spot: Spot, verb: StringName, args: PackedStringArray,
		undo: SeAudioUndo) -> Added:
	last_error = ""
	var document: DlgDocument = open(path)
	if document == null or spot == null:
		return _refuse("Choose a conversation and a line first.")
	var section: DlgSection = document.section_named(spot.section)
	if section == null:
		return _refuse("That section isn't in the conversation any more.")
	var index: int = section.statements.size()
	if spot.id != END_ID:
		var line: DlgLine = document.line_by_id(spot.id)
		if line == null or line.raw != spot.raw or line.section != spot.section:
			return _refuse("The conversation changed since you chose that line. Choose it again.")
		index = WorkspaceAudioCues.index_before(section, line)
	var back: DlgEdit = document.insert_cue(spot.section, index, verb, args)
	if back == null:
		return _refuse(document.last_error)
	var written: Error = _write(path, document)
	if written != OK:
		document.apply(back)
		return _refuse("Couldn't save %s (%s)." % [path.get_file(), error_string(written)])
	var added: Added = Added.new()
	added.path = path
	added.words = WorkspaceAudioCues.written(verb, args)
	added.line_label = spot.label
	added.guarded = spot.guarded
	added.document = document
	added.undo_edit = back
	last_added = added
	last_path = path
	if undo != null:
		# The file is already written: nothing is left to save.
		undo.create_action("Add %s" % added.words, self, false)
		undo.do_method(self, &"put_back", [added])
		undo.undo_method(self, &"take_back", [added])
		undo.commit_action(false)
	changed.emit()
	return added


## Takes [param added] out again. Safe to ask twice. Returns whether it's out.
func take_back(added: Added) -> bool:
	if added == null or not added.applied:
		return true
	var redo: DlgEdit = _step(added, added.undo_edit)
	if redo == null:
		return false
	added.redo_edit = redo
	added.applied = false
	if last_added == added:
		last_added = null
	changed.emit()
	return true


## Puts [param added] back after [method take_back].
func put_back(added: Added) -> bool:
	if added == null or added.applied or added.redo_edit == null:
		return true
	var undo: DlgEdit = _step(added, added.redo_edit)
	if undo == null:
		return false
	added.undo_edit = undo
	added.applied = true
	last_added = added
	changed.emit()
	return true


# Applies one edit of ours and saves, unless the file changed in between.
func _step(added: Added, edit: DlgEdit) -> DlgEdit:
	last_error = ""
	var document: DlgDocument = added.document
	if not FileAccess.file_exists(added.path) \
			or FileAccess.get_sha256(added.path) != document.saved_hash:
		last_error = "%s has changed since, so that can't be undone here." % added.path.get_file()
		changed.emit()
		return null
	var opposite: DlgEdit = document.apply(edit)
	if opposite == null:
		last_error = document.last_error
		changed.emit()
		return null
	if _write(added.path, document) != OK:
		document.apply(opposite)
		last_error = "Couldn't save %s." % added.path.get_file()
		changed.emit()
		return null
	last_path = added.path
	return opposite


func _write(path: String, document: DlgDocument) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(document.to_bytes())
	file.close()
	document.mark_saved()
	return OK


# Nothing after a jump or a choice would ever be reached.
static func _can_add_at_end(section: DlgSection) -> bool:
	if section.statements.is_empty():
		return true
	var last: DlgLine = section.statements[section.statements.size() - 1]
	return last.kind != DlgLine.Kind.JUMP and last.kind != DlgLine.Kind.REPLY \
			and last.kind != DlgLine.Kind.OTHER


func _name_of(speaker: StringName) -> String:
	if speaker == &"" or speaker == &"narrator":
		return "Narrator"
	if person_name.is_valid():
		return person_name.call(speaker)
	return WorkspaceNames.person(speaker)


func _refuse(why: String) -> Added:
	last_error = why
	changed.emit()
	return null
