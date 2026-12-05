@tool
class_name SeQuestDesk
extends RefCounted
## What the Quests section and the Quest panel work on: which quest, stage or
## point is chosen, and every change they make. Quests are edited through
## their [SeQuestDocument] (undoable, saved like any document); points and
## triggers on the open scene's undo history.

## Something shown has changed.
signal changed
## A command asks the panel for something: a name or a choice.
signal asked(what: StringName)

enum View { QUEST, STAGE, POINT }

const PANEL: StringName = &"quest"
const POINT_SCENE: String = "res://scenes/story/interaction_point.tscn"
const TRIGGER_SCENE: String = "res://scenes/story/story_trigger.tscn"
## The id of a picker choice that asks for a new flag's name.
const NEW_FLAG: String = "new_flag"
const REGISTRY_FAILED: String = "Couldn't add the flag to the registry."

var services: SeServices
## The flag registry. Tests point it at a copy.
var registry_path: String = StoryRegistry.PATH
var view: View = View.QUEST
var quest_id: StringName = &""
var stage_id: StringName = &""
## The point being edited, by its path from the scene's root.
var point_path: String = ""

var _documents: Dictionary[StringName, SeQuestDocument] = {}


func _init(shared: SeServices) -> void:
	services = shared
	services.catalog.cleared.connect(_emit)
	services.workspace.changed.connect(_emit)
	services.history_changed.connect(_emit)
	services.documents.changed.connect(_emit)
	# Choosing another quest or stage changes what the buttons can do.
	changed.connect(services.commands.refresh)


## Adds the quest commands. Every button in the section and the panel that
## does something routine runs one of these. Methods, not lambdas: a lambda
## holds on to the desk, which holds the commands, and neither would ever go.
func register(commands: SeCommands) -> void:
	commands.add(SeCommand.new(&"quest.new", "New quest", _ask.bind(&"quest_name"))
			.with_icon(&"Add"))
	commands.add(SeCommand.new(&"quest.open", "Open quest", _open_panel)
			.with_icon(&"Edit").when(_has_quest))
	commands.add(SeCommand.new(&"quest.save", "Save quest", _save_and_say)
			.with_icon(&"Save").when(_can_save))
	commands.add(SeCommand.new(&"quest.play_stage", "Play this stage", _play_chosen_stage)
			.with_icon(&"Play")
			.with_tooltip("start the game here, saving first")
			.when(_can_play_stage))
	commands.add(SeCommand.new(&"quest.add_stage", "Add stage", _ask.bind(&"stage_name"))
			.with_icon(&"Add").when(_has_quest))
	commands.add(SeCommand.new(&"quest.add_check", "Add check", _ask.bind(&"check"))
			.with_icon(&"Add").when(_can_add_check))
	commands.add(SeCommand.new(&"quest.add_action", "Add action", _ask.bind(&"action"))
			.with_icon(&"Add").when(_has_quest))
	commands.add(SeCommand.new(&"quest.new_point", "New interaction point", _new_point_and_show)
			.with_icon(&"Add")
			.with_tooltip("on the part selected in the location")
			.when(_has_location))
	commands.add(SeCommand.new(&"quest.show_point", "Show in scene", show_point)
			.with_icon(&"Search").when(_can_show_point))


## Selects the chosen point in the location.
func show_point() -> void:
	var made: InteractionPoint = point()
	if made != null:
		services.editor.show_main_screen("3D")
		services.editor.select_node(made)


func catalog() -> SeCatalogQuests:
	return SeCatalogQuests.of(services.catalog)


func quests() -> Array[Quest]:
	var found: Array[Quest] = catalog().quests()
	# One deleted outside Godot while it had edits stays until you choose.
	for id: StringName in _documents:
		var held: SeQuestDocument = _documents[id]
		if held.is_dirty() and not FileAccess.file_exists(held.path) and not found.has(held.quest):
			found.append(held.quest)
	return found


