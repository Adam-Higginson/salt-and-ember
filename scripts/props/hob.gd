class_name Hob
extends Counter3D
## A place on the galley hearth's hot iron top, over the fire. It works like a
## counter (put a pan down, put food in it, take it off), and whatever vessel
## sits here is heated: it has [member heat] (fire) for as long as it stays,
## so fire recipes cook in it, second by second. Take the pan off and the
## cooking pauses, keeping its progress, until it goes back on.

## The timed element this provides: fire.
@export var heat: Element
## Whether there's a fire under it. Cold, it's only somewhere to stand a pan.
@export var lit: bool = true:
	set(value):
		lit = value
		if is_node_ready():
			_warm(slot.get_item())

## The vessel being heated now, or null.
var heated: ItemInstance:
	get:
		return _heated

var _heated: ItemInstance = null


func _ready() -> void:
	super()
	slot.item_changed.connect(_on_item_changed)
	slot.food_made.connect(_remember_remedy)
	_on_item_changed(slot.get_item())


func _physics_process(delta: float) -> void:
	# What you're doing by hand takes a while to show. The pot waits for it, so food
	# caught at its best is still at its best when it's lifted out.
	if _heated != null and (_hands == null or not _hands.busy):
		_heated.contents.tick(delta)


func _remember_remedy(food: ItemInstance) -> void:
	if food.item.id == &"spicy_tomato_soup":
		Game.dialogue.set_flag(&"ship_cooked_remedy")


func _on_item_changed(item: ItemInstance) -> void:
	_warm(item)


# Heats what's here, if it can be, and lets go of what was.
func _warm(item: ItemInstance) -> void:
	var hot: ItemInstance = item if lit and item != null and item.is_vessel() else null
	if hot == _heated:
		return
	if _heated != null:
		_heated.contents.remove_element(heat)
	_heated = hot
	if _heated != null:
		_heated.contents.add_element(heat)
