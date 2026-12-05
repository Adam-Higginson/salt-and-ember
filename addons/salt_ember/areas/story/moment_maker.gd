@tool
class_name SeMomentMaker
extends RefCounted
## Makes a new moment (a file in data/beats) from things picked, never typed:
## the location, the mark you start at, what runs, the quest stage, and which
## moment's story state it starts with. Its title, chapter and place in the
## list follow from those. [method unwrite] takes the file away again, unless
## it has been changed since.

## A made file was written or taken away: the lists are out of date.
signal files_changed(path: String)

const QUESTS: String = "res://data/quests"
## How far after its chapter's last moment a new one goes.
const ORDER_STEP: int = 10


## What was picked.
class Draft extends RefCounted:
	## The scene it plays.
	var location: String = ""
	## The mark's node name, or &"" to start where the scene puts you.
	var spawn: StringName = &""
	## "conversation" or "conversation.section", or "".
	var run: String = ""
	var quest: StringName = &""
	var stage: StringName = &""
	## The moment whose story state it starts with, or &"" for a fresh start.
	var story_from: StringName = &""


## A moment that has been written.
class Made extends RefCounted:
	var id: StringName
	var path: String
	## The file as it was written.
	var text: String
	var title: String
	var chapter: String


var catalog: SeCatalog
## Where moments are written. "" means where the catalog reads them.
var folder: String = ""
## Takes a path and gets rid of the file: to the recycle bin. Tests, which
## would fill the bin, give their own.
var remover: Callable = func(path: String) -> void:
	OS.move_to_trash(ProjectSettings.globalize_path(path))


func _init(content: SeCatalog) -> void:
	catalog = content


## Every quest, for choosing a stage of one.
static func quests() -> Array[Quest]:
	var found: Array[Quest] = []
	for path: String in SeCatalogDomain.files_in(QUESTS, ".tres"):
		var quest: Quest = load(path) as Quest
		if quest != null:
			found.append(quest)
	return found


## What the stage of a quest is called.
static func stage_title(stage: QuestStage) -> String:
	return stage.title if not stage.title.is_empty() else WorkspaceNames.words(String(stage.id))


## The title of the mark whose node is [param spawn] in [param location], or "".
func mark_title(location: String, spawn: StringName) -> String:
	if location.is_empty() or spawn == &"":
		return ""
	for mark: WorkspaceThing in SeCatalogDirect.of(catalog).marks(location):
		if mark.node_path.get_file() == String(spawn):
			return mark.title
	return WorkspaceNames.words(String(spawn).to_snake_case())


## The chapter the moment goes under: the one its location's moments are in,
## else the one of the moment its story state comes from, else none.
func chapter_for(draft: Draft) -> String:
	var story: SeCatalogStory = SeCatalogStory.of(catalog)
	for moment: SeCatalogStory.Moment in story.moments():
		if moment.scene == draft.location and not moment.chapter.is_empty():
			return moment.chapter
	var source: SeCatalogStory.Moment = story.moment(draft.story_from)
	return source.chapter if source != null else ""


## What the moment will be called, such as "Workshop: By the bench". No
## other moment has the same name.
func title_for(draft: Draft) -> String:
	var chapter: String = chapter_for(draft)
	var what: String = _what(draft)
	var title: String = what.left(1).to_upper() + what.substr(1) if chapter.is_empty() \
			else "%s: %s" % [chapter, what]
	var taken: PackedStringArray = PackedStringArray()
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(catalog).moments():
		taken.append(moment.title)
	var made: String = title
	var number: int = 2
	while taken.has(made):
		made = "%s %d" % [title, number]
		number += 1
	return made


## The moment [param draft] describes, not yet written.
func build(draft: Draft) -> BeatPreset:
	var story: SeCatalogStory = SeCatalogStory.of(catalog)
	var preset: BeatPreset = BeatPreset.new()
	preset.chapter = chapter_for(draft)
	preset.title = title_for(draft)
	preset.order = _order_in(preset.chapter)
	preset.scene = draft.location
	preset.spawn = draft.spawn
	preset.run = draft.run
	preset.quest = draft.quest
	preset.stage = draft.stage
	preset.home_entry = _entry_for(draft.location)
	var source: SeCatalogStory.Moment = story.moment(draft.story_from)
	if source == null:
		preset.note = "Starts with nothing having happened yet."
	else:
		# A copy: the source's dictionary belongs to its own file.
		preset.flags = source.flags.duplicate()
		preset.note = "Starts with the story as it is at “%s”." % source.title
	return preset


