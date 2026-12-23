class_name CookFire
extends Node3D
## A campfire that cooks whatever fish ends up on it, put there or thrown
## (#873). It smells more and more as it cooks.

const GROUP: StringName = &"cook_fire"
const REACH: float = 1.1
const COOKED_ITEM: Item = preload("res://data/test_beach/grilled_herring.tres")

@export var reach: Interactable3D
@export var cook_seconds: float = 4.0

var item: ItemInstance = null
var _heat: float = 0.0
var _food: Node3D = null
var _smell: Smell = null


## The fire something landing at [param at] falls into, or null.
static func near(tree: SceneTree, at: Vector3) -> CookFire:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var fire: CookFire = node as CookFire
		if fire != null and (fire.global_position - at).slide(Vector3.UP).length() < REACH:
			return fire
	return null


func _ready() -> void:
	add_to_group(GROUP)
	reach.describe_interact = func(_player: Player3D) -> String:
		return "" if item == null else "Take %s" % item.item.display_name
	reach.describe_use = func(player: Player3D) -> String:
		var held: ItemInstance = player.toolbar.top()
		return "" if not _wants(held) else "Cook %s" % held.item.display_name
	reach.used.connect(func(player: Player3D) -> void:
		if _wants(player.toolbar.top()):
			lay(player.toolbar.take_top()))
	reach.interacted.connect(func(player: Player3D) -> void:
		if item != null and player.toolbar.add(item):
			_clear())


## Puts [param what] over the flames. Returns whether there was room.
func lay(what: ItemInstance) -> bool:
	if not _wants(what):
		return false
	item = what
	_heat = 0.0
	_show()
	return true


func is_cooked() -> bool:
	return item != null and item.item.id == COOKED_ITEM.id


func _physics_process(delta: float) -> void:
	if item == null or is_cooked():
		return
	_heat += delta / cook_seconds
	_smell.strength = lerpf(Smell.RAW, Smell.COOKED, clampf(_heat, 0.0, 1.0))
	if _heat >= 1.0:
		item = ItemInstance.new(COOKED_ITEM)
		_show()


func _wants(what: ItemInstance) -> bool:
	return item == null and what != null and what.item.id == &"herring"


func _show() -> void:
	if is_instance_valid(_food):
		_food.queue_free()
	_food = Smell.show_food(item)
	_food.position = Vector3.UP * 0.5
	add_child(_food)
	_smell = Smell.on(_food, item)
	_smell.taken.connect(_clear)


func _clear() -> void:
	item = null
	if is_instance_valid(_food):
		_food.queue_free()
	_food = null
	_smell = null
