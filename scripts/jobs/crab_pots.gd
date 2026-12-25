class_name CrabPots
extends Node3D
## Tom's crab pots (#1029): once every [RunawayPot] under here is in, his job is done and
## he owes you.

@export var job: StringName = &"crabs"


func _ready() -> void:
	for pot: RunawayPot in pots():
		pot.hauled.connect(_count)


func pots() -> Array[RunawayPot]:
	var found: Array[RunawayPot] = []
	for child: Node in get_children():
		if child is RunawayPot:
			found.append(child as RunawayPot)
	return found


func _count() -> void:
	for pot: RunawayPot in pots():
		if pot.state != RunawayPot.State.TAKEN:
			return
	var owed: SideJob = SideJob.find(get_tree(), job)
	if owed != null:
		owed.finish()
