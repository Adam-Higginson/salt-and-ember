class_name DialogueState
extends RefCounted
## What conversations remember and can ask about. [b]Flags[/b] are whole
## numbers that scripts set and that are saved with the voyage (0 means "not
## set"). [b]Facts[/b] are things the game knows right now (is it night?),
## which scripts can read but not change.
##
## The game's is [code]Game.dialogue[/code]. Tests make their own.

## Emitted when a flag changes.
signal flag_changed(flag: StringName, value: int)
## Emitted when every flag was replaced at once, by [method reset] or
## [method restore], which emit no [signal flag_changed] of their own. The
## quests (#327) bring themselves into line with the new flags, quietly.
signal restored
## Emitted by [method reset] only, after [signal restored]: the story starts
## over (a beat, a new game), as against a saved one coming back.
signal cleared

## Flags that have been renamed, by their old name, so a voyage saved before
## the rename keeps its progress (see [method restore]). Every new name must be
## in the story registry (data/story/registry.txt).
const RENAMED: Dictionary[StringName, StringName] = {
	&"arriving": &"cove_arriving",
	&"at_cove": &"cove_arrived",
	&"asked_follow": &"ship_asked_follow",
	&"asked_fresh_water": &"ship_asked_fresh_water",
	&"asked_heading": &"ship_asked_heading",
	&"captain_asleep": &"ship_captain_asleep",
	&"captain_stirred": &"ship_captain_stirred",
	&"deck_talk": &"ship_deck_talk",
	&"met_heron": &"ship_met_heron",
	&"news_fish": &"ship_news_fish",
	&"overheard_new_cook": &"ship_overheard_new_cook",
	&"said_a_cook": &"ship_said_a_cook",
	&"stove_lit": &"ship_stove_lit",
	&"warmed_lantern": &"ship_warmed_lantern",
	&"lantern_low": &"ship_lantern_low",
	&"fetched_water": &"ship_fetched_water",
	&"cooked_remedy": &"ship_cooked_remedy",
	&"read_fire_spirits": &"ship_read_fire_spirits",
	&"served_plain_soup": &"ship_served_plain_soup",
	&"supper_plain_soup": &"ship_supper_plain_soup",
	&"first_quest_begun": &"ship_first_quest_begun",
	&"opened_galley_chest": &"ship_opened_galley_chest",
	&"opened_beach_chest": &"cove_opened_beach_chest",
}

var _flags: Dictionary[StringName, int] = {}
## Each fact's name, and a function taking nothing and returning an int.
var _facts: Dictionary[StringName, Callable] = {}


func _init() -> void:
	# A flag-derived fact must also exist in rehearsals without a running scene.
	set_fact(&"home_waiting_for_song", _waiting_for_song)
	set_fact(&"home_work_done", _work_done)


## The value of [param name]: a fact if there is one, otherwise the flag, or
## 0 if it's never been set.
func value(name: StringName) -> int:
	if _facts.has(name):
		var fact: Callable = _facts[name]
		if fact.is_valid():
			var answer: int = fact.call()
			return answer
		return 0
	return _flag(name)


## Whether [param name] is anything other than 0.
func is_set(name: StringName) -> bool:
	return value(name) != 0


## Sets flag [param name] to [param amount]. Facts can't be set.
func set_flag(name: StringName, amount: int = 1) -> void:
	if _facts.has(name):
		push_error("DialogueState: '%s' is a fact, and can't be set" % name)
		return
	if _flag(name) == amount:
		return
	if amount == 0:
		_flags.erase(name)
	else:
		_flags[name] = amount
	flag_changed.emit(name, amount)


## Adds [param amount] to flag [param name].
func add(name: StringName, amount: int = 1) -> void:
	set_flag(name, _flag(name) + amount)


## Puts flag [param name] back to 0.
func clear(name: StringName) -> void:
	set_flag(name, 0)


## Gives scripts something to read called [param name]: [param answer] takes
## nothing and returns an int (a bool counts as 1 or 0), asked each time.
func set_fact(name: StringName, answer: Callable) -> void:
	_facts[name] = answer


## Takes fact [param name] away again.
func remove_fact(name: StringName) -> void:
	_facts.erase(name)


## Whether [param name] is a fact.
func is_fact(name: StringName) -> bool:
	return _facts.has(name)


## Forgets every flag. Facts stay.
func reset() -> void:
	_flags.clear()
	restored.emit()
	cleared.emit()


## A separate copy of the flags and facts: what's set in it, nothing else
## hears, so no quest moves and nothing in the world changes.
func copy() -> DialogueState:
	var other: DialogueState = DialogueState.new()
	other._flags = _flags.duplicate()
	for name: StringName in _facts:
		# Its own facts answer from its own flags.
		if _facts[name].get_object() != self:
			other._facts[name] = _facts[name]
	return other


## The flags as plain data, for saving.
func to_dict() -> Dictionary:
	var data: Dictionary = {}
	for name: StringName in _flags:
		data[String(name)] = _flags[name]
	return data


## Puts saved flags back, replacing the ones there now. A flag saved under
## a name that has since changed (see [constant RENAMED]) comes back under
## its new one.
func restore(data: Dictionary) -> void:
	_flags.clear()
	for key: Variant in data:
		var amount: int = int(str(data[key]).to_float())
		if amount != 0:
			var name: StringName = StringName(str(key))
			_flags[RENAMED.get(name, name)] = amount
	restored.emit()


# A flag's value, 0 if it's never been set.
func _flag(name: StringName) -> int:
	var amount: int = _flags.get(name, 0)
	return amount


# The bells on the older route; supper, on the evening that has no bells.
func _work_done() -> int:
	return int(is_set(&"home_bells") or is_set(&"home_supper_served") or is_set(&"home_bedtime"))


func _waiting_for_song() -> int:
	return int(is_set(&"home_first_watch") and not is_set(&"home_bell_song"))
