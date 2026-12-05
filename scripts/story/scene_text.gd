@tool
class_name SceneText
extends RefCounted
## A scene (a [code].tscn[/code] file) read as plain text, never loaded: its
## nodes (where each is, what type, which groups, which script, which fields it
## sets), the clips of its animation libraries and the node path each
## animation track points at. [StoryCheck] uses it, because reading text gives
## the same answer on every machine, with or without the third-party art that
## some scenes need to load.

## The script of the node whose Timeline keys start music and play sounds.
const TIMELINE_AUDIO_SCRIPT: String = "res://scripts/audio/timeline_audio.gd"

## Each script the scene uses: its id in the file, to its path.
var scripts: Dictionary[String, String] = {}
## Each other scene put in here: its id in the file, to its path.
var scenes: Dictionary[String, String] = {}
## Each other resource the scene uses (not a script or a scene): its id in the
## file, to its path.
var resources: Dictionary[String, String] = {}
## Each plain Resource written inside the scene, by its id in the file.
var written: Dictionary[String, Written] = {}
## Each animation's id, to its length in seconds.
var animation_lengths: Dictionary[String, float] = {}
## The ids of the animations that loop.
var looping: Dictionary[String, bool] = {}
## Every node, in file order.
var nodes: Array[SceneNode] = []
## Each animation library's id, to a dictionary of its clips (name to the
## animation's id).
var libraries: Dictionary[String, Dictionary] = {}
## Each animation's id, to the node path of each of its tracks.
var animations: Dictionary[String, PackedStringArray] = {}
## Each animation's id, to the keys of its call tracks ([SceneText.MethodCall]).
var animation_calls: Dictionary[String, Array] = {}

static var _regexes: Dictionary[String, RegEx] = {}


## One node of a scene.
class SceneNode extends RefCounted:
	var name: String = ""
	## Where it is from the scene's root, like "Marks/Doorway". The root is "".
	var path: String = ""
	var type: String = ""
	## Whether it is another scene put in here.
	var is_scene: bool = false
	var groups: PackedStringArray = PackedStringArray()
	## The fields the scene sets, name to the text of the value.
	var fields: Dictionary[String, String] = {}
	## The id of its script in the file, or "".
	var script_id: String = ""
	## The id in the file of the scene it is, if it is one.
	var scene_id: String = ""
	## For an AnimationPlayer: the ids of its animation libraries.
	var library_ids: PackedStringArray = PackedStringArray()

	## What field [param field_name] is set to, as written, or "".
	func field(field_name: String) -> String:
		return fields.get(field_name, "")


## A plain Resource written inside the scene.
class Written extends RefCounted:
	## The id of its script in the file, or "".
	var script_id: String = ""
	## The fields it sets, name to the text of the value.
	var fields: Dictionary[String, String] = {}


## One key of a call track.
class MethodCall extends RefCounted:
	## The node path of its track.
	var path: String = ""
	var method: String = ""
	## Its first argument if that's a name or text, else "".
	var first: String = ""


## Reads [param text], the contents of a .tscn file.
static func parse(text: String) -> SceneText:
	var scene: SceneText = SceneText.new()
	var kind: String = ""
	var node: SceneNode = null
	var block_id: String = ""
	var body: PackedStringArray = PackedStringArray()
	var all: PackedStringArray = text.split("\n")
	all.append("[end]")
	for line: String in all:
		if not line.begins_with("["):
			body.append(line)
			continue
		scene._close_block(kind, node, block_id, body)
		kind = ""
		node = null
		block_id = ""
		body = PackedStringArray()
		if line.begins_with("[ext_resource"):
			if line.contains("type=\"Script\""):
				scene.scripts[attribute(line, "id")] = attribute(line, "path")
			elif line.contains("type=\"PackedScene\""):
				scene.scenes[attribute(line, "id")] = attribute(line, "path")
			else:
				scene.resources[attribute(line, "id")] = attribute(line, "path")
		elif line.begins_with("[sub_resource"):
			var type: String = attribute(line, "type")
			if type == "AnimationLibrary" or type == "Animation" or type == "Resource":
				kind = type
				block_id = attribute(line, "id")
		elif line.begins_with("[node"):
			kind = "node"
			node = _node_from(line)
	return scene


