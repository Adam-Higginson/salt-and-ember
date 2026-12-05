@tool
class_name SeTimelineNote
extends RefCounted
## Goes along with a sound put on a timeline, so what said "added" can say
## otherwise when it is undone, and back again.

signal changed

## Whether the sound is on the timeline.
var applied: bool = false
## Whether it took the place of a key that was there.
var replaced: bool = false


func set_applied(value: bool) -> void:
	applied = value
	changed.emit()
