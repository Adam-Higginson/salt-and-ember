@tool
class_name SeDocuments
extends RefCounted
## The open [SeDocument]s, so unsaved work in our panels counts like an
## unsaved scene: Godot asks about it on close, Save All and Play save it, and
## outside changes are caught. [code]plugin.gd[/code] passes the editor's
## hooks to [method unsaved_status], [method save_all] and
## [method check_disk].

## A document was added or removed, or one changed.
signal changed
## A document's file was written.
signal written(document: SeDocument)
## A clean document was read again because its file changed.
signal reloaded(document: SeDocument)
## A document with unsaved edits has a file that changed on disk.
signal conflicted(document: SeDocument)
## Asks whoever holds words still being typed to put them where they go: a
## panel's field applies them only when it's left.
signal gathering

var _documents: Array[SeDocument] = []


func add(document: SeDocument) -> void:
	if _documents.has(document):
		return
	_documents.append(document)
	document.changed.connect(_on_document_changed)
	document.written.connect(_on_document_saved)
	changed.emit()


func remove(document: SeDocument) -> void:
	if not _documents.has(document):
		return
	_documents.erase(document)
	document.changed.disconnect(_on_document_changed)
	document.written.disconnect(_on_document_saved)
	changed.emit()


## The open document of the file [param path], or null.
func find(path: String) -> SeDocument:
	for document: SeDocument in _documents:
		if document.path == path:
			return document
	return null


func all() -> Array[SeDocument]:
	return _documents.duplicate()


## Takes in what is still being typed, before saving or asking what is unsaved.
func gather() -> void:
	gathering.emit()


## Documents with unsaved edits.
func unsaved() -> Array[SeDocument]:
	var found: Array[SeDocument] = []
	for document: SeDocument in _documents:
		if document.is_dirty():
			found.append(document)
	return found


func unsaved_titles() -> PackedStringArray:
	var titles: PackedStringArray = PackedStringArray()
	for document: SeDocument in unsaved():
		titles.append(document.title)
	return titles


## What the editor asks about before closing ([method
## EditorPlugin._get_unsaved_status]): "" if everything's saved. Closing a
## scene ([param for_scene] not empty) closes no document.
func unsaved_status(for_scene: String) -> String:
	if not for_scene.is_empty():
		return ""
	gather()
	if unsaved().is_empty():
		return ""
	return "Salt & Ember has unsaved changes in: %s.\nSave them before closing?" \
			% ", ".join(unsaved_titles())


## Saves everything unsaved. Returns the titles that couldn't be saved.
func save_all() -> PackedStringArray:
	gather()
	var failed: PackedStringArray = PackedStringArray()
	for document: SeDocument in unsaved():
		if document.save() != OK:
			failed.append(document.title)
			if document.conflicted:
				conflicted.emit(document)
	return failed


## Catches files changed outside: a clean document is read again; one with
## edits is marked conflicted and left alone.
func check_disk() -> void:
	# Typed words count as unsaved: reading again mustn't pass them by.
	gather()
	for document: SeDocument in _documents:
		if not document.changed_on_disk():
			continue
		if document.is_dirty():
			document.conflicted = true
			conflicted.emit(document)
		elif document.reload() == OK:
			reloaded.emit(document)


func _on_document_changed() -> void:
	changed.emit()


func _on_document_saved(document: SeDocument) -> void:
	written.emit(document)
