class_name SceneTrim
extends RefCounted
## Leaves parts out of a scene that has been made and isn't in the tree yet, for a place
## that shows only some of another (#974, #982): the title's far island, the storm's home.


## Takes [param part] out of its scene and frees it.
static func drop(part: Node) -> void:
	_free_what_it_made(part)
	if part.get_parent() != null:
		part.get_parent().remove_child(part)
	part.free()


## Call on what's left once every part is dropped.
##
## What's kept may point at what wasn't: a light at the walk it follows, say. That reads
## as nothing there, which those parts allow for, and not as something freed.
static func forget_what_went(part: Node) -> void:
	if part.get_script() != null:
		for property: Dictionary in part.get_property_list():
			var usage: int = property["usage"]
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
				continue
			var name: StringName = property["name"]
			var value: Variant = part.get(name)
			if typeof(value) == TYPE_OBJECT and not is_instance_valid(value):
				part.set(name, null)
			elif value is Array:
				var things: Array = value
				var there: Array = things.filter(func(thing: Variant) -> bool:
					return typeof(thing) != TYPE_OBJECT or is_instance_valid(thing))
				if there.size() < things.size():
					part.set(name, there)
	for inner: Node in part.get_children():
		forget_what_went(inner)


# Some scripts make nodes of their own as they're made, and add them only once they're in
# the tree. These never will be, so nothing else would free them.
static func _free_what_it_made(part: Node) -> void:
	if part.get_script() != null:
		for property: Dictionary in part.get_property_list():
			# Only what holds a thing: others may work themselves out from the tree.
			if property["type"] != TYPE_OBJECT:
				continue
			var usage: int = property["usage"]
			# What the scene set is a part of the scene, even one with no parent: its root.
			if not usage & PROPERTY_USAGE_SCRIPT_VARIABLE or usage & PROPERTY_USAGE_STORAGE:
				continue
			var name: StringName = property["name"]
			var value: Variant = part.get(name)
			if is_instance_valid(value) and value is Node:
				var made: Node = value
				if made.get_parent() == null:
					_free_what_it_made(made)
					made.free()
	for inner: Node in part.get_children():
		_free_what_it_made(inner)
