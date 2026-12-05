@tool
class_name WorkspaceThing
extends RefCounted
## Something in a location, in the workspace's words: a shot, a mark, a
## person, a timeline, or just a part. The editor workspace shows these, so it
## never needs to show a node path.

const SHOT: StringName = &"shot"
const MARK: StringName = &"mark"
const PERSON: StringName = &"person"
const TIMELINE: StringName = &"timeline"
const PART: StringName = &"part"

## The groups the game's cues look in.
const SHOTS_GROUP: StringName = &"shots"
const MARKS_GROUP: StringName = &"marks"
const CLIPS_GROUP: StringName = &"clips"
## The node metadata holding a title the user typed (see [method from_node]).
const TITLE_META: String = "title"

## One of the constants above.
var kind: StringName = PART
## The name a script uses: [code]over_your_shoulder[/code].
var id: String = ""
## Plain words: "Over your shoulder", "Your twin".
var title: String = ""
## Where it is from the location's root. Only ever shown as small print.
var node_path: String = ""


static func make(new_kind: StringName, new_id: String, new_title: String,
		new_path: String) -> WorkspaceThing:
	var thing: WorkspaceThing = WorkspaceThing.new()
	thing.kind = new_kind
	thing.id = new_id
	thing.title = new_title
	thing.node_path = new_path
	return thing


## What [param node] is, as part of the scene whose root is [param root].
## Reads only groups and properties, so it works on the editor's own nodes.
static func from_node(node: Node, root: Node) -> WorkspaceThing:
	var path: String = String(root.get_path_to(node)) if root != node else "."
	var snake: String = String(node.name).to_snake_case()
	var words: String = WorkspaceNames.words(String(node.name))
	var kept: String = str(node.get_meta(TITLE_META, ""))
	if not kept.is_empty():
		words = kept
	if node.is_in_group(SHOTS_GROUP):
		return make(SHOT, snake, words, path)
	if node.is_in_group(MARKS_GROUP):
		return make(MARK, snake, words, path)
	if node is AnimationPlayer and node.is_in_group(CLIPS_GROUP):
		return make(TIMELINE, snake, words, path)
	var person_id: StringName = _person_of(node)
	if person_id != &"":
		return make(PERSON, String(person_id), WorkspaceNames.person(person_id), path)
	return make(PART, snake, words, path)


# The speaker id of [param node] if it's someone, else &"".
static func _person_of(node: Node) -> StringName:
	var script: Script = node.get_script()
	if script != null and script.resource_path.ends_with("/player_3d.gd"):
		return &"player"
	if script != null and script.resource_path.ends_with("/lantern_spirit.gd"):
		return &"lantern"
	var value: Variant = node.get(&"person")
	if value is Resource:
		var person: Resource = value
		var found_id: Variant = person.get(&"id")
		if found_id != null:
			return StringName(str(found_id))
	return &""
