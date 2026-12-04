@tool
class_name WorkspaceRegistry
extends RefCounted
## Adds and takes away flag lines in [code]data/story/registry.txt[/code], so a
## new flag is made by the workspace and never typed. Only the line asked for
## changes: every other line and its ending stays as it was. A new flag goes
## after the last one with its prefix, under that island's heading.

const WORKSHOP_PREFIX: String = "home_workshop_"

## The registry file.
var path: String = StoryRegistry.PATH


func _init(file_path: String = StoryRegistry.PATH) -> void:
	path = file_path


## The registry as it is on disk now.
func read() -> StoryRegistry:
	return StoryRegistry.parse(_text())


## Lists [param flag] with [param note] (one line), unless it is listed already.
## Returns [constant OK] or what went wrong writing it.
func add(flag: StringName, note: String) -> Error:
	if read().knows_name(flag):
		return OK
	return _write(with_flag(_text(), String(flag), note))


## Takes the line listing [param flag] out again.
func remove(flag: StringName) -> Error:
	return _write(without_flag(_text(), String(flag)))


## [param text] with a line for [param flag] and its [param note].
static func with_flag(text: String, flag: String, note: String) -> String:
	var sentence: String = " ".join(note.split("\n", false)).strip_edges()
	if sentence.is_empty():
		sentence = "Made by the workspace."
	var lines: PackedStringArray = text.split("\n")
	var at: int = _where(lines, flag)
	lines.insert(at, "flag %s %s" % [flag, sentence])
	return "\n".join(lines)


## [param text] without the line listing [param flag].
static func without_flag(text: String, flag: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	for index: int in lines.size():
		if _flag_on(lines[index]) == flag:
			lines.remove_at(index)
			break
	return "\n".join(lines)


# The line to insert at: after the last flag of the same prefix, else of the
# island, else before the families, else at the end.
static func _where(lines: PackedStringArray, flag: String) -> int:
	var prefixes: PackedStringArray = PackedStringArray()
	if flag.begins_with(WORKSHOP_PREFIX):
		prefixes.append(WORKSHOP_PREFIX)
	prefixes.append(flag.get_slice("_", 0) + "_")
	for prefix: String in prefixes:
		var last: int = -1
		for index: int in lines.size():
			var listed: String = _flag_on(lines[index])
			if listed.begins_with(prefix) \
					and (prefix == WORKSHOP_PREFIX or not listed.begins_with(WORKSHOP_PREFIX)):
				last = index
		if last >= 0:
			return last + 1
	for index: int in lines.size():
		if lines[index].begins_with("# ---- Families"):
			# Before the blank line that separates the sections.
			return index - 1 if index > 0 and lines[index - 1].strip_edges().is_empty() else index
	# The end: before the empty string after a last newline.
	return lines.size() - 1 if lines.size() > 0 and lines[-1].is_empty() else lines.size()


# The flag a line lists, or "".
static func _flag_on(line: String) -> String:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 2)
	return words[1] if words.size() >= 2 and words[0] == "flag" else ""


func _text() -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _write(text: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK
