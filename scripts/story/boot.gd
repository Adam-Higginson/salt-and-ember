class_name Boot
extends Node
## The game's first scene (#232): nothing to see, it only decides where to
## go. A new game goes to the opening ([OpeningFlow]); a saved voyage goes to
## the nameboard, the way it always did. See [method OpeningFlow.route].

## Whether to go as soon as it's in the tree. Tests turn it off.
@export var go_on_start: bool = true

## Changes the scene, given its path. Tests swap it for a recorder.
var changer: Callable = Callable()


func _ready() -> void:
	if go_on_start:
		go.call_deferred()


## Whether there's a saved voyage to carry on.
static func has_saved_voyage() -> bool:
	return not SaveGame.read().is_empty()


## Where this game goes.
static func destination() -> String:
	return OpeningFlow.scene_for(OpeningFlow.route(has_saved_voyage()))


## Goes there.
func go() -> void:
	var path: String = destination()
	if changer.is_valid():
		changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
