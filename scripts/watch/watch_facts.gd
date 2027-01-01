class_name WatchFacts
extends RefCounted
## What the garrison's dialogue can ask about the watch: who has it, how late a relief is, what
## time it is. The voyage answers from its clock and the campaign from the story, so one
## conversation serves both.

## Each fact, and what it is when nobody has said. All are in the story registry.
const NAMES: Dictionary[StringName, int] = {
	&"sarr_on_watch": 0, &"tully_on_watch": 0, &"wilf_on_watch": 0,
	&"watch_hour": 18, &"watch_late": 0, &"watch_days": 0, &"watch_evening": 0,
}


## Starts answering. [param answers] has a function for each fact it knows; the rest are as in
## [constant NAMES].
static func answer(answers: Dictionary[StringName, Callable]) -> void:
	for name: StringName in NAMES:
		var plain: int = NAMES[name]
		var told: Callable = answers.get(name, func() -> int: return plain)
		Game.dialogue.set_fact(name, told)
