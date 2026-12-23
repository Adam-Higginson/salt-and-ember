class_name Kept
extends RefCounted
## What the props of a place remember, for a save. A prop whose state isn't
## already in a story flag calls [method join] in its [code]_ready[/code] and has
## two methods:
##
## [codeblock]
## func to_dict() -> Dictionary          # what to keep; {} for nothing
## func restore(data: Dictionary) -> void # put it back, or start again on {}
## [/codeblock]
##
## A prop is known by its path in the place, so give one made in code a name of
## its own. One that isn't there yet when a voyage is loaded (a board that's only
## set out later) gets what was kept as it joins.
##
## An interactable prop that does neither this nor use a flag must be listed, with
## why it may start again, in [code]data/story/not_kept.txt[/code]. A test checks.

const GROUP: StringName = &"kept"

# What was loaded for props that haven't joined yet, by path.
static var _waiting: Dictionary[String, Dictionary] = {}
# The place those paths start from.
static var _place: Node = null


## [param prop] is kept from now on.
static func join(prop: Node) -> void:
	prop.add_to_group(GROUP)
	if not is_instance_valid(_place) or not _place.is_ancestor_of(prop):
		return
	var path: String = String(_place.get_path_to(prop))
	if _waiting.has(path):
		var data: Dictionary = _waiting[path]
		_waiting.erase(path)
		# Its own _ready may still have to set it up.
		prop.call_deferred(&"restore", data)


## What every kept prop in [param place] remembers, by its path. Props whose
## state was loaded but that haven't been set out yet are still remembered.
static func capture(place: Node) -> Dictionary:
	var kept: Dictionary = {}
	if _place == place:
		for path: String in _waiting:
			kept[path] = _waiting[path]
	for prop: Node in place.get_tree().get_nodes_in_group(GROUP):
		if not place.is_ancestor_of(prop):
			continue
		var data: Dictionary = prop.call(&"to_dict")
		if not data.is_empty():
			kept[String(place.get_path_to(prop))] = data
	return kept


## Puts back what [method capture] took of [param place].
static func restore(place: Node, kept: Dictionary) -> void:
	_place = place
	_waiting.clear()
	for path: Variant in kept:
		if not kept[path] is Dictionary:
			continue
		var data: Dictionary = kept[path]
		var prop: Node = place.get_node_or_null(NodePath(str(path)))
		if prop != null and prop.is_in_group(GROUP):
			prop.call(&"restore", data)
		else:
			_waiting[str(path)] = data


## Forgets anything still waiting for a prop of [param place], which is being left.
static func forget(place: Node) -> void:
	if _place == place or not is_instance_valid(_place):
		_waiting.clear()
		_place = null
