class_name Haul
extends Node3D
## Something a side job wants fetched (#300): a crab pot to haul up, a toy
## boat on the shingle. Interact picks it up: its [member item] goes on your
## toolbar, so you hold it in your hand, and it's gone from where it lay. With
## the toolbar full it stays.
##
## Give it an [Interactable3D] child named Reach. [member finishes_job] names
## a job to finish the moment it's taken (the toy boat). The crab pots leave
## that empty: their job finishes when the crabs are in the basket, a
## [Dropoff].

## Emitted when it's been picked up.
signal hauled(item: ItemInstance)

## What you get: a file in data/items.
@export var item: Item
## The prompt: "Haul up the pot", "Pick up the toy boat".
@export var prompt_text: String = "Pick up"
## The job finished by picking this up, if any (its [member SideJob.id]).
@export var finishes_job: StringName = &""
## The parts of it that go when it's taken (the whole thing if empty).
@export var hide_when_taken: Array[Node3D] = []

## Whether it's been taken.
var taken: bool = false

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.describe_interact = func(_player: Player3D) -> String:
		return "" if taken or item == null else prompt_text
	_reach.interacted.connect(pick_up)


## Puts it on [param player]'s toolbar. Returns whether it did.
func pick_up(player: Player3D) -> bool:
	if taken or item == null:
		return false
	var held: ItemInstance = ItemInstance.new(item)
	if not player.toolbar.add(held):
		return false
	taken = true
	_reach.enabled = false
	if hide_when_taken.is_empty():
		visible = false
	else:
		for part: Node3D in hide_when_taken:
			part.visible = false
	hauled.emit(held)
	if finishes_job != &"":
		var job: SideJob = SideJob.find(get_tree(), finishes_job)
		if job != null:
			job.finish()
	return true
