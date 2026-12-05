@tool
class_name SeCueEditor
extends RefCounted
## Puts audio cues into conversations, through the lossless dialogue model, and
## takes them back. Each cue added is one step of the editor's undo.
##
## A conversation the Script panel has open takes the cue as its own unsaved
## work, and as a step of its undo too (see [member shared]). Otherwise the file is saved as the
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
	## The Script panel's open conversation it went into, or null for a file.
	var shared: SeDlgDocument = null
	## That conversation without the cue, and with it.
	var before: PackedByteArray
	var after: PackedByteArray
	## The [member DlgLine.id] of the cue's line there.
	var line_id: int = 0


## Something was added, taken back or put back.
signal changed

## Names the people in a conversation (the Story catalog's), or empty.
var person_name: Callable
## Gives the [SeDlgDocument] the Script panel has open for a path, or null.
var shared: Callable

var _documents: Dictionary[String, DlgDocument] = {}
## Why the last request was refused, in words, or "".
var last_error: String = ""
## The last cue added that is still in.
var last_added: Added = null
## The conversation last written to, or "".
var last_path: String = ""
# Every cue that went into an open conversation: any of them may be undone or
# redone there, and Godot's history still holds them all.
var _in_script: Array[Added] = []


## The document of the file [param path]: the Script panel's if it has it open,
## else the file's, read again if it changed on disk. Null if it isn't there.
func open(path: String) -> DlgDocument:
	var held: SeDlgDocument = _open_in_script(path)
	if held != null:
		return held.model
	if not FileAccess.file_exists(path):
		_documents.erase(path)
		return null
	var read: DlgDocument = _documents.get(path)
	if read == null:
		read = DlgDocument.load_file(path)
		_documents[path] = read
	elif read.saved_hash != FileAccess.get_sha256(path):
		read.load_bytes(FileAccess.get_file_as_bytes(path))
	return read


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
## the conversation at [param path], unsaved if the Script panel has it open and
## saved if not, and records one step with [param undo] (the editor's, so Ctrl+Z
## takes it out). Returns what was added, or null with [member last_error]
## saying why not.
func add(path: String, spot: Spot, verb: StringName, args: PackedStringArray,
		undo: SeAudioUndo) -> Added:
	last_error = ""
	var held: SeDlgDocument = _open_in_script(path)
	if held != null and not _take_typing(held):
		return _refuse("Finish what's being typed in the Script panel: it can't be written yet.")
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
	var before: PackedByteArray = document.to_bytes()
	var back: DlgEdit = document.insert_cue(spot.section, index, verb, args)
	if back == null:
		return _refuse(document.last_error)
	if held == null:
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
	added.shared = held
	added.before = before
	added.after = document.to_bytes()
	last_added = added
	last_path = path
	if held != null:
		added.line_id = document.focus_id
		_in_script.append(added)
		var step: ScriptStep = ScriptStep.new("Add cue")
		step.take(back, document)
		step.focus_id = spot.id if spot.id != END_ID else document.focus_id
		held.take(step)
	if undo != null:
		# Nothing of Godot's is left to save: the file is written, or the Script
		# panel counts it as its own unsaved work.
		undo.create_action("Add %s" % added.words, self, false)
		undo.do_method(self, &"put_back", [added])
		undo.undo_method(self, &"take_back", [added])
		undo.commit_action(false)
	changed.emit()
	return added


## Takes [param added] out again. Safe to ask twice. Returns whether it's out.
func take_back(added: Added) -> bool:
	sync_shared()
	if added == null or not added.applied:
		return true
	if added.shared != null:
		return _take_back_open(added)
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
	sync_shared()
	if added == null or added.applied:
		return true
	if added.shared != null:
		return _put_back_open(added)
	if added.redo_edit == null:
		return true
	var undo: DlgEdit = _step(added, added.redo_edit)
	if undo == null:
		return false
	added.undo_edit = undo
	added.applied = true
	last_added = added
	changed.emit()
	return true


## Notices cues in open conversations being taken out, or brought back, in the
## Script panel itself.
func sync_shared() -> void:
	var moved: bool = false
	for added: Added in _in_script:
		moved = _look(added) or moved
	if moved:
		last_error = ""
		changed.emit()


