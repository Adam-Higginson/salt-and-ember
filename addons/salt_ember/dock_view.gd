@tool
class_name SeDockView
extends VBoxContainer
## What's inside the dock: a header (brand, the open location, unsaved work),
## the area tabs, the area shown, and the footer status line.

const LOCATION_COMMAND: StringName = &"dock.location"
const HOME: StringName = &"home"
## The most of a location's name the header chip shows.
const CHIP_LETTERS: int = 18

var _services: SeServices
var _areas: Dictionary[StringName, SeArea] = {}
var _tabs: Dictionary[StringName, Button] = {}
var _current: StringName = &""
var _location: Button
var _unsaved: Label
var _playing: Label
var _save_banner: SeBanner
var _tab_bar: HBoxContainer
var _host: VBoxContainer
var _picker: SePicker
var _status: SeStatusLine


func _init(services: SeServices) -> void:
	_services = services
	name = "SaltEmber"
	custom_minimum_size.x = SeStyle.px(SeStyle.DOCK_WIDTH)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 0)
	apply_theme()
	_build_header()
	_build_save_banner()
	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override(&"separation", 0)
	add_child(_tab_bar)
	_build_host()
	_status = SeStatusLine.new()
	add_child(_status)
	_picker = SePicker.new()
	_picker.picked.connect(_on_location_picked)
	add_child(_picker)
	_register_commands()
	_build_areas()
	services.area_requested.connect(show_area)
	services.status_message.connect(_status.say)
	services.workspace.location_changed.connect(_on_location_changed)
	services.documents.changed.connect(refresh_saved)
	services.link.running_changed.connect(_show_playing.unbind(1))
	services.link.moment_changed.connect(_show_playing.unbind(1))
	services.link.now_changed.connect(_show_playing)
	services.save_first.asked.connect(_on_save_asked)
	services.save_first.settled.connect(_on_save_settled)
	services.studio.changed.connect(_show_studio)
	if services.studio.is_workspace() and services.commands.find(SeStudio.CHECKPOINT_COMMAND) != null:
		_status.set_action(SeCommandButton.new(
				services.commands, SeStudio.CHECKPOINT_COMMAND, services.editor))
	_on_location_changed(services.workspace.location)
	show_area(HOME)


## Takes the editor theme's current fonts and colours.
func apply_theme() -> void:
	theme = SeStyle.build_theme(_services.editor.theme())


## The areas there are tabs for, in tab order.
func area_ids() -> Array[StringName]:
	var found: Array[StringName] = []
	for info: SeAreaRegistry.Info in _services.areas:
		found.append(info.id)
	return found


func current_area() -> StringName:
	return _current


func area(id: StringName) -> SeArea:
	return _areas.get(id)


## Shows the area [param id], building it if it's the first time.
func show_area(id: StringName) -> void:
	if not _areas.has(id):
		_services.say("There's no %s area yet." % id, true)
		return
	_current = id
	for other: StringName in _areas:
		_areas[other].visible = other == id
		_tabs[other].set_pressed_no_signal(other == id)
	if id != HOME:
		# Home is where you come back to, so it isn't what you were doing.
		_services.memory.remember(SeMemory.AREA, String(id))
	_open_current()


## Checks the unsaved dot and the footer again.
func refresh_saved() -> void:
	var documents: PackedStringArray = _services.documents.unsaved_titles()
	var scenes: bool = _services.editor.has_unsaved_scenes()
	_status.set_saved(documents, scenes)
	_unsaved.visible = scenes or not documents.is_empty()
	_services.saved_state_checked.emit()


## The location chooser the header opens.
func location_picker() -> SePicker:
	return _picker


## The question "save all first?", when it's up.
func save_banner() -> SeBanner:
	return _save_banner


