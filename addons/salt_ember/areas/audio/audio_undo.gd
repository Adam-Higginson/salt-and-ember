@tool
class_name SeAudioUndo
extends RefCounted
## The part of the editor's undo the Audio area needs. This one works on a
## plain [UndoRedo] (tests use it); [SeAudioEditorUndo] is the editor's, so
## Ctrl+Z, the scene's unsaved mark and Godot's own save all work.

var _history: UndoRedo = UndoRedo.new()


## Starts an undo step on what [param context] belongs to. A step that writes
## its own file passes [param marks_unsaved] as false, so Godot doesn't ask to
## save anything on its account.
func create_action(label: String, _context: Object, _marks_unsaved: bool = true) -> void:
	_history.create_action(label)


func do_method(object: Object, method: StringName, args: Array = []) -> void:
	_history.add_do_method(Callable(object, method).bindv(args))


func undo_method(object: Object, method: StringName, args: Array = []) -> void:
	_history.add_undo_method(Callable(object, method).bindv(args))


## Keeps [param object] alive while the step can be done again.
func do_reference(object: Object) -> void:
	_history.add_do_reference(object)


## Keeps the step for undoing, doing it now unless [param execute] says it has
## been done already.
func commit_action(execute: bool = true) -> void:
	_history.commit_action(execute)


## Takes the last step back (tests; in the editor it's Ctrl+Z).
func undo() -> bool:
	return _history.undo()


func redo() -> bool:
	return _history.redo()


func dispose() -> void:
	if _history != null:
		_history.free()
		_history = null


# A script method can't be called on an object being deleted.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _history != null:
		_history.free()
