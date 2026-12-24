@tool
class_name BeatPreset
extends Resource
## A named story moment to start at (#325): which scene to play, which flags
## are set, where the player stands and what starts. Make one in the editor
## (right-click in the FileSystem > New Resource > BeatPreset, save it in
## [code]data/beats[/code]), fill it in in the Inspector, and it shows up in
## the beat picker (F3) and the console's [code]beat[/code] command. Put it on
## a [StartAtBeat] node and F6 on a scene starts there.
##
## [code]@tool[/code] so the editor workspace (#350) can read one. The
## workspace must not call [method problems] (it reads dialogue files with
## scripts that don't run in the editor): the story check does that.

## How a home-waters beat opens. Other scenes ignore it.
enum HomeEntry {
	## The scene opens as it does on its own.
	NONE,
	## The title is skipped and the opening cutscene plays.
	OPENING,
	## The title and the cutscene are skipped: you're on the jetty, free to walk.
	ASHORE,
	## The title is skipped and the walk plays the New Game film, holding the view
	## to its end as a New Game does.
	NEW_GAME,
}

## What playing the moment shows you, for lists that mark each one.
enum Kind {
	## Worked out from what the moment does (see [method shown_kind]).
	AUTO,
	CUTSCENE,
	CONVERSATION,
	PLAY,
	QUEST,
}

## The heading for moments that have no [member chapter].
const NO_CHAPTER: String = "Other"

## What the picker shows.
@export var title: String = ""
## The run of moments it belongs to; moments are listed under it, chapters in
## the order of their first moment. Empty puts it under "Other".
@export var chapter: String = ""
## Where it sits in the picker: lower comes first, then by file name.
@export var order: int = 0
## Whether this is a cutscene, a conversation, play or a quest. Auto guesses.
@export var kind: Kind = Kind.AUTO
## What this beat is for, one line.
@export_multiline var note: String = ""
## The scene to play. Empty means whichever scene is running.
@export_file("*.tscn") var scene: String = ""
## The flags this beat starts with. Every other flag is cleared first, so the
## beat always starts the same way. Names must be in data/story/registry.txt.
@export var flags: Dictionary[StringName, int] = {}
## How a home-waters beat opens.
@export var home_entry: HomeEntry = HomeEntry.NONE
## The mark (or any node) the player is put at once the scene is up. Empty
## leaves them where the scene puts them.
@export var spawn: StringName = &""
## Starts the night in Nell's house (home waters only), on this beat of it:
## "window" from asleep in bed, or knock, otis, cellar, mugs, dark, hide, vale.
## "door" is later: on the way down to the knocking at Nell's.
## Brings the flags the night needs, so [member flags] can stay empty.
@export var night: StringName = &""
## A cutscene to play once the scene is up: a file in data/dialogue, or
## "file.section" to start at a section. Empty plays nothing.
@export var run: String = ""
## A quest (a file name in data/quests) this moment is about. With [member
## stage] set, starting the moment jumps the quest to that stage.
@export var quest: StringName = &""
## The quest stage the moment starts at. Needs [member quest].
@export var stage: StringName = &""


## The id the console and the picker use: the file's name without its ending,
## or the title (lower case, underscores) for one not saved yet.
func id() -> StringName:
	if resource_path != "":
		return StringName(resource_path.get_file().get_basename())
	return StringName(title.to_lower().replace(" ", "_"))


## [member chapter], or [constant NO_CHAPTER] if it has none.
func chapter_label() -> String:
	return chapter if not chapter.is_empty() else NO_CHAPTER


## [member kind], or if that is [code]AUTO[/code] a guess: a quest, a cutscene
## (it runs one, or opens home waters on one) or else play.
func shown_kind() -> Kind:
	if kind != Kind.AUTO:
		return kind
	if quest != &"":
		return Kind.QUEST
	if not run.is_empty() or home_entry in [HomeEntry.OPENING, HomeEntry.NEW_GAME]:
		return Kind.CUTSCENE
	return Kind.PLAY


## Everything wrong with this preset, one sentence each: a flag that isn't
## in [param registry], a flag that is a fact, a scene or cutscene file that
## isn't there, a section or a quest stage that doesn't exist. Empty if it's
## fine.
func problems(registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for flag: StringName in flags:
		var why: String = registry.flag_problem(flag)
		if not why.is_empty():
			found.append("flag: %s" % why)
	if scene != "" and not ResourceLoader.exists(scene):
		found.append("scene: %s isn't there" % scene)
	# Loaded here, not above: the editor workspace reads presets and has no use
	# for the whole night.
	const NightHouse = preload("res://scripts/night/night_house.gd")
	const Night = BeatStarter.NightCheckpoint
	if night not in [&"", Night.DOOR, Night.CLIMB, Night.STONE] and night not in NightHouse.BEATS:
		found.append("night: Nell's house has no beat '%s'" % night)
	_check_run(found)
	_check_quest(found)
	return found


func _check_run(found: PackedStringArray) -> void:
	if run == "":
		return
	var parts: PackedStringArray = run.split(".", false, 1)
	if parts.is_empty():
		found.append("run: '%s' names no cutscene" % run)
		return
	var tree: DialogueTree = DialogueLibrary.find(StringName(parts[0]))
	if tree == null:
		found.append("run: there's no cutscene called '%s'" % parts[0])
	elif parts.size() > 1 and not tree.has_section(StringName(parts[1])):
		found.append("run: '%s' has no section '%s'" % [parts[0], parts[1]])


func _check_quest(found: PackedStringArray) -> void:
	if quest == &"":
		if stage != &"":
			found.append("stage: '%s' names no quest" % stage)
		return
	for each: Quest in QuestBook.load_all():
		if each.id != quest:
			continue
		if stage != &"" and each.stage(stage) == null:
			found.append("stage: quest '%s' has no stage '%s'" % [quest, stage])
		return
	found.append("quest: there's no quest called '%s'" % quest)
