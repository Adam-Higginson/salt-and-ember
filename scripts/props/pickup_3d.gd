class_name Pickup3D
extends Node3D
## Something lying loose on the ground to pick up, like the meat a crab
## leaves behind. Interact picks it up onto the toolbar ("Pick up Crab Meat
## ★"); with the toolbar full it stays where it lies.
##
## Its scene ([constant SCENE_PATH]) has an [Interactable3D] for the player's
## detector to find. The item's greybox model is built from the item in code.

## Emitted when the player picks it up, just before it's gone.
signal picked_up(item: ItemInstance)

## Loaded when needed rather than preloaded: the scene uses this script, and
## a script preloading its own scene is a loop.
const SCENE_PATH: String = "res://scenes/props/pickup.tscn"

## The group of everything lying loose, which a save looks through.
const GROUP: StringName = &"lying_loose"

## How much bigger it is drawn at the top of a throw.
const IN_THE_AIR: float = 1.7

## What's lying here.
var item: ItemInstance = null

# Holds what's drawn of it while a [Toss] throws that about: the thing itself stays put.
var _thrown: Node3D = null

@onready var _interactable: Interactable3D = $Interactable


## Lays [param what] on the ground at [param at], as a child of [param parent].
static func spawn(parent: Node, at: Vector3, what: ItemInstance) -> Pickup3D:
	var pickup: Pickup3D = (load(SCENE_PATH) as PackedScene).instantiate() as Pickup3D
	pickup.item = what
	parent.add_child(pickup)
	pickup.global_position = at
	return pickup


func _ready() -> void:
	add_to_group(GROUP)
	_show_model()
	_interactable.describe_interact = prompt
	_interactable.interacted.connect(pick_up)


func _process(_delta: float) -> void:
	_show_model()


# Shows it as soon as its model is in: a crab's meat, the first time, is read
# on another thread rather than stopping the game as the crab dies.
func _show_model() -> void:
	var ready_now: bool = item == null or ItemModel.fetch(item)
	set_process(not ready_now)
	if ready_now and item != null:
		var holder: Node3D = _thrown if _thrown != null else self as Node3D
		holder.add_child(ItemModel.build(item))


## Shows it thrown up from [param from] in [param wait] seconds, to come down where it
## already lies. It can be picked up once it's down.
func toss(from: Vector3, wait: float) -> void:
	_interactable.enabled = false
	_thrown = Node3D.new()
	add_child(_thrown)
	if has_node("Item"):
		get_node("Item").reparent(_thrown, false)
	Toss.throw(self, _thrown, from, wait, IN_THE_AIR).landed.connect(_come_down)


func _come_down() -> void:
	for shown: Node in _thrown.get_children():
		shown.reparent(self, false)
	_thrown.queue_free()
	_thrown = null
	_interactable.enabled = true


## What Interact would do for [param player]: "Pick up Crab Meat ★".
func prompt(_player: Player3D) -> String:
	if item == null:
		return ""
	return "Pick up %s %s" % [item.item.display_name, "★".repeat(item.quality)]


## Makes it somebody else's: it still lies here, but it can't be picked up again, and it
## isn't saved as something lying about.
func give_away() -> void:
	remove_from_group(GROUP)
	_interactable.enabled = false


## Puts it on [param player]'s toolbar and takes it off the ground. Returns
## whether it fitted.
func pick_up(player: Player3D) -> bool:
	if item == null or not player.toolbar.add(item):
		return false
	picked_up.emit(item)
	item = null
	queue_free()
	return true