## The chosen quest, or the first there is, or null.
func quest() -> Quest:
	var all: Array[Quest] = quests()
	for each: Quest in all:
		if each.id == quest_id:
			return each
	if all.is_empty():
		return null
	quest_id = all[0].id
	return all[0]


## The chosen stage, or null.
func stage() -> QuestStage:
	var of_quest: Quest = quest()
	if of_quest == null or stage_id == &"":
		return null
	return of_quest.stage(stage_id)


## The chosen point, if it is in the open scene.
func point() -> InteractionPoint:
	var root: Node = services.editor.edited_root()
	if root == null or point_path.is_empty():
		return null
	return root.get_node_or_null(NodePath(point_path)) as InteractionPoint


func choose(id: StringName, at_stage: StringName = &"") -> void:
	quest_id = id
	stage_id = at_stage
	view = View.STAGE if at_stage != &"" else View.QUEST
	changed.emit()


func choose_point(path: String) -> void:
	point_path = path
	view = View.POINT
	changed.emit()


## Brings the Quest panel up on a quest or one of its stages.
func open(id: StringName, at_stage: StringName = &"") -> void:
	choose(id, at_stage)
	services.show_panel(PANEL)


## The moment [param at_stage] of the quest [param id] is played at, or null.
func moment_for(id: StringName, at_stage: StringName) -> SeCatalogStory.Moment:
	return SeQuestPlay.choose(SeCatalogStory.of(services.catalog).moments(), id, at_stage,
			services.editor.edited_scene_path(),
			StringName(services.memory.text(_play_at_key(id))))


## Starts the game at [param at_stage] of the quest [param id]. With no moment
## to start from, the panel is shown on the stage, where one can be chosen.
func play_stage(id: StringName, at_stage: StringName) -> bool:
	var found: SeCatalogStory.Moment = moment_for(id, at_stage)
	if found == null:
		open(id, at_stage)
		services.say("No moment starts in this location: choose where to start.", true)
		return false
	# A new game each time: a running one keeps the quests it started with.
	if SeQuestPlay.is_made_for(found, id, at_stage):
		return services.player.play(found.id, "", &"", &"", true)
	return services.player.play(found.id, "", id, at_stage, true)


## The moments a quest can be played from, for a picker.
func moment_choices() -> Array[SePickerItem]:
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var found: Array[SePickerItem] = []
	for heading: String in story.headings():
		for each: SeCatalogStory.Moment in story.moments_under(heading):
			found.append(SePickerItem.new(String(each.id), each.title, heading, String(each.id)))
	return found


## Remembers [param moment] as where the quest [param id] is played from.
func play_from(id: StringName, moment: StringName) -> void:
	services.memory.remember(_play_at_key(id), String(moment))
	changed.emit()


## The document of the chosen quest, opened if need be, or null.
func document() -> SeQuestDocument:
	var made: Quest = quest()
	if made == null:
		return null
	var found: SeQuestDocument = _documents.get(made.id)
	if found == null or found.quest != made:
		if found != null:
			services.documents.remove(found)
		found = SeQuestDocument.new(services.editor, made)
		_documents[made.id] = found
		services.documents.add(found)
		found.changed.connect(_emit)
	return found


## Whether the quest [param id] has changes not yet saved.
func is_unsaved(id: StringName) -> bool:
	var found: SeQuestDocument = _documents.get(id)
	return found != null and found.is_dirty()


## The two answers to a quest that changed on disk under unsaved edits: keep
## the panel's (the next save writes over the file), or take the file's.
func keep_mine() -> void:
	var open_document: SeQuestDocument = document()
	if open_document != null:
		open_document.keep_mine()


func take_theirs() -> void:
	var open_document: SeQuestDocument = document()
	if open_document != null and open_document.reload() != OK:
		services.say("Couldn't read %s." % open_document.title, true)


