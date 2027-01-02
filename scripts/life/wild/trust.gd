class_name Trust
extends RefCounted
## How many different days somebody has been kind to an animal (#1240), and whether that is
## enough. It is kept in two story flags, which it is told, so a voyage remembers it. The days
## needn't be in a row, and nothing is ever taken away.

var _day_flag: StringName
var _count_flag: StringName
var _needed: int


## [param day_flag] keeps the last day, [param count_flag] how many, and [param needed] is how
## many it takes. Both flags must be in [code]data/story/registry.txt[/code].
func _init(day_flag: StringName, count_flag: StringName, needed: int) -> void:
	_day_flag = day_flag
	_count_flag = count_flag
	_needed = needed


## A kindness done on day [param today], counted from 1. Returns whether it is a new day's.
func be_kind(today: int) -> bool:
	if was_kind_on(today):
		return false
	Game.dialogue.set_flag(_day_flag, today)
	Game.dialogue.set_flag(_count_flag, count() + 1)
	return true


func was_kind_on(today: int) -> bool:
	return Game.dialogue.value(_day_flag) == today


func count() -> int:
	return Game.dialogue.value(_count_flag)


func is_won() -> bool:
	return count() >= _needed
