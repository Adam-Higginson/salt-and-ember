@tool
class_name SeCatalogPlaces
extends SeCatalogDomain
## Locations: the scenes you can open, by plain name. A location is a scene
## that a moment plays, that names itself ([code]metadata/location_name[/code]
## on its root), or that has marks or shots of its own.

const SCENES: String = "res://scenes"


class Location extends RefCounted:
	var path: String
	var title: String


static func of(catalog: SeCatalog) -> SeCatalogPlaces:
	return catalog.domain(&"places") as SeCatalogPlaces


## Every location, by name.
func locations() -> Array[Location]:
	var found: Array[Location] = []
	var kept: Array = cached(&"locations", _read_locations)
	found.assign(kept)
	return found


## What to call the scene at [param path]: its own name for itself, else the
## file's name in plain words. "" for no scene.
func name_of(path: String) -> String:
	if path.is_empty():
		return ""
	var root: Node = owner().editor.edited_root()
	if root != null and root.scene_file_path == path:
		if root.has_meta(&"location_name"):
			return str(root.get_meta(&"location_name"))
		return WorkspaceNames.words(path.get_file().get_basename())
	var index: WorkspaceSceneIndex = index_of(path)
	if index != null and not index.location_name.is_empty():
		return index.location_name
	return WorkspaceNames.words(path.get_file().get_basename())


## What the scene file at [param path] holds, read as text, or null if there's
## no such file.
func index_of(path: String) -> WorkspaceSceneIndex:
	var key: StringName = StringName("index:" + path)
	var index: WorkspaceSceneIndex = cached(key, _read_index.bind(path))
	return index


# Parsing every scene took over half a second; searching its text first is
# enough to skip the many that name no place, mark or shot.
static func _may_be_a_place(path: String) -> bool:
	var text: String = FileAccess.get_file_as_string(path)
	return (text.contains(WorkspaceSceneIndex.NAME_FIELD)
			or text.contains("\"%s\"" % WorkspaceThing.MARKS_GROUP)
			or text.contains("\"%s\"" % WorkspaceThing.SHOTS_GROUP))


static func _read_index(path: String) -> WorkspaceSceneIndex:
	if not FileAccess.file_exists(path):
		return null
	return WorkspaceSceneIndex.parse(FileAccess.get_file_as_string(path))


func _read_locations() -> Array:
	var paths: Dictionary[String, bool] = {}
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(owner()).moments():
		if not moment.scene.is_empty() and FileAccess.file_exists(moment.scene):
			paths[moment.scene] = true
	for path: String in files_in(SCENES, ".tscn"):
		if not _may_be_a_place(path):
			continue
		var index: WorkspaceSceneIndex = index_of(path)
		if index != null and (not index.location_name.is_empty()
				or not index.marks.is_empty() or not index.shots.is_empty()):
			paths[path] = true
	var found: Array[Location] = []
	for path: String in paths:
		var each: Location = Location.new()
		each.path = path
		each.title = name_of(path)
		found.append(each)
	found.sort_custom(func(a: Location, b: Location) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found
