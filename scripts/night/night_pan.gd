extends Node3D
## Nell's frying pan, lying in her lane on the storm night (#876). You have come this far with
## only a knife, and what is at her door has blows a pan can turn. Walk past it and Clem picks
## it up for you.
##
## It's the pan that washes up at the cove: the sea takes it when it takes you, so it is never
## given for good, and lies here again if you come back to the night.

const PAN: Item = preload("res://data/items/frying_pan.tres")
const Voice = preload("res://scripts/night/night_voice.gd")
## In the lane, just over the bridge on the way from the shrine.
const LIES_AT: Vector3 = Vector3(-17.0, 14.4, 33.0)
## As near the door as you get without it.
const TOO_FAR: float = 6.5
## Its light, to be found by in the rain.
const GLEAM: Color = Color("ffb45e")

var _player: Player3D
var _voice: Voice
var _pan: Pickup3D
var _door: Vector3


func lay(player: Player3D, voice: Voice, door: Vector3) -> void:
	if is_instance_valid(_pan) or (player.get_node(^"Duellist") as Duellist).has_pan():
		return
	_player = player
	_voice = voice
	_door = door
	var spot: Vector3 = LIES_AT
	spot.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), spot.x, spot.z)
	_pan = Pickup3D.spawn(self, spot + Vector3.UP * 0.05, ItemInstance.new(PAN))
	_pan.rotation = Vector3(0.12, 0.7, 0.0)
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = GLEAM
	gleam.light_energy = 0.9
	gleam.omni_range = 2.2
	_pan.add_child(gleam)
	gleam.position = Vector3.UP * 0.7
	_pan.picked_up.connect(_found)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_pan) or not _player.controls_enabled:
		return
	if _player.global_position.distance_to(_door) < TOO_FAR:
		_pan.pick_up(_player)


func _found(_item: ItemInstance) -> void:
	_voice.cue(&"nells_pan", 4.2)
