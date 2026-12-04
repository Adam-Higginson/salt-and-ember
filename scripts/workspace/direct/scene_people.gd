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


## Everyone in the scene at [param scene_path], in the order the file puts them.
static func of(scene_path: String) -> Array[Found]:
	var found: Dictionary[String, Found] = {}
	_walk(scene_path, "", found, {}, 0)
	var people: Array[Found] = []
	people.assign(found.values())
	return people


# Adds who is in [param scene_path], whose root is at [param prefix] in the
# location. [param read] keeps each file read once.
static func _walk(scene_path: String, prefix: String, found: Dictionary[String, Found],
		read: Dictionary, depth: int) -> void:
	var scene: SceneText = _read(scene_path, read)
	if scene == null or depth > MOST_NESTING:
		return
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
			found[at] = each
		if not instanced.is_empty():
			nested.append(node)
	# The location's own nodes first: they override what an instanced scene says.
	for node: SceneText.SceneNode in nested:
		_walk(scene.scene_file(node.scene_id), _join(prefix, node.path), found, read, depth + 1)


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
