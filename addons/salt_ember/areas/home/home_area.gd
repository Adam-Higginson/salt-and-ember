@tool
class_name SeHomeArea
extends SeArea
## Home: where you left off, the story at a glance (chapters and problems),
## what you can do (by activity) and the keys. It offers only what is there: an
## area that isn't built offers nothing.

const ORDER: int = 10
const TITLE: String = "Home"
const ICON: String = "Favorites"

const CONTINUE_COMMAND: StringName = &"home.continue"
const STORY: StringName = &"story"
const STUDIO: StringName = &"studio"
## What Home offers of the other areas' activities, in this order:
## [code]label[/code], [code]icon[/code], the [code]area[/code] that must be
## there, and, if not just showing it, the [code]command[/code] to run.
const ACTIVITIES: Array[Dictionary] = [
	{"label": "Compose a shot", "icon": "Camera3D", "area": &"direct"},
	{"label": "Write a conversation", "icon": "Edit", "area": &"story",
			"command": &"story.write"},
	{"label": "Play from a moment", "icon": "Play", "area": &"play"},
	{"label": "Add music", "icon": "AudioStreamPlayer", "area": &"audio"},
	{"label": "Make a quest", "icon": "CheckBox", "area": &"story",
			"needs": "res://addons/salt_ember/quests/quests_section.gd"},
]

var _card: SeCard
var _nothing: SeNotice
var _story_heading: SeSectionHeader
var _story: VBoxContainer
var _studio_heading: SeSectionHeader
var _studio: VBoxContainer
var _entries_heading: SeSectionHeader
var _entries: VBoxContainer
var _keys_heading: SeSectionHeader
var _keys: VBoxContainer


func setup(shared: SeServices) -> void:
	super(shared)
	services.problems.changed.connect(mark_stale)
	services.studio.changed.connect(mark_stale)


func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(CONTINUE_COMMAND, "Continue", _continue)
			.with_icon(&"ArrowRight").with_tooltip("go back to where you left off")
			.when(services.memory.has_a_place))


func _build() -> void:
	add_child(SeSectionHeader.new("Where you left off"))
	_card = SeCard.new()
	add_child(_card)
	_card.set_actions(SeCommandButton.new(
			services.commands, CONTINUE_COMMAND, services.editor, true))
	_nothing = SeNotice.new("Nothing to carry on yet. Open a location and your place is kept.",
			services.editor.icon(&"Info"), SeCommandButton.new(
			services.commands, SeDockView.LOCATION_COMMAND, services.editor))
	add_child(_nothing)
	_story_heading = SeSectionHeader.new("The story")
	add_child(_story_heading)
	_story = _list()
	_studio_heading = SeSectionHeader.new("Your studio")
	add_child(_studio_heading)
	_studio = _list()
	_entries_heading = SeSectionHeader.new("What would you like to do?")
	add_child(_entries_heading)
	_entries = _list()
	_keys_heading = SeSectionHeader.new("Keys")
	add_child(_keys_heading)
	_keys = _list()


func _refresh() -> void:
	_refresh_card()
	_refresh_story()
	_refresh_studio()
	_refresh_entries()
	_refresh_keys()


func _list() -> VBoxContainer:
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(list)
	return list


func _refresh_card() -> void:
	var memory: SeMemory = services.memory
	_card.visible = memory.has_a_place()
	_nothing.visible = not _card.visible
	if not _card.visible:
		return
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	var location: String = memory.text(SeMemory.LOCATION)
	var place: String = ""
	if not location.is_empty():
		place = SeCatalogPlaces.of(services.catalog).name_of(location)
	var kicker: String = "Location"
	var title: String = place
	var details: PackedStringArray = PackedStringArray()
	var talk: SeCatalogStory.Talk = story.conversation(
			StringName(memory.text(SeMemory.CONVERSATION)))
	var moment: SeCatalogStory.Moment = story.moment(StringName(memory.text(SeMemory.MOMENT)))
	if talk != null:
		kicker = "Conversation"
		title = talk.title
		var section: String = memory.text(SeMemory.SECTION)
		if not section.is_empty() and section != "start":
			details.append("Section [b]%s[/b]" % WorkspaceNames.words(section))
	elif moment != null:
		kicker = "Moment"
		title = moment.title
	if moment != null and title != moment.title:
		details.append("From [b]%s[/b]" % moment.title)
	if not place.is_empty() and title != place:
		details.append("In [b]%s[/b]" % place)
	var selected: String = memory.selection()
	var move: String = memory.timeline()
	if not move.is_empty():
		details.append("Timeline [b]%s[/b]" % _move_words(move))
	elif not selected.is_empty():
		details.append("Selected [b]%s[/b]" % WorkspaceNames.words(selected.get_file()))
	var last_area: SeAreaRegistry.Info = _area_info(StringName(memory.text(SeMemory.AREA)))
	if last_area != null:
		details.append("Last in [b]%s[/b]" % last_area.title)
	_card.set_content(kicker, title, "\n".join(details))


