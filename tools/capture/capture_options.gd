class_name CaptureOptions
extends RefCounted
## The capture tool's command line, read and checked. Everything after the
## first "--" is ours; Godot keeps the rest. See capture.gd for the list.

const DEFAULT_SETTLE: int = 180
const DEFAULT_CELL_WIDTH: int = 640

const _VALUE_FLAGS: PackedStringArray = [
	"scene", "views", "views-file", "out", "settle", "toggle", "title",
	"reference", "fov", "cell-width", "size", "set", "vary",
]
const _SWITCHES: PackedStringArray = ["freeze", "sheet", "hide-ui"]

## The scene to load, as a res:// path.
var scene: String = ""
## Node names (or "scene") for views taken from the scene.
var view_names: PackedStringArray = []
## A JSON file of views, or "".
var views_file: String = ""
## The folder the PNGs go in: absolute, outside the repo.
var out_dir: String = ""
## Physics ticks to wait before the first shot.
var settle: int = DEFAULT_SETTLE
## Stop game time before shooting.
var freeze: bool = false
## Toggles as {"path": String, "property": String}, all flipped together.
var toggles: Array[Dictionary] = []
## Properties set once before settling, as {"path", "property", "value"}.
var sets: Array[Dictionary] = []
## A property shot at several values, one column each, as {"path",
## "property", "values": PackedStringArray}; empty when there is none.
var vary: Dictionary = {}
## Hide every CanvasLayer (the HUD, prompts and captions) before shooting.
var hide_ui: bool = false
## The window size to shoot at, or (0, 0) to keep the project's default.
var size: Vector2i = Vector2i.ZERO
## Whether to build a comparison sheet.
var sheet: bool = false
var title: String = ""
## A reference image, or a folder holding <view name>.png files, or "".
var reference: String = ""
var fov: float = CaptureView.DEFAULT_FOV
## The width of one picture on the sheet.
var cell_width: int = DEFAULT_CELL_WIDTH
## What went wrong in reading the line; empty when it is fine.
var errors: PackedStringArray = []


## Reads [param args] (the part of the command line after "--") into options.
## Anything wrong is added to [member errors].
static func parse(args: PackedStringArray) -> CaptureOptions:
	var opts: CaptureOptions = CaptureOptions.new()
	var seen: Dictionary = {}
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		i += 1
		if not arg.begins_with("--"):
			opts.errors.append("Unexpected '%s'. Options start with --." % arg)
			continue
		var key: String = arg.substr(2)
		var value: String = ""
		var has_value: bool = false
		if key.contains("="):
			value = key.substr(key.find("=") + 1)
			key = key.get_slice("=", 0)
			has_value = true
		if _SWITCHES.has(key):
			opts._set_switch(key, value if has_value else "true")
			continue
		if not _VALUE_FLAGS.has(key):
			opts.errors.append("Unknown option --%s." % key)
			continue
		if not has_value:
			if i >= args.size():
				opts.errors.append("--%s needs a value." % key)
				continue
			value = args[i]
			i += 1
		seen[key] = true
		opts._set_value(key, value)
	opts._check(seen)
	return opts


## Returns the toggles' node path and property from "path:property", or an
## empty dictionary when it isn't of that form.
static func parse_toggle(text: String) -> Dictionary:
	var cut: int = text.rfind(":")
	if cut <= 0 or cut >= text.length() - 1:
		return {}
	return {"path": text.substr(0, cut), "property": text.substr(cut + 1)}


## Splits a --vary list on its commas, leaving alone those inside brackets, so
## a value can be a Vector3(0, 0.3, 0) and not three values (#616).
static func split_values(listed: String) -> PackedStringArray:
	var values: PackedStringArray = []
	var deep: int = 0
	var word: String = ""
	for letter: String in listed:
		if letter == "(" or letter == "[":
			deep += 1
		elif letter == ")" or letter == "]":
			deep -= 1
		if letter == "," and deep <= 0:
			if not word.strip_edges().is_empty():
				values.append(word.strip_edges())
			word = ""
			continue
		word += letter
	if not word.strip_edges().is_empty():
		values.append(word.strip_edges())
	return values


