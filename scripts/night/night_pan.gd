extends Node3D
## Nell's frying pan, lying on the bridge on the storm night (#876). You have come this far with
## only a knife, and what is at her door has blows a pan can turn. Walk up to it, or past it, and
## you have it.
##
## It's the pan that washes up at the cove: the sea takes it when it takes you, so it is never
## given for good, and lies here again if you come back to the night.

## You have it.
signal found

const PAN: Item = preload("res://data/items/frying_pan.tres")
## On the bridge, under its lantern, on the way from the shrine.
const LIES_AT: Vector3 = Vector3(-11.6, 14.4, 32.6)
## As near the door as you get without it: before the knocker can know you are there.
const TOO_FAR: float = 12.4
## And this near it you stoop for it by yourself.
const AT_YOUR_FEET: float = 1.5
## Its light, to be found by in the rain.
const GLEAM: Color = Color("ffb45e")

var _player: Player3D
var _pan: Pickup3D
var _door: Vector3
## What is left on the planks to be looked at, until you hold it up.
var _lying: Node3D


func lay(player: Player3D, door: Vector3) -> void:
	if is_instance_valid(_pan) or (player.get_node(^"Duellist") as Duellist).has_pan():
		return
	_player = player
	_door = door
	var spot: Vector3 = LIES_AT
	spot.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), spot.x, spot.z)
	# On the planks, not the stream bed under them.
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 4.0, spot + Vector3.DOWN)
	down.exclude = [player.get_rid()]
	var planks: Dictionary = get_world_3d().direct_space_state.intersect_ray(down)
	if not planks.is_empty():
		spot = planks["position"]
	_pan = Pickup3D.spawn(self, spot + Vector3.UP * 0.05, ItemInstance.new(PAN))
	# It lies here again whenever you come back without it, so a save must not keep
	# it as a thing left lying about: there would be two.
	_pan.remove_from_group(Pickup3D.GROUP)
	_pan.rotation = Vector3(0.12, 0.7, 0.0)
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = GLEAM
	gleam.light_energy = 1.8
	gleam.omni_range = 2.8
	_pan.add_child(gleam)
	_lying = ItemModel.build(ItemInstance.new(PAN))
	add_child(_lying)
	_lying.global_transform = _pan.global_transform
	_lying.hide()
	gleam.position = Vector3.UP * 0.7
	_pan.picked_up.connect(_found)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_pan) or not _player.controls_enabled:
		return
	if _player.global_position.distance_to(_door) < TOO_FAR \
			or _player.global_position.distance_to(_pan.global_position) < AT_YOUR_FEET:
		_pan.pick_up(_player)


## You have it in your hands now.
func lift() -> void:
	if is_instance_valid(_lying):
		_lying.queue_free()


## Where it lies.
func spot() -> Vector3:
	return _lying.global_position


func _found(_item: ItemInstance) -> void:
	_lying.show()
	found.emit()
