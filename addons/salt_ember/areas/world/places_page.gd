@tool
class_name SeWorldPlacesPage
extends VBoxContainer
## World's first page: the open location, the ones opened lately, and its
## ground.

## The most recent locations listed here; the chooser has the rest.
const RECENT_SHOWN: int = 5

var _area: SeWorldPanel
var _card: SeCard
var _none: SeNotice
var _recent_heading: SeSectionHeader
var _recent: VBoxContainer
var _all: SeCommandButton
var _ground_heading: SeSectionHeader
var _ground: VBoxContainer
var _recent_shown: String = "-"
var _ground_shown: String = "-"


func _init(area: SeWorldPanel) -> void:
	_area = area
	var services: SeServices = area.services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_card = SeCard.new()
	add_child(_card)
	_none = SeNotice.new("No location is open.", services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND, services.editor,
			true))
	add_child(_none)
	_recent_heading = SeSectionHeader.new("Recent")
	add_child(_recent_heading)
	_recent = VBoxContainer.new()
	_recent.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(_recent)
	_all = SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND, services.editor,
			false, "All locations…")
	add_child(_all)
	_ground_heading = SeSectionHeader.new("Ground")
	add_child(_ground_heading)
	_ground = VBoxContainer.new()
	add_child(_ground)


func refresh() -> void:
	var open: bool = _area.has_location()
	_card.visible = open
	_none.visible = not open
	_all.visible = open
	_ground_heading.visible = open
	_ground.visible = open
	_refresh_recent()
	if open:
		_refresh_card()
		_refresh_ground()


func _refresh_card() -> void:
	var services: SeServices = _area.services
	var path: String = services.editor.edited_scene_path()
	var marks: int = _area.marks().size()
	var details: PackedStringArray = PackedStringArray()
	details.append("%d mark%s" % [marks, "" if marks == 1 else "s"])
	details.append("Painted look [b]%s[/b]" % ("on" if _area.painted_here() else "off"))
	_card.set_content("Location", _area.name_of(path), "\n".join(details))
	_card.set_actions(
			SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND, services.editor,
			true, "Open another…"))


func _refresh_recent() -> void:
	var services: SeServices = _area.services
	var current: String = services.editor.edited_scene_path()
	# The same places the chooser offers, so the two never disagree.
	var known: Dictionary[String, bool] = {}
	for place: SeCatalogPlaces.Location in SeCatalogPlaces.of(services.catalog).locations():
		known[place.path] = true
	var paths: PackedStringArray = PackedStringArray()
	for path: String in services.memory.recent_locations():
		if path != current and paths.size() < RECENT_SHOWN and known.has(path):
			paths.append(path)
	_recent_heading.visible = not paths.is_empty()
	_recent.visible = _recent_heading.visible
	# Rows are only remade when they differ, so a click is never lost to one.
	var signature: String = "\n".join(paths)
	if signature == _recent_shown:
		return
	_recent_shown = signature
	_empty(_recent)
	for path: String in paths:
		var row: SeListRow = SeListRow.new(_area.name_of(path), path.get_file().get_basename(),
				services.editor.icon(&"PackedScene"))
		row.one_click = true
		row.activated.connect(services.open_location.bind(path))
		_recent.add_child(row)


func _refresh_ground() -> void:
	var services: SeServices = _area.services
	var terrain: Node = _area.terrain_here()
	var text: String = ""
	var button: String = "Terrain tools"
	if terrain == null:
		text = "This location has no sculpted ground."
		var others: PackedStringArray = SeCatalogWorld.of(services.catalog).terrain_scenes()
		button = "Open %s" % (_area.name_of(others[0]) if not others.is_empty() else "the ground")
	elif not _area.is_own_ground(terrain):
		var home: Array[String] = _area.ground_home(terrain)
		var holder: String = _area.name_of(home[0]) if not home.is_empty() else "another location"
		text = "The ground here is part of %s." % holder
		button = "Open %s" % holder
	var signature: String = "%s|%s" % [text, button]
	if signature == _ground_shown:
		return
	_ground_shown = signature
	_empty(_ground)
	var tools: SeCommandButton = SeCommandButton.new(
			services.commands, SeWorldArea.TERRAIN, services.editor, false, button)
	if text.is_empty():
		_ground.add_child(tools)
	else:
		_ground.add_child(SeNotice.new(text, services.editor.icon(&"Info"), tools))


static func _empty(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
