@tool
class_name SeWorldAddPage
extends VBoxContainer
## World's second page: what you can put into the open location. Choose a
## character or a prop from the library and place it, or drag it into the 3D
## view.

## The heading characters are listed under, and the start of their tiles' ids.
const CHARACTERS: StringName = &"characters"
const PERSON: String = "character:"

var _area: SeWorldPanel
var _none: SeNotice
var _card: SeCard
var _browser: SeBrowser
var _category: StringName = CHARACTERS
var _listed: String = "-"


func _init(area: SeWorldPanel) -> void:
	_area = area
	var services: SeServices = area.services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_none = SeNotice.new("Open a location to add things to it.", services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, SeDockView.LOCATION_COMMAND, services.editor,
			true))
	add_child(_none)
	_card = SeCard.new()
	add_child(_card)
	_browser = SeBrowser.new()
	_browser.pictures = _picture
	_browser.stamp = _stamp
	_browser.drag_data = _drag_data
	_browser.chosen.connect(_on_chosen)
	_browser.activated.connect(_on_activated)
	_browser.category_chosen.connect(_on_category_chosen)
	add_child(_browser)


## The library, for the driver and tests.
func browser() -> SeBrowser:
	return _browser


func refresh() -> void:
	var open: bool = _area.has_location()
	_none.visible = not open
	_card.visible = open
	_refresh_library()
	if open:
		_refresh_card()


func _refresh_card() -> void:
	var services: SeServices = _area.services
	var thing: RefCounted = _area.chosen()
	if thing == null:
		_card.set_content("To place", "Nothing chosen",
				"Click something below, or drag it into the 3D view.")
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
			details.append("Already here: placing adds another.")
	else:
		var asset: SeCatalogWorld.Asset = thing
		title = asset.title
		kicker = "Prop"
		placeable = asset.placeable
		others.append(SeCommandButton.new(
				services.commands, SeWorldArea.SHOW_FILE, services.editor, false, "Show file"))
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
	var by_person: Dictionary[String, StringName] = {}
	var by_scene: Dictionary[String, StringName] = {}
	for each: SeCatalogWorld.Character in _catalog().characters():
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


func _refresh_library() -> void:
	var catalog: SeCatalogWorld = _catalog()
	var headings: Array[SePickerItem] = [SePickerItem.new(String(CHARACTERS), "Characters")]
	var known: bool = _category == CHARACTERS
	for each: SeCatalogWorld.Category in catalog.categories():
		headings.append(SePickerItem.new(String(each.id), each.title))
		known = known or each.id == _category
	if not known:
		_category = CHARACTERS
	_browser.set_categories(headings, String(_category))
	var items: Array[SePickerItem] = []
	var signature: PackedStringArray = PackedStringArray([String(_category)])
	if _category == CHARACTERS:
		var here: Dictionary[StringName, bool] = _here()
		for person: SeCatalogWorld.Character in catalog.characters():
			var detail: String = "Already here" if here.has(person.id) else ""
			items.append(SePickerItem.new(PERSON + String(person.id), person.title, "", detail))
	else:
		for asset: SeCatalogWorld.Asset in catalog.assets(_category):
			items.append(SePickerItem.new(asset.path, asset.title, "", asset.path.get_file()))
	for item: SePickerItem in items:
		signature.append("%s|%s" % [item.id, item.detail])
	# Only remade when it differs, so a click or the scroll is never lost.
	if "\n".join(signature) != _listed:
		_listed = "\n".join(signature)
		var icon_name: StringName = &"CharacterBody3D" if _category == CHARACTERS else &"PackedScene"
		_browser.set_items(items, _area.services.editor.icon(icon_name))
	_browser.refresh_pictures()


func _catalog() -> SeCatalogWorld:
	return SeCatalogWorld.of(_area.services.catalog)


func _person(id: String) -> SeCatalogWorld.Character:
	if not id.begins_with(PERSON):
		return null
	return _catalog().character(StringName(id.trim_prefix(PERSON)))


func _picture(id: String, done: Callable) -> void:
	var person: SeCatalogWorld.Character = _person(id)
	if person != null:
		_area.character_picture(person, done)
	else:
		_area.picture(id, done)


# When what a tile pictures was last saved.
func _stamp(id: String) -> int:
	var person: SeCatalogWorld.Character = _person(id)
	if person == null:
		return FileAccess.get_modified_time(id)
	var latest: int = FileAccess.get_modified_time(person.scene)
	if not person.copied_from.is_empty():
		latest = maxi(latest, FileAccess.get_modified_time(person.copied_from))
	return latest


func _drag_data(id: String) -> Variant:
	var path: String = id
	var person: SeCatalogWorld.Character = _person(id)
	if person != null:
		# Somebody copied from where they stand needs their settings, which a
		# drag can't carry: those are placed with the buttons.
		if not person.copied_from.is_empty():
			return null
		path = person.scene
	return {"type": "files", "files": PackedStringArray([path])}


func _on_chosen(id: String) -> void:
	var person: SeCatalogWorld.Character = _person(id)
	if person != null:
		_area.choose(person)
	else:
		_area.choose(_catalog().asset(_category, id))


func _on_activated(id: String) -> void:
	_on_chosen(id)
	_area.services.commands.run(SeWorldArea.PLACE_CENTRE)


func _on_category_chosen(id: String) -> void:
	_category = StringName(id)
	_area.mark_stale()
