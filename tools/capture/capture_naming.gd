class_name CaptureNaming
extends RefCounted
## File names for the capture tool: unique to the run, so any number of
## parallel runs can share one output folder without overwriting each other.


## Returns a short id for one run: the date and time, and the process id. Two
## runs at the same second still differ by process id.
static func run_id(date_time: Dictionary, pid: int) -> String:
	return "%04d%02d%02d-%02d%02d%02d-p%d" % [
		_part(date_time, "year"), _part(date_time, "month"), _part(date_time, "day"),
		_part(date_time, "hour"), _part(date_time, "minute"), _part(date_time, "second"),
		pid]


static func _part(date_time: Dictionary, key: String) -> int:
	var value: int = date_time.get(key, 0)
	return value


## Returns [param text] made safe for a file name: lower case letters and
## digits, with every other run of characters turned into one dash.
static func slug(text: String) -> String:
	var out: String = ""
	var last_dash: bool = true
	for ch: String in text.to_lower():
		var is_word: bool = (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9")
		if is_word:
			out += ch
			last_dash = false
		elif not last_dash:
			out += "-"
			last_dash = true
	out = out.trim_suffix("-")
	return out if not out.is_empty() else "x"


## Returns the PNG name for one view in one state (the state is "" when the
## run has no toggle): capture_<scene>_<run>_<view>[_<state>].png.
static func image_name(scene_path: String, run: String, view: String,
		state: String) -> String:
	var parts: PackedStringArray = [
		"capture", slug(scene_path.get_file().get_basename()), run, slug(view)]
	if not state.is_empty():
		parts.append(slug(state))
	return "_".join(parts) + ".png"


## Returns the name of the comparison sheet for a run. It has a double
## underscore, which [method slug] can't produce, so no view's PNG can share it.
static func sheet_name(scene_path: String, run: String) -> String:
	return "capture_%s_%s__sheet.png" % [slug(scene_path.get_file().get_basename()), run]


## Returns [param path] as a plain, absolute, simplified file path: res:// and
## user:// are turned into the folders they stand for, and ".." parts are
## folded away, so a containment check sees where it really is.
static func normalise_dir(path: String) -> String:
	var plain: String = path
	if plain.begins_with("res://") or plain.begins_with("user://"):
		plain = ProjectSettings.globalize_path(plain)
	return plain.replace("\\", "/").simplify_path()


## Returns true when [param path] is [param folder] or inside it. Both must be
## absolute. Compared without case, as Windows paths are.
static func is_inside(path: String, folder: String) -> bool:
	var p: String = path.simplify_path().replace("\\", "/").trim_suffix("/").to_lower()
	var f: String = folder.simplify_path().replace("\\", "/").trim_suffix("/").to_lower()
	return p == f or p.begins_with(f + "/")
