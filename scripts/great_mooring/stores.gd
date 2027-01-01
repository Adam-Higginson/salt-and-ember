extends Node3D
## What the people who tended the chain left behind: pots, barrels and crates to smash (#1209).
## They're laid out in [code]stores.tscn[/code], under the space each is seen from, in island
## metres. This remembers which are broken, what is still lying there and what you carried off.

signal disturbed

const SCENE: String = "res://scenes/prototype/great_mooring/stores.tscn"

var hero: Player3D


func _ready() -> void:
	for shelf: Node in get_children():
		shelf.child_entered_tree.connect(_watch)
		for prop: Node in shelf.get_children():
			_watch(prop)


func to_dict() -> Dictionary:
	var props: Dictionary = {}
	var lying: Array[Dictionary] = []
	for shelf: Node in get_children():
		for node: Node in shelf.get_children():
			var prop: Breakable = node as Breakable
			var loose: Pickup3D = node as Pickup3D
			if prop != null and prop.is_broken:
				props[String(get_path_to(prop))] = prop.to_dict()
			elif loose != null and loose.item != null:
				lying.append({"shelf": String(shelf.name), "at": loose.global_position,
						"item": loose.item.to_dict()})
	return {"props": props, "lying": lying, "carried": hero.toolbar.to_dict()}


## Before the launcher is given, as what you carried goes back first.
func restore(data: Dictionary) -> void:
	if data.get("carried") is Dictionary:
		var carried: Dictionary = data["carried"]
		hero.toolbar.restore(carried)
	var props: Dictionary = data["props"] if data.get("props") is Dictionary else {}
	for path: Variant in props:
		var prop: Breakable = get_node_or_null(NodePath(str(path))) as Breakable
		if prop != null and props[path] is Dictionary:
			var kept: Dictionary = props[path]
			prop.restore(kept)
	var lying: Array = data["lying"] if data.get("lying") is Array else []
	for one: Variant in lying:
		if not one is Dictionary:
			continue
		var row: Dictionary = one
		var shelf: Node = get_node_or_null(NodePath(str(row.get("shelf", "-"))))
		var saved: Dictionary = row["item"] if row.get("item") is Dictionary else {}
		var item: ItemInstance = ItemInstance.from_dict(saved)
		if shelf != null and item != null and row.get("at") is Vector3:
			var at: Vector3 = row["at"]
			Pickup3D.spawn(shelf, at, item)


func _watch(node: Node) -> void:
	if node is Breakable:
		(node as Breakable).broke.connect(_changed)
	elif node is Pickup3D:
		(node as Pickup3D).picked_up.connect(_changed.unbind(1))


# Once what fell out is lying there, or what was picked up has left the ground.
func _changed() -> void:
	disturbed.emit.call_deferred()
