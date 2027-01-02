@tool
class_name DayMeeting
extends Node3D
## Something two residents share, when the clock has them in the same place: an entry corrected in
## a ledger, a net held for somebody, a lesson. Put it under a [DayMeetings]; their timetables bring
## the two together, and this is what comes of it. It happens whether you're there or not.
##
## What they say is in a file of remarks, by [member moments]: several remarks for each, so it isn't
## the same every day. Between one moment and the next they do [member does_one] and
## [member does_other] together for [member seconds].

## The two of them, as their [DayPlan]s are named.
@export var one: StringName = &""
@export var other: StringName = &""
## The stretch of the day it can begin in: "08:15" to "10:00".
@export var from: String = "08:00"
@export var until: String = "20:00"
## How near each other they have to be, in metres.
@export var near: float = 3.0
## What they talk about, in order: the [code][on moment][/code]s of the remarks.
@export var moments: Array[StringName] = []
## What each of them does between the moments, or after the only one: a clip in their cast. Empty
## goes on as they were. Somebody in a seat needs a clip for somebody sitting.
@export var does_one: StringName = &""
@export var does_other: StringName = &""
## How long that takes, in seconds.
@export var seconds: float = 6.0
## Whether they turn to each other. Otherwise only their heads do.
@export var turn_to_each_other: bool = true
## It only happens while this holds: a flag or fact, or several joined by [code]and[/code].
@export_custom(PROPERTY_HINT_NONE, "story:condition")
var when: StringName = &""
## How many days before it happens again.
@export var every_days: int = 1


## Whether it can begin at [param minute], since midnight.
func is_time(minute: float) -> bool:
	var first: int = DayBlock.minute_of(from)
	var last: int = DayBlock.minute_of(until)
	if last < first:
		return minute >= first or minute < last
	return minute >= first and minute < last


func _get_configuration_warnings() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	if one == &"" or other == &"" or one == other:
		problems.append("It takes two different people.")
	if moments.is_empty():
		problems.append("They have nothing to say: give it a moment.")
	return problems
