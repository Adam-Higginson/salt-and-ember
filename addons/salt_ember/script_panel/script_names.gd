@tool
class_name SeScriptNames
extends RefCounted
## What to call the shots, marks, people and the rest that a conversation names,
## in the words of the location it plays in. One is made for each redraw.

var location: String

var _services: SeServices
var _tables: Dictionary[StringName, Dictionary] = {}


func _init(services: SeServices, at: String = "") -> void:
	_services = services
	location = at


## The title for [param id] of [param kind] (see [ScriptCue]'s kinds). Matches
## what [method ScriptCue.label] asks for.
func name_of(kind: StringName, id: String) -> String:
	if kind == ScriptCue.PERSON:
		return SeCatalogStory.of(_services.catalog).person_name(StringName(id))
	var table: Dictionary = _table(kind)
	if table.has(id):
		return str(table[id])
	return ScriptCue.plain_name(kind, id)


## Why [param line] names something that isn't there, in words, or "".
func problem_with(line: DlgLine) -> String:
	if line.kind != DlgLine.Kind.CUE or line.args.is_empty():
		return ""
	var first: String = line.args[0]
	var second: String = line.args[1] if line.args.size() > 1 else ""
	match line.verb:
		&"shot":
			return "" if first == "free" else _missing(ScriptCue.SHOT, first, "shot")
		&"play", &"start", &"queue":
			return _missing(ScriptCue.CLIP, first, "move")
		&"walk", &"send", &"go", &"place":
			return "" if second.is_empty() or second == "home" \
					else _missing(ScriptCue.MARK, second, "mark")
		&"sound":
			return _missing(ScriptCue.NOISE, first, "sound")
	return ""


# Only says so when there is a list to check against.
func _missing(kind: StringName, id: String, what: String) -> String:
	var table: Dictionary = _table(kind)
	if table.is_empty() or table.has(id):
		return ""
	var where: String = SeCatalogPlaces.of(_services.catalog).name_of(location)
	if where.is_empty():
		return "There's no %s called %s." % [what, ScriptCue.plain_name(kind, id)]
	return "%s has no %s called %s." % [where, what, ScriptCue.plain_name(kind, id)]


func _table(kind: StringName) -> Dictionary:
	if _tables.has(kind):
		return _tables[kind]
	var table: Dictionary = {}
	var direct: SeCatalogDirect = SeCatalogDirect.of(_services.catalog)
	var script: SeCatalogScript = SeCatalogScript.of(_services.catalog)
	match kind:
		ScriptCue.SHOT:
			if not location.is_empty():
				for thing: WorkspaceThing in direct.shots(location):
					table[thing.id] = thing.title
		ScriptCue.MARK:
			if not location.is_empty():
				for thing: WorkspaceThing in direct.marks(location):
					table[thing.id] = thing.title
		ScriptCue.CLIP:
			if not location.is_empty():
				for move: SeCatalogDirect.Move in direct.moves(location):
					table[String(move.id)] = move.title
		ScriptCue.NOISE:
			for option: SeCatalogScript.Option in script.sounds(location):
				table[String(option.id)] = option.title
		ScriptCue.TRACK:
			for option: SeCatalogScript.Option in script.music():
				table[String(option.id)] = option.title
	_tables[kind] = table
	return table
