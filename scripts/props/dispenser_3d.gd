class_name Dispenser3D
extends StaticBody3D
## Gives the player a fresh item on Interact, without limit: the galley's
## plate rack. A model of what it gives sits on top, at its [code]ItemSpot[/code]
## marker.

## Emitted when an item is handed over.
signal dispensed(item: ItemInstance)

## What it gives out.
@export var item: Item = null
## How good what it gives is, in stars: 1 is normal, as from the pantry.
@export_range(1, 3) var quality: int = ItemInstance.MIN_QUALITY

## What it says instead of "Take" and the item's name: "Take a bottled tomato".
@export var words: String = ""
## Whether what it gives stands on top. Off where the scene already shows it.
@export var shows_item: bool = true

@onready var _interactable: Interactable3D = $Interactable
@onready var _item_spot: Node3D = $ItemSpot


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	_interactable.describe_interact = func(player: Player3D) -> String:
		return interact_prompt(player.arms)
	if item != null and shows_item:
		_item_spot.add_child(ItemModel.build(ItemInstance.new(item)))


## Puts a fresh item on top of [param arms]. Returns false, changing nothing,
## with full arms or nothing to give.
func dispense(arms: Arms) -> bool:
	if item == null:
		return false
	var instance: ItemInstance = ItemInstance.new(item, quality)
	if not arms.add(instance):
		return false
	dispensed.emit(instance)
	return true


## What [method dispense] would do, for the HUD prompt: "Take Plate", or ""
## with full arms.
func interact_prompt(arms: Arms) -> String:
	if item == null or not arms.has_room_for(ItemInstance.new(item, quality)):
		return ""
	return words if not words.is_empty() else "Take %s" % item.display_name


func _on_interacted(player: Player3D) -> void:
	dispense(player.arms)
