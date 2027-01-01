@tool
class_name SoundHours
extends Node
## When a sound of the island is heard (#256). Put one under a [ZoneLoop], [BedLoop], [ShoreWash]
## or [BedShot] and draw [member through_the_day]: birds at dawn, cicadas in the heat, crickets at
## night. A sound without one is the same at every hour. It is told the time
## through [Hours], so in a world with no clock nothing changes.

## Along is the hour, 0 to 24. Up is how much of the sound there is: 0 is none and 1 is as it is
## set. For a loop that is how loud it is. For calls it is how often they come: at 2, twice as
## often.
@export var through_the_day: Curve:
	set(value):
		through_the_day = value
		update_configuration_warnings()


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(Hours.GROUP)


func _get_configuration_warnings() -> PackedStringArray:
	if through_the_day == null:
		return ["Give it a curve: along is the hour, up is how much is heard."]
	return []


## How much of the sound there is at [param hour], 0 to 24.
func amount_at(hour: float) -> float:
	return 1.0 if through_the_day == null else maxf(through_the_day.sample(hour), 0.0)


## Sets the sound above this to how it is at [param hour].
func show_hour(hour: float) -> void:
	var amount: float = amount_at(hour)
	var sound: Node = get_parent()
	if sound is BedShot:
		(sound as BedShot).often = amount
	elif sound is ZoneLoop:
		(sound as ZoneLoop).gain = minf(amount, 1.0)
	elif sound is BedLoop:
		(sound as BedLoop).gain = minf(amount, 1.0)
	elif sound is ShoreWash:
		(sound as ShoreWash).gain = minf(amount, 1.0)