## Saves the chosen quest. Returns what to say.
func save() -> String:
	services.documents.gather()
	var open_document: SeQuestDocument = document()
	if open_document == null:
		return "No quest to save."
	var error: Error = open_document.save()
	if error == ERR_FILE_ALREADY_IN_USE:
		return "Not saved: %s changed on disk." % open_document.title
	if error != OK:
		return "Not saved: %s." % open_document.title
	return "Saved %s." % open_document.title


# ---- Quests and stages -------------------------------------------------------

## Makes a quest called [param title], saves it and chooses it. Returns what
## went wrong, or "".
func create_quest(title: String) -> String:
	var words: String = WorkspaceQuestIds.slug(title)
	if words.is_empty():
		return "Give the quest a name."
	var taken: PackedStringArray = PackedStringArray()
	for each: Quest in quests():
		taken.append(String(each.id))
	for file: String in DirAccess.get_files_at(catalog().folder):
		taken.append(file.get_basename())
	var made: Quest = Quest.new()
	made.id = StringName(WorkspaceQuestIds.unique(words, taken))
	made.title = title.strip_edges()
	var path: String = catalog().folder.path_join("%s.tres" % made.id)
	made.take_over_path(path)
	if ResourceSaver.save(made, path) != OK:
		return "Couldn't save the quest."
	services.editor.file_changed(path)
	services.catalog.clear()
	choose(made.id)
	return ""


## Adds a stage to the chosen quest and chooses it. Returns what went wrong.
func add_stage(title: String) -> String:
	if title.strip_edges().is_empty():
		return "Give the stage a name."
	var open_document: SeQuestDocument = document()
	if open_document == null:
		return "Make a quest first."
	var made: QuestStage = open_document.add_stage(title.strip_edges())
	choose(quest_id, made.id)
	return ""


func remove_stage(id: StringName) -> void:
	var at: int = _index_of(id)
	if at >= 0:
		document().remove_stage(at)
		if stage_id == id:
			choose(quest_id)


func move_stage(id: StringName, by: int) -> void:
	var at: int = _index_of(id)
	if at >= 0:
		document().move_stage(at, by)


## Sets a property of the chosen quest, one of its stages or actions.
func set_value(label: String, target: Resource, property: StringName, value: Variant) -> void:
	var open_document: SeQuestDocument = document()
	if open_document != null:
		open_document.set_value(label, target, property, value)


# ---- "Complete when" and "starts when" ----------------------------------------

## Everything a condition can wait for.
func check_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = []
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	for talker: SeCatalogQuests.Talker in catalog().talkers():
		found.append(SePickerItem.new("talked:%s" % talker.talk, talker.title,
				"Talk to someone here", String(talker.talk)))
	for spot: SeCatalogQuests.Spot in catalog().spots():
		if spot.waits_for != &"":
			found.append(SePickerItem.new("spot:%s" % spot.node_path, spot.title,
					"Use something here" if spot.used else "Walk in somewhere here",
					spot.node_path))
	for mark: SeCatalogQuests.Mark in catalog().marks():
		found.append(SePickerItem.new("mark:%s" % mark.node_path, mark.title,
				"Reach a mark here", String(mark.name)))
	for talk: SeCatalogStory.Talk in story.conversations():
		if not talk.remarks:
			found.append(SePickerItem.new("talked:%s" % talk.id, talk.title,
					"Finish a conversation", String(talk.id)))
	for talk: SeCatalogStory.Talk in story.conversations():
		if talk.remarks:
			continue
		for section: String in talk.sections:
			found.append(SePickerItem.new("section:%s.%s" % [talk.id, section],
					"%s › %s" % [talk.title, WorkspaceNames.words(section)],
					"Hear a section", "%s.%s" % [talk.id, section]))
	var items: Dictionary[StringName, String] = catalog().items()
	for id: StringName in items:
		found.append(SePickerItem.new("holds:%s" % id, items[id], "Have an item", String(id)))
	found.append_array(_flag_choices("flag:", "A flag"))
	return found


