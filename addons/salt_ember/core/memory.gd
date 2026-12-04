@tool
class_name SeMemory
extends RefCounted
## Context remembered between sessions, per project folder and never in git
## ([EditorSettings] project metadata, under [constant EditorStore.SECTION]).
## Home's "Where you left off" reads it.

const AREA: StringName = &"area"
const LOCATION: StringName = &"location"
## The selected part, as a node path from the location's root.
const SELECTION: StringName = &"selection"
const MOMENT: StringName = &"moment"
const CONVERSATION: StringName = &"conversation"
const SECTION: StringName = &"section"
const TIMELINE: StringName = &"timeline"


## Where memory is kept. This one forgets when freed: tests use it.
class Store extends RefCounted:
	var _data: Dictionary[String, Variant] = {}

	func read(key: String, fallback: Variant) -> Variant:
		return _data.get(key, fallback)

	func write(key: String, value: Variant) -> void:
		_data[key] = value


## The editor's per-project store.
class EditorStore extends Store:
	const SECTION: String = "salt_ember"

	func read(key: String, fallback: Variant) -> Variant:
		return EditorInterface.get_editor_settings().get_project_metadata(SECTION, key, fallback)

	func write(key: String, value: Variant) -> void:
		EditorInterface.get_editor_settings().set_project_metadata(SECTION, key, value)


var _store: Store


func _init(store: Store = null) -> void:
	_store = store if store != null else Store.new()


func text(key: StringName) -> String:
	return str(_store.read(String(key), ""))


func remember(key: StringName, value: String) -> void:
	if text(key) != value:
		_store.write(String(key), value)


func is_set(key: StringName) -> bool:
	var kept: Variant = _store.read(String(key), false)
	return kept is bool and kept == true


func set_flag(key: StringName, value: bool) -> void:
	_store.write(String(key), value)


## Whether there is somewhere to carry on from.
func has_a_place() -> bool:
	return not text(LOCATION).is_empty()


## Remembers what [param workspace] does from now on.
func attach(workspace: SeWorkspace) -> void:
	workspace.location_changed.connect(_on_location_changed)
	workspace.selection_changed.connect(_on_selection_changed)
	workspace.moment_changed.connect(_on_moment_changed)
	workspace.conversation_changed.connect(_on_conversation_changed)


func _on_location_changed(path: String) -> void:
	if path.is_empty():
		return
	# A selection belongs to its location.
	if path != text(LOCATION):
		remember(SELECTION, "")
		remember(LOCATION, path)


func _on_selection_changed(thing: WorkspaceThing) -> void:
	# Nothing selected (as when the editor starts) isn't worth remembering.
	if thing != null and thing.node_path != ".":
		remember(SELECTION, thing.node_path)


func _on_moment_changed(moment: StringName) -> void:
	if moment != &"":
		remember(MOMENT, String(moment))


func _on_conversation_changed(conversation: StringName, section: StringName) -> void:
	if conversation != &"":
		remember(CONVERSATION, String(conversation))
		remember(SECTION, String(section))
