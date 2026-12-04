@tool
class_name ScenePeople
extends RefCounted
## Who is in a location, read from its [code].tscn[/code] file and the files of
## the scenes put in it, never loading them (see [SceneText]). The open
## location is read from its live tree instead (see [SeCatalogDirect]).
##
## Someone is a node whose [code]person[/code] names a file in
## [code]data/people[/code], or the player or the lantern, which are known by
## their scripts.

const PEOPLE_FOLDER: String = "res://data/people/"
const PLAYER_SCRIPT: String = "/player_3d.gd"
const LANTERN_SCRIPT: String = "/lantern_spirit.gd"
## How deep scenes inside scenes are followed.
const MOST_NESTING: int = 6


## One person found.
class Found extends RefCounted:
	## Their speaker id, such as [code]twin[/code].
	var id: StringName
	## Their node's name.
	var name: String
	## Their node's path from the location's root.
	var path: String
	## The scene file that is them, or "" if their nodes are in the location.
	var scene: String
	## The files that change them where they are put in, outermost first, each as
	## [code][file, their node path in that file][/code] (see
	## [method ScenePeople.changes_to]).
	var within: Array[PackedStringArray] = []


## A property a containing scene sets on someone, or on a node of theirs.
class Change extends RefCounted:
	## The node, from the person's own root ("." for the root itself).
	var node: NodePath
	var property: StringName
	var value: Variant


## The fields of a placed person's own node that don't change what they can do.
const PLACING_FIELDS: PackedStringArray = [
	"transform", "position", "rotation", "rotation_degrees", "scale", "visible",
	"person", "talk",
]


## Everyone in the scene at [param scene_path], in the order the file puts them.
static func of(scene_path: String) -> Array[Found]:
	var found: Dictionary[String, Found] = {}
	_walk(scene_path, "", found, {}, [])
	var people: Array[Found] = []
	people.assign(found.values())
	return people


## What the scenes [param person] is put in change about them, to be set on an
## instance of their own scene before it's used: a model or borrowed clips are
## often chosen where someone is placed. In order, so the outermost file wins.
## Loads only the files that change something.
static func changes_to(person: Found) -> Array[Change]:
	var changes: Array[Change] = []
	for index: int in range(person.within.size() - 1, -1, -1):
		var packed: PackedScene = load(person.within[index][0]) as PackedScene
		if packed == null:
			continue
		var at: String = person.within[index][1]
		var state: SceneState = packed.get_state()
		for node: int in state.get_node_count():
			var path: String = String(state.get_node_path(node)).trim_prefix("./")
			if path != at and not path.begins_with(at + "/"):
				continue
			for number: int in state.get_node_property_count(node):
				var change: Change = Change.new()
				change.node = NodePath("." if path == at else path.substr(at.length() + 1))
				change.property = state.get_node_property_name(node, number)
				change.value = state.get_node_property_value(node, number)
				# Pointers into the location mean nothing on their own.
				if change.property != &"script" and not change.value is NodePath:
					changes.append(change)
	return changes


# Adds who is in [param scene_path], whose root is at [param prefix] in the
# location. [param read] keeps each file read once; [param outer] is the files
# this one is put in, each as [file, where its root is].
static func _walk(scene_path: String, prefix: String, found: Dictionary[String, Found],
		read: Dictionary, outer: Array[PackedStringArray]) -> void:
	var scene: SceneText = _read(scene_path, read)
	if scene == null or outer.size() > MOST_NESTING:
		return
	var chain: Array[PackedStringArray] = outer.duplicate()
	chain.append(PackedStringArray([scene_path, prefix]))
	var nested: Array[SceneText.SceneNode] = []
	for node: SceneText.SceneNode in scene.nodes:
		var at: String = _join(prefix, node.path)
		var instanced: String = scene.scene_file(node.scene_id) if node.is_scene else ""
		var id: StringName = _id_of(scene, node)
		if id == &"" and not instanced.is_empty():
			# The person may be what the instanced scene's own root says.
			var inner: SceneText = _read(instanced, read)
			if inner != null and not inner.nodes.is_empty():
				id = _id_of(inner, inner.nodes[0])
		if id != &"" and not found.has(at):
			var each: Found = Found.new()
			each.id = id
			each.name = node.name
			each.path = at
			each.scene = instanced
			if not instanced.is_empty():
				each.within = _changing(chain, at, read)
			found[at] = each
		if not instanced.is_empty():
			nested.append(node)
	# The location's own nodes first: they override what an instanced scene says.
	for node: SceneText.SceneNode in nested:
		_walk(scene.scene_file(node.scene_id), _join(prefix, node.path), found, read, chain)


# Which of the files in [param chain] change something about the person at
# [param at] in the location, from their text alone.
static func _changing(chain: Array[PackedStringArray], at: String,
		read: Dictionary) -> Array[PackedStringArray]:
	var changing: Array[PackedStringArray] = []
	for level: PackedStringArray in chain:
		var within: String = at if level[1].is_empty() else at.trim_prefix(level[1] + "/")
		for node: SceneText.SceneNode in _read(level[0], read).nodes:
			var changes: bool = node.path.begins_with(within + "/")
			if node.path == within:
				changes = node.fields.keys().any(func(field: String) -> bool:
						return not PLACING_FIELDS.has(field))
			if changes:
				changing.append(PackedStringArray([level[0], within]))
				break
	return changing


static func _id_of(scene: SceneText, node: SceneText.SceneNode) -> StringName:
	var script: String = scene.scripts.get(node.script_id, "")
	if script.ends_with(PLAYER_SCRIPT):
		return &"player"
	if script.ends_with(LANTERN_SCRIPT):
		return &"lantern"
	var written: String = node.field("person")
	if written.is_empty():
		return &""
	var resource: String = scene.resource_named_by(written)
	if not resource.begins_with(PEOPLE_FOLDER):
		return &""
	return StringName(resource.get_file().get_basename())


static func _read(path: String, read: Dictionary) -> SceneText:
	if not read.has(path):
		read[path] = SceneText.parse(FileAccess.get_file_as_string(path)) \
				if FileAccess.file_exists(path) else null
	var scene: SceneText = read[path]
	return scene


static func _join(prefix: String, path: String) -> String:
	if prefix.is_empty():
		return path
	return prefix if path.is_empty() else prefix.path_join(path)
