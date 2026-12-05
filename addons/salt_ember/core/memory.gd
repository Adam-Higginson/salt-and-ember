@tool
class_name SeMemory
extends RefCounted
## Context remembered between sessions, per project folder and never in git
## ([EditorSettings] project metadata, under [constant EditorStore.SECTION]).
## Home's "Where you left off" reads it.

const AREA: StringName = &"area"
const LOCATION: StringName = &"location"
## The selected part, as a node path from its location's root. Read it with
## [method selection], which only gives it for the location it belongs to.
const SELECTION: StringName = &"selection"
const SELECTION_AT: StringName = &"selection_location"
const MOMENT: StringName = &"moment"
const CONVERSATION: StringName = &"conversation"
const SECTION: StringName = &"section"
## The move last in the Animation panel, with its AnimationPlayer's path and
## location. Read it with [method timeline].
const TIMELINE: StringName = &"timeline"
const TIMELINE_PLAYER: StringName = &"timeline_player"
const TIMELINE_AT: StringName = &"timeline_location"
## The locations opened lately, newest first, one a line.
const RECENT: StringName = &"recent_locations"
const RECENT_MOST: int = 8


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


## True while Godot is still reopening. What it selects then is what it last
## saved with each scene, which can be older than what you left selected, so
## neither a selection nor a timeline is recorded.
var holding: bool = false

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


## The part selected at the remembered location, or "". A selection made
## somewhere else isn't forgotten, so opening other scenes (as Godot does when
## it restores several at start-up) loses nothing.
func selection() -> String:
	return text(SELECTION) if text(SELECTION_AT) == text(LOCATION) else ""


## [param move] is in the Animation panel, on the AnimationPlayer at [param
## player_path] of the remembered location.
func remember_timeline(player_path: String, move: String) -> void:
	if holding:
		return
	remember(TIMELINE, move)
	remember(TIMELINE_PLAYER, player_path)
	remember(TIMELINE_AT, text(LOCATION))


## The move you were on, or "": only while its player is still what you had
## selected, so an old one isn't offered for good.
func timeline() -> String:
	var selected: String = selection()
	var current: bool = not selected.is_empty() and text(TIMELINE_PLAYER) == selected \
			and text(TIMELINE_AT) == text(LOCATION)
	return text(TIMELINE) if current else ""


## Godot has finished reopening: what's selected from now on is yours.
func release() -> void:
	holding = false


## The locations opened lately, newest first.
func recent_locations() -> PackedStringArray:
	return text(RECENT).split("\n", false)


## [param path] was just opened.
func add_recent_location(path: String) -> void:
	if not path.begins_with("res://scenes/"):
		return
	var recent: PackedStringArray = recent_locations()
	var at: int = recent.find(path)
	if at >= 0:
		recent.remove_at(at)
	recent.insert(0, path)
	remember(RECENT, "\n".join(recent.slice(0, RECENT_MOST)))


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
	if not path.is_empty():
		remember(LOCATION, path)
		add_recent_location(path)


func _on_selection_changed(thing: WorkspaceThing) -> void:
	# Nothing selected (as when the editor starts) isn't worth remembering.
	if not holding and thing != null and thing.node_path != ".":
		remember(SELECTION, thing.node_path)
		remember(SELECTION_AT, text(LOCATION))


func _on_moment_changed(moment: StringName) -> void:
	if moment != &"":
		remember(MOMENT, String(moment))


func _on_conversation_changed(conversation: StringName, section: StringName) -> void:
	if conversation != &"":
		remember(CONVERSATION, String(conversation))
		remember(SECTION, String(section))
