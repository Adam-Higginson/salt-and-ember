class_name DebugCommands
extends RefCounted
## The console's commands (#325), with no screen of their own so tests can
## run them: [method execute] takes a typed line and returns what to show.
##
##   flag                       lists the flags that are set
##   flag set <name> [n]        sets a flag (to 1, or n)
##   flag clear <name>          clears it
##   goto <mark>                puts the player at a mark (or any named node)
##   run <file[.section]>       plays a cutscene from data/dialogue
##   beat [preset]              starts at a beat; without a name, lists them
##   quest                      lists the quests and where each is up to
##   quest set <quest> <stage>  jumps a quest to a stage (running nothing)
##   crafts                     lists each craft's level and XP (#743)
##   crafts give <craft> <source> [quality]
##                              pays a craft for a piece of its work, as doing
##                              it well (quality 1, the default) to poorly (0)
##                              would, so the HUD's pop-up and ribbon show
##   help                       lists these
##
## Flag names are checked against [StoryRegistry], so a misspelt one is
## refused (with a guess) rather than quietly doing nothing.

## What [code]help[/code] says.
const HELP: PackedStringArray = [
	"flag                    list the flags that are set",
	"flag set <name> [n]     set a flag",
	"flag clear <name>       clear a flag",
	"goto <mark>             stand at a mark",
	"run <file[.section]>    play a cutscene",
	"beat [preset]           start at a beat (no name: list them)",
	"quest                   list the quests and where each is",
	"quest set <quest> <stage>  jump a quest to a stage (no rewards)",
	"look <who> [as]         try another look on somebody (look nell nell_otter; no name: their own)",
	"crafts                  list each craft's level and XP",
	"crafts give <craft> <source> [quality]  pay a craft for its work",
]

## Whether the last command did what it said. False means its answer is an
## error.
var ok: bool = true
## Called with a [BeatPreset] to start it. The debug hub sets this; it
## changes scenes, so tests give it a recorder instead.
var beat_starter: Callable = Callable()
## What couldn't be done while a beat was being set up (see [BeatStarter]), for
## a tool that has to stop rather than record the wrong moment.
var beat_failures: PackedStringArray = PackedStringArray()
## The crafts [code]crafts[/code] reads and pays: the game's own unless a test
## gives others.
var crafts: Crafts = null

var _tree: SceneTree = null
var _state: DialogueState = null
var _registry: StoryRegistry = null
var _quests: QuestBook = null


func _init(tree: SceneTree, state: DialogueState, registry: StoryRegistry,
		quests: QuestBook = null) -> void:
	_tree = tree
	_state = state
	_registry = registry
	_quests = quests


## Runs one typed line and returns the answer to show.
func execute(line: String) -> String:
	ok = true
	var words: PackedStringArray = line.strip_edges().split(" ", false)
	if words.is_empty():
		return ""
	var rest: PackedStringArray = words.slice(1)
	match words[0].to_lower():
		"help":
			return "\n".join(HELP)
		"flag":
			return _flag(rest)
		"goto":
			return goto_mark(rest[0] if not rest.is_empty() else "")
		"run":
			return run_cutscene(rest[0] if not rest.is_empty() else "")
		"beat":
			return _beat(rest)
		"quest":
			return _quest(rest)
		"crafts":
			return _crafts(rest)
		"look":
			return _look(rest)
	return _fail("Unknown command '%s'. Try help." % words[0])


## Puts the player at the mark called [param mark_name]. Marks are the
## markers in the group "marks"; any other node of that name will do too.
func goto_mark(mark_name: String) -> String:
	ok = true
	if mark_name.is_empty():
		return _fail("goto what? Give a mark's name.")
	var spot: Node3D = _find_spot(mark_name)
	if spot == null:
		return _fail("There's no mark called '%s' in this scene." % mark_name)
	var player: Player3D = _tree.get_first_node_in_group(Player3D.GROUP) as Player3D
	if player == null or not player.visible:
		return _fail("There's no player on foot in this scene to move.")
	Island.stand_at(player, spot)
	return "Went to %s." % mark_name


## Plays the cutscene [param target], "file" or "file.section".
func run_cutscene(target: String) -> String:
	ok = true
	if target.is_empty():
		return _fail("run what? Give a file, or file.section.")
	var parts: PackedStringArray = target.split(".", false, 1)
	if parts.is_empty():
		return _fail("run what? Give a file, or file.section.")
	var file: StringName = StringName(parts[0])
	var section: StringName = StringName(parts[1]) if parts.size() > 1 else DialogueTree.START
	var script: DialogueTree = DialogueLibrary.find(file)
	if script == null:
		return _fail("There's no cutscene called '%s' (data/dialogue/%s.dlg)." % [file, file])
	if not script.has_section(section):
		return _fail("'%s' has no section '%s'." % [file, section])
	var conversation: Conversation = _tree.get_first_node_in_group(Conversation.GROUP) \
			as Conversation
	var player: Player3D = _tree.get_first_node_in_group(Player3D.GROUP) as Player3D
	if conversation == null:
		return _fail("This scene has no Conversation to play it in.")
	if not conversation.play_tree(script, player, section):
		return _fail("Couldn't start it: something is already playing.")
	return "Running %s." % target


