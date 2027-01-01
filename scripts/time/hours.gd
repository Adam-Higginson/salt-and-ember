class_name Hours
extends RefCounted
## The hour of the day, for anything that keeps hours of its own (#1238): a sound
## ([SoundHours]), an animal ([WildAnimal]). Join [constant GROUP] and have a
## [code]show_hour(hour: float)[/code], and whoever runs the clock tells you, whichever island
## it is. In a world with no clock nobody is ever told, so start as you would be at any hour.

const GROUP: StringName = &"keeps_hours"


## Tells everybody it is [param hour], 0 to 24.
static func tell(tree: SceneTree, hour: float) -> void:
	tree.call_group(GROUP, &"show_hour", hour)


## Whether [param hour] is from [param start] up to [param end], which may be past midnight.
## The same hour twice, or 0 to 24, is always.
static func is_between(hour: float, start: float, end: float) -> bool:
	if is_equal_approx(fposmod(start, 24.0), fposmod(end, 24.0)):
		return true
	return fposmod(hour - start, 24.0) < fposmod(end - start, 24.0)