## What the location chooser offers: the ones opened lately first, then the
## rest by name.
func location_items() -> Array[SePickerItem]:
	var places: Array[SeCatalogPlaces.Location] = (
			SeCatalogPlaces.of(_services.catalog).locations())
	var recent: PackedStringArray = _services.memory.recent_locations()
	var items: Array[SePickerItem] = []
	var first: Array[SePickerItem] = []
	for path: String in recent:
		for place: SeCatalogPlaces.Location in places:
			if place.path == path:
				first.append(_location_item(place, "Recent"))
	var group: String = "All" if not first.is_empty() else ""
	for place: SeCatalogPlaces.Location in places:
		if not recent.has(place.path):
			items.append(_location_item(place, group))
	return first + items


static func _location_item(place: SeCatalogPlaces.Location, group: String) -> SePickerItem:
	return SePickerItem.new(place.path, place.title, group, place.path.get_file().get_basename())


## The chooser that is open (an area's own, or the location chooser): the one a
## script or test is working with.
func open_picker() -> SePicker:
	for node: Node in find_children("*", "PopupPanel", true, false):
		var picker: SePicker = node as SePicker
		if picker != null and picker.visible:
			return picker
	return _picker


## What can be seen in the dock, as data: for the [code]Driver[/code] and tests.
func report() -> Dictionary:
	var items: Array[Dictionary] = []
	if _save_banner.visible:
		items.append(_save_banner.se_report())
	if _areas.has(_current):
		_collect(_areas[_current], items)
	var tabs: Array[String] = []
	for id: StringName in area_ids():
		tabs.append(String(id))
	return {
		"area": String(_current), "tabs": tabs, "location": _location.text,
		"unsaved_dot": _unsaved.visible, "items": items,
		"playing": _playing.visible,
		"picker": open_picker().se_report(), "status": _status.se_report(),
		"size": [roundi(size.x), roundi(size.y)], "on_screen": is_visible_in_tree(),
	}


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_open_current.call_deferred()
		refresh_saved.call_deferred()


func _shortcut_input(event: InputEvent) -> void:
	# The plugin handles keys in the main window; this is for a floating dock.
	if _services.commands.handle_key(event):
		get_viewport().set_input_as_handled()


func _open_current() -> void:
	# An area is only built once it can be seen.
	if _areas.has(_current) and is_visible_in_tree():
		_areas[_current].open()


func _build_header() -> void:
	var header: PanelContainer = PanelContainer.new()
	header.theme_type_variation = &"SeHeader"
	add_child(header)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	header.add_child(line)
	var brand: Label = Label.new()
	brand.theme_type_variation = &"SeBrand"
	brand.text = "◆ Salt & Ember"
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(brand)
	_unsaved = Label.new()
	_unsaved.theme_type_variation = &"SeUnsaved"
	_unsaved.text = "●"
	_unsaved.tooltip_text = "Something isn't saved yet."
	_unsaved.mouse_filter = Control.MOUSE_FILTER_PASS
	_unsaved.visible = false
	line.add_child(_unsaved)
	_playing = Label.new()
	_playing.theme_type_variation = &"SeOk"
	_playing.text = "▶"
	_playing.tooltip_text = "The game is running."
	_playing.mouse_filter = Control.MOUSE_FILTER_PASS
	_playing.visible = false
	line.add_child(_playing)
	_location = Button.new()
	_location.theme_type_variation = &"SeChip"
	_location.pressed.connect(func() -> void: _services.commands.run(LOCATION_COMMAND))
	line.add_child(_location)


func _build_save_banner() -> void:
	_save_banner = SeBanner.new()
	_save_banner.visible = false
	add_child(_save_banner)


# The game running shows in the header, and the status line says what's on.
func _show_playing() -> void:
	var link: SeLink = _services.link
	_playing.visible = link.running
	if not link.running:
		_status.set_segment(&"playing", "")
		return
	var story: SeCatalogStory = SeCatalogStory.of(_services.catalog)
	var talk: SeCatalogStory.Talk = story.conversation(
			StringName(str(link.now.get("conversation", ""))))
	var moment: SeCatalogStory.Moment = story.moment(link.moment)
	_status.set_segment(&"playing", WorkspaceNowPlaying.summary(link.now,
			talk.title if talk != null else "", moment.title if moment != null else ""))


