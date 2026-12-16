extends RefCounted
## Writes a shot's camera changes, tried in the running game, into its scene file
## (#602). Only the lines that hold them are rewritten: the shot's
## [code]transform[/code] and [code]fov[/code], and the keys of the clips that
## move it. Each gets what the file holds plus the change, never where a moving
## camera happens to be. It writes nothing unless every value is still the one
## the game read.

## A camera's fov when its scene doesn't say.
const DEFAULT_FOV: float = 75.0
## How far apart two values can be and still be the same one in a file.
const CLOSE: float = 0.001


## Saves the changes in [param answer], a camera answer from the game. Returns
## why it couldn't, or nothing.
static func save(answer: Dictionary) -> String:
	var source: Dictionary = answer.get("source", {})
	var by: Dictionary = answer.get("edited", {})
	if source.is_empty() or by.is_empty():
		return "there's nothing changed to save, or the shot isn't in a scene file"
	var path: String = source["file"]
	var texts: Dictionary[String, PackedStringArray] = {}
	var failed: String = _patch_node(texts, path, source, answer)
	var tracks: Array = source["tracks"]
	for track: Array in tracks:
		if failed.is_empty():
			failed = _patch_track(texts, track, by)
	if not failed.is_empty():
		return failed
	return _write(texts)


static func _patch_node(texts: Dictionary[String, PackedStringArray], path: String,
		source: Dictionary, answer: Dictionary) -> String:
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
	return ""


static func _patch_track(texts: Dictionary[String, PackedStringArray], track: Array,
		by: Dictionary) -> String:
	var clip: String = track[0]
	var index: int = track[1]
	var keyed: String = track[2]
	var now: Array = track[3]
	if not clip.contains("::"):
		return "the clip %s isn't written inside a scene or resource file" % clip.get_file()
	var path: String = clip.get_slice("::", 0)
	var lines: PackedStringArray = _lines(texts, path)
	var block: int = _find(lines, 0, "[sub_resource type=\"Animation\" ",
			"id=\"%s\"" % clip.get_slice("::", 1))
	var at: int = -1
	if block >= 0:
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


# Writes every file patched, and puts them all back if one won't then load.
static func _write(texts: Dictionary[String, PackedStringArray]) -> String:
	var before: Dictionary[String, String] = {}
	for path: String in texts:
		before[path] = FileAccess.get_file_as_string(path)
	for path: String in texts:
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null or not file.store_string("\n".join(texts[path])):
			return _put_back(before, "%s couldn't be written" % path.get_file())
		file.close()
	for path: String in texts:
		if ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) == null:
			return _put_back(before, "%s wouldn't load afterwards" % path.get_file())
	return ""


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
