extends Node3D
## What the people who tended the chain left behind: pots, barrels and crates to smash (#1209).
## They're laid out in [code]stores.tscn[/code], under the space each is seen from, in island
## metres. This remembers which are broken, what is still lying there and what you carried off.

signal disturbed

const SCENE: String = "res://scenes/prototype/great_mooring/stores.tscn"
## How far past its own width each one's soft shadow spreads on the floor.
const SHADOW_SPREAD: float = 2.3

var hero: Player3D

var _shade: GradientTexture2D = _pool()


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
		_ground(node as Breakable)
	elif node is Pickup3D:
		(node as Pickup3D).picked_up.connect(_changed.unbind(1))


# Once what fell out is lying there, or what was picked up has left the ground.
func _changed() -> void:
	disturbed.emit.call_deferred()


# A soft pool of shade under each, so it stands on the floor. It goes when the prop is broken.
func _ground(prop: Breakable) -> void:
	var shadow: Decal = Decal.new()
	shadow.texture_albedo = _shade
	var across: float = prop.radius * 2.0 * SHADOW_SPREAD
	shadow.size = Vector3(across, 0.24, across)
	shadow.normal_fade = 0.5
	prop.add_child(shadow)


func _pool() -> GradientTexture2D:
	var falloff: Gradient = Gradient.new()
	falloff.colors = PackedColorArray([Color(0.05, 0.035, 0.06, 0.85),
			Color(0.06, 0.05, 0.1, 0.5), Color(0.08, 0.06, 0.12, 0.0)])
	falloff.offsets = PackedFloat32Array([0.35, 0.6, 1.0])
	var pool: GradientTexture2D = GradientTexture2D.new()
	pool.gradient = falloff
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1.0, 0.5)
	return pool
