@tool
class_name SeCatalogStory
extends SeCatalogDomain
## Moments and chapters (data/beats), conversations and their sections
## (data/dialogue), and what people are called.

const BEATS: String = "res://data/beats"
const DIALOGUE: String = "res://data/dialogue"
const PEOPLE: String = "res://data/people"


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
	for path: String in files_in(BEATS, ".tres"):
		var preset: Resource = load(path)
		if preset == null or preset.get(&"title") == null:
			continue
		var each: Moment = Moment.new()
		each.id = StringName(path.get_file().get_basename())
		each.path = path
		each.title = str(preset.get(&"title"))
		each.chapter = _text(preset, &"chapter")
		each.note = _text(preset, &"note")
		each.scene = _text(preset, &"scene")
		each.spawn = StringName(_text(preset, &"spawn"))
		each.run = _text(preset, &"run")
		var order: Variant = preset.get(&"order")
		if order is int:
			each.order = order
		found.append(each)
	found.sort_custom(func(a: Moment, b: Moment) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return found


func _text(resource: Resource, property: StringName) -> String:
	var value: Variant = resource.get(property)
	return str(value) if value != null else ""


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