# The chapters, and one line for the problems: both lead to Story.
func _refresh_story() -> void:
	_clear(_story)
	var there: bool = _area_info(STORY) != null
	_story_heading.visible = there
	_story.visible = there
	if not there:
		return
	services.problems.check_if_never()
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	for heading: String in story.headings():
		var count: int = story.moments_under(heading).size()
		var row: SeListRow = SeListRow.new(heading,
				"%d moment%s" % [count, "" if count == 1 else "s"],
				services.editor.icon(&"Script"))
		row.one_click = true
		row.activated.connect(services.show_area.bind(STORY))
		_story.add_child(row)
	var problems: SeProblems = services.problems
	var icon_name: StringName = &"Reload"
	if not problems.is_checking() and problems.state == SeProblems.State.CHECKED:
		icon_name = &"StatusSuccess" if problems.error_count() == 0 else &"StatusError"
	elif problems.state == SeProblems.State.FAILED:
		icon_name = &"StatusWarning"
	var said: String = SeStoryArea.problem_summary(problems, Time.get_unix_time_from_system())
	# The row's icon already says whether all is well.
	var line: SeMessageRow = SeMessageRow.new(said.trim_prefix("✓ "), "",
			services.editor.icon(icon_name))
	line.activated.connect(services.commands.run.bind(SeStoryArea.PROBLEMS_COMMAND))
	_story.add_child(line)


# One line for the workspace's checkpoint, backup and updates: it leads to
# Studio. Elsewhere there is nothing to say.
func _refresh_studio() -> void:
	_clear(_studio)
	var studio: SeStudio = services.studio
	var there: bool = _area_info(STUDIO) != null and studio.available()
	var said: String = ""
	if there:
		studio.refresh_if_old()
		studio.look_if_old()
		said = studio.summary_line()
	_studio_heading.visible = not said.is_empty()
	_studio.visible = _studio_heading.visible
	if said.is_empty():
		return
	var icon_name: StringName = &"StatusWarning" if studio.needs_attention() else &"StatusSuccess"
	var line: SeMessageRow = SeMessageRow.new(said, "", services.editor.icon(icon_name))
	line.activated.connect(services.show_area.bind(STUDIO))
	_studio.add_child(line)


func _refresh_entries() -> void:
	_clear(_entries)
	var offered: Dictionary[String, bool] = {}
	for activity: Dictionary in ACTIVITIES:
		var area_id: StringName = activity["area"]
		var info: SeAreaRegistry.Info = _area_info(area_id)
		var needs: String = activity.get("needs", "")
		if info == null or (not needs.is_empty() and not ResourceLoader.exists(needs)):
			continue
		var command: StringName = activity.get("command", &"")
		var action: Callable = services.show_area.bind(area_id)
		if command != &"":
			action = services.commands.run.bind(command)
		var label: String = activity["label"]
		var icon_name: String = activity["icon"]
		_add_entry(label, icon_name, info.title, action)
		offered[label] = true
	for info: SeAreaRegistry.Info in services.areas:
		for entry: Dictionary in info.entries:
			var label: String = entry.get("label", "")
			if offered.has(label):
				continue
			var icon_name: String = entry.get("icon", String(info.icon))
			_add_entry(label, icon_name, info.title, services.show_area.bind(info.id))
	_entries_heading.visible = _entries.get_child_count() > 0
	_entries.visible = _entries_heading.visible


func _add_entry(label: String, icon_name: String, where: String, action: Callable) -> void:
	var row: SeListRow = SeListRow.new(label, where,
			services.editor.icon(StringName(icon_name)))
	row.one_click = true
	row.activated.connect(action)
	_entries.add_child(row)


func _refresh_keys() -> void:
	_clear(_keys)
	for command: SeCommand in services.commands.all():
		if command.keys == KEY_NONE:
			continue
		var row: SeListRow = SeListRow.new(command.label, command.key_text())
		row.activated.connect(services.commands.run.bind(command.id))
		_keys.add_child(row)
	_keys_heading.visible = _keys.get_child_count() > 0
	_keys.visible = _keys_heading.visible


func _continue() -> void:
	var memory: SeMemory = services.memory
	# Read it all first: opening the location records the new place.
	var location: String = memory.text(SeMemory.LOCATION)
	var selected: String = memory.selection()
	var move: String = memory.timeline()
	var moment: String = memory.text(SeMemory.MOMENT)
	var conversation: String = memory.text(SeMemory.CONVERSATION)
	var section: String = memory.text(SeMemory.SECTION)
	var last_area: String = memory.text(SeMemory.AREA)
	if not move.is_empty():
		if not services.show_timeline(location, selected, StringName(move), _move_words(move)):
			return
	elif not location.is_empty() and not services.open_location(location, selected):
		return
	if not moment.is_empty():
		services.workspace.set_moment(StringName(moment))
	if not conversation.is_empty():
		services.workspace.set_conversation(
				StringName(conversation), StringName(section if not section.is_empty() else "start"))
	if _area_info(StringName(last_area)) != null:
		services.show_area(StringName(last_area))
	# The Script panel, if there is one, shows the conversation you were in. Not
	# in Notepad: Continue shouldn't open another program. And not over the
	# Animation panel, if you left on a timeline: they share the bottom.
	if move.is_empty() and not conversation.is_empty() \
			and services.commands.find(SeServices.SCRIPT_COMMAND) != null:
		services.open_conversation(StringName(conversation),
				StringName(section if not section.is_empty() else "start"))
	services.say("Back where you left off.")


func _area_info(id: StringName) -> SeAreaRegistry.Info:
	for info: SeAreaRegistry.Info in services.areas:
		if info.id == id and id != SeDockView.HOME:
			return info
	return null


# A move can be "library/move": only the move's own name is said.
static func _move_words(move: String) -> String:
	return WorkspaceNames.words(move.get_file())


static func _clear(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