# The footer's last checkpoint and backup, in the user's workspace.
func _show_studio() -> void:
	_status.set_segment(&"checkpoint", _services.studio.checkpoint_segment())
	_status.set_segment(&"backup", _services.studio.backup_segment())


func _on_save_asked(names: PackedStringArray, doing: String) -> void:
	var save: Button = Button.new()
	save.theme_type_variation = &"SePrimary"
	save.text = "Save all and continue"
	save.pressed.connect(_services.save_first.save_all_and_continue)
	var stop: Button = Button.new()
	stop.text = "Cancel"
	stop.pressed.connect(_services.save_first.cancel)
	var choices: Array[Button] = [save, stop]
	_save_banner.set_content("Not saved yet: %s. Save everything before %s?"
			% [", ".join(names), doing], choices)
	_save_banner.visible = true
	_services.commands.run(&"dock.show")


func _on_save_settled() -> void:
	_save_banner.visible = false


func _build_host() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# So an area that wants the whole height can take it.
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, SeStyle.px(SeStyle.SPACE_S))
	scroll.add_child(margin)
	_host = VBoxContainer.new()
	margin.add_child(_host)


func _register_commands() -> void:
	_services.commands.add(SeCommand.new(LOCATION_COMMAND, "Choose a location…",
			_open_location_picker).with_icon(&"PackedScene").with_tooltip("open another place"))


func _build_areas() -> void:
	var group: ButtonGroup = ButtonGroup.new()
	for info: SeAreaRegistry.Info in _services.areas:
		var made: SeArea = info.area_script.new()
		made.name = String(info.id).capitalize()
		made.visible = false
		made.setup(_services)
		made.register_commands(_services.commands)
		_host.add_child(made)
		_areas[info.id] = made
		var key: int = KEY_MASK_ALT | KEY_MASK_SHIFT | (KEY_0 + info.order / 10)
		var command: SeCommand = _services.commands.add(SeCommand.new(
				StringName("area.%s" % info.id), "Show %s" % info.title,
				_services.show_area.bind(info.id)).with_icon(info.icon).with_keys(key))
		var tab: Button = Button.new()
		tab.theme_type_variation = &"SeTab"
		tab.toggle_mode = true
		tab.button_group = group
		tab.text = info.title
		tab.icon = _services.editor.icon(info.icon)
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.clip_text = true
		tab.tooltip_text = command.hint()
		tab.pressed.connect(show_area.bind(info.id))
		_tab_bar.add_child(tab)
		_tabs[info.id] = tab


func _open_location_picker() -> void:
	var started: int = SePerf.start()
	_picker.set_items(location_items())
	if _location.is_visible_in_tree():
		_picker.open_under(_location)
	SePerf.report("location chooser", started)


func _on_location_picked(path: String) -> void:
	_services.open_location(path)


func _on_location_changed(path: String) -> void:
	var title: String = "No location open"
	if not path.is_empty():
		title = SeCatalogPlaces.of(_services.catalog).name_of(path)
	# The chip is as wide as its text, so a long name is cut here.
	var short: String = title
	if title.length() > CHIP_LETTERS:
		short = title.left(CHIP_LETTERS - 1).strip_edges() + "…"
	_location.text = "%s ▾" % short
	_location.tooltip_text = "%s\nClick to open another location." % title


static func _collect(node: Node, into: Array[Dictionary]) -> void:
	var control: Control = node as Control
	if control != null and not control.visible:
		return
	if node.has_method(&"se_report"):
		var said: Dictionary = node.call(&"se_report")
		into.append(said)
		return
	for child: Node in node.get_children():
		_collect(child, into)
