@tool
class_name SeCatalogWorld
extends SeCatalogDomain
## What can be put into a location, and where the ground is: the characters
## that have a look of their own, props and assets by category, the
## environments the skies come from and the locations with sculpted ground.

const PEOPLE: String = "res://data/people"
const PEOPLE_SCENES: String = "res://scenes/prototype/people"
const SCENES: String = "res://scenes"
const SKIES: String = "res://data/art/environments"
## People whose scene isn't in [constant PEOPLE_SCENES].
const OWN_SCENES: Dictionary[StringName, String] = {
	&"lantern": "res://scenes/prototype/lantern_spirit.tscn",
}
## The script that makes a location's ground.
const TERRAIN_TYPE: String = "type=\"Terrain3D\""

## Our own folders of things to place: [code][id, title, folder, ending,
## recursive][/code], in the order offered.
const OURS: Array[Array] = [
	["greybox", "Greybox props", "res://scenes/prototype/props", ".tscn", false],
	["dressing", "Dressing", "res://scenes/prototype/dressing", ".tscn", false],
	["deck", "Ship's deck", "res://scenes/prototype/deck", ".tscn", false],
	["home", "Home island", "res://scenes/props/home", ".tscn", false],
	["nature", "Nature", "res://scenes/props/home/nature", ".tscn", false],
	["creatures", "Creatures", "res://scenes/prototype/creatures", ".tscn", false],
	["materials", "Materials (drag onto a shape)", "res://assets/placeholder/materials",
			".tres", false],
]
## Things to gather and pick up: the 3D ones among the old 2D props.
const FINDS: PackedStringArray = [
	"res://scenes/props/gatherable.tscn", "res://scenes/props/pickup.tscn",
]
## Whole places and sets that live among the props: not something to drop in.
const NOT_PROPS: PackedStringArray = [
	"res://scenes/props/home/home_island.tscn", "res://scenes/props/home/sunset_sit.tscn",
	"res://scenes/prototype/deck/upper_deck.tscn",
]
const THIRD_PARTY: String = "res://assets/third_party"
## Packs that hold no props of their own: sounds, textures and the people's
## bodies, clothes and animations.
const NOT_PACKS: PackedStringArray = [
	"_kiln", "audio", "meshy", "quaternius_base_characters", "quaternius_outfits_fantasy",
	"quaternius_ual1", "quaternius_ual2",
]
const MESHY: String = "res://assets/third_party/meshy"
const MESHY_MODEL: String = "model/model.glb"
const MODEL_ENDINGS: PackedStringArray = [".glb", ".gltf"]

## Who comes first in the list of characters.
const FIRST: Array[StringName] = [&"twin", &"lantern", &"heron"]


## A person who can be put into a location.
class Character extends RefCounted:
	var id: StringName
	var title: String
	## The [Person] resource's path.
	var person: String
	## The scene to instance.
	var scene: String
	## A scene where they already stand with settings of their own (their
	## model and animations), or "".
	var copied_from: String = ""


## A heading assets are listed under.
class Category extends RefCounted:
	var id: StringName
	var title: String


## Something to place in a location (or, for a material, to drag onto a part).
class Asset extends RefCounted:
	var path: String
	var title: String
	var category: StringName
	## False for a material: it's dragged onto a shape, not placed.
	var placeable: bool = true


static func of(catalog: SeCatalog) -> SeCatalogWorld:
	return catalog.domain(&"world") as SeCatalogWorld


## Everyone with a look of their own, the main three first.
func characters() -> Array[Character]:
	var found: Array[Character] = []
	var kept: Array = cached(&"characters", _read_characters)
	found.assign(kept)
	return found


func character(id: StringName) -> Character:
	for each: Character in characters():
		if each.id == id:
			return each
	return null


## The headings there is something under, in order.
func categories() -> Array[Category]:
	var found: Array[Category] = []
	var kept: Array = cached(&"categories", _read_categories)
	found.assign(kept)
	return found


