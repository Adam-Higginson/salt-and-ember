extends RefCounted
## Writes a shot's camera changes, tried in the running game, into its scene file
## (#602). Only the lines that hold them are rewritten: the shot's
## [code]transform[/code] and [code]fov[/code], and the keys of the clips that
## move it. Each gets what the file holds plus the change, never where a moving
## camera happens to be. It writes nothing unless every value is still the one
## the game read, and it keeps what it wrote only if the files, loaded again,
## show what the game was showing.

## A camera's fov when its scene doesn't say.
const DEFAULT_FOV: float = 75.0
## How far apart two values can be and still be the same one in a file.
const CLOSE: float = 0.001


## Whether [param answer] is the one to the query numbered [param id]: replies
## to commands sent before it may still be on their way.
static func answers(answer: Dictionary, id: int) -> bool:
	var found: float = answer.get("save_id", -1)
	return roundi(found) == id


## Saves the changes in [param answer], a camera answer from the game. Returns
## why it couldn't, or nothing.
static func save(answer: Dictionary) -> String:
	var source: Dictionary = answer.get("source", {})
	var by: Dictionary = answer.get("edited", {})
	if source.is_empty() or by.is_empty():
		return "there's nothing changed to save, or the shot isn't in a scene file"
	var path: String = source["file"]
	var texts: Dictionary[String, PackedStringArray] = {}
	var expected: Dictionary = {}
	var failed: String = _patch_node(texts, path, source, answer, expected)
	var tracks: Array = source["tracks"]
	for track: Array in tracks:
		if failed.is_empty():
			failed = _patch_track(texts, track, by)
	if not failed.is_empty():
		return failed
	return _write(texts, source, expected)


## Saves the move in [param answer], a prop answer from the game: the node's
## [code]transform[/code] line, and nothing else. Returns why it couldn't, or
## nothing.
static func save_prop(answer: Dictionary) -> String:
	if not answer.get("edited", false):
		return "nothing there has been moved"
	var path: String = answer["file"]
	var node: String = answer["inside"]
	var texts: Dictionary[String, PackedStringArray] = {}
	var lines: PackedStringArray = _lines(texts, path)
	var parent: String = node.get_base_dir() if node.contains("/") else "."
	var header: int = _find(lines, 0, "[node name=\"%s\" " % node.get_file(),
			"parent=\"%s\"" % parent)
	if header < 0:
		return "%s isn't written in %s" % [node, path.get_file()]
	var was: Transform3D = str_to_var(str(answer["was"]))
	var becomes: Transform3D = str_to_var(str(answer["becomes"]))
	# However the file says it now (or doesn't), it must still come to the same.
	var found: Variant = PropEdits.authored(path, NodePath(node))
	var on_disk: Transform3D = Transform3D()
	if found != null:
		on_disk = found
	if found == null or not on_disk.is_equal_approx(was):
		return "%s isn't where the game read it in the file: restart first" % node
	# Written by hand as separate lines, they'd override the one written here.
	for property: String in ["position", "rotation", "rotation_degrees", "scale"]:
		var line: int = _property(lines, header, property)
		if line >= 0:
			lines.remove_at(line)
	_set_line(lines, header, _property(lines, header, "transform"),
			"transform = %s" % var_to_str(becomes))
	texts[path] = lines
	return _write(texts, {"file": path, "node": node, "tracks": []}, {"transform": becomes})


