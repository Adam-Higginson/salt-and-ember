class_name BeatPreset
extends Resource
## A named story moment to start at (#325): which scene to play, which flags
## are set, where the player stands and what starts. Make one in the editor
## (right-click in the FileSystem > New Resource > BeatPreset, save it in
## [code]data/beats[/code]), fill it in in the Inspector, and it shows up in
## the beat picker (F3) and the console's [code]beat[/code] command. Put it on
## a [StartAtBeat] node and F6 on a scene starts there.

## How a home-waters beat opens. Other scenes ignore it.
enum HomeEntry {
	## The scene opens as it does on its own.
	NONE,
	## The title is skipped and the opening cutscene plays.
	OPENING,
	## The title and the cutscene are skipped: you're on the jetty, free to walk.
	ASHORE,
}

## What the picker shows.
@export var title: String = ""
## Where it sits in the picker: lower comes first, then by file name.
@export var order: int = 0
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
## A cutscene to play once the scene is up: a file in data/dialogue, or
## "file.section" to start at a section. Empty plays nothing.
@export var run: String = ""


## The id the console and the picker use: the file's name without its ending,
## or the title (lower case, underscores) for one not saved yet.
func id() -> StringName:
	if resource_path != "":
		return StringName(resource_path.get_file().get_basename())
	return StringName(title.to_lower().replace(" ", "_"))


## Everything wrong with this preset, one sentence each: a flag that isn't
## in [param registry], a flag that is a fact, a scene or cutscene file that
## isn't there, a section that doesn't exist. Empty if it's fine.
func problems(registry: StoryRegistry) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for flag: StringName in flags:
		var why: String = registry.flag_problem(flag)
		if not why.is_empty():
			found.append("flag: %s" % why)
	if scene != "" and not ResourceLoader.exists(scene):
		found.append("scene: %s isn't there" % scene)
	if run != "":
		var parts: PackedStringArray = run.split(".", false, 1)
		if parts.is_empty():
			found.append("run: '%s' names no cutscene" % run)
			return found
		var tree: DialogueTree = DialogueLibrary.find(StringName(parts[0]))
		if tree == null:
			found.append("run: there's no cutscene called '%s'" % parts[0])
		elif parts.size() > 1 and not tree.has_section(StringName(parts[1])):
			found.append("run: '%s' has no section '%s'" % [parts[0], parts[1]])
	return found