## Adds the choice [param id] of [method check_choices] to the condition
## [param property] of [param target]. Returns what went wrong, or "".
func pick_check(target: Resource, property: StringName, id: String) -> String:
	var kind: String = id.get_slice(":", 0)
	var rest: String = id.substr(kind.length() + 1)
	var part: WorkspaceCondition.Part = null
	match kind:
		"talked":
			part = WorkspaceCondition.part(WorkspaceCondition.TALKED, rest)
		"section":
			part = WorkspaceCondition.part(WorkspaceCondition.SECTION,
					rest.get_slice(".", 0), rest.get_slice(".", 1))
		"holds":
			part = WorkspaceCondition.part(WorkspaceCondition.HOLDS, rest)
		"flag":
			part = WorkspaceCondition.part(WorkspaceCondition.SET, rest)
		"spot":
			for spot: SeCatalogQuests.Spot in catalog().spots():
				if spot.node_path == rest and spot.waits_for != &"":
					part = WorkspaceCondition.part(WorkspaceCondition.SET,
							String(spot.waits_for))
		"mark":
			var flag: StringName = _trigger_at(rest)
			if flag != &"":
				part = WorkspaceCondition.part(WorkspaceCondition.SET, String(flag))
	if part == null:
		return "That isn't in this location any more."
	var open_document: SeQuestDocument = document()
	if open_document == null:
		return "Make a quest first."
	open_document.add_check(target, property, part)
	return ""


func remove_check(target: Resource, property: StringName, index: int) -> void:
	var open_document: SeQuestDocument = document()
	if open_document != null:
		open_document.remove_check(target, property, index)


## Makes a flag called [param title], registers it and makes the condition
## wait for it. Returns what went wrong, or "".
func add_new_flag_check(target: Resource, property: StringName, title: String) -> String:
	if WorkspaceQuestIds.slug(title).is_empty():
		return "Give the flag a name."
	var flag: StringName = new_flag_name(title)
	var before: String = target.get(property)
	var after: String = WorkspaceCondition.with_part(before,
			WorkspaceCondition.part(WorkspaceCondition.SET, String(flag)))
	return _edit_with_flag(
			"Wait for a new flag", flag, title, target, property, before, after)


# ---- "Then" ------------------------------------------------------------------

## Everything an action can do.
func action_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = []
	found.append_array(_flag_choices("set:", "Set a flag"))
	var items: Dictionary[StringName, String] = catalog().items()
	var givable: Array[StringName] = []
	for item: Resource in Catalog.load_default().items:
		givable.append(StringName(str(item.get(&"id"))))
	for id: StringName in givable:
		found.append(SePickerItem.new("give:%s" % id, _item_name(items, id),
				"Give an item", String(id)))
	for id: StringName in givable:
		found.append(SePickerItem.new("take:%s" % id, _item_name(items, id),
				"Take an item back", String(id)))
	for talk: SeCatalogStory.Talk in SeCatalogStory.of(services.catalog).conversations():
		if talk.remarks:
			continue
		for section: String in talk.sections:
			found.append(SePickerItem.new("play:%s.%s" % [talk.id, section],
					"%s › %s" % [talk.title, WorkspaceNames.words(section)],
					"Play a section", "%s.%s" % [talk.id, section]))
	var of_quest: Quest = quest()
	if of_quest != null:
		for moment: StringName in moments_in(of_quest.remarks):
			found.append(SePickerItem.new("says:%s" % moment,
					WorkspaceNames.words(String(moment)), "The lantern says", String(moment)))
	return found