static func _patch_node(texts: Dictionary[String, PackedStringArray], path: String,
		source: Dictionary, answer: Dictionary, expected: Dictionary) -> String:
	var lines: PackedStringArray = _lines(texts, path)
	var node: String = source["node"]
	var parent: String = node.get_base_dir() if node.contains("/") else "."
	var header: int = _find(lines, 0, "[node name=\"%s\" " % node.get_file(),
			"parent=\"%s\"" % parent)
	if header < 0:
		return "%s isn't written in %s" % [node, path.get_file()]
	var by: Dictionary = answer["edited"]
	var keyed: Array = source["keyed"]
	var shot: Node3D = Node3D.new()
	var at: int = _property(lines, header, "transform")
	if at >= 0:
		shot.transform = str_to_var(_value(lines[at]))
	var fov_at: int = _property(lines, header, "fov")
	var fov: float = _value(lines[fov_at]).to_float() if fov_at >= 0 else DEFAULT_FOV
	var failed: String = ""
	for property: String in by:
		var held: Variant = fov if property == "fov" else shot.get(property)
		var wanted: Variant = _plus(held, by[property])
		# A clip says where a shot it moves is; its own value is only its rest.
		if not keyed.has(property):
			var now: Variant = answer[property.trim_suffix("_degrees")]
			if not _same(wanted, now):
				failed = "%s's %s in the file isn't what the game read: restart first" % [
						node, property]
		if property == "fov":
			fov = wanted
		else:
			shot.set(property, wanted)
	var moved: bool = by.has("position") or by.has("rotation_degrees")
	var transform: Transform3D = shot.transform
	shot.free()
	if not failed.is_empty():
		return failed
	if by.has("fov"):
		_set_line(lines, header, fov_at, "fov = %s" % var_to_str(fov))
	if moved:
		# Found again: adding a line moves the ones after it.
		_set_line(lines, header, _property(lines, header, "transform"),
				"transform = %s" % var_to_str(transform))
	texts[path] = lines
	expected["transform"] = transform
	expected["fov"] = fov
	return ""


static func _patch_track(texts: Dictionary[String, PackedStringArray], track: Array,
		by: Dictionary) -> String:
	var clip: String = track[0]
	var index: int = track[1]
	var keyed: String = track[2]
	var now: Array = track[3]
	var target: String = track[4]
	if not clip.contains("::"):
		return "the clip %s isn't written inside a scene or resource file" % clip.get_file()
	var path: String = clip.get_slice("::", 0)
	var lines: PackedStringArray = _lines(texts, path)
	var block: int = _find(lines, 0, "[sub_resource type=\"Animation\" ",
			"id=\"%s\"" % clip.get_slice("::", 1))
	var at: int = -1
	# Its place in the clip isn't enough: it may since move something else.
	var aimed: String = "tracks/%d/path = %s" % [index, var_to_str(NodePath(target))]
	var found: int = _find(lines, block, "tracks/%d/path = " % index, "")
	if found >= 0 and lines[found].strip_edges() != aimed:
		return "a clip's tracks have changed since the game read them: restart first"
	if block >= 0 and found >= 0:
		at = _find(lines, _find(lines, block, "tracks/%d/keys = {" % index, ""),
				"\"values\": ", "")
	if at < 0:
		return "a track of %s can't be found, or isn't a value track" % path.get_file()
	var values: Array = str_to_var(_value_after(lines[at], "\"values\": "))
	var property: String = "rotation_degrees" if keyed == "rotation" else keyed
	var amount: Variant = by[property]
	if keyed == "rotation":
		amount = _radians(amount)
	if values.size() != now.size():
		return "a clip's keys have changed since the game read them: restart first"
	for key: int in values.size():
		values[key] = _plus(values[key], amount)
		if not _same(values[key], now[key]):
			return "a clip's keys have changed since the game read them: restart first"
	var ending: String = "\r" if lines[at].ends_with("\r") else ""
	lines[at] = "\"values\": %s%s" % [var_to_str(values).replace("\n", ""), ending]
	texts[path] = lines
	return ""


# Writes every file patched, and puts them all back if the files, loaded again,
# don't show what was meant.
static func _write(texts: Dictionary[String, PackedStringArray], source: Dictionary,
		expected: Dictionary) -> String:
	var before: Dictionary[String, String] = {}
	for path: String in texts:
		before[path] = FileAccess.get_file_as_string(path)
	for path: String in texts:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null or not file.store_string("\n".join(texts[path])):
			return _put_back(before, "%s couldn't be written" % path.get_file())
		file.close()
	var failed: String = _check(texts.keys(), source, expected)
	if not failed.is_empty():
		return _put_back(before, failed)
	return ""


