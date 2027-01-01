class_name WatchFacts
extends RefCounted
## What the garrison's dialogue can ask about the watch: who has it, how late a relief is, what
## time it is. The voyage answers from its clock and the campaign from the story, so one
## conversation serves both.

## Each fact, and what it is when nobody has said. All are in the story registry.
const NAMES: Dictionary[StringName, int] = {
	&"sarr_on_watch": 0, &"tully_on_watch": 0, &"wilf_on_watch": 0,
	&"sarr_has_more": 1, &"tully_has_more": 1, &"wilf_has_more": 1, &"watch_odd": 0,
	&"watch_hour": 18, &"watch_late": 0, &"watch_days": 0, &"watch_evening": 0,
}

## What each of them lets out a little at a time, in order: the sections of their conversation that
## tell it, one a day at most.
const TOLD: Dictionary[StringName, Array] = {
	&"sarr": [&"letters_1", &"letters_2", &"letters_3"],
	&"tully": [&"seal_1", &"seal_2", &"seal_3"],
	&"wilf": [&"home_1", &"home_2", &"home_3"],
}


## Who has just let something out, if [param flag] says somebody has, or nothing.
static func who_told(flag: StringName) -> StringName:
	for id: StringName in TOLD:
		for section: StringName in TOLD[id]:
			if flag == StringName("talked.%s.%s" % [id, section]):
				return id
	return &""


## How much [param id] has let out so far.
static func how_much(id: StringName) -> int:
	var count: int = 0
	for section: StringName in TOLD[id]:
		count += int(Game.dialogue.is_set(StringName("talked.%s.%s" % [id, section])))
	return count


## Starts answering. [param answers] has a function for each fact it knows; the rest are as in
## [constant NAMES].
static func answer(answers: Dictionary[StringName, Callable]) -> void:
	for name: StringName in NAMES:
		var plain: int = NAMES[name]
		var told: Callable = answers.get(name, func() -> int: return plain)
		Game.dialogue.set_fact(name, told)
