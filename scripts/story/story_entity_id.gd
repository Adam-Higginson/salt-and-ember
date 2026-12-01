@tool
class_name StoryEntityId
extends RefCounted
## The name every placed story entity (a [StoryTrigger], [SpeechSpot],
## [ActivitySpot], [ScheduleRow]) carries in its [code]id[/code] field (#326).
##
## The id is what the entity's own once-flag is named after, like RPG Maker's
## self-switch: [code]once.<id>[/code]. In the editor an empty id is filled with
## a made-up one when the entity is dropped into a scene. Two entities with the
## same id (a copy and paste) would share one flag, so the editor warns and
## [StoryCheck] fails; clear the id on the copy and it gets a new one.

## Every entity script has this method, so a scene can be searched for them.
const METHOD: StringName = &"story_id"


## A new made-up id.
static func generate() -> StringName:
	return StringName("e%08x" % (randi() & 0x7fffffff))


## The flag that remembers [param id] has fired. Registered as the family
## [code]once.*[/code].
static func once_flag(id: StringName) -> StringName:
	return StringName("once.%s" % id)


## What the id of [param node] should be: [param current], or a new one if it is
## empty and the node was dropped into an edited scene. Call it in the editor,
## deferred from [code]_ready[/code], because the scene's owner is set a moment
## after the node is added.
static func filled(node: Node, current: StringName) -> StringName:
	if current != &"" or not Engine.is_editor_hint() or not node.is_inside_tree():
		return current
	# The prefab's own scene (no owner) keeps its id empty, or every copy would match.
	if node.owner == null:
		return current
	return generate()


## The editor warnings every entity shares: no id, or an id another one in the
## same scene has too.
static func warnings_for(node: Node, id: StringName) -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	if id == &"":
		if node.owner != null:
			warnings.append("id is empty: clear it and re-enter the scene, or type one in.")
		return warnings
	var root: Node = node.owner
	if root == null and node.is_inside_tree():
		root = node.get_tree().edited_scene_root
	if root == null:
		return warnings
	for other: Node in root.find_children("*", "", true, false):
		if other != node and other.has_method(METHOD) and other.call(METHOD) == id:
			warnings.append("id '%s' is also on %s: two entities would share one once-flag. "
					% [id, root.get_path_to(other)]
					+ "Clear the id on one of them to get a new one.")
			break
	return warnings


## What's wrong with the condition [param text] (flags and facts joined by
## [code]and[/code]), or "": it can't be read, or it names something the
## registry doesn't know.
static func condition_problem(registry: StoryRegistry, text: String) -> String:
	if text.strip_edges().is_empty():
		return ""
	var unreadable: String = DialogueCondition.error_in(text)
	if not unreadable.is_empty():
		return unreadable
	for name: StringName in DialogueCondition.names_in(text):
		if not registry.knows_name(name):
			return registry.unknown_name(name)
	return ""
