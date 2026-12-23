class_name Boot
extends Node
## Both fresh and saved voyages begin at the live home waters menu.

## Whether to start immediately. Tests turn this off.
@export var go_on_start: bool = true

## Changes the scene, given its path. Tests swap it for a recorder.
var changer: Callable = Callable()


func _ready() -> void:
	if go_on_start:
		go.call_deferred()


## Whether any slot has a saved voyage to carry on.
static func has_saved_voyage() -> bool:
	return VoyageSlots.last_played() != 0


## Goes to the shared title.
func go() -> void:
	var path: String = OpeningFlow.FLOW_SCENE
	if changer.is_valid():
		changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
