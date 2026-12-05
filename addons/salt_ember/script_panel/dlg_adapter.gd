@tool
class_name SeDlgDocument
extends SeDocument
## A conversation open in the Script panel, as one of the workspace's
## [SeDocuments]: unsaved work counts like an unsaved scene, a save never
## overwrites a change made outside, and it keeps its own undo history.
##
## It holds a [DlgDocument] (which never changes a line it wasn't asked to) and
## reads and writes bytes, so a BOM, line endings and the last newline survive.
## Make changes with [ScriptEdits] and hand the result to [method take].

## The conversation itself.
var model: DlgDocument
## Why the last thing asked of it couldn't be done, in words to show, or "".
var last_error: String = ""
## Set by the panel while words are being typed in a field: whether they differ
## from the line's.
var typing: Callable
## Puts what's being typed into the document.
var commit_typing: Callable

var _undo: Array[ScriptStep] = []
var _redo: Array[ScriptStep] = []
# What note_typing last found.
var _said_typing: bool = false
# What was here before "Take theirs", so it can be had back.
var _before_theirs: PackedByteArray = PackedByteArray()


func _init(document_path: String = "") -> void:
	super(document_path)
	model = DlgDocument.new()
	model.is_remarks = DialogueLibrary.is_remarks(
			StringName(document_path.get_file().trim_suffix(DialogueLibrary.ENDING)))
	# A method, not a lambda: a lambda would keep this alive for ever.
	model.changed.connect(_on_model_changed)


## The conversation at [param path], read. Null if there's no such file.
static func open(file_path: String) -> SeDlgDocument:
	var document: SeDlgDocument = SeDlgDocument.new(file_path)
	return document if document.reload() == OK else null


func is_dirty() -> bool:
	return model.is_dirty or _is_typing()


## The panel says something was typed, or a box closed. Words still in a box are
## unsaved, so whatever shows that is told when it begins and ends, not at every
## key.
func note_typing() -> void:
	var typed_now: bool = _is_typing()
	if typed_now == _said_typing:
		return
	_said_typing = typed_now
	changed.emit()


## Whether the file is still on disk.
func exists() -> bool:
	return FileAccess.file_exists(path)


## Writes what's here, putting in anything still being typed first. Refused with
## [constant ERR_INVALID_DATA] if that can't be written, and, as every
## [SeDocument], with [constant ERR_FILE_ALREADY_IN_USE] if the file changed
## since it was read.
func save() -> Error:
	_flush()
	if _is_typing():
		return ERR_INVALID_DATA
	if not is_dirty() and not changed_on_disk():
		return OK
	return super.save()


## Remembers a change just made with [ScriptEdits], so it can be undone. Returns
## whether it was made; when not, [member last_error] says why.
func take(step: ScriptStep) -> bool:
	last_error = step.error
	if step.failed():
		return false
	if not step.is_empty():
		_undo.append(step)
		_redo.clear()
		changed.emit()
	return true


func can_undo() -> bool:
	return not _undo.is_empty() or not _before_theirs.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


## What undoing would undo, such as "Add line", or "".
func undo_label() -> String:
	if not _undo.is_empty():
		return _undo[-1].label
	return "Take theirs" if not _before_theirs.is_empty() else ""


func redo_label() -> String:
	return _redo[-1].label if not _redo.is_empty() else ""


## Undoes the last change. Returns the [member DlgLine.id] to show, 0 for none, or
## -1 if nothing was undone.
func undo() -> int:
	last_error = ""
	_flush()
	# Words that can't be written stay in their box, and nothing else changes.
	if _is_typing():
		return -1
	if _undo.is_empty():
		return _bring_back_mine()
	var step: ScriptStep = _undo.pop_back()
	var back: ScriptStep = step.apply(model)
	if back == null:
		last_error = step.error
		_undo.append(step)
		return -1
	_redo.append(back)
	changed.emit()
	return back.focus_id


## Redoes what was last undone, as [method undo].
func redo() -> int:
	last_error = ""
	_flush()
	if _is_typing():
		return -1
	if _redo.is_empty():
		return -1
	var step: ScriptStep = _redo.pop_back()
	var back: ScriptStep = step.apply(model)
	if back == null:
		last_error = step.error
		_redo.append(step)
		return -1
	_undo.append(back)
	changed.emit()
	return back.focus_id


## The choice "take theirs": reads the file, keeping what was here so that one undo
## brings it back.
func take_theirs() -> Error:
	_flush()
	if _is_typing():
		return ERR_INVALID_DATA
	var mine: PackedByteArray = model.to_bytes()
	var result: Error = reload()
	if result == OK and mine != model.to_bytes():
		_before_theirs = mine
		changed.emit()
	return result


## What the file holds now, for Compare.
func disk_text() -> String:
	return FileAccess.get_file_as_bytes(path).get_string_from_utf8()


func _take_file() -> void:
	_undo.clear()
	_redo.clear()
	_before_theirs = PackedByteArray()
	model.load_bytes(FileAccess.get_file_as_bytes(path))


func _write(file: FileAccess) -> void:
	file.store_buffer(model.to_bytes())


func _mark_saved() -> void:
	model.mark_saved()
	_before_theirs = PackedByteArray()


# Undoing "Take theirs": my version again, still not saved, and the same choice
# to make about the file.
func _bring_back_mine() -> int:
	if _before_theirs.is_empty():
		return -1
	var theirs: String = DlgDocument.hash_of(FileAccess.get_file_as_bytes(path))
	model.load_bytes(_before_theirs)
	model.saved_hash = theirs
	_before_theirs = PackedByteArray()
	# So a save is refused until the choice is made again.
	_disk_hash = ""
	conflicted = true
	changed.emit()
	return 0


func _is_typing() -> bool:
	return typing.is_valid() and typing.call() == true


func _flush() -> void:
	if commit_typing.is_valid():
		commit_typing.call()


func _on_model_changed() -> void:
	changed.emit()
