@tool
class_name WorldRecipe
extends RefCounted
## How somebody already placed in a scene looks and moves, read from that
## scene's stored state, so a copy added somewhere else is the same person. An
## islander has no scene of their own: their model and animations are set
## where they stand, and those settings are the one source of truth.
##
## A recipe is the node path from the person (".": the person itself) to the
## properties set there. Positions, and links to other nodes of the scene they
## came from, are left out.

## Where the person stood, and the node they are: not part of who they are.
const SKIP: Array[StringName] = [
	&"transform", &"position", &"rotation", &"rotation_degrees", &"scale", &"quaternion",
	&"script", &"unique_name_in_owner", &"editor_description", &"metadata/_edit_lock_",
]


## The node of [param state] whose [code]person[/code] is the resource at
## [param person_path]: its index in the state, or -1.
static func find_person(state: SceneState, person_path: String) -> int:
	for index: int in state.get_node_count():
		for property: int in state.get_node_property_count(index):
			if state.get_node_property_name(index, property) != &"person":
				continue
			var kept: Variant = state.get_node_property_value(index, property)
			if kept is Resource:
				var value: Resource = kept
				if value.resource_path == person_path:
					return index
	return -1


## The scene the node at [param index] is an instance of, or "".
static func instance_of(state: SceneState, index: int) -> String:
	var scene: PackedScene = state.get_node_instance(index)
	return scene.resource_path if scene != null else ""


## What the person at [param index] and the nodes under them were given.
static func read(state: SceneState, index: int) -> Dictionary[String, Dictionary]:
	var found: Dictionary[String, Dictionary] = {}
	var base: String = _path(state, index)
	for each: int in state.get_node_count():
		var path: String = _path(state, each)
		var relative: String = "."
		if each != index:
			if not path.begins_with(base + "/"):
				continue
			relative = path.substr(base.length() + 1)
		var values: Dictionary = {}
		for property: int in state.get_node_property_count(each):
			var property_name: StringName = state.get_node_property_name(each, property)
			var value: Variant = state.get_node_property_value(each, property)
			if SKIP.has(property_name) or _links(value):
				continue
			values[property_name] = value
		if not values.is_empty():
			found[relative] = values
	return found


## Sets [param recipe] on [param instance]. Returns whether anything below the
## instance's own node changed, which only saves with "Editable Children".
static func apply(instance: Node, recipe: Dictionary[String, Dictionary]) -> bool:
	var below: bool = false
	for path: String in recipe:
		var node: Node = instance.get_node_or_null(NodePath(path))
		if node == null:
			continue
		var values: Dictionary = recipe[path]
		for property: StringName in values:
			var value: Variant = values[property]
			if value is Array:
				var list: Array = value
				value = list.duplicate(true)
			elif value is Dictionary:
				var table: Dictionary = value
				value = table.duplicate(true)
			node.set(property, value)
		below = below or path != "."
	return below


static func _path(state: SceneState, index: int) -> String:
	return String(state.get_node_path(index)).trim_prefix("./")


# A link to another node of the scene it came from means nothing elsewhere.
static func _links(value: Variant) -> bool:
	if value is NodePath:
		return true
	if value is Array:
		var list: Array = value
		for each: Variant in list:
			if each is NodePath or each is Node:
				return true
	return value is Node