## The action the choice [param id] of [method action_choices] makes, or null.
static func action_for(id: String) -> QuestAction:
	var kind: String = id.get_slice(":", 0)
	var rest: String = id.substr(kind.length() + 1)
	match kind:
		"set":
			var set_flag: SetFlagAction = SetFlagAction.new()
			set_flag.flag = StringName(rest)
			return set_flag
		"give", "take":
			var give: GiveItemAction = GiveItemAction.new()
			give.item = StringName(rest)
			give.take = kind == "take"
			return give
		"play":
			var play: PlaySectionAction = PlaySectionAction.new()
			play.cutscene = StringName(rest.get_slice(".", 0))
			play.section = StringName(rest.get_slice(".", 1))
			return play
		"says":
			var says: LanternSaysAction = LanternSaysAction.new()
			says.moment = StringName(rest)
			return says
	return null


## [method action_for] for an interaction point: with no quest to ask when it
## runs, a lantern line keeps the file it came from.
func point_action_for(id: String) -> QuestAction:
	var made: QuestAction = action_for(id)
	var says: LanternSaysAction = made as LanternSaysAction
	if says != null and quest() != null:
		says.file = quest().remarks
	return made


## Adds the choice [param id] to the actions [param property] of [param target].
func pick_action(target: Resource, property: StringName, id: String) -> void:
	var made: QuestAction = action_for(id)
	var open_document: SeQuestDocument = document()
	if made != null and open_document != null:
		open_document.add_action(target, property, made)


func remove_action(target: Resource, property: StringName, index: int) -> void:
	var open_document: SeQuestDocument = document()
	if open_document != null:
		open_document.remove_action(target, property, index)


## Makes a flag called [param title], registers it and adds an action setting it.
func add_new_flag_action(target: Resource, property: StringName, title: String) -> String:
	if WorkspaceQuestIds.slug(title).is_empty():
		return "Give the flag a name."
	var made: SetFlagAction = SetFlagAction.new()
	made.flag = new_flag_name(title)
	var before: Array[QuestAction] = target.get(property)
	var after: Array[QuestAction] = before.duplicate()
	after.append(made)
	return _edit_with_flag(
			"Set a new flag", made.flag, title, target, property, before, after)


# ---- Lantern hints -------------------------------------------------------------

## Who or where the lantern can lean toward.
func target_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = [SePickerItem.new("", "Nobody")]
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	for path: String in SeCatalogDomain.files_in(SeCatalogStory.PEOPLE, ".tres"):
		var id: String = path.get_file().get_basename()
		found.append(SePickerItem.new(id, story.person_name(StringName(id)), "People", id))
	for mark: SeCatalogQuests.Mark in catalog().marks():
		found.append(SePickerItem.new(String(mark.name), mark.title, "Marks here",
				String(mark.name)))
	return found


## The files of lantern lines the game reads.
func remarks_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = [SePickerItem.new("", "None")]
	for file: StringName in DialogueLibrary.REMARK_FILES:
		found.append(SePickerItem.new(String(file), WorkspaceNames.words(String(file)), "",
				String(file)))
	return found


