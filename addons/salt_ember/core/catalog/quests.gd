@tool
class_name SeCatalogQuests
extends SeCatalogDomain
## Quests and everything the quest editor picks from: flags, items, and who and
## what in the open location can be waited for.
##
## What's in the files is cached. What's in the open location is read each time:
## it changes under us.

const QUESTS: String = "res://data/quests"
const ITEMS: String = "res://data/items"

## Where the quests are. Tests point it at a folder of their own.
var folder: String = QUESTS


## Someone in the open location you can talk to.
class Talker extends RefCounted:
	var title: String
	## The conversation they start.
	var talk: StringName
	var node_path: String


## A "press E here" point or a walk-in trigger in the open location.
class Spot extends RefCounted:
	## The point's prompt, or the trigger's name in words.
	var title: String
	## The flag it sets, or &"".
	var done: StringName
	var node_path: String
	## Whether it is a point you use, not a trigger you walk into.
	var used: bool
	## The flag a quest waits for: [member done], or the one the point keeps of
	## having been used. &"" if it keeps none (a repeating trigger).
	var waits_for: StringName


## A mark in the open location.
class Mark extends RefCounted:
	var title: String
	var name: StringName
	var node_path: String


static func of(catalog: SeCatalog) -> SeCatalogQuests:
	return catalog.domain(&"quests") as SeCatalogQuests


## Every quest file, by title. These are the resources the Inspector edits too.
func quests() -> Array[Quest]:
	var found: Array[Quest] = []
	var kept: Array = cached(&"quests", _read_quests)
	found.assign(kept)
	return found


## The quest [param id], or null.
func quest(id: StringName) -> Quest:
	for each: Quest in quests():
		if each.id == id:
			return each
	return null


## The flag registry, as it is on disk.
func registry() -> StoryRegistry:
	var kept: StoryRegistry = cached(&"registry", _read_registry)
	return kept


## Every item: its id and what the player calls it.
func items() -> Dictionary[StringName, String]:
	var found: Dictionary[StringName, String] = {}
	var kept: Dictionary = cached(&"items", _read_items)
	found.assign(kept)
	return found


## The game's catalogue of items, held on to once read: the quest's checks load
## it for every "give", and with nothing holding it each load is a tenth of a
## second.
func game_catalog() -> Resource:
	return cached(&"game_catalog", _read_game_catalog)


## Who can be talked to in the open location.
func talkers() -> Array[Talker]:
	var found: Array[Talker] = []
	var story: SeCatalogStory = SeCatalogStory.of(owner())
	var root: Node = owner().editor.edited_root()
	for node: Node in _parts_of(root):
		# Duck-typed: a Crewmate's script doesn't run in the editor, but its
		# values can be read.
		var talk: Variant = node.get(&"talk")
		if not talk is StringName:
			continue
		var talks_about: StringName = talk
		if talks_about == &"":
			continue
		var each: Talker = Talker.new()
		each.talk = talks_about
		each.node_path = str(root.get_path_to(node))
		var person: Variant = node.get(&"person")
		if person is Resource:
			var who: Resource = person
			each.title = story.person_name(StringName(str(who.get(&"id"))))
		else:
			each.title = WorkspaceNames.words(node.name.to_snake_case())
		found.append(each)
	return found


## The points and triggers in the open location.
func spots() -> Array[Spot]:
	var found: Array[Spot] = []
	var root: Node = owner().editor.edited_root()
	for node: Node in _parts_of(root):
		var point: InteractionPoint = node as InteractionPoint
		var trigger: StoryTrigger = node as StoryTrigger
		if point == null and trigger == null:
			continue
		var each: Spot = Spot.new()
		each.used = point != null
		each.title = point.prompt if point != null \
				else WorkspaceNames.words(node.name.to_snake_case())
		each.done = point.done if point != null else trigger.done
		each.node_path = str(root.get_path_to(node))
		var id: StringName = point.id if point != null else trigger.id
		each.waits_for = each.done
		if each.waits_for == &"" and id != &"" and (point != null or not trigger.repeat):
			each.waits_for = StoryEntityId.once_flag(id)
		found.append(each)
	return found


## The marks in the open location.
func marks() -> Array[Mark]:
	var found: Array[Mark] = []
	var root: Node = owner().editor.edited_root()
	for node: Node in _parts_of(root):
		if not node.is_in_group(WorkspaceThing.MARKS_GROUP):
			continue
		var each: Mark = Mark.new()
		each.name = node.name
		each.title = WorkspaceNames.words(String(node.name).to_snake_case())
		each.node_path = str(root.get_path_to(node))
		found.append(each)
	return found


## What conditions and actions are called, for [WorkspaceQuestWords].
func names() -> WorkspaceQuestWords.Names:
	var made: WorkspaceQuestWords.Names = WorkspaceQuestWords.Names.new()
	var kept: Dictionary[StringName, String] = items()
	for id: StringName in kept:
		made.items[String(id)] = kept[id]
	for each: Talker in talkers():
		made.talkers[String(each.talk)] = each.title
	for each: Spot in spots():
		if each.waits_for != &"":
			var how: String = "Used" if each.used else "Reached"
			made.set_by[String(each.waits_for)] = "%s “%s”" % [how, each.title]
	for each: Quest in quests():
		made.quests[String(each.id)] = each.title
	return made


func _read_game_catalog() -> Resource:
	return load(Catalog.PATH)


func _read_registry() -> StoryRegistry:
	return StoryRegistry.load_default()


func _read_quests() -> Array:
	var found: Array[Quest] = []
	for path: String in files_in(folder, ".tres"):
		var each: Quest = load(path) as Quest
		if each != null:
			found.append(each)
	found.sort_custom(func(a: Quest, b: Quest) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found


func _read_items() -> Dictionary:
	var found: Dictionary[StringName, String] = {}
	for path: String in files_in(ITEMS, ".tres"):
		var id: StringName = StringName(path.get_file().get_basename())
		# Item's script doesn't run in the editor, but its values can be read.
		var item: Resource = load(path)
		var shown: Variant = item.get(&"display_name") if item != null else null
		found[id] = str(shown) if shown != null and not str(shown).is_empty() \
				else WorkspaceNames.words(String(id))
	return found


# Every node under [param root], itself included, in tree order.
func _parts_of(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	if root == null:
		return found
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_back()
		found.append(node)
		var children: Array[Node] = node.get_children()
		children.reverse()
		waiting.append_array(children)
	return found