## The keys of the clip written as [param animation_id], played by
## [param player], that call one of this scene's [TimelineAudio] nodes.
func timeline_audio_calls(player: SceneNode, animation_id: String) -> Array[MethodCall]:
	var found: Array[MethodCall] = []
	var calls: Array = animation_calls.get(animation_id, [])
	if calls.is_empty():
		return found
	var targets: Dictionary[String, bool] = {}
	for node: SceneNode in nodes:
		if scripts.get(node.script_id, "") == TIMELINE_AUDIO_SCRIPT:
			targets[node.path] = true
	var root: String = animation_root(player)
	for keyed: MethodCall in calls:
		if targets.has(join_path(root, keyed.path)):
			found.append(keyed)
	return found


## Where [param player]'s track paths start from.
static func animation_root(player: SceneNode) -> String:
	var root_node: RegExMatch = regex("node_path", "NodePath\\(\"([^\"]*)\"\\)") \
			.search(player.field("root_node"))
	return join_path(player.path, root_node.get_string(1) if root_node != null else "..")


## [param relative] from the node at [param base], both written as paths from the
## scene's root.
static func join_path(base: String, relative: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for piece: String in ("%s/%s" % [base, relative]).split("/", false):
		if piece == ".":
			continue
		if piece == ".." and not parts.is_empty() and parts[parts.size() - 1] != "..":
			parts.remove_at(parts.size() - 1)
		else:
			parts.append(piece)
	return "/".join(parts)


## Whether the scene is another scene with changes (its root is a scene put
## in), so most of its nodes can't be seen in its own text.
func is_inherited() -> bool:
	return not nodes.is_empty() and nodes[0].is_scene


## The path of every node here.
func node_paths() -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for node: SceneNode in nodes:
		found[node.path] = true
	return found


## The value of attribute [param attribute_name] in a [...] header line, or "".
static func attribute(header: String, attribute_name: String) -> String:
	var at: int = header.find(" %s=\"" % attribute_name)
	if at < 0:
		return ""
	var start: int = at + attribute_name.length() + 3
	return header.substr(start, header.find("\"", start) - start)


## What's inside a quoted value ([code]&"x"[/code] or [code]"x"[/code]), or ""
## if [param value] isn't one.
static func unquote(value: String) -> String:
	var found: RegExMatch = regex("value", "^&?\"([^\"]*)\"$").search(value.strip_edges())
	return found.get_string(1) if found != null else ""


## A pattern read once and kept.
static func regex(key: String, pattern: String) -> RegEx:
	if not _regexes.has(key):
		_regexes[key] = RegEx.create_from_string(pattern)
	return _regexes[key]


# The keys of every call track of an animation written as [param animation].
static func _calls(animation: String) -> Array:
	var called: Dictionary[String, bool] = {}
	for found: RegExMatch in regex("call_track", "tracks/(\\d+)/type = \"method\"") \
			.search_all(animation):
		called[found.get_string(1)] = true
	var paths: Dictionary[String, String] = {}
	for found: RegExMatch in regex("track_path",
			"tracks/(\\d+)/path = NodePath\\(\"([^\"]*)\"\\)").search_all(animation):
		paths[found.get_string(1)] = found.get_string(2)
	var made: Array = []
	# The block ends at a "}" on a line of its own: each key's ends "}," or "}]".
	for block: RegExMatch in regex("track_keys",
			"(?s)tracks/(\\d+)/keys = \\{(.*?)\\n\\}\\r?(?=\\n|$)").search_all(animation):
		var track: String = block.get_string(1)
		if not called.has(track):
			continue
		for key: RegExMatch in regex("call_key", "\\{[^{}]*\\}").search_all(block.get_string(2)):
			var method: RegExMatch = regex("method", "\"method\": &?\"([^\"]*)\"") \
					.search(key.get_string())
			if method == null:
				continue
			var first: RegExMatch = regex("first_arg", "\"args\": \\[\\s*&?\"([^\"]*)\"") \
					.search(key.get_string())
			var keyed: MethodCall = MethodCall.new()
			keyed.path = paths.get(track, "")
			keyed.method = method.get_string(1)
			keyed.first = first.get_string(1) if first != null else ""
			made.append(keyed)
	return made


# A node's header line's facts.
static func _node_from(header: String) -> SceneNode:
	var node: SceneNode = SceneNode.new()
	node.name = attribute(header, "name")
	node.type = attribute(header, "type")
	node.is_scene = header.contains(" instance=")
	var instance: RegExMatch = regex("ext", "ExtResource\\(\"([^\"]+)\"\\)") \
			.search(header.substr(maxi(header.find(" instance="), 0)))
	if node.is_scene and instance != null:
		node.scene_id = instance.get_string(1)
	var parent: String = attribute(header, "parent")
	if header.contains(" parent=\""):
		node.path = node.name if parent == "." else "%s/%s" % [parent, node.name]
	var groups_at: int = header.find("groups=[")
	if groups_at >= 0:
		var list: String = header.substr(groups_at, header.find("]", groups_at) - groups_at)
		for found: RegExMatch in regex("quoted", "&?\"([^\"]+)\"").search_all(list):
			node.groups.append(found.get_string(1))
	return node


# Files away the block that has just ended, whose lines are [param body].
func _close_block(kind: String, node: SceneNode, id: String, body: PackedStringArray) -> void:
	var joined: String = "\n".join(body)
	match kind:
		"node":
			for raw: String in body:
				var at: int = raw.find(" = ")
				if at > 0:
					node.fields[raw.substr(0, at)] = raw.substr(at + 3)
			var script: RegExMatch = regex("ext", "ExtResource\\(\"([^\"]+)\"\\)") \
					.search(node.field("script"))
			node.script_id = script.get_string(1) if script != null else ""
			if node.type == "AnimationPlayer":
				for found: RegExMatch in regex("sub", "SubResource\\(\"([^\"]+)\"\\)") \
						.search_all(joined):
					node.library_ids.append(found.get_string(1))
			nodes.append(node)
		"Resource":
			var made: Written = Written.new()
			for raw: String in body:
				var at: int = raw.find(" = ")
				if at > 0:
					made.fields[raw.substr(0, at)] = raw.substr(at + 3)
			var named: String = made.fields.get("script", "")
			var script: RegExMatch = regex("ext", "ExtResource\\(\"([^\"]+)\"\\)").search(named)
			made.script_id = script.get_string(1) if script != null else ""
			written[id] = made
		"AnimationLibrary":
			var clips: Dictionary = {}
			for found: RegExMatch in regex("entry",
					"&?\"([^\"]+)\"\\s*:\\s*SubResource\\(\"([^\"]+)\"\\)").search_all(joined):
				clips[found.get_string(1)] = found.get_string(2)
			libraries[id] = clips
		"Animation":
			var paths: PackedStringArray = PackedStringArray()
			for found: RegExMatch in regex("track",
					"tracks/\\d+/path = NodePath\\(\"([^\"]*)\"\\)").search_all(joined):
				paths.append(found.get_string(1))
			animations[id] = paths
			animation_calls[id] = _calls(joined)
			# Godot leaves out what's at its default: one second, not looping.
			animation_lengths[id] = 1.0
			for raw: String in body:
				if raw.begins_with("length = "):
					animation_lengths[id] = raw.substr(9).to_float()
				elif raw.begins_with("loop_mode = ") and raw.substr(12).to_int() != 0:
					looping[id] = true


## The path of the scene the file calls [param id], or "".
func scene_file(id: String) -> String:
	return scenes.get(id, "")


## The path of the resource a field written as [code]ExtResource("id")[/code]
## points at, or "".
func resource_named_by(value: String) -> String:
	var found: RegExMatch = regex("ext", "ExtResource\\(\"([^\"]+)\"\\)").search(value)
	return resources.get(found.get_string(1), "") if found != null else ""
