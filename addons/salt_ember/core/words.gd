@tool
class_name SeWords
extends RefCounted
## Short phrases more than one part of the workspace says. They live here, and
## not in an area, so that saying one doesn't compile that area.


## "1 problem", "2 problems".
static func count(number: int, word: String) -> String:
	return "%d %s%s" % [number, word, "" if number == 1 else "s"]


## [param seconds] ago in words.
static func ago(seconds: float) -> String:
	if seconds < 60.0:
		return "just now"
	if seconds < 3600.0:
		return "%d min ago" % floori(seconds / 60.0)
	if seconds < 86400.0:
		return "%d h ago" % floori(seconds / 3600.0)
	return "%s ago" % count(floori(seconds / 86400.0), "day")


## The one line that says how the story check stands, as of [param now].
static func problem_summary(problems: SeProblems, now: float) -> String:
	if problems.is_checking():
		return "Checking the story…"
	if problems.state == SeProblems.State.NEVER:
		return "Not checked yet."
	if problems.state == SeProblems.State.FAILED:
		return "The story couldn't be checked."
	var errors: int = problems.error_count()
	var when: String = ago(now - problems.checked_at)
	if errors == 0:
		return "✓ Nothing leads nowhere · checked %s" % when
	return "%s · checked %s" % [count(errors, "problem"), when]
