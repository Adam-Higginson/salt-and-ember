@tool
class_name SeWorldAddPage
extends VBoxContainer
## World's second page: what you can put into the open location. Choose a
## character or a prop and place it, or drag a prop into the 3D view.

const START: StringName = &"greybox"

var _area: SeWorldArea
var _none: SeNotice
var _card: SeCard
var _characters_heading: SeSectionHeader
var _characters: VBoxContainer
var _assets_heading: SeSectionHeader
var _browser: SeBrowser
var _rows: Dictionary[StringName, SeListRow] = {}
var _category: StringName = START
var _listed: String = "-"


func _init(area: SeWorldArea) -> void:
	_area = area
	var services: SeServices = area.services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_none = SeNotice.new("Open a location to add things to it.", services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND, services.editor,
			true))
	add_child(_none)
	_card = SeCard.new()
	add_child(_card)
	_characters_heading = SeSectionHeader.new("Characters")
	add_child(_characters_heading)
	_characters = VBoxContainer.new()
	_characters.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(_characters)
	_assets_heading = SeSectionHeader.new("Props and assets")
	add_child(_assets_heading)
	_browser = SeBrowser.new()
	_browser.pictures = services.editor.preview
	_browser.drag_data = _drag_data
	_browser.chosen.connect(_on_asset_chosen)
	_browser.activated.connect(_on_asset_activated)
	_browser.category_chosen.connect(_on_category_chosen)
	add_child(_browser)


## The library of props and assets, for the driver and tests.
func browser() -> SeBrowser:
	return _browser


func refresh() -> void:
	var open: bool = _area.has_location()
	_none.visible = not open
	_card.visible = open
	_refresh_characters()
	_refresh_assets()
	if open:
		_refresh_card()


func _refresh_card() -> void:
	var services: SeServices = _area.services
	var thing: RefCounted = _area.chosen()
	if thing == null:
		_card.set_content("To place", "Nothing chosen",
				"Click a character or a prop below. Props can also be dragged into the 3D view.")
		_card.set_actions(null)
		return
	var title: String = ""
	var kicker: String = "To place"
	var details: PackedStringArray = PackedStringArray()
	var others: Array[Button] = [
		SeCommandButton.new(services.commands, SeWorldArea.PLACE_MARK, services.editor),
	]
	var placeable: bool = true
	if thing is SeCatalogWorld.Character:
		var person: SeCatalogWorld.Character = thing
		title = person.title
		kicker = "Character"
		if is_here(person):
			details.append("Already in this location. Placing makes a second one.")
	else:
		var asset: SeCatalogWorld.Asset = thing
		title = asset.title
		kicker = "Prop"
		placeable = asset.placeable
		others.append(SeCommandButton.new(
				services.commands, SeWorldArea.SHOW_FILE, services.editor))
	if not placeable:
		kicker = "Material"
		details.append("Drag it onto a shape in the 3D view.")
	else:
		var parent: Node = _area.parent_for_next()
		if parent != null and parent != services.editor.edited_root():
			details.append("Goes in [b]%s[/b]" % WorkspaceNames.words(String(parent.name)))
		if _area.marks().is_empty():
			details.append("This location has no marks.")
	_card.set_content(kicker, title, "\n".join(details))
	_card.set_actions(SeCommandButton.new(
			services.commands, SeWorldArea.PLACE_CENTRE, services.editor, true), others)


## Whether [param person] already stands somewhere in the open location.
func is_here(person: SeCatalogWorld.Character) -> bool:
	return _here().has(person.id)


