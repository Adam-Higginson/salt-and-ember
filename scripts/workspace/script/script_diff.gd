@tool
class_name ScriptDiff
extends RefCounted
## Which lines differ between your version of a conversation and the one now on
## disk, for the Script panel's Compare.

enum Kind { SAME, MINE, THEIRS, GAP }


## One line of the comparison.
class Row extends RefCounted:
	var kind: ScriptDiff.Kind
	var text: String

	func _init(row_kind: ScriptDiff.Kind = ScriptDiff.Kind.SAME, row_text: String = "") -> void:
		kind = row_kind
		text = row_text


## Every line of both, marked, in order.
static func rows(mine: String, theirs: String) -> Array[Row]:
	var a: PackedStringArray = _lines(mine)
	var b: PackedStringArray = _lines(theirs)
	# The longest run of lines they share from each pair of places on, worked out from
	# the ends. One flat table: [i * wide + j].
	var wide: int = b.size() + 1
	var longest: PackedInt32Array = PackedInt32Array()
	longest.resize((a.size() + 1) * wide)
	for i: int in range(a.size() - 1, -1, -1):
		for j: int in range(b.size() - 1, -1, -1):
			var best: int = maxi(longest[(i + 1) * wide + j], longest[i * wide + j + 1])
			if a[i] == b[j]:
				best = longest[(i + 1) * wide + j + 1] + 1
			longest[i * wide + j] = best
	var found: Array[Row] = []
	var x: int = 0
	var y: int = 0
	while x < a.size() or y < b.size():
		if x < a.size() and y < b.size() and a[x] == b[y]:
			found.append(Row.new(Kind.SAME, a[x]))
			x += 1
			y += 1
		elif x < a.size() and (y >= b.size()
				or longest[(x + 1) * wide + y] >= longest[x * wide + y + 1]):
			found.append(Row.new(Kind.MINE, a[x]))
			x += 1
		else:
			found.append(Row.new(Kind.THEIRS, b[y]))
			y += 1
	return found


## Only the differences, with [param context] lines around each and a
## [constant Kind.GAP] where lines are left out.
static func changes(mine: String, theirs: String, context: int = 1) -> Array[Row]:
	var all: Array[Row] = rows(mine, theirs)
	var keep: Array[bool] = []
	keep.resize(all.size())
	keep.fill(false)
	for index: int in all.size():
		if all[index].kind != Kind.SAME:
			for near: int in range(maxi(index - context, 0), mini(index + context + 1, all.size())):
				keep[near] = true
	var found: Array[Row] = []
	var skipped: bool = false
	for index: int in all.size():
		if keep[index]:
			if skipped:
				found.append(Row.new(Kind.GAP, ""))
				skipped = false
			found.append(all[index])
		else:
			skipped = true
	return found


# Without endings, so a change of line ending alone doesn't fill the view.
static func _lines(text: String) -> PackedStringArray:
	var found: PackedStringArray = text.replace("\r\n", "\n").split("\n")
	if not found.is_empty() and found[-1].is_empty():
		found.remove_at(found.size() - 1)
	return found
