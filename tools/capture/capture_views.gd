class_name CaptureViews
extends RefCounted
## Builds the capture tool's views: from named Camera3D or Marker3D nodes in
## the scene, from a JSON file, or the scene's own camera. Each function that
## can fail adds a message to the errors it is given and carries on.

## The name of the view that means the scene's own camera.
const SCENE_VIEW: String = "scene"


## Returns a view for each name in [param names]. A name is a node name or a
## path from the scene root to a Camera3D or Marker3D, or "scene" for the
## scene's own camera. A Marker3D looks along its own -Z axis, as a camera
## does; give it a "fov" metadata value to change the field of view.
static func from_nodes(root: Node, names: PackedStringArray, default_fov: float,
		errors: PackedStringArray) -> Array[CaptureView]:
	var views: Array[CaptureView] = []
	for view_name: String in names:
		if view_name == SCENE_VIEW:
			views.append(scene_view())
			continue
		var found: Node = root.get_node_or_null(view_name)
		if found == null:
			found = root.find_child(view_name, true, false)
		if found == null:
			errors.append("No node named '%s' in the scene. Cameras and markers it has: %s" % [
				view_name, ", ".join(list_candidates(root))])
			continue
		var view: CaptureView = _from_node(found, default_fov)
		if view == null:
			errors.append("Node '%s' is a %s, not a Camera3D or Marker3D." % [
				view_name, found.get_class()])
			continue
		view.view_name = String(found.name)
		views.append(view)
	return views


## Returns the view for the scene's own camera.
static func scene_view() -> CaptureView:
	var view: CaptureView = CaptureView.new()
	view.view_name = SCENE_VIEW
	view.use_scene_camera = true
	return view


## Returns the names of every Camera3D and Marker3D under [param root].
static func list_candidates(root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for node: Node in root.find_children("*", "Node3D", true, false):
		if node is Camera3D or node is Marker3D:
			out.append(String(node.name))
	return out


## Reads views from a JSON file: either a list, or an object with a "views"
## list. Each entry has a "name", then either a "position" [x, y, z] with a
## "look_at" [x, y, z], or a "transform" (twelve numbers: the three rows of
## the rotation matrix, then the origin), and an optional "fov".
static func from_file(path: String, default_fov: float,
		errors: PackedStringArray) -> Array[CaptureView]:
	if not FileAccess.file_exists(path):
		errors.append("Views file not found: %s" % path)
		return []
	return from_json(FileAccess.get_file_as_string(path), default_fov, errors)


## Reads views from JSON text, as [method from_file] does.
static func from_json(text: String, default_fov: float,
		errors: PackedStringArray) -> Array[CaptureView]:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		errors.append("Views file is not valid JSON (line %d): %s" % [
			json.get_error_line(), json.get_error_message()])
		return []
	var data: Variant = json.data
	if data is Dictionary:
		var dict: Dictionary = data
		data = dict.get("views", null)
	if not data is Array:
		errors.append("Views file must hold a list of views, or an object with a 'views' list.")
		return []
	var views: Array[CaptureView] = []
	var index: int = 0
	var entries: Array = data
	for entry: Variant in entries:
		index += 1
		if not entry is Dictionary:
			errors.append("View %d is not an object." % index)
			continue
		var fields: Dictionary = entry
		var view: CaptureView = _from_entry(fields, index, default_fov, errors)
		if view != null:
			views.append(view)
	return views


## Returns an error message when two views would share a file name, or "".
static func duplicate_error(views: Array[CaptureView]) -> String:
	var seen: Dictionary = {}
	for view: CaptureView in views:
		var key: String = CaptureNaming.slug(view.view_name)
		if seen.has(key):
			return "Two views are both called '%s'. Give each its own name." % view.view_name
		seen[key] = true
	return ""


static func _from_node(node: Node, default_fov: float) -> CaptureView:
	if not (node is Camera3D or node is Marker3D):
		return null
	var view: CaptureView = CaptureView.new()
	view.node = node as Node3D
	view.fov = default_fov
	if node is Camera3D:
		var cam: Camera3D = node
		view.fov = cam.fov
		view.near = cam.near
		view.far = cam.far
	elif node.has_meta("fov"):
		view.fov = _number(node.get_meta("fov"), default_fov)
	return view


static func _from_entry(entry: Dictionary, index: int, default_fov: float,
		errors: PackedStringArray) -> CaptureView:
	var label: String = str(entry.get("name", ""))
	if label.is_empty():
		errors.append("View %d has no 'name'." % index)
		return null
	var view: CaptureView = CaptureView.new()
	view.view_name = label
	view.fov = _number(entry.get("fov", null), default_fov)
	if entry.has("transform"):
		var t: Array = entry["transform"] if entry["transform"] is Array else []
		if t.size() != 12:
			errors.append("View '%s': 'transform' needs twelve numbers." % label)
			return null
		view.transform = Transform3D(
			Basis(_vec3(t, 0), _vec3(t, 3), _vec3(t, 6)).transposed(), _vec3(t, 9))
		return view
	var pos: Variant = _vector(entry.get("position", null))
	var target: Variant = _vector(entry.get("look_at", null))
	if pos == null or target == null:
		errors.append("View '%s' needs 'position' and 'look_at' as [x, y, z]." % label)
		return null
	var from: Vector3 = pos
	var to: Vector3 = target
	if from.is_equal_approx(to):
		errors.append("View '%s': 'position' and 'look_at' are the same point." % label)
		return null
	var up: Vector3 = Vector3.UP
	if absf((to - from).normalized().dot(up)) > 0.999:
		up = Vector3.FORWARD
	view.transform = Transform3D(Basis.looking_at(to - from, up), from)
	return view


static func _vector(value: Variant) -> Variant:
	if not value is Array:
		return null
	var arr: Array = value
	if arr.size() != 3:
		return null
	for item: Variant in arr:
		if not (item is float or item is int):
			return null
	return _vec3(arr, 0)


static func _vec3(numbers: Array, start: int) -> Vector3:
	return Vector3(_number(numbers[start], 0.0), _number(numbers[start + 1], 0.0),
			_number(numbers[start + 2], 0.0))


static func _number(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var number: float = value
		return number
	return fallback
