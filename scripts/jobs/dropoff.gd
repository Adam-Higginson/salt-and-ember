class_name Dropoff
extends Node3D
## Somewhere to put what a side job asked for (#300): the fisherman's barrel
## takes crabs, the hill cottage's door takes the gardener's vegetables. Hold
## the thing and press Use (left click, F): it's taken out of your hand (or
## from another slot, if you carry more) and counted. When [member needed] have gone in, the job is
## finished.
##
## Give it an [Interactable3D] child named Reach.

## Emitted each time something's put in, with how many are in now.
signal received(count: int)
## Emitted when the last one's in and the job is finished.
signal completed

## The kind of item it takes: an item id.
@export var accepts: StringName = &""
## How many it needs.
@export var needed: int = 1
## The job it finishes (a [member SideJob.id]).
@export var job: StringName = &""
## The prompt: "Put the crab in the barrel".
@export var prompt_text: String = "Put it here"
## What [member speaker] says when it's done, if anything.
@export var thanks: String = ""
## Who says it: a [Speaker] near here.
@export var speaker: Speaker
## What appears here as each one goes in, in order.
@export var shown: Array[Node3D] = []

## How many have gone in.
var count: int = 0

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.describe_use = func(player: Player3D) -> String:
		return prompt_text if _can_take(player) else ""
	_reach.used.connect(put_in)
	Kept.join(self)
	var owner_job: SideJob = SideJob.find(get_tree(), job)
	_show_what_is_in(needed if owner_job != null \
			and owner_job.state() >= SideJob.State.DONE else 0)


## Whether it's finished: all that's needed is in.
func is_complete() -> bool:
	return count >= needed


## Takes the held item out of [param player]'s hand if it's what's wanted.
## Returns whether it did.
func put_in(player: Player3D) -> bool:
	if not _can_take(player):
		return false
	player.toolbar.take_item(_slot_of(player))
	count += 1
	# Another to put in? Hold it, so Use is offered again straight away.
	var next: int = _slot_of(player)
	if not is_complete() and next != -1:
		player.toolbar.select(next)
	_show_what_is_in(count)
	received.emit(count)
	if is_complete():
		_reach.enabled = false
		var owner_job: SideJob = SideJob.find(get_tree(), job)
		if owner_job != null:
			owner_job.finish()
		if speaker != null and thanks != "":
			speaker.say(thanks)
		completed.emit()
	return true


func _show_what_is_in(many: int) -> void:
	for i: int in shown.size():
		shown[i].visible = i < many


func _can_take(player: Player3D) -> bool:
	return not is_complete() and _slot_of(player) != -1


# The slot with what's wanted: the selected one if it's that, otherwise any
# other carrying it (a second crab in another slot). -1 if none.
func _slot_of(player: Player3D) -> int:
	var held: ItemInstance = player.toolbar.top()
	if held != null and held.item.id == accepts:
		return player.toolbar.selected_index
	for slot: int in Toolbar.SLOT_COUNT:
		var other: ItemInstance = player.toolbar.get_item(slot)
		if other != null and other.item.id == accepts:
			return slot
	return -1


## For a save: how many are in (see [Kept]).
func to_dict() -> Dictionary:
	return {"count": count} if count > 0 else {}


func restore(data: Dictionary) -> void:
	count = clampi(str(data.get("count", 0)).to_int(), 0, needed)
	_reach.enabled = not is_complete()
	_show_what_is_in(count)
