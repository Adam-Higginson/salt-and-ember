@tool
class_name DayPlan
extends Node3D
## One resident's timetable: a [DayBlock] child for each part of their day, in order of the clock.
## The last one runs through midnight to the first.

## Who, from the world: "Islanders/Gardener".
@export var person: String = ""
## The door they live behind.
@export var door: DayDoor
## Or the house whose room they really live in, from the world: "Island/WatchHouse". Blocks then
## name one of its marks ([member DayBlock.mark]) and there's no door to vanish behind.
@export var house: String = ""


func blocks() -> Array[DayBlock]:
	var found: Array[DayBlock] = []
	for child: Node in get_children():
		if child is DayBlock:
			found.append(child as DayBlock)
	return found


## Which part of the day holds at [param minute] (since midnight).
func at(minute: float) -> DayBlock:
	var all: Array[DayBlock] = blocks()
	if all.is_empty():
		return null
	var best: DayBlock = all[-1]
	for block: DayBlock in all:
		if float(block.minute()) <= minute:
			best = block
		else:
			break
	return best


func _get_configuration_warnings() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var last: int = -1
	for block: DayBlock in blocks():
		if block.minute() <= last:
			problems.append("%s starts at %s, no later than the one before it." % [block.name, block.from])
		last = block.minute()
	return problems
