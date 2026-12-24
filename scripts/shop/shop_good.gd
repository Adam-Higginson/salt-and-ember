@tool
class_name ShopGood
extends Node3D
## One thing standing on a shop's counter (#843): add it to the shopfront a
## [ShopCounter] points at, choose its [member item] and put it where the shop
## keeps it. You see the item's own model there, in the editor too. The player
## looks along these, picks one up and buys it. Put out one for each the shop
## has to sell; one is enough when its stock never runs out.
##
## Give it a child of its own to show something else than the item's model (a
## bigger fish, a loaf on a cloth).

## The item's id: the name of a file in [code]data/items[/code] ([code]loaf[/code]).
@export var item: StringName = &"":
	set(value):
		item = value
		if is_node_ready():
			_show_item()
		update_configuration_warnings()
		_tell_counters()
## Off: the shop sells this. On: the shop buys it, and this is the clear spot
## where the player's own appears when they are carrying one.
@export var from_player: bool = false:
	set(value):
		from_player = value
		_tell_counters()
## How it is turned in the hand, in degrees, from facing the player: a fish is
## held side on.
@export var held_turn: float = 0.0
## How far its top is tipped towards the player in the hand, in degrees: what's
## in a basket shows.
@export var held_tilt: float = 0.0
## How big it is in the hand, against how big most things are held: a chunky tin fills the
## screen at 1.
@export_range(0.3, 1.0) var held_size: float = 1.0

var _model: Node3D = null


func _ready() -> void:
	_show_item()


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		_tell_counters()


func _get_configuration_warnings() -> PackedStringArray:
	if item_file() == null:
		return ["Choose an item: the name of a file in data/items."]
	return []


## The item it is, or null when there's no such file.
func item_file() -> Item:
	var path: String = "res://data/items/%s.tres" % item
	if item == &"" or not ResourceLoader.exists(path):
		return null
	return load(path) as Item


## The box its visible parts fill, in its own space.
func box() -> AABB:
	var found: AABB = AABB()
	var into: Transform3D = global_transform.affine_inverse()
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null or not mesh.visible:
			continue
		var part: AABB = (into * mesh.global_transform) * mesh.get_aabb()
		found = part if found.size == Vector3.ZERO else found.merge(part)
	return found


## The middle of it, in the world.
func middle() -> Vector3:
	return to_global(box().get_center())


## Just above it, in the world, however it is lying.
func above() -> Vector3:
	var bounds: AABB = global_transform * box()
	return Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)


# In the editor, a counter's yellow triangle keeps up with what's put on it.
func _tell_counters() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, ShopCounter.GROUP,
				&"update_configuration_warnings")


# The model is made here and never saved into the scene, like ThirdPartyModel's.
func _show_item() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	var found: Item = item_file()
	if found == null:
		return
	for child: Node in get_children():
		if child is Node3D and not child.is_queued_for_deletion():
			# Its own dressing. A fresh clone hasn't the art: show the greybox.
			var art: ThirdPartyModel = child as ThirdPartyModel
			if art == null or art.model != null:
				return
	_model = ItemModel.food(found, ItemModel.FOOD_SIZE)
	add_child(_model)
