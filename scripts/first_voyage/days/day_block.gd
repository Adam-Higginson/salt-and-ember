@tool
class_name DayBlock
extends Marker3D
## A stretch of somebody's day: from when, and where they belong until their next one begins.
## The marker is where they stand, its -Z the way they face. They set off at [member from], so
## they get there as long afterwards as the walk takes.
##
## With [IslanderStop]s under it, or [member round_path] naming some the island already has, they work
## round those from here. With neither they simply stay.

## When they set off for it, "07:30".
@export var from: String = "07:00"
## What they're doing, for the timetable and the journal of a test.
@export var what: String = ""
## They go indoors for it, by their own door, and the marker isn't used.
@export var indoors: bool = false
## This is their work: Jo's shop is open while she is at this.
@export var work: bool = false
## They're here for the company, so [Greetings] has them talk.
@export var company: bool = false
## What the body does while they stand there. Empty is their ordinary idle.
@export var clip: StringName = &""
## A round of stops the island has already, from the world: "Islanders/Neighbours/KitRound".
@export var round_path: String = ""
## Instead of where this marker is, a mark in the plan's [member DayPlan.house]: "Table1".
@export var mark: String = ""
## The house's mark on the mattress they sleep on, for a block whose own mark is beside the bed.
@export var lies_on: String = ""
## They keep a watch here. When the next block comes round they don't go to it until somebody has
## taken over from them (see [WatchRelief]).
@export var post: bool = false
## Bells to ring on getting here or at the hour, for whoever has the rope: "07:00, 12:00".
@export var bells: String = ""


## Minutes since midnight that [member from] says.
func minute() -> int:
	return minute_of(from)


## "19:15" as minutes since midnight.
static func minute_of(time: String) -> int:
	var parts: PackedStringArray = time.strip_edges().split(":")
	return clampi(parts[0].to_int() * 60 + (parts[1].to_int() if parts.size() > 1 else 0), 0, 1439)


## The bells in [member bells], in minutes.
func bell_minutes() -> PackedInt32Array:
	var times: PackedInt32Array = PackedInt32Array()
	for time: String in bells.split(",", false):
		times.append(minute_of(time))
	return times


## Whether it has stops to work round, its own or the island's.
func stops_here() -> bool:
	if not round_path.is_empty():
		return true
	for child: Node in get_children():
		if child is IslanderStop:
			return true
	return false
