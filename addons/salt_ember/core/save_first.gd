@tool
class_name SeSaveFirst
extends RefCounted
## Before something that needs everything saved (Play, Checkpoint, Update):
## if anything isn't, the dock lists it with "Save all and continue" or
## Cancel, and nothing is silently left out. The dock shows the question and
## calls [method save_all_and_continue] or [method cancel].

## Something unsaved is in the way: [param names] says what, [param doing] is
## what would happen next ("playing").
signal asked(names: PackedStringArray, doing: String)
## The question is over.
signal settled

var _editor: SeEditor
var _documents: SeDocuments
var _catalog: SeCatalog
var _say: Callable
var _then: Callable


func _init(editor: SeEditor, documents: SeDocuments, catalog: SeCatalog, say: Callable) -> void:
	_editor = editor
	_documents = documents
	_catalog = catalog
	_say = say


## Everything not saved, in plain words.
func waiting() -> PackedStringArray:
	var found: PackedStringArray = _documents.unsaved_titles()
	found.append_array(_unsaved_scenes())
	return found


## Does [param then] now if everything is saved; otherwise asks first. Returns
## whether it was done at once.
func run(then: Callable, doing: String = "going on") -> bool:
	_documents.gather()
	var names: PackedStringArray = waiting()
	if names.is_empty():
		_then = Callable()
		then.call()
		return true
	_then = then
	asked.emit(names, doing)
	return false


func is_asking() -> bool:
	return _then.is_valid()


## Saves every scene and document, then does what was waiting. If something
## couldn't be saved, it says so and does nothing.
func save_all_and_continue() -> void:
	if not is_asking():
		return
	var then: Callable = _then
	_then = Callable()
	_editor.save_all_scenes()
	var failed: PackedStringArray = _documents.save_all()
	# The editor doesn't say whether the scenes saved, so look again. A new one
	# has no file name to be saved under.
	var nameless: bool = _editor.unsaved_scene_paths().has("")
	failed.append_array(_unsaved_scenes())
	settled.emit()
	if nameless:
		_say.call("A new scene has no file name yet. Save or close it, then try again.", true)
		return
	if not failed.is_empty():
		_say.call("Not saved: %s." % ", ".join(failed), true)
		return
	then.call()


func cancel() -> void:
	if not is_asking():
		return
	_then = Callable()
	settled.emit()
	_say.call("Cancelled. Nothing was saved or started.", false)


func _unsaved_scenes() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var places: SeCatalogPlaces = SeCatalogPlaces.of(_catalog)
	for path: String in _editor.unsaved_scene_paths():
		var title: String = places.name_of(path) if not path.is_empty() else "a new scene"
		found.append("%s (the scene)" % title)
	return found
