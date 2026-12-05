@tool
class_name SeQuestDocument
extends SeDocument
## A quest being edited. The [Quest] resource itself holds the edits (so the
## Inspector shows them too), each one on the editor's undo history. This
## knows whether the quest differs from its file, and saves it.
##
## Unsaved is worked out from what the quest holds, so undoing back to the
## saved state reads as saved.

var quest: Quest

var _editor: SeEditor
var _saved_state: String = ""
# Goes up each time the file is read again. An edit made before that holds
# stages and lists the quest no longer has, so undoing it does nothing rather
# than put the old ones back over what was read.
var _reads: int = 0


func _init(bridge: SeEditor, made: Quest) -> void:
	super(made.resource_path, made.title)
	_editor = bridge
	quest = made
	_disk_hash = _hash_of(path)
	_saved_state = state_of(quest)


func is_dirty() -> bool:
	return state_of(quest) != _saved_state


## Whether somebody else changed the file. Godot's own save (Ctrl+S) writes a
## loaded quest too: a file holding just what the quest holds is that, and is
## taken as saved.
func changed_on_disk() -> bool:
	if not super():
		return false
	if not FileAccess.file_exists(path):
		return true
	var written: Quest = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Quest
	if written == null or state_of(written) != state_of(quest):
		return true
	_disk_hash = _hash_of(path)
	_saved_state = state_of(quest)
	conflicted = false
	changed.emit()
	return false


func save() -> Error:
	if changed_on_disk():
		conflicted = true
		changed.emit()
		return ERR_FILE_ALREADY_IN_USE
	var error: Error = ResourceSaver.save(quest, path)
	if error == OK:
		_disk_hash = _hash_of(path)
		_saved_state = state_of(quest)
		changed.emit()
		# As any document says it, so the story is checked again.
		written.emit(self)
	return error


## Reads the file again into the same resource, dropping unsaved edits.
func reload() -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	# Read apart from the cache, then given to the quest everyone holds: a
	# cached load keeps the stages and actions as they were.
	var fresh: Quest = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Quest
	if fresh == null:
		return ERR_PARSE_ERROR
	_reads += 1
	for property: String in _stored_properties(quest):
		quest.set(property, fresh.get(property))
	title = quest.title
	conflicted = false
	_disk_hash = _hash_of(path)
	_saved_state = state_of(quest)
	changed.emit()
	return OK


## An undoable change: [param make] does it and [param unmake] takes it back.
## [signal SeDocument.changed] follows either.
func edit(label: String, make: Callable, unmake: Callable) -> void:
	_editor.commit(label, quest, _then_changed.bind(make, _reads),
			_then_changed.bind(unmake, _reads))


## Sets [param property] of [param target] (the quest, a stage or an action). A
## stage or action in a file of its own is left alone: see [method has_own_file].
func set_value(label: String, target: Resource, property: StringName, value: Variant) -> void:
	if target != quest and has_own_file(target):
		return
	var before: Variant = target.get(property)
	if typeof(before) == typeof(value) and before == value:
		return
	edit(label, target.set.bind(property, value), target.set.bind(property, before))


## Adds a stage called [param stage_title] at the end, and returns it. Its id
## is made from the title once, and never changes.
func add_stage(stage_title: String) -> QuestStage:
	var taken: PackedStringArray = PackedStringArray()
	for each: QuestStage in quest.stages:
		if each != null:
			taken.append(String(each.id))
	var made: QuestStage = QuestStage.new()
	made.id = StringName(WorkspaceQuestIds.stage_id(stage_title, taken))
	made.title = stage_title
	var after: Array[QuestStage] = quest.stages.duplicate()
	after.append(made)
	set_value("Add a stage", quest, &"stages", after)
	return made


func remove_stage(index: int) -> void:
	if index < 0 or index >= quest.stages.size():
		return
	var after: Array[QuestStage] = quest.stages.duplicate()
	after.remove_at(index)
	set_value("Remove a stage", quest, &"stages", after)


## Moves the stage at [param index] up (-1) or down (1).
func move_stage(index: int, by: int) -> void:
	var to: int = index + by
	if index < 0 or index >= quest.stages.size() or to < 0 or to >= quest.stages.size():
		return
	var after: Array[QuestStage] = quest.stages.duplicate()
	var moved: QuestStage = after[index]
	after.remove_at(index)
	after.insert(to, moved)
	set_value("Move a stage", quest, &"stages", after)


## Joins [param part] onto the condition [param property] of [param target].
func add_check(target: Resource, property: StringName, part: WorkspaceCondition.Part) -> void:
	var before: String = target.get(property)
	set_value("Add a check", target, property, WorkspaceCondition.with_part(before, part))


func remove_check(target: Resource, property: StringName, index: int) -> void:
	var before: String = target.get(property)
	set_value("Remove a check", target, property, WorkspaceCondition.without(before, index))


## Adds [param made] to the actions [param property] of [param target].
func add_action(target: Resource, property: StringName, made: QuestAction) -> void:
	var before: Array[QuestAction] = target.get(property)
	var after: Array[QuestAction] = before.duplicate()
	after.append(made)
	set_value("Add an action", target, property, after)


func remove_action(target: Resource, property: StringName, index: int) -> void:
	var before: Array[QuestAction] = target.get(property)
	if index < 0 or index >= before.size():
		return
	var after: Array[QuestAction] = before.duplicate()
	after.remove_at(index)
	set_value("Remove an action", target, property, after)


## Whether [param part] (a stage or an action) is kept in a file of its own. The
## quest only refers to it, so saving the quest wouldn't save a change to it.
static func has_own_file(part: Resource) -> bool:
	return not part.resource_path.is_empty() and not part.resource_path.contains("::")


## Everything [param made] holds, as text: two the same are saved the same.
static func state_of(made: Resource) -> String:
	return var_to_str(_values_of(made))


func _then_changed(change: Callable, made_at: int) -> void:
	if made_at != _reads:
		return
	change.call()
	title = quest.title
	changed.emit()


static func _values_of(made: Resource) -> Dictionary:
	var script: Script = made.get_script()
	var found: Dictionary = {"script": script.resource_path if script != null else ""}
	for property: String in _stored_properties(made):
		found[property] = _plain(made.get(property))
	return found


# The properties [param made] writes to its file.
static func _stored_properties(made: Resource) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for info: Dictionary in made.get_property_list():
		var usage: int = info["usage"]
		var property: String = info["name"]
		if usage & PROPERTY_USAGE_STORAGE != 0 and property != "script" \
				and not property.begins_with("resource_"):
			found.append(property)
	return found


static func _plain(value: Variant) -> Variant:
	if value is Resource:
		var resource: Resource = value
		# One with a file of its own is named; one kept inside is read.
		if has_own_file(resource):
			return resource.resource_path
		return _values_of(resource)
	if value is Array:
		var list: Array = value
		var found: Array = []
		for each: Variant in list:
			found.append(_plain(each))
		return found
	return value