## The moments the lantern has lines for in [param file].
func moments_in(file: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	if file == &"":
		return found
	for remark: Remark in DialogueLibrary.remarks(file):
		if not found.has(remark.moment):
			found.append(remark.moment)
	return found


func nudge_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = [SePickerItem.new("", "None")]
	var of_quest: Quest = quest()
	if of_quest != null:
		for moment: StringName in moments_in(of_quest.remarks):
			found.append(SePickerItem.new(String(moment), WorkspaceNames.words(String(moment)),
					"", String(moment)))
	return found


# ---- Problems ------------------------------------------------------------------

## A thing wrong with the chosen quest, in plain words.
class Problem extends RefCounted:
	var text: String
	## The stage it is about, or &"" for the quest itself.
	var stage: StringName


func problems() -> Array[Problem]:
	var found: Array[Problem] = []
	var made: Quest = quest()
	if made == null:
		return found
	var head: RegEx = RegEx.create_from_string("^stage '([^']*)'")
	catalog().game_catalog()
	for message: String in made.problems(catalog().registry()):
		var each: Problem = Problem.new()
		each.text = WorkspaceQuestWords.problem(message, made)
		var matched: RegExMatch = head.search(message)
		each.stage = StringName(matched.get_string(1)) if matched != null else &""
		found.append(each)
	return found


# ---- Interaction points --------------------------------------------------------

## What the open location is called for a new point: the selected part, else
## the whole location.
func point_place() -> Node:
	var root: Node = services.editor.edited_root()
	if root == null:
		return null
	var selected: Array[Node] = services.editor.selected_nodes()
	if selected.size() != 1:
		return root
	var chosen: Node = selected[0]
	if chosen is InteractionPoint:
		chosen = chosen.get_parent()
	# Only onto a part of this scene itself: not one inside a placed scene.
	if chosen != root and (not chosen is Node3D or chosen.owner != root):
		return root
	return chosen


## Puts a new point on the selected part and chooses it. Returns what went
## wrong, or "".
func new_point() -> String:
	var parent: Node = point_place()
	if parent == null:
		return "Open a location first."
	var root: Node = services.editor.edited_root()
	var scene: PackedScene = load(POINT_SCENE)
	var made: InteractionPoint = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	made.id = StoryEntityId.generate()
	made.name = "InteractionPoint"
	if parent != root:
		made.prompt = "Look at the %s" % WorkspaceNames.words(
				String(parent.name).to_snake_case()).to_lower()
	services.editor.add_node_undoably("New interaction point", parent, made,
			services.editor.edited_root(), false)
	choose_point(str(root.get_path_to(made)))
	return ""


## Sets a property of the chosen point, undoably.
func set_point(property: StringName, value: Variant) -> void:
	var made: InteractionPoint = point()
	if made != null:
		services.editor.set_undoably("Change the interaction point",
				services.editor.edited_root(), [[made, property, value]])


## Makes a flag called [param title] and has the chosen point set it. The
## registry line stays if the point's change is undone.
func set_point_new_flag(title: String) -> String:
	if WorkspaceQuestIds.slug(title).is_empty():
		return "Give the flag a name."
	if point() == null:
		return "That point isn't in this location any more."
	var flag: StringName = new_flag_name(title)
	if not _register(flag, title):
		return REGISTRY_FAILED
	set_point(&"done", flag)
	return ""


# ---- Flags -------------------------------------------------------------------

## A name for a new flag called [param title], for the location open.
func new_flag_name(title: String) -> StringName:
	var taken: PackedStringArray = PackedStringArray()
	for each: StringName in catalog().registry().flag_names():
		taken.append(String(each))
	return StringName(WorkspaceQuestIds.flag(title, services.workspace.location, taken))


func _register(flag: StringName, title: String) -> bool:
	var note: String = "%s (made in the Quest panel)." % title.strip_edges().trim_suffix(".")
	var error: Error = WorkspaceRegistry.new(registry_path).add(flag, note)
	services.catalog.clear()
	return error == OK


# The flag is listed first, so a quest never waits for or sets one that isn't.
# Returns what went wrong, or "".
func _edit_with_flag(label: String, flag: StringName, title: String, target: Resource,
		property: StringName, before: Variant, after: Variant) -> String:
	var open_document: SeQuestDocument = document()
	if open_document == null:
		return "No quest to change."
	if not _register(flag, title):
		return REGISTRY_FAILED
	open_document.edit(label, _apply_flag.bind(true, flag, title, target, property, after),
			_apply_flag.bind(false, flag, title, target, property, before))
	return ""


# Does or undoes an edit that comes with a new flag: the registry line follows.
func _apply_flag(add: bool, flag: StringName, title: String, target: Resource,
		property: StringName, value: Variant) -> void:
	if add:
		# Redone, it is listed again; if it can't be, the quest is left as it is.
		if not _register(flag, title):
			services.say(REGISTRY_FAILED, true)
			return
		target.set(property, value)
	else:
		target.set(property, value)
		WorkspaceRegistry.new(registry_path).remove(flag)
		services.catalog.clear()


func _flag_choices(prefix: String, group: String) -> Array[SePickerItem]:
	var found: Array[SePickerItem] = []
	var registry: StoryRegistry = catalog().registry()
	for flag: StringName in registry.flag_names():
		if StoryRegistry.is_family(flag):
			continue
		found.append(flag_item(prefix + String(flag), flag, group, registry.flags[flag]))
	found.append(SePickerItem.new(NEW_FLAG, "New flag…", group))
	return found


## A flag in a picker: grouped by the place its name starts with, which the name
## then leaves out so that it fits.
static func flag_item(id: String, flag: StringName, group: String, note: String) -> SePickerItem:
	var place: String = String(flag).get_slice("_", 0)
	if place in ["home", "ship", "cove"]:
		return SePickerItem.new(id, WorkspaceNames.words(String(flag).substr(place.length() + 1)),
				"%s: %s" % [group, place], note)
	return SePickerItem.new(id, WorkspaceNames.words(String(flag)), group, note)


# A story trigger at the mark at [param path], and the flag it sets. One made
# for that mark before is used again.
func _trigger_at(path: String) -> StringName:
	var root: Node = services.editor.edited_root()
	if root == null:
		return &""
	var mark: Node3D = root.get_node_or_null(NodePath(path)) as Node3D
	if mark == null:
		return &""
	var called: String = "Reach%s" % mark.name
	var there: StoryTrigger = root.get_node_or_null(NodePath(called)) as StoryTrigger
	if there != null and there.done != &"":
		return there.done
	var title: String = "Reached %s" % WorkspaceNames.words(String(mark.name).to_snake_case()) \
			.to_lower()
	var flag: StringName = new_flag_name(title)
	if not _register(flag, title):
		return &""
	var scene: PackedScene = load(TRIGGER_SCENE)
	var made: StoryTrigger = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	made.id = StoryEntityId.generate()
	made.name = called
	made.done = flag
	made.position = _position_in(root, mark)
	services.editor.add_node_undoably("Add a place to reach", root, made, root, false)
	return flag


static func _position_in(root: Node, part: Node3D) -> Vector3:
	var at: Transform3D = part.transform
	var above: Node = part.get_parent()
	while above != null and above != root:
		var holder: Node3D = above as Node3D
		if holder != null:
			at = holder.transform * at
		above = above.get_parent()
	return at.origin


static func _item_name(items: Dictionary[StringName, String], id: StringName) -> String:
	return items[id] if items.has(id) else String(id)


func _index_of(id: StringName) -> int:
	var of_quest: Quest = quest()
	if of_quest != null:
		for index: int in of_quest.stages.size():
			if of_quest.stages[index] != null and of_quest.stages[index].id == id:
				return index
	return -1


func _emit() -> void:
	changed.emit()


func _open_panel() -> void:
	services.show_panel(PANEL)


func _save_and_say() -> void:
	var said: String = save()
	services.say(said, not said.begins_with("Saved"))


func _new_point_and_show() -> void:
	var error: String = new_point()
	if error.is_empty():
		services.show_panel(PANEL)
	else:
		services.say(error, true)


func _play_chosen_stage() -> void:
	play_stage(quest_id, stage_id)


func _can_play_stage() -> bool:
	return view == View.STAGE and stage() != null and moment_for(quest_id, stage_id) != null


static func _play_at_key(id: StringName) -> StringName:
	return StringName("quest_play_from.%s" % id)


func _has_quest() -> bool:
	return quest() != null


func _can_save() -> bool:
	return quest() != null and is_unsaved(quest().id)


func _can_add_check() -> bool:
	return view != View.POINT and quest() != null


func _has_location() -> bool:
	return services.editor.edited_root() != null


func _can_show_point() -> bool:
	return view == View.POINT and point() != null


func _ask(what: StringName) -> void:
	services.show_panel(PANEL)
	asked.emit(what)
