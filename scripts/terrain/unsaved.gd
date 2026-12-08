@tool
class_name Unsaved
extends RefCounted
## Nodes a tool script draws (stones, water, pebbles) that must never be saved
## into the scene (#330). They are internal children, marked so building
## again can replace them. In the editor they are owned by the piece, as an
## instanced scene's own nodes are, so a click on one picks the piece, but
## [code]owner[/code] is the piece and not the scene root, so saving the scene
## leaves them out.

## Marks the nodes made through [method keep].
const DRAWN: StringName = &"unsaved_drawn"


## Adds [param made] under [param parent] as a node that is never saved.
static func keep(parent: Node, made: Node) -> void:
	made.set_meta(DRAWN, true)
	parent.add_child(made, false, Node.INTERNAL_MODE_BACK)
	# The editor only lets you click what has an owner. Not when the parent is
	# itself the scene being edited: there it would be saved.
	if Engine.is_editor_hint() and parent.is_inside_tree() \
			and parent.get_tree().edited_scene_root != parent:
		made.owner = parent


## Adds [param made] like [method keep], at the world origin whatever the
## parent's transform is: for things drawn from world-space numbers (stones,
## water), which must not be moved a second time by their parent.
static func keep_in_world(parent: Node3D, made: Node3D) -> void:
	keep(parent, made)
	if made.is_inside_tree():
		made.global_transform = Transform3D.IDENTITY


## Removes every node [method keep] added under [param parent].
static func clear(parent: Node) -> void:
	for child: Node in parent.get_children(true):
		if child.has_meta(DRAWN):
			parent.remove_child(child)
			child.free()


## For a tool script's [code]_validate_property[/code]: when [param property]
## is one of [param names], the script builds it from code, so it is dropped
## from storage. The editor still shows it, but saving the scene doesn't write
## it. Author inputs (exports) stay saved.
static func not_stored(property: Dictionary, names: Array[StringName]) -> void:
	var name: StringName = property[&"name"]
	if name in names:
		var usage: int = property[&"usage"]
		property[&"usage"] = usage & ~PROPERTY_USAGE_STORAGE
