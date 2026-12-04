@tool
class_name WorkspaceDialogueIndex
extends RefCounted
## The few facts about a [code].dlg[/code] file the editor workspace lists,
## read straight from its text. The editor can't run the game's own reader
## (its static patterns aren't set up outside the game). The full line model
## is [code]scripts/workspace/dlg/[/code].


## The names of the sections in [param text], in order, once each.
static func section_names(text: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for raw: String in text.split("\n"):
		var line: String = raw.strip_edges()
		if not line.begins_with("~"):
			continue
		# The name is the rest of the line, as the game's reader takes it.
		var section: String = line.substr(1).strip_edges()
		if not section.is_empty() and not names.has(section):
			names.append(section)
	return names
