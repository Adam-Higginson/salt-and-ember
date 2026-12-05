@tool
class_name SeCatalogStory
extends SeCatalogDomain
## Moments and chapters (data/beats), conversations and their sections
## (data/dialogue), and what people are called.

const BEATS: String = "res://data/beats"
const DIALOGUE: String = "res://data/dialogue"
const PEOPLE: String = "res://data/people"

## Where the moments are read from. Tests point it at a folder of their own.
var beats_folder: String = BEATS


## A starting point you can play from (a [BeatPreset]).
class Moment extends RefCounted:
	var id: StringName
	var title: String
	var chapter: String
	var note: String
	## The scene it plays.
	var scene: String
	var spawn: StringName
	## "conversation" or "conversation.section", or "".
	var run: String
	var order: int
	var path: String
	## What playing it shows: a [enum BeatPreset.Kind], never AUTO.
	var kind: BeatPreset.Kind = BeatPreset.Kind.PLAY
	var quest: StringName
	var stage: StringName
	## The story flags it starts with.
	var flags: Dictionary[StringName, int]
	var home_entry: BeatPreset.HomeEntry = BeatPreset.HomeEntry.NONE

	## "Cutscene", "Conversation", "Play" or "Quest".
	func kind_name() -> String:
		return WorkspaceNames.words(str(BeatPreset.Kind.find_key(kind)).to_lower())

	## The heading it is listed under: its chapter, or "Other".
	func heading() -> String:
		return chapter if not chapter.is_empty() else BeatPreset.NO_CHAPTER


## A conversation file.
class Talk extends RefCounted:
	var id: StringName
	var title: String
	var path: String
	var sections: PackedStringArray
	## Things said in passing rather than a conversation.
	var remarks: bool


static func of(catalog: SeCatalog) -> SeCatalogStory:
	return catalog.domain(&"story") as SeCatalogStory


## Every moment, by its order and then its id.
func moments() -> Array[Moment]:
	var found: Array[Moment] = []
	var kept: Array = cached(&"moments", _read_moments)
	found.assign(kept)
	return found


## The moment [param id], or null.
func moment(id: StringName) -> Moment:
	# Asking for none of them mustn't read them all.
	if id.is_empty():
		return null
	for each: Moment in moments():
		if each.id == id:
			return each
	return null


## The chapters moments are in, in the order they're met.
func chapters() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for each: Moment in moments():
		if not each.chapter.is_empty() and not found.has(each.chapter):
			found.append(each.chapter)
	return found


## Every heading moments are listed under: the chapters, then "Other" if any
## moment has none (see [method BeatLibrary.chapters_in]).
func headings() -> PackedStringArray:
	var found: PackedStringArray = chapters()
	for each: Moment in moments():
		if each.chapter.is_empty() and not found.has(BeatPreset.NO_CHAPTER):
			found.append(BeatPreset.NO_CHAPTER)
	return found


## The moments under [param heading], in order.
func moments_under(heading: String) -> Array[Moment]:
	var found: Array[Moment] = []
	for each: Moment in moments():
		if each.heading() == heading:
			found.append(each)
	return found


## The moments that run the conversation [param id].
func moments_running(id: StringName) -> Array[Moment]:
	var found: Array[Moment] = []
	for each: Moment in moments():
		if each.run == String(id) or each.run.begins_with("%s." % id):
			found.append(each)
	return found


func conversations() -> Array[Talk]:
	var found: Array[Talk] = []
	var kept: Array = cached(&"conversations", _read_conversations)
	found.assign(kept)
	return found


## The conversation [param id], or null.
func conversation(id: StringName) -> Talk:
	# Asking for none of them mustn't read them all.
	if id.is_empty():
		return null
	for each: Talk in conversations():
		if each.id == id:
			return each
	return null


## What the player calls the speaker [param id].
func person_name(id: StringName) -> String:
	var path: String = "%s/%s.tres" % [PEOPLE, id]
	var display: String = ""
	if ResourceLoader.exists(path):
		var person: Resource = load(path)
		display = str(person.get(&"display_name"))
	return WorkspaceNames.person(id, display)


func _read_moments() -> Array:
	var found: Array[Moment] = []
	for path: String in files_in(beats_folder, ".tres"):
		# BeatPreset is @tool, so it can be read and asked in the editor too.
		var preset: BeatPreset = load(path) as BeatPreset
		if preset == null:
			continue
		var each: Moment = Moment.new()
		each.id = StringName(path.get_file().get_basename())
		each.path = path
		each.title = preset.title
		each.chapter = preset.chapter
		each.note = preset.note
		each.scene = preset.scene
		if each.scene.begins_with("uid://"):
			each.scene = ResourceUID.ensure_path(each.scene)
		each.spawn = preset.spawn
		each.run = preset.run
		each.order = preset.order
		each.kind = preset.shown_kind()
		each.quest = preset.quest
		each.stage = preset.stage
		each.flags = preset.flags
		each.home_entry = preset.home_entry
		found.append(each)
	found.sort_custom(func(a: Moment, b: Moment) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return found


func _read_conversations() -> Array:
	var found: Array[Talk] = []
	for path: String in files_in(DIALOGUE, ".dlg"):
		var each: Talk = Talk.new()
		each.id = StringName(path.get_file().get_basename())
		each.path = path
		each.title = WorkspaceNames.words(path.get_file().get_basename())
		each.sections = WorkspaceDialogueIndex.section_names(FileAccess.get_file_as_string(path))
		each.remarks = DialogueLibrary.REMARK_FILES.has(each.id)
		found.append(each)
	return found
