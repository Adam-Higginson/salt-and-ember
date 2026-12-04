@tool
class_name WorkspaceSceneIndex
extends RefCounted
## What a location holds (its plain name, marks, shots and moves), read from a
## [code].tscn[/code] file's text without loading it, so listing a heavy island
## costs nothing. The open scene is read from its live tree instead (see
## [SeCatalogDirect]).

## The root node's metadata that names a location in plain words.
const NAME_FIELD: String = "metadata/location_name"

## The name the scene gives itself, or "".
var location_name: String = ""
var marks: Array[WorkspaceThing] = []
var shots: Array[WorkspaceThing] = []
## Each move (animation) of a clips AnimationPlayer: name to that player's
## node path.
var moves: Dictionary[String, String] = {}


## Reads [param text], a scene file's contents.
static func parse(text: String) -> WorkspaceSceneIndex:
	var index: WorkspaceSceneIndex = WorkspaceSceneIndex.new()
	var scene: SceneText = SceneText.parse(text)
	if not scene.nodes.is_empty():
		index.location_name = SceneText.unquote(scene.nodes[0].field(NAME_FIELD))
	for node: SceneText.SceneNode in scene.nodes:
		if node.groups.has(String(WorkspaceThing.MARKS_GROUP)):
			index.marks.append(_thing(WorkspaceThing.MARK, node))
		if node.groups.has(String(WorkspaceThing.SHOTS_GROUP)):
			index.shots.append(_thing(WorkspaceThing.SHOT, node))
		if node.type == "AnimationPlayer" and node.groups.has(String(WorkspaceThing.CLIPS_GROUP)):
			for library_id: String in node.library_ids:
				var clips: Dictionary = scene.libraries.get(library_id, {})
				for clip: String in clips:
					if clip != "RESET":
						index.moves[clip] = node.path
	return index


static func _thing(kind: StringName, node: SceneText.SceneNode) -> WorkspaceThing:
	return WorkspaceThing.make(kind, node.name.to_snake_case(),
			WorkspaceNames.words(node.name), node.path)
