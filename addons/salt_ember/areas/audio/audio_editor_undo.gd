@tool
class_name SeAudioEditorUndo
extends SeAudioUndo
## [SeAudioUndo] on the editor's own undo, [EditorUndoRedoManager].

var _manager: EditorUndoRedoManager


func _init(manager: EditorUndoRedoManager) -> void:
	_manager = manager


func create_action(label: String, context: Object, marks_unsaved: bool = true) -> void:
	_manager.create_action(label, UndoRedo.MERGE_DISABLE, context, false, marks_unsaved)


func do_method(object: Object, method: StringName, args: Array = []) -> void:
	_manager.callv(&"add_do_method", [object, method] + args)


func undo_method(object: Object, method: StringName, args: Array = []) -> void:
	_manager.callv(&"add_undo_method", [object, method] + args)


func do_reference(object: Object) -> void:
	_manager.add_do_reference(object)


func commit_action(execute: bool = true) -> void:
	_manager.commit_action(execute)


func undo() -> bool:
	return false


func redo() -> bool:
	return false