# A write can succeed, and load, and still not say what was meant (a line set
# twice keeps the last): so read the shot and its clips back.
static func _check(paths: Array, source: Dictionary, expected: Dictionary) -> String:
	var scene: String = source["file"]
	for path: String in paths:
		if path != scene:
			ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	var packed: PackedScene = ResourceLoader.load(scene, "PackedScene",
			ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed == null:
		return "%s wouldn't load afterwards" % scene.get_file()
	var root: Node = packed.instantiate()
	var node: String = source["node"]
	var shot: Node3D = root.get_node_or_null(NodePath(node)) as Node3D
	var failed: String = ""
	var transform: Transform3D = expected["transform"]
	if shot == null or not shot.transform.is_equal_approx(transform):
		failed = "%s, loaded again, isn't where it was saved" % node
	elif shot is Camera3D:
		var fov: float = expected["fov"]
		if absf((shot as Camera3D).fov - fov) >= CLOSE:
			failed = "%s, loaded again, doesn't have the fov saved" % node
	var tracks: Array = source["tracks"]
	for track: Array in tracks:
		if failed.is_empty() and not _plays(root, track):
			failed = "a clip that moves %s, loaded again, doesn't have the keys saved" % node
	root.free()
	return failed


# Whether a clip in [param root] is the track's, with the keys the game showed.
static func _plays(root: Node, track: Array) -> bool:
	var path: String = track[0]
	var index: int = track[1]
	var now: Array = track[3]
	for found: Node in root.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = found as AnimationPlayer
		for name: String in player.get_animation_list():
			var clip: Animation = player.get_animation(name)
			if clip.resource_path != path:
				continue
			if str(clip.track_get_path(index)) != track[4]:
				return false
			for key: int in now.size():
				if not _same(clip.track_get_key_value(index, key), now[key]):
					return false
			return true
	return false


static func _put_back(before: Dictionary[String, String], why: String) -> String:
	for path: String in before:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(before[path])
	return why


static func _lines(texts: Dictionary[String, PackedStringArray], path: String) -> PackedStringArray:
	if not texts.has(path):
		texts[path] = FileAccess.get_file_as_string(path).split("\n")
	return texts[path]


# The first line from [param from] that starts with one text and holds another.
static func _find(lines: PackedStringArray, from: int, start: String, holds: String) -> int:
	if from < 0:
		return -1
	for i: int in range(from, lines.size()):
		# Looking on from a block's own line stops where the next one starts.
		if from > 0 and i > from and lines[i].begins_with("["):
			break
		if lines[i].begins_with(start) and (holds.is_empty() or lines[i].contains(holds)):
			return i
	return -1


# The line of the node at [param header] that sets [param name], or -1.
static func _property(lines: PackedStringArray, header: int, name: String) -> int:
	for i: int in range(header + 1, lines.size()):
		if lines[i].begins_with("["):
			break
		if lines[i].begins_with(name + " = "):
			return i
	return -1


static func _set_line(lines: PackedStringArray, header: int, at: int, text: String) -> void:
	var ending: String = "\r" if lines[header].ends_with("\r") else ""
	if at >= 0:
		lines[at] = text + ending
	else:
		lines.insert(header + 1, text + ending)


static func _value(line: String) -> String:
	return line.substr(line.find(" = ") + 3).strip_edges()


static func _value_after(line: String, start: String) -> String:
	return line.substr(line.find(start) + start.length()).strip_edges()


# [param by] comes as a number, or as the three of a vector.
static func _plus(value: Variant, by: Variant) -> Variant:
	if by is Array:
		var parts: Array = by
		var x: float = parts[0]
		var y: float = parts[1]
		var z: float = parts[2]
		return value + Vector3(x, y, z)
	return value + by


static func _radians(by: Variant) -> Array:
	var parts: Array = by
	var found: Array = []
	for part: float in parts:
		found.append(deg_to_rad(part))
	return found


static func _same(a: Variant, b: Variant) -> bool:
	if b is Array:
		var parts: Array = b
		var x: float = parts[0]
		var y: float = parts[1]
		var z: float = parts[2]
		b = Vector3(x, y, z)
	if a is Vector3:
		var first: Vector3 = a
		var second: Vector3 = b
		return first.distance_to(second) < CLOSE
	var one: float = a
	var other: float = b
	return absf(one - other) < CLOSE
