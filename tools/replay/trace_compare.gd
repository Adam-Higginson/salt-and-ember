class_name TraceCompare
extends RefCounted
## Finds where two [StateTrace] files part company (#599): the first tick whose
## line differs, and what differs in it.

## How many differences are listed for that tick.
const SHOWN: int = 20


## Compares the traces at [param first] and [param second]. The result has
## "comparable" (bool), "same" (bool, never true unless comparable), "ticks"
## (how many matched), "tick" (the first one that differs, -1 if none does) and
## "report" (text to print).
##
## Two traces can't be compared if they weren't told the same (scene, beat,
## input or seed), or if either watched nothing: matching lines would then say
## nothing about whether the game plays the same twice.
static func compare(first: String, second: String) -> Dictionary:
	var a: FileAccess = FileAccess.open(first, FileAccess.READ)
	var b: FileAccess = FileAccess.open(second, FileAccess.READ)
	if a == null or b == null:
		return _result("Can't read %s" % (first if a == null else second), 0, -1, "")
	var headers: String = _header_difference(a.get_line(), b.get_line())
	var ticks: int = 0
	var tick: int = -1
	var found: String = ""
	var first_watched: bool = false
	var second_watched: bool = false
	while not a.eof_reached() or not b.eof_reached():
		var left: String = a.get_line()
		var right: String = b.get_line()
		first_watched = first_watched or _watched_something(left)
		second_watched = second_watched or _watched_something(right)
		if tick >= 0:
			continue
		if left != right:
			tick = ticks
			found = _report(ticks, left, right)
		elif not left.is_empty():
			ticks += 1
	var refusal: String = ""
	if ticks == 0 and tick < 0:
		refusal = "No ticks to compare."
	elif not first_watched or not second_watched:
		refusal = "Nothing was watched in the %s run: no nodes on any tick." % (
				"first" if not first_watched else "second")
	elif not headers.is_empty():
		refusal = "The two weren't told the same: %s" % headers
	if not refusal.is_empty():
		refusal = "Not comparable. %s" % refusal
		return _result(refusal if found.is_empty() else "%s\n%s" % [refusal, found],
				ticks, tick, "")
	if tick >= 0:
		return _result(found, ticks, tick, "differ")
	return _result("Same on all %d ticks." % ticks, ticks, -1, "same")


## Every place [param a] and [param b] differ, as "where: one | other".
static func differences(a: Variant, b: Variant, where: String = "") -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if a is Dictionary and b is Dictionary:
		var left: Dictionary = a
		var right: Dictionary = b
		var keys: Array = left.keys()
		for key: Variant in right.keys():
			if not left.has(key):
				keys.append(key)
		for key: Variant in keys:
			var inner: String = str(key) if where.is_empty() else "%s.%s" % [where, key]
			if not left.has(key):
				found.append("%s: only in the second" % inner)
			elif not right.has(key):
				found.append("%s: only in the first" % inner)
			else:
				found.append_array(differences(left[key], right[key], inner))
	elif typeof(a) != typeof(b) or a != b:
		found.append("%s: %s | %s" % [where, a, b])
	return found


# What the two runs were told differently, if anything.
static func _header_difference(left: String, right: String) -> String:
	if left == right:
		return ""
	return ", ".join(differences(JSON.parse_string(left), JSON.parse_string(right)))


static func _watched_something(line: String) -> bool:
	return not line.is_empty() and not line.contains("\"nodes\":{}")


# [param verdict] is "same", "differ", or empty where there can't be one.
static func _result(report: String, ticks: int, tick: int, verdict: String) -> Dictionary:
	return {"comparable": not verdict.is_empty(), "same": verdict == "same",
			"ticks": ticks, "tick": tick, "report": report}


static func _report(tick: int, left: String, right: String) -> String:
	var heading: String = "First differ at tick %d." % tick
	if left.is_empty() or right.is_empty():
		return "%s The %s run stops there." % [heading, "first" if left.is_empty() else "second"]
	var found: PackedStringArray = differences(JSON.parse_string(left), JSON.parse_string(right))
	var lines: PackedStringArray = PackedStringArray()
	lines.append("%s %d difference(s):" % [heading, found.size()])
	for i: int in mini(found.size(), SHOWN):
		lines.append("  " + found[i])
	if found.size() > SHOWN:
		lines.append("  ... and %d more" % (found.size() - SHOWN))
	return "\n".join(lines)