# Brings [param added] up to date by whether its line is in the open
# conversation, however many steps ago it went or came. Returns whether it moved.
func _look(added: Added) -> bool:
	if _open_in_script(added.path) != added.shared:
		return false
	var model: DlgDocument = added.shared.model
	var here: bool = model.line_by_id(added.line_id) != null
	if here == added.applied or _read_again(model, added.line_id):
		return false
	added.applied = here
	if here:
		last_added = added
	elif last_added == added:
		last_added = null
	return true


# A conversation read from its file again numbers every line afresh, higher than
# any before, so a missing line then says nothing.
static func _read_again(model: DlgDocument, id: int) -> bool:
	return model.all_lines().all(func(line: DlgLine) -> bool: return line.id > id)


# Takes out a cue that went into an open conversation: by that conversation's
# own undo while the Script panel still has it, else (saved and closed since)
# by putting the file back, if nothing else has changed it.
func _take_back_open(added: Added) -> bool:
	if not _step_open(added, added.after, added.before, false):
		return false
	added.applied = false
	if last_added == added:
		last_added = null
	changed.emit()
	return true


func _put_back_open(added: Added) -> bool:
	if not _step_open(added, added.before, added.after, true):
		return false
	added.applied = true
	last_added = added
	changed.emit()
	return true


# Changes the conversation from [param from] to [param to], and only from
# exactly that: anything done to it since is left alone.
func _step_open(added: Added, from: PackedByteArray, to: PackedByteArray, redo: bool) -> bool:
	var held: SeDlgDocument = _open_in_script(added.path)
	if held == added.shared:
		if not _take_typing(held) or held.model.to_bytes() != from:
			return _cannot("The conversation has changed since. Undo it in the Script panel.")
		var stepped: int = held.redo() if redo else held.undo()
		if stepped >= 0 and held.model.to_bytes() == to:
			last_error = ""
			last_path = added.path
			return true
		# Its history had something else next: put that back as it was.
		if stepped >= 0:
			if redo:
				held.undo()
			else:
				held.redo()
		return _cannot("That can't be done here any more. Use the Script panel's own undo.")
	var busy: String = _unsaved_in_script(added.path)
	if not busy.is_empty():
		return _cannot(busy)
	var file: FileAccess = null
	if FileAccess.get_file_as_bytes(added.path) == from:
		file = FileAccess.open(added.path, FileAccess.WRITE)
	if file == null:
		return _cannot("%s has changed since, so that can't be undone here."
				% added.path.get_file())
	file.store_buffer(to)
	file.close()
	last_error = ""
	last_path = added.path
	return true


func _cannot(why: String) -> bool:
	_refuse(why)
	return false


func _open_in_script(path: String) -> SeDlgDocument:
	if not shared.is_valid():
		return null
	var found: SeDlgDocument = shared.call(path)
	return found


# The Script panel may have opened the conversation since a cue was written to
# its file. With unsaved work there, the file isn't changed under it: returns
# why, or "". With none, it's written and the panel reads it again.
func _unsaved_in_script(path: String) -> String:
	var held: SeDlgDocument = _open_in_script(path)
	if held == null or not held.is_dirty():
		return ""
	return "%s has unsaved work in the Script panel, so change it there." % path.get_file()


# Puts words still being typed in the Script panel into its conversation. False
# if they can't be written, and nothing else should change under them.
func _take_typing(held: SeDlgDocument) -> bool:
	if held.commit_typing.is_valid():
		held.commit_typing.call()
	return not (held.typing.is_valid() and held.typing.call() == true)


# Applies one edit of ours and saves, unless the file changed in between.
func _step(added: Added, edit: DlgEdit) -> DlgEdit:
	last_error = ""
	var document: DlgDocument = added.document
	var why: String = _unsaved_in_script(added.path)
	if why.is_empty() and (not FileAccess.file_exists(added.path)
			or FileAccess.get_sha256(added.path) != document.saved_hash):
		why = "%s has changed since, so that can't be undone here." % added.path.get_file()
	if not why.is_empty():
		last_error = why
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
