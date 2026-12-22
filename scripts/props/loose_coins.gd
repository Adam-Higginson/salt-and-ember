@tool
class_name LooseCoins
extends Node3D
## A few coins somebody dropped, to find by looking about (#840). Interact
## pockets them, once ever: [member found_flag] remembers it in the save.
## Drag [code]scenes/props/loose_coins.tscn[/code] into a scene, say how many
## and give it a flag of its own.

const CLINK: AudioStream = preload("res://assets/audio/ui/brass.wav")

## How many you get.
@export_range(1, 20) var coins: int = 2
## The flag that says they've been found, from data/story/registry.txt.
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var found_flag: StringName = &"":
	set(value):
		found_flag = value
		update_configuration_warnings()

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_reach.describe_interact = func(_player: Player3D) -> String:
		return "Pick up the coins" if coins > 1 else "Pick up the coin"
	_reach.interacted.connect(pick_up)
	Game.dialogue.restored.connect(_refresh)
	_refresh()


func _get_configuration_warnings() -> PackedStringArray:
	if found_flag == &"":
		return ["Give it a found flag, or the coins come back every time."]
	return []


## Whether they've already been pocketed.
func is_found() -> bool:
	return found_flag != &"" and Game.dialogue.is_set(found_flag)


## Pockets them. Returns whether there were any left to take.
func pick_up(_player: Player3D) -> bool:
	if is_found() or not visible:
		return false
	if found_flag != &"":
		Game.dialogue.set_flag(found_flag)
	Game.pockets.earn(coins)
	_refresh()
	hide()
	_reach.enabled = false
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.stream = CLINK
	sound.pitch_scale = 1.35
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()
	return true


func _refresh() -> void:
	visible = not is_found()
	_reach.enabled = visible