## What's under the heading [param category], by name.
func assets(category: StringName) -> Array[Asset]:
	var found: Array[Asset] = []
	var kept: Array = cached(StringName("assets:%s" % category), _read_assets.bind(category))
	found.assign(kept)
	return found


## The asset at [param path] under [param category], or null.
func asset(category: StringName, path: String) -> Asset:
	for each: Asset in assets(category):
		if each.path == path:
			return each
	return null


## The environments offered as skies.
func skies() -> PackedStringArray:
	return files_in(SKIES, ".tres") if DirAccess.dir_exists_absolute(SKIES) else PackedStringArray()


## The scenes that hold sculpted ground of their own.
func terrain_scenes() -> PackedStringArray:
	var kept: PackedStringArray = cached(&"terrain", _read_terrain_scenes)
	return kept


func _read_characters() -> Array:
	var found: Array[Character] = []
	var placed: Dictionary[String, PackedStringArray] = _placed_people()
	for path: String in files_in(PEOPLE, ".tres"):
		var id: StringName = StringName(path.get_file().get_basename())
		var each: Character = _character(id, path, placed)
		if each != null:
			found.append(each)
	found.sort_custom(func(a: Character, b: Character) -> bool:
			var first: int = _rank(a.id)
			var second: int = _rank(b.id)
			if first != second:
				return first < second
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found


static func _rank(id: StringName) -> int:
	var at: int = FIRST.find(id)
	return at if at >= 0 else FIRST.size()


# Who already stands somewhere as an instance: each person's resource path to
# [code][the body's scene, the scene they stand in][/code]. Read from the
# files' text, since loading a location to look is slow.
func _placed_people() -> Dictionary[String, PackedStringArray]:
	var found: Dictionary[String, PackedStringArray] = {}
	for path: String in files_in(SCENES, ".tscn"):
		var text: String = FileAccess.get_file_as_string(path)
		if not text.contains(PEOPLE + "/"):
			continue
		var people: Dictionary[String, String] = {}
		for line: String in text.split("
"):
			if line.begins_with("[ext_resource") and line.contains(PEOPLE + "/"):
				people["ExtResource(\"%s\")" % SceneText.attribute(line, "id")] = (
						SceneText.attribute(line, "path"))
		var scene: SceneText = SceneText.parse(text)
		for node: SceneText.SceneNode in scene.nodes:
			var person: String = people.get(node.field("person").strip_edges(), "")
			var body: String = scene.scene_file(node.scene_id)
			if not person.is_empty() and not body.is_empty() and not found.has(person):
				found[person] = PackedStringArray([body, path])
	return found


# Somebody has a look if they have a scene of their own, or already stand
# somewhere in the game. The rest of data/people are the old restaurant's
# customers, who have no 3D figure.
func _character(id: StringName, person: String,
		placed: Dictionary[String, PackedStringArray]) -> Character:
	var each: Character = Character.new()
	each.id = id
	each.person = person
	var own: String = PEOPLE_SCENES.path_join("%s.tscn" % id)
	if OWN_SCENES.has(id):
		each.scene = OWN_SCENES[id]
	elif ResourceLoader.exists(own):
		each.scene = own
	elif placed.has(person):
		var where: PackedStringArray = placed[person]
		each.scene = where[0]
		each.copied_from = where[1]
	if each.scene.is_empty() or not FileAccess.file_exists(each.scene):
		return null
	var resource: Resource = load(person)
	var display: String = str(resource.get(&"display_name")) if resource != null else ""
	each.title = WorkspaceNames.person(id, display)
	return each


# Only whether there is something under each heading: listing them all waits
# until one is shown.
func _read_categories() -> Array:
	var found: Array[Category] = []
	for row: Array in OURS:
		var id: String = row[0]
		var title: String = row[1]
		var folder: String = row[2]
		var ending: String = row[3]
		if _has_file(folder, PackedStringArray([ending]), false):
			_add_category(found, StringName(id), title)
	if ResourceLoader.exists(FINDS[0]):
		_add_category(found, &"finds", "Things to gather")
	if DirAccess.dir_exists_absolute(THIRD_PARTY):
		for pack: String in DirAccess.get_directories_at(THIRD_PARTY):
			if not NOT_PACKS.has(pack) and _has_file(
					THIRD_PARTY.path_join(pack), MODEL_ENDINGS, true):
				_add_category(found, StringName("pack:" + pack), WorkspaceNames.words(pack))
		if not _meshy_models().is_empty():
			_add_category(found, &"meshy", "Our models (Meshy)")
	return found


func _add_category(found: Array[Category], id: StringName, title: String) -> void:
	var category: Category = Category.new()
	category.id = id
	category.title = title
	found.append(category)


static func _has_file(folder: String, endings: PackedStringArray, deep: bool) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return false
	for file: String in DirAccess.get_files_at(folder):
		if endings.has("." + file.get_extension()):
			return true
	if deep:
		for inner: String in DirAccess.get_directories_at(folder):
			if _has_file(folder.path_join(inner), endings, true):
				return true
	return false


func _read_assets(category: StringName) -> Array:
	var paths: PackedStringArray = PackedStringArray()
	var placeable: bool = category != &"materials"
	if category == &"finds":
		for path: String in FINDS:
			if ResourceLoader.exists(path):
				paths.append(path)
	elif category == &"meshy":
		paths = _meshy_models()
	elif String(category).begins_with("pack:"):
		var pack: String = THIRD_PARTY.path_join(String(category).trim_prefix("pack:"))
		for ending: String in MODEL_ENDINGS:
			paths.append_array(files_in(pack, ending))
	else:
		for row: Array in OURS:
			if StringName(str(row[0])) != category:
				continue
			var folder: String = row[2]
			var ending: String = row[3]
			if not DirAccess.dir_exists_absolute(folder):
				continue
			for file: String in DirAccess.get_files_at(folder):
				var path: String = folder.path_join(file)
				if file.ends_with(ending) and not NOT_PROPS.has(path) and _is_3d(path):
					paths.append(path)
	var found: Array[Asset] = []
	for path: String in paths:
		var each: Asset = Asset.new()
		each.path = path
		each.category = category
		each.placeable = placeable
		var file_name: String = path.get_file().get_basename()
		if category == &"meshy":
			file_name = path.get_base_dir().get_base_dir().get_file()
		each.title = WorkspaceNames.words(file_name)
		found.append(each)
	found.sort_custom(func(a: Asset, b: Asset) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found


# A Meshy model of a thing: people (those with a rig) are characters.
func _meshy_models() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(MESHY):
		return found
	for name_of: String in DirAccess.get_directories_at(MESHY):
		var folder: String = MESHY.path_join(name_of)
		if DirAccess.dir_exists_absolute(folder.path_join("rig")):
			continue
		var model: String = folder.path_join(MESHY_MODEL)
		if FileAccess.file_exists(model):
			found.append(model)
	return found


# Whether the file isn't a scene for the old 2D game or the interface.
static func _is_3d(path: String) -> bool:
	if not path.ends_with(".tscn"):
		return true
	# The root's header is enough: parsing the whole of every prop is slow.
	var text: String = FileAccess.get_file_as_string(path)
	var at: int = text.find("
[node ")
	if at < 0:
		return false
	var type: String = SceneText.attribute(text.substr(at + 1).get_slice("
", 0), "type")
	return not (type.ends_with("2D") or type == "Control" or type == "CanvasLayer"
			or type.ends_with("Container"))


func _read_terrain_scenes() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for path: String in files_in(SCENES, ".tscn"):
		if FileAccess.get_file_as_string(path).contains(TERRAIN_TYPE):
			found.append(path)
	return found