## Returns the node path, property and value from "path:property=value", or
## an empty dictionary when it isn't of that form.
static func parse_assignment(text: String) -> Dictionary:
	var equals: int = text.find("=")
	if equals <= 0:
		return {}
	var target: Dictionary = parse_toggle(text.substr(0, equals))
	if target.is_empty():
		return {}
	target["value"] = text.substr(equals + 1)
	return target


## Returns the size in "WxH" text, or (0, 0) when it isn't of that form.
static func parse_size(text: String) -> Vector2i:
	var parts: PackedStringArray = text.to_lower().split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	var out: Vector2i = Vector2i(int(parts[0]), int(parts[1]))
	if out.x < 64 or out.y < 64 or out.x > 8192 or out.y > 8192:
		return Vector2i.ZERO
	return out


func _set_switch(key: String, value: String) -> void:
	var on: bool = value != "false" and value != "0"
	match key:
		"freeze":
			freeze = on
		"hide-ui":
			hide_ui = on
		_:
			sheet = on


func _set_value(key: String, value: String) -> void:
	match key:
		"scene":
			scene = value
		"views":
			for item: String in value.split(",", false):
				view_names.append(item.strip_edges())
		"views-file":
			views_file = value
		"out":
			out_dir = value
		"settle":
			if value.is_valid_int() and int(value) >= 0:
				settle = int(value)
			else:
				errors.append("--settle must be a whole number of physics ticks, not '%s'." % value)
		"toggle":
			var parsed: Dictionary = parse_toggle(value)
			if parsed.is_empty():
				errors.append("--toggle must look like <node path>:<property>, not '%s'." % value)
			else:
				toggles.append(parsed)
		"set":
			var assignment: Dictionary = parse_assignment(value)
			if assignment.is_empty():
				errors.append("--set must look like <node path>:<property>=<value>, not '%s'."
						% value)
			else:
				sets.append(assignment)
		"vary":
			var varied: Dictionary = parse_assignment(value)
			var values: PackedStringArray = []
			if not varied.is_empty():
				var listed: String = varied["value"]
				values = split_values(listed)
			if varied.is_empty() or values.is_empty():
				errors.append("--vary must look like <node path>:<property>=<a>,<b>,..., not '%s'."
						% value)
			elif not vary.is_empty():
				errors.append("--vary can be given only once.")
			else:
				varied.erase("value")
				varied["values"] = values
				vary = varied
		"size":
			var parsed_size: Vector2i = parse_size(value)
			if parsed_size == Vector2i.ZERO:
				errors.append("--size must look like 1600x900, not '%s'." % value)
			else:
				size = parsed_size
		"title":
			title = value
		"reference":
			reference = value
		"fov":
			if value.is_valid_float() and float(value) > 1.0 and float(value) < 179.0:
				fov = float(value)
			else:
				errors.append("--fov must be a number of degrees between 1 and 179.")
		"cell-width":
			if value.is_valid_int() and int(value) >= 64:
				cell_width = int(value)
			else:
				errors.append("--cell-width must be a number of pixels, at least 64.")


func _check(seen: Dictionary) -> void:
	if not vary.is_empty() and not toggles.is_empty():
		errors.append("--vary and --toggle can't be used together: each makes the sheet's columns.")
	if scene.is_empty():
		errors.append("--scene is required, e.g. --scene res://scenes/prototype/galley.tscn")
	elif not scene.begins_with("res://"):
		errors.append("--scene must be a res:// path, not '%s'." % scene)
	if out_dir.is_empty():
		errors.append("--out is required: a folder outside the repo for the PNGs.")
	elif not out_dir.is_absolute_path():
		errors.append("--out must be an absolute path, not '%s'." % out_dir)
	if view_names.is_empty() and views_file.is_empty():
		if seen.has("views"):
			errors.append("--views is empty: name at least one Camera3D or Marker3D.")
		else:
			view_names.append(CaptureViews.SCENE_VIEW)
