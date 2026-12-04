@tool
class_name DialogueCondition
extends RefCounted
## Reads the conditions written after a [code]?[/code] in a dialogue script,
## and answers them from a [DialogueState].
##
## A condition is one or more checks joined by [code]and[/code]. A check is
## [code]name[/code] (set, not 0), [code]not name[/code], or a comparison
## with a whole number: [code]visits >= 2[/code], [code]day == 1[/code].

const COMPARISONS: PackedStringArray = ["==", "!=", "<=", ">=", "<", ">"]


## Whether [param condition] holds for [param state]. An empty condition
## always holds; one that can't be read never does.
static func holds(condition: String, state: DialogueState) -> bool:
	for check: String in _checks(condition):
		var words: PackedStringArray = check.split(" ", false)
		if not _is_well_formed(words):
			return false
		if not _check_holds(words, state):
			return false
	return true


## What's wrong with [param condition] as written, or "" if it reads fine.
static func error_in(condition: String) -> String:
	if condition.strip_edges().is_empty():
		return "a ? needs a condition after it"
	for check: String in _checks(condition):
		var words: PackedStringArray = check.split(" ", false)
		if not _is_well_formed(words):
			return "can't read the condition '%s'" % check.strip_edges()
	return ""


## The checks of [param condition], the parts between each [code]and[/code],
## as written (see [WorkspaceCondition]). An empty condition has none.
static func checks_of(condition: String) -> PackedStringArray:
	if condition.strip_edges().is_empty():
		return PackedStringArray()
	return _checks(condition)


## The flag and fact names [param condition] asks about, in order (see
## [StoryCheck]). A condition that can't be read gives none.
static func names_in(condition: String) -> Array[StringName]:
	var found: Array[StringName] = []
	for check: String in _checks(condition):
		var words: PackedStringArray = check.split(" ", false)
		if not _is_well_formed(words):
			continue
		found.append(StringName(words[1] if words.size() == 2 else words[0]))
	return found


## Changes the flags in [param state] so that [param condition] holds, for a
## debug jump or a test: sets what [code]name[/code] needs, clears what
## [code]not name[/code] needs, picks a number that passes a comparison.
## Returns false if it can't (the condition can't be read, or it asks about a
## fact, which can't be set). An empty condition needs nothing.
static func satisfy(condition: String, state: DialogueState) -> bool:
	return _force(condition, state, true)


## Changes the flags so that [param condition] does not hold, by breaking its
## first check (an empty condition always holds, so it can't be broken).
## Returns false if it can't.
static func unsatisfy(condition: String, state: DialogueState) -> bool:
	return _force(condition, state, false)


static func _force(condition: String, state: DialogueState, want_true: bool) -> bool:
	if condition.strip_edges().is_empty():
		return want_true
	for check: String in _checks(condition):
		var words: PackedStringArray = check.split(" ", false)
		if not _is_well_formed(words):
			return false
		if not want_true and _check_holds(words, state):
			return _set_check(words, state, false)
		if want_true and not _check_holds(words, state):
			if not _set_check(words, state, true):
				return false
	return want_true or not holds(condition, state)


# Sets the flag a check is about so that the check comes out [param passes].
static func _set_check(words: PackedStringArray, state: DialogueState, passes: bool) -> bool:
	var name: StringName = StringName(words[1] if words.size() == 2 else words[0])
	if state.is_fact(name):
		return false
	if words.size() == 1:
		state.set_flag(name, 1 if passes else 0)
	elif words.size() == 2:
		state.set_flag(name, 0 if passes else 1)
	else:
		var want: int = words[2].to_int()
		var pass_by: Dictionary = {"==": want, "!=": want + 1, "<=": want, ">=": want,
				"<": want - 1, ">": want + 1}
		var fail_by: Dictionary = {"==": want + 1, "!=": want, "<=": want + 1,
				">=": want - 1, "<": want, ">": want}
		var table: Dictionary = pass_by if passes else fail_by
		var amount: int = table[words[1]]
		state.set_flag(name, amount)
	return true


# The checks of a condition: the parts between each "and".
static func _checks(condition: String) -> PackedStringArray:
	var padded: String = " %s " % condition.strip_edges()
	var checks: PackedStringArray = PackedStringArray()
	for part: String in padded.split(" and "):
		if not part.strip_edges().is_empty() or padded.contains(" and "):
			checks.append(part.strip_edges())
	return checks


static func _is_well_formed(words: PackedStringArray) -> bool:
	match words.size():
		1:
			return _is_name(words[0])
		2:
			return words[0] == "not" and _is_name(words[1])
		3:
			return _is_name(words[0]) and COMPARISONS.has(words[1]) and words[2].is_valid_int()
	return false


static func _check_holds(words: PackedStringArray, state: DialogueState) -> bool:
	if words.size() == 1:
		return state.is_set(StringName(words[0]))
	if words.size() == 2:
		return not state.is_set(StringName(words[1]))
	var have: int = state.value(StringName(words[0]))
	var want: int = words[2].to_int()
	match words[1]:
		"==":
			return have == want
		"!=":
			return have != want
		"<=":
			return have <= want
		">=":
			return have >= want
		"<":
			return have < want
		">":
			return have > want
	return false


# Names are lower-case words, digits, underscores and dots: talked.heron.
static func _is_name(word: String) -> bool:
	if word.is_empty() or word == "not" or word == "and" or word == "else":
		return false
	for letter: String in word:
		if not (letter >= "a" and letter <= "z") and not letter.is_valid_int() \
				and letter != "_" and letter != ".":
			return false
	return not word[0].is_valid_int()
