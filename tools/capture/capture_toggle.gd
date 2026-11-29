class_name CaptureToggle
extends RefCounted
## A true/false property on a node in the scene, which the capture tool turns
## off and then on to take a before and after shot in one run.

var node: Node = null
var property: String = ""


## Finds the node and property for each entry of [param specs] (see
## [method CaptureOptions.parse_toggle]). The node is a path from the scene
## root or a node name. The property must hold a bool, such as "visible".
static func resolve(root: Node, specs: Array[Dictionary],
		errors: PackedStringArray) -> Array[CaptureToggle]:
	var out: Array[CaptureToggle] = []
	for spec: Dictionary in specs:
		var path: String = spec["path"]
		var prop: String = spec["property"]
		var found: Node = root.get_node_or_null(path)
		if found == null:
			found = root.find_child(path, true, false)
		if found == null:
			errors.append("--toggle: no node '%s' in the scene." % path)
			continue
		if typeof(found.get(prop)) != TYPE_BOOL:
			errors.append("--toggle: '%s' has no true/false property '%s'." % [path, prop])
			continue
		var toggle: CaptureToggle = CaptureToggle.new()
		toggle.node = found
		toggle.property = prop
		out.append(toggle)
	return out


## Finds the node named by [param path] (a path from [param root] or a node
## name), or null.
static func find_node(root: Node, path: String) -> Node:
	var found: Node = root.get_node_or_null(path)
	if found == null:
		found = root.find_child(path, true, false)
	return found


## Reads [param text] as a Godot value ("2", "0.5", "true", "Color(1, 0, 0)"),
## or keeps it as text when it isn't one.
static func value_of(text: String) -> Variant:
	var parsed: Variant = str_to_var(text)
	return text if parsed == null else parsed


## Sets the property to [param value].
func apply(value: bool) -> void:
	node.set(property, value)


## Returns a short description for captions: "Node:property".
func describe() -> String:
	return "%s:%s" % [node.name, property]
