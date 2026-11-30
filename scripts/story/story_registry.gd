@tool
class_name StoryRegistry
extends RefCounted
## The list of every name the story uses: its flags, the facts the game
## computes, and the sections a scene or script starts directly. It is
## [code]data/story/registry.txt[/code], plain text, one name to a line:
##
## [codeblock]
## # a comment
## prefix home            Home island. (Every flag below starts with a prefix.)
## flag home_fish         The fish for the stew has been caught.
## flag talked.*          A whole family at once: anything starting talked.
## fact night             Something the game works out; scripts read it only.
## entry intro.stove      A section (file.section) that code starts directly.
## own_mesh res://scenes/prototype/deck/upper_deck.tscn  Mesh we made ourselves.
## [/codeblock]
##
## A [code]*[/code] at the end of a flag or fact makes it a family, for names
## the game builds as it goes ([code]talked.heron[/code], [code]find_shell[/code]).
## Anything else a script, scene or dialogue file says must be listed here:
## [StoryCheck] fails on a name that isn't, which is how a misspelling is caught
## before you play.
##
## This is [code]@tool[/code] so the editor can use it: a [StoryTrigger] checks
## its names against it, and shows a yellow triangle when one isn't there.

## Where the registry lives.
const PATH: String = "res://data/story/registry.txt"
## The words that start a line, and what each one lists.
const KINDS: PackedStringArray = ["prefix", "flag", "fact", "entry", "own_mesh"]

## What each island or quest prefix is for, by prefix (without its underscore).
var prefixes: Dictionary[StringName, String] = {}
## Each flag's note, by name. Families (ending in *) are here too.
var flags: Dictionary[StringName, String] = {}
## Each fact's note, by name. Families are here too.
var facts: Dictionary[StringName, String] = {}
## Each entry section's note, by "file.section".
var entries: Dictionary[StringName, String] = {}
## Scenes whose saved meshes are our own work, by path, with why.
var own_meshes: Dictionary[String, String] = {}
## What's wrong with the file itself, with line numbers.
var errors: PackedStringArray = PackedStringArray()


## The registry in [constant PATH], read afresh (so an edit shows at once).
static func load_default() -> StoryRegistry:
	if not FileAccess.file_exists(PATH):
		var missing: StoryRegistry = StoryRegistry.new()
		missing.errors.append("there's no registry at %s" % PATH)
		return missing
	return parse(FileAccess.get_file_as_string(PATH))


## Reads [param text] as a registry.
static func parse(text: String) -> StoryRegistry:
	var registry: StoryRegistry = StoryRegistry.new()
	var number: int = 0
	for raw: String in text.split("\n"):
		number += 1
		var line: String = raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var words: PackedStringArray = line.split(" ", false, 2)
		var kind: String = words[0]
		if not KINDS.has(kind):
			registry._error(number, "'%s' isn't a kind of line. Each line starts with one of: %s"
					% [kind, ", ".join(KINDS)])
			continue
		if words.size() < 2:
			registry._error(number, "'%s' needs a name after it" % kind)
			continue
		var name: String = words[1]
		var note: String = words[2].strip_edges() if words.size() > 2 else ""
		if note.begins_with("- "):
			note = note.substr(2)
		registry._add(kind, name, note, number)
	return registry


## Whether [param name] is a flag scripts may set or read: listed, or in a
## family.
func knows_flag(name: StringName) -> bool:
	return _listed(flags, name)


## Whether [param name] is a fact the game works out.
func is_fact(name: StringName) -> bool:
	return _listed(facts, name)


## Whether [param name] is a flag or a fact: anything a condition may say.
func knows_name(name: StringName) -> bool:
	return knows_flag(name) or is_fact(name)


## Whether section [param section] of the file [param file] is listed as one
## code starts directly.
func has_entry(file: StringName, section: StringName) -> bool:
	return entries.has(StringName("%s.%s" % [file, section]))


## Every flag that isn't a family, sorted, for a list in the editor.
func flag_names() -> Array[StringName]:
	var found: Array[StringName] = []
	for name: StringName in flags:
		if not is_family(name):
			found.append(name)
	found.sort()
	return found


## Whether [param name] is a family (a name with a * on its start or end).
static func is_family(name: StringName) -> bool:
	return String(name).contains("*")


## Whether [param name] starts with one of the registered prefixes and an
## underscore, like home_fish.
func has_prefix(name: StringName) -> bool:
	for prefix: StringName in prefixes:
		if String(name).begins_with("%s_" % prefix):
			return true
	return false


# Whether [param name] is in [param names], exactly or by a family: a * on the
# end (talked.*) or the start (*_at_post).
func _listed(names: Dictionary[StringName, String], name: StringName) -> bool:
	if names.has(name):
		return true
	for listed: StringName in names:
		var text: String = String(listed)
		if text.ends_with("*") and String(name).begins_with(text.trim_suffix("*")):
			return true
		if text.begins_with("*") and String(name).ends_with(text.trim_prefix("*")):
			return true
	return false


func _add(kind: String, name: String, note: String, number: int) -> void:
	if note.is_empty() and kind != "own_mesh":
		_error(number, "'%s' needs a one-line note after the name, saying what it's for" % name)
	var key: StringName = StringName(name)
	match kind:
		"prefix":
			_put(prefixes, key, note, number)
		"flag":
			_put(flags, key, note, number)
		"fact":
			_put(facts, key, note, number)
		"entry":
			_put(entries, key, note, number)
		"own_mesh":
			if own_meshes.has(name):
				_error(number, "'%s' is listed twice" % name)
			own_meshes[name] = note


func _put(into: Dictionary[StringName, String], key: StringName, note: String,
		number: int) -> void:
	if into.has(key):
		_error(number, "'%s' is listed twice" % key)
		return
	into[key] = note


func _error(number: int, message: String) -> void:
	errors.append("line %d: %s" % [number, message])


## What's wrong with using [param name] as a flag that is set: "" if it's fine
## (or empty, which means no flag), else a sentence saying why, with the
## nearest registered name if there is one.
func flag_problem(name: StringName) -> String:
	if name == &"" or knows_flag(name):
		return ""
	if is_fact(name):
		return "'%s' is a fact the game works out, and can't be set" % name
	return unknown_name(name)


## The sentence for a [param name] that isn't registered.
func unknown_name(name: StringName) -> String:
	return "'%s' isn't in the registry (%s)%s" % [name, PATH, suggestion(name)]


## ". Did you mean 'x'?" for the registered flag or fact nearest to
## [param name], or "" if none is close.
func suggestion(name: StringName) -> String:
	var best: String = ""
	var best_score: float = 0.55
	var candidates: Array[StringName] = []
	candidates.append_array(flags.keys())
	candidates.append_array(facts.keys())
	for candidate: StringName in candidates:
		var score: float = String(name).similarity(String(candidate).trim_suffix("*"))
		if score > best_score:
			best_score = score
			best = String(candidate)
	return ". Did you mean '%s'?" % best if not best.is_empty() else ""
