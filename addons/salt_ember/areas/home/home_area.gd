@tool
class_name SeHomeArea
extends SeArea
## Home: where you left off, what you can do (by activity) and the keys. It
## offers only what is there: an area that isn't built offers nothing.

const ORDER: int = 10
const TITLE: String = "Home"
const ICON: String = "Favorites"

const CONTINUE_COMMAND: StringName = &"home.continue"

var _card: SeCard
var _nothing: SeNotice
var _entries_heading: SeSectionHeader
var _entries: VBoxContainer
var _keys_heading: SeSectionHeader
var _keys: VBoxContainer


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
	_entries_heading = SeSectionHeader.new("What would you like to do?")
	add_child(_entries_heading)
	_entries = _list()
	_keys_heading = SeSectionHeader.new("Keys")
	add_child(_keys_heading)
	_keys = _list()


func _refresh() -> void:
	_refresh_card()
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
	var selected: String = memory.text(SeMemory.SELECTION)
	if not selected.is_empty():
		details.append("Selected [b]%s[/b]" % WorkspaceNames.words(selected.get_file()))
	var last_area: SeAreaRegistry.Info = _area_info(StringName(memory.text(SeMemory.AREA)))
	if last_area != null:
		details.append("Last in [b]%s[/b]" % last_area.title)
	_card.set_content(kicker, title, "\n".join(details))


func _refresh_entries() -> void:
	_clear(_entries)
	for info: SeAreaRegistry.Info in services.areas:
		for entry: Dictionary in info.entries:
			var label: String = entry.get("label", "")
			var icon_name: String = entry.get("icon", String(info.icon))
			var row: SeListRow = SeListRow.new(label, info.title,
					services.editor.icon(StringName(icon_name)))
			row.one_click = true
			row.activated.connect(services.show_area.bind(info.id))
			_entries.add_child(row)
	_entries_heading.visible = _entries.get_child_count() > 0
	_entries.visible = _entries_heading.visible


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
	var selected: String = memory.text(SeMemory.SELECTION)
	var moment: String = memory.text(SeMemory.MOMENT)
	var conversation: String = memory.text(SeMemory.CONVERSATION)
	var section: String = memory.text(SeMemory.SECTION)
	var last_area: String = memory.text(SeMemory.AREA)
	if not location.is_empty() and not services.open_location(location, selected):
		return
	if not moment.is_empty():
		services.workspace.set_moment(StringName(moment))
	if not conversation.is_empty():
		services.workspace.set_conversation(
				StringName(conversation), StringName(section if not section.is_empty() else "start"))
	if _area_info(StringName(last_area)) != null:
		services.show_area(StringName(last_area))
	services.say("Back where you left off.")


func _area_info(id: StringName) -> SeAreaRegistry.Info:
	for info: SeAreaRegistry.Info in services.areas:
		if info.id == id and id != SeDockView.HOME:
			return info
	return null


static func _clear(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
