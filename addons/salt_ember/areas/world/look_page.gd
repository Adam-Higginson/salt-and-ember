@tool
class_name SeWorldLookPage
extends VBoxContainer
## World's third page: the open location in other light and weather. Clicking a
## look previews it in the 3D view; applying it is a separate, undoable step.

const GROUPS: PackedStringArray = [
	WorldLook.SKY, WorldLook.EVENING, WorldLook.TIME, WorldLook.WEATHER,
]

var _area: SeWorldPanel
var _none: SeNotice
var _banner: SeBanner
var _painted_heading: SeSectionHeader
var _painted: HFlowContainer
var _painted_view: SeCommandButton
var _painted_here: SeCommandButton
var _list: VBoxContainer
var _rows: Dictionary[String, SeListRow] = {}
var _looks: Dictionary[String, WorldLook] = {}
var _listed: String = "-"
var _banner_shown: String = "-"


func _init(area: SeWorldPanel) -> void:
	_area = area
	var services: SeServices = area.services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_none = SeNotice.new("Open a location to see it in other light and weather.",
			services.editor.icon(&"Info"), SeCommandButton.new(
			services.commands, SeDockView.LOCATION_COMMAND, services.editor, true))
	add_child(_none)
	_banner = SeBanner.new()
	add_child(_banner)
	_painted_heading = SeSectionHeader.new("Painted look")
	add_child(_painted_heading)
	_painted = HFlowContainer.new()
	_painted.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	_painted.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	add_child(_painted)
	_painted_view = SeCommandButton.new(
			services.commands, SeWorldArea.PAINTED_VIEW, services.editor)
	_painted.add_child(_painted_view)
	_painted_here = SeCommandButton.new(
			services.commands, SeWorldArea.PAINTED_HERE, services.editor)
	_painted.add_child(_painted_here)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(_list)


func refresh() -> void:
	var open: bool = _area.has_location()
	_none.visible = not open
	_painted_heading.visible = open
	_painted.visible = open
	_list.visible = open
	_banner.visible = false
	if not open:
		return
	_painted_view.text = "Hide in the 3D view" if _area.is_painted_view() else "Show in the 3D view"
	_painted_here.text = (
			"Turn off in this location" if _area.painted_here() else "Turn on in this location")
	_refresh_looks()
	_refresh_banner()


func _refresh_looks() -> void:
	var services: SeServices = _area.services
	var found: Array[WorldLook] = WorldLooks.for_scene(services.editor.edited_root(),
			SeCatalogWorld.of(services.catalog).skies())
	_looks.clear()
	var ids: PackedStringArray = PackedStringArray([services.editor.edited_scene_path()])
	for look: WorldLook in found:
		_looks[look.id] = look
		ids.append(look.id)
	var signature: String = ",".join(ids)
	if signature != _listed:
		_listed = signature
		_make_rows(found)
	var shown: WorldLook = _area.previewing()
	for id: String in _rows:
		var look: WorldLook = _looks[id]
		var row: SeListRow = _rows[id]
		var said: String = "in use" if look.is_applied() else ""
		if row.secondary() != said:
			row.set_content(look.title, said, _icon_of(look.group))
		row.selected = shown != null and shown.id == id


func _make_rows(found: Array[WorldLook]) -> void:
	var services: SeServices = _area.services
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	var grouped: Dictionary[String, bool] = {}
	for group: String in GROUPS:
		for look: WorldLook in found:
			if look.group != group:
				continue
			if not grouped.has(group):
				grouped[group] = true
				_list.add_child(SeSectionHeader.new(group))
			var row: SeListRow = SeListRow.new(look.title, "", _icon_of(group))
			row.one_click = true
			row.activated.connect(_on_look.bind(look.id))
			_list.add_child(row)
			_rows[look.id] = row
	var light: bool = grouped.size() > (1 if grouped.has(WorldLook.WEATHER) else 0)
	if not light:
		_list.add_child(SeNotice.new("This location has no sky of its own to change.",
				services.editor.icon(&"Info"), SeCommandButton.new(
				services.commands, SeWorldArea.OPEN_SEA, services.editor)))
	if not grouped.has(WorldLook.WEATHER):
		_list.add_child(SeSectionHeader.new(WorldLook.WEATHER))
		# One button to the sea is enough when there is nothing here at all.
		var button: SeCommandButton = null
		if light:
			button = SeCommandButton.new(
					services.commands, SeWorldArea.OPEN_SEA, services.editor)
		_list.add_child(SeNotice.new("This location has no weather.",
				services.editor.icon(&"Info"), button))


func _refresh_banner() -> void:
	var services: SeServices = _area.services
	var look: WorldLook = _area.previewing()
	if look == null:
		_banner_shown = "-"
		return
	_banner.visible = true
	# The one in the list is made from the location as it is now.
	var now: WorldLook = _looks.get(look.id, look)
	var applied: bool = now.is_applied()
	var text: String = "Previewing %s. Nothing is saved." % look.title
	if applied:
		text = "%s is what this location uses." % look.title
	if not look.note.is_empty():
		text += "\n" + look.note
	if text == _banner_shown:
		return
	_banner_shown = text
	var apply: SeCommandButton = SeCommandButton.new(
			services.commands, SeWorldArea.APPLY_LOOK, services.editor, true)
	var stop: SeCommandButton = SeCommandButton.new(
			services.commands, SeWorldArea.STOP_PREVIEW, services.editor)
	var choices: Array[Button] = [apply, stop]
	_banner.set_content(text, choices)


func _icon_of(group: String) -> Texture2D:
	match group:
		WorldLook.SKY:
			return _area.services.editor.icon(&"Sky")
		WorldLook.WEATHER:
			return _area.services.editor.icon(&"GPUParticles3D")
	return _area.services.editor.icon(&"DirectionalLight3D")


func _on_look(id: String) -> void:
	var shown: WorldLook = _area.previewing()
	if shown != null and shown.id == id:
		_area.preview_look(null)
	else:
		var look: WorldLook = _looks.get(id)
		_area.preview_look(look)