## Writes the moment [param draft] describes to a new file. Null if it has no
## location or the file couldn't be written. Nothing there is ever written over.
func make(draft: Draft) -> Made:
	if draft.location.is_empty():
		return null
	var preset: BeatPreset = build(draft)
	var into: String = _folder()
	var taken: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(into):
		taken.append(file.get_basename())
	var base: String = WorkspaceQuestIds.slug(preset.title)
	var id: String = WorkspaceQuestIds.unique(base if not base.is_empty() else "moment", taken)
	var path: String = into.path_join(id + ".tres")
	if FileAccess.file_exists(path):
		return null
	# Whatever was loaded from this path before is forgotten.
	preset.take_over_path(path)
	if ResourceSaver.save(preset, path) != OK:
		return null
	var made: Made = Made.new()
	made.id = StringName(id)
	made.path = path
	made.text = FileAccess.get_file_as_string(path)
	made.title = preset.title
	made.chapter = preset.chapter_label()
	files_changed.emit(path)
	return made


## Puts a made file back (redo). Does nothing if something is there.
func write(path: String, text: String) -> void:
	if FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()
	files_changed.emit(path)


## Takes a made file away (undo), if it still holds [param text] and nothing
## typed into it since is waiting to be saved. False if it was left because it
## has changed, or couldn't be taken.
func unwrite(path: String, text: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	if FileAccess.get_file_as_string(path) != text or _has_unsaved_edits(path):
		return false
	# The Inspector may still hold it: without its path, nothing Godot saves
	# later can bring the file back.
	if ResourceLoader.has_cached(path):
		ResourceLoader.get_cached_ref(path).resource_path = ""
	remover.call(path)
	if FileAccess.file_exists(path):
		return false
	files_changed.emit(path)
	return true


# Changed in the Inspector and not saved yet: the file is as it was made, but
# what Godot holds for it isn't.
func _has_unsaved_edits(path: String) -> bool:
	if not ResourceLoader.has_cached(path):
		return false
	var held: Resource = ResourceLoader.get_cached_ref(path)
	var saved: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if saved == null:
		return false
	var wanted: int = PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_STORAGE
	for property: Dictionary in held.get_property_list():
		var usage: int = property["usage"]
		var field: StringName = property["name"]
		if usage & wanted == wanted and held.get(field) != saved.get(field):
			return true
	return false


func _folder() -> String:
	return folder if not folder.is_empty() else SeCatalogStory.of(catalog).beats_folder


# What sets this moment apart, for its title: the most particular thing picked.
func _what(draft: Draft) -> String:
	if draft.stage != &"":
		for quest: Quest in quests():
			if quest.id == draft.quest and quest.stage(draft.stage) != null:
				return stage_title(quest.stage(draft.stage))
		return WorkspaceNames.words(String(draft.stage))
	var run: PackedStringArray = draft.run.split(".", false, 1)
	if run.size() > 1 and run[1] != "start":
		return WorkspaceNames.words(run[1])
	if draft.spawn != &"":
		return mark_title(draft.location, draft.spawn)
	if not run.is_empty():
		return WorkspaceNames.words(run[0])
	return "new moment"


# After the last of its chapter; a moment with no chapter goes after them all.
func _order_in(chapter: String) -> int:
	var last: int = 0
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(catalog).moments():
		if chapter.is_empty() or moment.chapter == chapter:
			last = maxi(last, moment.order)
	return last + ORDER_STEP


# A location whose moments skip its title screen (home waters) is entered
# ashore: its opening cutscene would be in the way of what was picked.
func _entry_for(location: String) -> BeatPreset.HomeEntry:
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(catalog).moments():
		if moment.scene == location and moment.home_entry != BeatPreset.HomeEntry.NONE:
			return BeatPreset.HomeEntry.ASHORE
	return BeatPreset.HomeEntry.NONE
