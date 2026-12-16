class_name TraceCompare
extends RefCounted
## Finds where two [StateTrace] files part company (#599): the first tick whose
## line differs, and what differs in it.

## How many differences are listed for that tick.
const SHOWN: int = 20


## Compares the traces at [param first] and [param second]. The result has
## "same" (bool), "ticks" (how many matched), "report" (text to print) and
## "tick", the first one that differs (-1 if none does). Only the ticks decide:
## headers that differ (another seed, other input) are noted in the report.
static func compare(first: String, second: String) -> Dictionary:
	var a: FileAccess = FileAccess.open(first, FileAccess.READ)
	var b: FileAccess = FileAccess.open(second, FileAccess.READ)
	if a == null or b == null:
		return {"same": false, "ticks": 0, "tick": -1,
				"report": "Can't read %s" % (first if a == null else second)}
	var note: String = _header_note(a.get_line(), b.get_line())
	var ticks: int = 0
	while not a.eof_reached() or not b.eof_reached():
		var left: String = a.get_line()
		var right: String = b.get_line()
		if left != right:
			return {"same": false, "ticks": ticks, "tick": ticks,
					"report": note + _report(ticks, left, right)}
		if not left.is_empty():
			ticks += 1
	if ticks == 0:
		return {"same": false, "ticks": 0, "tick": -1, "report": note + "No ticks to compare."}
	return {"same": true, "ticks": ticks, "tick": -1,
			"report": note + "Same on all %d ticks." % ticks}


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
static func _header_note(left: String, right: String) -> String:
	if left == right:
		return ""
	return "The headers differ: %s\n" % ", ".join(
			differences(JSON.parse_string(left), JSON.parse_string(right)))


static func _report(tick: int, left: String, right: String) -> String:
	var heading: String = "First differ at tick %d." % tick
	if left.is_empty() or right.is_empty():
		return "%s The %s run stops there." % [heading, "first" if left.is_empty() else "second"]
	var found: PackedStringArray = differences(JSON.parse_string(left), JSON.parse_string(right))
	var lines: PackedStringArray = PackedStringArray(["%s %d difference(s):" % [heading, found.size()]])
	for i: int in mini(found.size(), SHOWN):
		lines.append("  " + found[i])
	if found.size() > SHOWN:
		lines.append("  ... and %d more" % (found.size() - SHOWN))
	return "\n".join(lines)
