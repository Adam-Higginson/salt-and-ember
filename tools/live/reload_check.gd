extends RefCounted
## What swapping a changed script into a running game won't do (#602). Function
## bodies, constants, new functions and base classes take effect at once; what
## only runs when an object is made does not reach objects already made, and the
## game says nothing about it.

## The functions that run once, as an object is made or joins the tree.
const ONCE: PackedStringArray = ["func _init(", "func _ready(", "func _enter_tree("]

static var _declares: RegEx = RegEx.create_from_string(
		"^(@\\w+(\\(.*\\))?\\s+)*(static\\s+)?var\\s")


## What of the change from [param before] to [param after] objects already made
## will miss, in words; nothing if they miss none of it.
static func missed(before: String, after: String) -> PackedStringArray:
	var was: Array[PackedStringArray] = _sorted(before)
	var now: Array[PackedStringArray] = _sorted(after)
	var found: PackedStringArray = PackedStringArray()
	# A variable taken away is no loss: only one that is new or starts otherwise.
	for declaration: String in now[0]:
		if not was[0].has(declaration):
			found.append("a variable is new, or starts differently: %s"
					% declaration.get_slice("\n", 0))
	for body: String in now[1]:
		if not was[1].has(body):
			found.append("%s has changed, and has already run"
					% body.get_slice("(", 0).trim_prefix("func "))
	return found


# The script's variable declarations, and the functions that run once, each with
# its whole text, without comments and blank lines.
static func _sorted(source: String) -> Array[PackedStringArray]:
	var blocks: PackedStringArray = PackedStringArray()
	for line: String in source.replace("\r", "").split("\n"):
		var bare: String = line.strip_edges()
		if bare.is_empty() or bare.begins_with("#"):
			continue
		var carries_on: bool = line.begins_with("\t") or line.begins_with(" ") \
				or bare[0] in ")]}"
		if carries_on and not blocks.is_empty():
			blocks[-1] += "\n" + line
		else:
			blocks.append(line)
	var variables: PackedStringArray = PackedStringArray()
	var once: PackedStringArray = PackedStringArray()
	for block: String in blocks:
		if _declares.search(block) != null:
			variables.append(block)
		for start: String in ONCE:
			if block.begins_with(start):
				once.append(block)
	return [variables, once]
