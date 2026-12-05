@tool
class_name SeDocument
extends RefCounted
## Something edited in a panel that isn't a scene (a conversation, say). It
## keeps the file's hash from when it was read, so a save never overwrites a
## change made outside without that being chosen.
##
## A subclass says what it holds: [method is_dirty], [method _text_to_save],
## [method _take_text] and [method _mark_saved] (or [method _take_file] and
## [method _write] for bytes). Emit [signal changed] when what it holds changes.

## What it holds, or whether it's saved, changed.
signal changed
## The file was written.
signal written(document: SeDocument)

var path: String = ""
## Plain words, for the unsaved list.
var title: String = ""
## Set when the file changed on disk while there were unsaved edits.
var conflicted: bool = false

var _disk_hash: String = ""


func _init(document_path: String = "", document_title: String = "") -> void:
	path = document_path
	title = document_title if not document_title.is_empty() \
			else WorkspaceNames.words(document_path.get_file().get_basename())


## Override: whether there are edits not yet saved.
func is_dirty() -> bool:
	return false


## Override: the text a save writes.
func _text_to_save() -> String:
	return ""


## Override: takes [param text], the file's contents, dropping unsaved edits.
func _take_text(_text: String) -> void:
	pass


## Override: the edits are now saved.
func _mark_saved() -> void:
	pass


## Override to read the file some other way than as text (as bytes, to keep a
## BOM), instead of [method _take_text].
func _take_file() -> void:
	_take_text(FileAccess.get_file_as_string(path))


## Override to write some other way than [method _text_to_save] as text.
func _write(file: FileAccess) -> void:
	file.store_string(_text_to_save())


## Reads the file afresh, dropping any unsaved edits.
func reload() -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	_disk_hash = _hash_of(path)
	conflicted = false
	_take_file()
	changed.emit()
	return OK


## Writes the file. Refuses with [constant ERR_FILE_ALREADY_IN_USE] if it
## changed on disk since it was read, until [method keep_mine].
func save() -> Error:
	if changed_on_disk():
		conflicted = true
		changed.emit()
		return ERR_FILE_ALREADY_IN_USE
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	_write(file)
	file.close()
	_disk_hash = _hash_of(path)
	_mark_saved()
	changed.emit()
	written.emit(self)
	return OK


## Whether the file differs from what was last read or written.
func changed_on_disk() -> bool:
	return _hash_of(path) != _disk_hash


## The choice "keep mine": the next save overwrites what's on disk.
func keep_mine() -> void:
	_disk_hash = _hash_of(path)
	conflicted = false
	changed.emit()


func _hash_of(file_path: String) -> String:
	return FileAccess.get_md5(file_path) if FileAccess.file_exists(file_path) else ""