# The ids of the characters in the open location.
func _here() -> Dictionary[StringName, bool]:
	var found: Dictionary[StringName, bool] = {}
	var root: Node = _area.services.editor.edited_root()
	if root == null:
		return found
	var characters: Array[SeCatalogWorld.Character] = (
			SeCatalogWorld.of(_area.services.catalog).characters())
	var by_person: Dictionary[String, StringName] = {}
	var by_scene: Dictionary[String, StringName] = {}
	for each: SeCatalogWorld.Character in characters:
		by_person[each.person] = each.id
		# Several people can share one body, so only a scene of their own counts.
		if each.copied_from.is_empty():
			by_scene[each.scene] = each.id
	var waiting: Array[Node] = [root]
	var at: int = 0
	while at < waiting.size():
		var node: Node = waiting[at]
		at += 1
		waiting.append_array(node.get_children())
		if by_scene.has(node.scene_file_path):
			found[by_scene[node.scene_file_path]] = true
		var value: Variant = node.get(&"person")
		if value is Resource:
			var person: Resource = value
			if by_person.has(person.resource_path):
				found[by_person[person.resource_path]] = true
	return found


func _refresh_characters() -> void:
	var services: SeServices = _area.services
	var characters: Array[SeCatalogWorld.Character] = (
			SeCatalogWorld.of(services.catalog).characters())
	var ids: PackedStringArray = PackedStringArray()
	for each: SeCatalogWorld.Character in characters:
		ids.append(String(each.id))
	var signature: String = ",".join(ids)
	if signature != ",".join(PackedStringArray(_rows.keys())):
		for row: SeListRow in _rows.values():
			_characters.remove_child(row)
			row.queue_free()
		_rows.clear()
		for each: SeCatalogWorld.Character in characters:
			var row: SeListRow = SeListRow.new(each.title, "", services.editor.icon(&"CharacterBody3D"))
			row.chosen.connect(_on_character_chosen.bind(each.id))
			row.activated.connect(_on_character_activated.bind(each.id))
			_characters.add_child(row)
			_rows[each.id] = row
	var here: Dictionary[StringName, bool] = _here()
	var picked: SeCatalogWorld.Character = _area.chosen() as SeCatalogWorld.Character
	for each: SeCatalogWorld.Character in characters:
		var row: SeListRow = _rows[each.id]
		var said: String = "here" if here.has(each.id) else ""
		if row.secondary() != said:
			row.set_content(each.title, said, services.editor.icon(&"CharacterBody3D"))
		row.selected = picked != null and picked.id == each.id
	_characters_heading.visible = not characters.is_empty()


func _refresh_assets() -> void:
	var services: SeServices = _area.services
	var catalog: SeCatalogWorld = SeCatalogWorld.of(services.catalog)
	var categories: Array[SeCatalogWorld.Category] = catalog.categories()
	var headings: Array[SePickerItem] = []
	var known: bool = false
	for each: SeCatalogWorld.Category in categories:
		headings.append(SePickerItem.new(String(each.id), each.title))
		known = known or each.id == _category
	if not known and not categories.is_empty():
		_category = categories[0].id
	_browser.set_categories(headings, String(_category))
	var items: Array[SePickerItem] = []
	var paths: PackedStringArray = PackedStringArray()
	for asset: SeCatalogWorld.Asset in catalog.assets(_category):
		items.append(SePickerItem.new(asset.path, asset.title, "", asset.path.get_file()))
		paths.append(asset.path)
	var signature: String = "%s\n%s" % [_category, "\n".join(paths)]
	if signature != _listed:
		_listed = signature
		_browser.set_items(items, services.editor.icon(&"PackedScene"))
	_assets_heading.visible = not categories.is_empty()
	_browser.visible = _assets_heading.visible


func _drag_data(path: String) -> Variant:
	return {"type": "files", "files": PackedStringArray([path])}


func _on_character_chosen(id: StringName) -> void:
	_area.choose(SeCatalogWorld.of(_area.services.catalog).character(id))


func _on_character_activated(id: StringName) -> void:
	_on_character_chosen(id)
	_area.services.commands.run(SeWorldArea.PLACE_CENTRE)


func _on_asset_chosen(path: String) -> void:
	_area.choose(SeCatalogWorld.of(_area.services.catalog).asset(_category, path))


func _on_asset_activated(path: String) -> void:
	_on_asset_chosen(path)
	_area.services.commands.run(SeWorldArea.PLACE_CENTRE)


func _on_category_chosen(id: String) -> void:
	_category = StringName(id)
	_area.mark_stale()