func _flag(rest: PackedStringArray) -> String:
	if rest.is_empty():
		return _list_flags()
	if rest.size() < 2:
		return _fail("flag %s what? Give a flag's name." % rest[0])
	var flag: StringName = StringName(rest[1])
	var verb: String = rest[0].to_lower()
	if verb != "set" and verb != "clear":
		return _fail("flag set <name> or flag clear <name>.")
	var problem: String = _registry.flag_problem(flag)
	if not problem.is_empty():
		return _fail(problem)
	if verb == "clear":
		_state.clear(flag)
		return "%s cleared" % flag
	var amount: int = rest[2].to_int() if rest.size() > 2 else 1
	_state.set_flag(flag, amount)
	return "%s = %d" % [flag, _state.value(flag)]


func _quest(rest: PackedStringArray) -> String:
	if _quests == null:
		return _fail("There are no quests here.")
	if rest.is_empty():
		var lines: PackedStringArray = PackedStringArray()
		for each: Quest in _quests.all():
			lines.append(_quests.status(each.id))
		return "
".join(lines) if not lines.is_empty() else "No quests in data/quests yet."
	if rest[0].to_lower() != "set" or rest.size() < 3:
		return _fail("quest, or quest set <quest> <stage>.")
	return set_quest_stage(StringName(rest[1]), StringName(rest[2]))


## Jumps quest [param quest] to [param stage] (no actions run), as
## [code]quest set[/code] does. Returns where it now is, or what went wrong.
func set_quest_stage(quest: StringName, stage: StringName) -> String:
	ok = true
	if _quests == null:
		return _fail("There are no quests here.")
	var why: String = _quests.set_stage(quest, stage)
	if not why.is_empty():
		return _fail(why)
	return _quests.status(quest)


func _crafts(rest: PackedStringArray) -> String:
	var known: Crafts = crafts if crafts != null else Game.crafts
	if rest.is_empty():
		var lines: PackedStringArray = PackedStringArray()
		for id: StringName in known.ids():
			lines.append("%s: level %d, %d XP" % [id, known.level(id), known.xp(id)])
		return "\n".join(lines)
	if rest[0].to_lower() != "give" or rest.size() < 3:
		return _fail("crafts, or crafts give <craft> <source> [quality].")
	var craft: Craft = known.craft(StringName(rest[1]))
	if craft == null:
		return _fail("No craft called '%s'. Try crafts." % rest[1])
	var source: StringName = StringName(rest[2])
	if not craft.sources.has(source):
		var names: PackedStringArray = PackedStringArray()
		for each: StringName in craft.sources:
			names.append(String(each))
		return _fail("%s pays for %s." % [craft.display_name, ", ".join(names)])
	var quality: float = rest[3].to_float() if rest.size() > 3 else 1.0
	var player: Node3D = _tree.get_first_node_in_group(Player3D.GROUP) as Node3D
	var where: Vector3 = player.global_position + Vector3.UP * 1.6 if player != null \
			else Crafts.NOWHERE
	var paid: int = known.grant(craft.id, source, quality, where)
	return "%s +%d: level %d, %d XP" % [craft.display_name, paid, known.level(craft.id),
			known.xp(craft.id)]


# Somebody dressed as another cast file wherever they next appear, to compare the two.
func _look(rest: PackedStringArray) -> String:
	const CAST: String = "res://data/characters/cast/%s.tres"
	if rest.is_empty() or not ResourceLoader.exists(CAST % rest[0]):
		return _fail("look <who> [as], by their cast files' names.")
	var own: String = CAST % rest[0]
	if rest.size() < 2:
		CharacterModel.tried_looks.erase(own)
		return "%s looks like themself again, once the scene is next loaded." % rest[0]
	if not ResourceLoader.exists(CAST % rest[1]):
		return _fail("No cast file called '%s'." % rest[1])
	CharacterModel.tried_looks[own] = load(CAST % rest[1]) as CharacterParts
	return "%s will look like %s, once the scene is next loaded (beat)." % [rest[0], rest[1]]


func _list_flags() -> String:
	var shown: Dictionary = _state.to_dict()
	if shown.is_empty():
		return "No flags are set."
	var names: Array = shown.keys()
	names.sort()
	var lines: PackedStringArray = PackedStringArray()
	for flag_name: String in names:
		lines.append("%s = %s" % [flag_name, shown[flag_name]])
	return "\n".join(lines)


func _beat(rest: PackedStringArray) -> String:
	if rest.is_empty():
		var lines: PackedStringArray = PackedStringArray()
		for each: BeatPreset in BeatLibrary.all():
			lines.append("%s: %s" % [each.id(), each.title])
		return "\n".join(lines) if not lines.is_empty() else "No beats in data/beats yet."
	var preset: BeatPreset = BeatLibrary.find(StringName(rest[0]))
	if preset == null:
		return _fail("There's no beat called '%s'. Type beat to list them." % rest[0])
	var problems: PackedStringArray = preset.problems(_registry)
	if not problems.is_empty():
		return _fail("Beat '%s' has a problem: %s" % [rest[0], problems[0]])
	if not beat_starter.is_valid():
		return _fail("Starting a beat isn't available here.")
	beat_starter.call(preset)
	return "Starting %s." % preset.id()


func _find_spot(mark_name: String) -> Node3D:
	for node: Node in _tree.get_nodes_in_group(&"marks"):
		if node.name == mark_name and node is Node3D:
			return node as Node3D
	var scene: Node = _tree.current_scene
	if scene == null:
		return null
	return scene.find_child(mark_name, true, false) as Node3D


func _fail(message: String) -> String:
	ok = false
	return message
