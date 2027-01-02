class_name StormShelter
extends Node3D
## Keeps the animals under it out of a storm (#1238). While an [IslandStorm] has any rain, fog or
## dark up, they are gone and every quiet place is silent ([method Hush.hold]). Put it over an
## island's animals. With no storm there it does nothing.

const REASON: StringName = &"storm"
## A storm no stronger than this is only weather on its way.
const STARTS: float = 0.05
## How often it looks at the sky, in seconds.
const LOOKS: float = 0.2

## Whether they are in out of it.
var is_sheltering: bool = false

var _looks_in: float = 0.0


func _process(delta: float) -> void:
	_looks_in -= delta
	if _looks_in > 0.0:
		return
	_looks_in = LOOKS
	var storm: IslandStorm = get_tree().get_first_node_in_group(IslandStorm.GROUP) as IslandStorm
	shelter(storm != null and maxf(storm.rain, maxf(storm.fog, storm.night)) > STARTS)


func _exit_tree() -> void:
	shelter(false)


## Sends them in, or lets them out again.
func shelter(under: bool) -> void:
	if under == is_sheltering:
		return
	is_sheltering = under
	# However deep: a flock or a herd has a place of its own.
	for child: Node in find_children("*", "", true, false):
		if child is WildAnimal or child is FishingGulls:
			(child as Node3D).visible = not under
			child.process_mode = PROCESS_MODE_DISABLED if under else PROCESS_MODE_INHERIT
	for node: Node in get_tree().get_nodes_in_group(Hush.GROUP):
		if under:
			(node as Hush).hold(REASON)
		else:
			(node as Hush).release(REASON)
