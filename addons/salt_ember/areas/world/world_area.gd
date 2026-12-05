@tool
class_name SeWorldArea
extends SeArea
## World: build up a location. Open one, add characters, props and assets to
## it, see it in other light and weather, and get to the ground's tools.
##
## Every edit goes through Godot's own undo, on the open scene. Previewing
## light and weather changes only what the 3D view draws ([WorldPreview]).

const ORDER: int = 50
const TITLE: String = "World"
const ICON: String = "Environment"
const ENTRIES: Array = [
	{"label": "Add characters and props", "icon": "Add"},
	{"label": "Change the light and weather", "icon": "DirectionalLight3D"},
]

const PLACES: StringName = &"places"
const ADD: StringName = &"add"
const LOOK: StringName = &"look"

const PLACE_CENTRE: StringName = &"world.place_centre"
const PLACE_MARK: StringName = &"world.place_mark"
const SHOW_FILE: StringName = &"world.show_file"
const PAINTED_VIEW: StringName = &"world.painted_view"
const PAINTED_HERE: StringName = &"world.painted_here"
const APPLY_LOOK: StringName = &"world.apply_look"
const STOP_PREVIEW: StringName = &"world.stop_preview"
const TERRAIN: StringName = &"world.terrain"
const OPEN_SEA: StringName = &"world.open_sea"
const PREVIEW_KEY: int = KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_L

## Where the sea is: the location with a time of day and weather.
const SEA: String = "res://scenes/prototype/sea.tscn"
const PAINTED_SCRIPT: String = "res://scripts/art/painted_look.gd"

var _segments: SeSegments
var _pages: Dictionary[StringName, Control] = {}
var _places: SeWorldPlacesPage
var _add: SeWorldAddPage
var _look_page: SeWorldLookPage

var _page: StringName = PLACES
# The character or asset chosen to place: a catalog object, or null.
var _chosen: RefCounted = null
var _look: WorldLook = null
var _painted_view: bool = false
var _preview: WorldPreview = WorldPreview.new()
var _mark_picker: SePicker
var _pictures: WorldAssetPicture


func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(PLACE_CENTRE, "Place at view centre", _place_centre)
			.with_icon(&"CenterView").with_tooltip("put it where you're looking")
			.when(_can_place))
	commands.add(SeCommand.new(PLACE_MARK, "Place at a mark…", _choose_mark)
			.with_icon(&"Marker3D").with_tooltip("put it on a named spot")
			.when(_can_place_at_mark))
	commands.add(SeCommand.new(SHOW_FILE, "Show in FileSystem", _show_file)
			.with_icon(&"Filesystem").when(func() -> bool: return _chosen is SeCatalogWorld.Asset))
	commands.add(SeCommand.new(PAINTED_VIEW, "Painted look in the 3D view", _toggle_painted_view)
			.with_icon(&"Environment").with_keys(PREVIEW_KEY)
			.with_tooltip("see the painted look while you build; nothing is saved")
			.when(has_location))
	commands.add(SeCommand.new(PAINTED_HERE, "Painted look in this location", _toggle_painted_here)
			.with_icon(&"Save").when(has_location))
	commands.add(SeCommand.new(APPLY_LOOK, "Apply to this location", _apply_look)
			.with_icon(&"ImportCheck").with_tooltip("make the game use it")
			.when(func() -> bool:
				return _look != null and not _look.blocked and not _look.is_applied()))
	commands.add(SeCommand.new(STOP_PREVIEW, "Stop previewing", stop_preview)
			.with_icon(&"Stop").with_tooltip("show the scene as it is")
			.when(func() -> bool: return _look != null or _painted_view))
	commands.add(SeCommand.new(TERRAIN, "Terrain tools", _open_terrain)
			.with_icon(&"HeightMapShape3D").with_tooltip("sculpt and paint the ground")
			.when(has_location))
	commands.add(SeCommand.new(OPEN_SEA, "Open the sea", _open_sea)
			.with_icon(&"PackedScene").with_tooltip("the location with weather and a time of day"))
	services.workspace.location_changed.connect(_on_location_changed)
	services.workspace.edited.connect(mark_stale)


## The part of the area on screen.
func show_page(page: StringName) -> void:
	_segments.choose(page)


## The characters and assets chosen to place, or null.
func chosen() -> RefCounted:
	return _chosen


func choose(thing: RefCounted) -> void:
	_chosen = thing
	services.commands.refresh()
	mark_stale()


## The look being previewed, or null.
func previewing() -> WorldLook:
	return _look


func is_painted_view() -> bool:
	return _painted_view


## Shows [param look] in the 3D view, without changing the location.
func preview_look(look: WorldLook) -> void:
	_look = look
	_present()
	if look != null:
		services.say("Previewing %s in the 3D view. Nothing is saved." % look.title)


func stop_preview() -> void:
	_look = null
	_painted_view = false
	_present()


func _build() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_segments = SeSegments.new()
	add_child(_segments)
	_segments.add_part(PLACES, "Places", services.editor.icon(&"PackedScene"))
	_segments.add_part(ADD, "Add", services.editor.icon(&"Add"))
	_segments.add_part(LOOK, "Look", services.editor.icon(&"PreviewSun"))
	_places = SeWorldPlacesPage.new(self)
	_add = SeWorldAddPage.new(self)
	_look_page = SeWorldLookPage.new(self)
	_pages = {PLACES: _places, ADD: _add, LOOK: _look_page}
	for page: Control in _pages.values():
		page.visible = false
		add_child(page)
	_pictures = WorldAssetPicture.new()
	_pictures.allowed = _may_draw_pictures
	add_child(_pictures)
	_mark_picker = SePicker.new()
	_mark_picker.picked.connect(_place_at_mark)
	add_child(_mark_picker)
	_segments.chosen.connect(_on_page_chosen)
	_segments.choose(_page)


func _refresh() -> void:
	for id: StringName in _pages:
		_pages[id].visible = id == _page
	_pictures.resume()
	match _page:
		PLACES:
			_places.refresh()
		ADD:
			_add.refresh()
		LOOK:
			_look_page.refresh()
	services.commands.refresh()


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_PREDELETE:
		_preview.clear()


## Hands [param done] a picture of the asset at [param path] when there is one.
func picture(path: String, done: Callable) -> void:
	# Godot's previewer draws materials; scenes and models are drawn here.
	if path.get_extension() == "tres":
		services.editor.preview(path, done)
	else:
		_pictures.request(path, done)


## Hands [param done] a picture of [param person], dressed as they are placed
## and turned to face us.
func character_picture(person: SeCatalogWorld.Character, done: Callable) -> void:
	var source: int = (FileAccess.get_modified_time(person.copied_from)
			if not person.copied_from.is_empty() else 0)
	_pictures.request(person.scene, done, "%s-%d" % [person.id, source],
			func(node: Node) -> void:
				_dress(node, person)
				var spatial: Node3D = node as Node3D
				if spatial != null:
					spatial.rotation.y = PI)


func _may_draw_pictures() -> bool:
	return is_visible_in_tree() and not services.workspace.running


## The picker of marks, for the driver and tests.
func mark_picker() -> SePicker:
	return _mark_picker


func _on_page_chosen(page: StringName) -> void:
	_page = page
	mark_stale()


func _on_location_changed(_path: String) -> void:
	# A preview belongs to the location it was made on.
	if _look != null or _painted_view:
		stop_preview()


## Whether there is an open location to work on.
func has_location() -> bool:
	return services.editor.edited_root() != null and not services.editor.edited_scene_path().is_empty()


func _can_place() -> bool:
	if _chosen is SeCatalogWorld.Asset:
		var asset: SeCatalogWorld.Asset = _chosen
		if not asset.placeable:
			return false
	return _chosen != null and has_location()


func _can_place_at_mark() -> bool:
	return _can_place() and not marks().is_empty()


## The marks of the open location.
func marks() -> Array[WorkspaceThing]:
	if not has_location():
		var none: Array[WorkspaceThing] = []
		return none
	return SeCatalogDirect.of(services.catalog).marks(services.editor.edited_scene_path())


## Where the next thing goes: the group selected, or the location's root.
func parent_for_next() -> Node:
	var root: Node = services.editor.edited_root()
	if root == null:
		return null
	return WorldPlacement.parent_for(root, services.editor.selected_nodes())


func _place_centre() -> void:
	var cameras: Array[Camera3D] = services.editor.view_cameras()
	if cameras.is_empty():
		services.say("There's no 3D view to look from.", true)
		return
	var camera: Camera3D = cameras[0]
	var eye: Vector3 = camera.global_position if camera.is_inside_tree() else camera.position
	var forward: Vector3 = -(camera.global_basis.z if camera.is_inside_tree() else camera.basis.z)
	var hit: Variant = services.editor.view_hit(
			eye, eye + forward.normalized() * WorldPlacement.MAX_DISTANCE)
	var spot: Vector3 = WorldPlacement.view_spot(eye, forward, hit, _ground_height())
	var yaw: float = 0.0
	if _chosen is SeCatalogWorld.Character:
		yaw = WorldPlacement.yaw_towards(spot, eye)
	_place(WorldPlacement.standing(spot, yaw), "where you're looking")


func _choose_mark() -> void:
	var items: Array[SePickerItem] = []
	for mark: WorkspaceThing in marks():
		items.append(SePickerItem.new(mark.node_path, mark.title, "", mark.id))
	_mark_picker.set_items(items)
	if is_visible_in_tree():
		_mark_picker.open_under(_segments)


func _place_at_mark(node_path: String) -> void:
	var root: Node = services.editor.edited_root()
	var mark: Node3D = root.get_node_or_null(NodePath(node_path)) as Node3D if root != null else null
	if mark == null:
		services.say("That mark isn't there any more.", true)
		return
	var global: Transform3D = WorldPlacement.global_of(mark)
	_place(WorldPlacement.standing(global.origin, WorldPlacement.yaw_of(global.basis)),
			"at the mark “%s”" % WorkspaceNames.words(String(mark.name)))


# Instances the chosen thing at [param global] as one step to undo.
func _place(global: Transform3D, where: String) -> void:
	var root: Node = services.editor.edited_root()
	if root == null or _chosen == null:
		return
	var title: String = ""
	var path: String = ""
	if _chosen is SeCatalogWorld.Character:
		var person: SeCatalogWorld.Character = _chosen
		title = person.title
		path = person.scene
	else:
		var asset: SeCatalogWorld.Asset = _chosen
		title = asset.title
		path = asset.path
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		services.say("%s didn't load." % title, true)
		return
	var node: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var editable: bool = false
	if _chosen is SeCatalogWorld.Character:
		editable = _dress(node, _chosen as SeCatalogWorld.Character)
	var spatial: Node3D = node as Node3D
	var parent: Node = parent_for_next()
	if spatial != null:
		var origin: Vector3 = global.origin
		if _chosen is SeCatalogWorld.Asset:
			var box: AABB = WorldAssetPicture.bounds_of(spatial)
			box.position -= spatial.position
			origin.y += WorldPlacement.lift_for(box)
		var turned: Transform3D = Transform3D(
				global.basis.scaled_local(spatial.transform.basis.get_scale()), origin)
		spatial.transform = WorldPlacement.local_to(parent, turned)
	services.editor.add_node_undoably("Salt & Ember: add %s" % title, parent, node, root, editable)
	services.editor.select_node(node)
	services.say("Added %s %s. Ctrl+Z takes it out." % [title, where])
	mark_stale()


# Gives [param node] the looks the person has where they already stand.
# Returns whether its inner nodes were changed (they save only if editable).
func _dress(node: Node, person: SeCatalogWorld.Character) -> bool:
	var node_name: String = WorkspaceNames.words(String(person.id)).replace(" ", "")
	node.name = node_name
	if person.copied_from.is_empty():
		return false
	var source: PackedScene = load(person.copied_from) as PackedScene
	if source == null:
		return false
	var state: SceneState = source.get_state()
	var index: int = WorldRecipe.find_person(state, person.person)
	if index < 0:
		return false
	return WorldRecipe.apply(node, WorldRecipe.read(state, index))


# The height of the sculpted ground below a point, or an invalid callable.
func _ground_height() -> Callable:
	var terrain: Node = terrain_here()
	if terrain == null:
		return Callable()
	var data: Variant = terrain.get(&"data")
	if not data is Object:
		return Callable()
	var ground: Object = data
	if not ground.has_method(&"get_height"):
		return Callable()
	return func(point: Vector3) -> float:
			var height: float = ground.call(&"get_height", point)
			return height


## The sculpted ground anywhere in the open location, or null.
func terrain_here() -> Node:
	var root: Node = services.editor.edited_root()
	if root == null:
		return null
	var found: Array[Node] = root.find_children("*", "Terrain3D", true, false)
	if root.is_class("Terrain3D"):
		return root
	return found[0] if not found.is_empty() else null


## The ground of [param terrain] that this location holds itself, and so can
## sculpt: null when it belongs to a location put inside this one.
func is_own_ground(terrain: Node) -> bool:
	var root: Node = services.editor.edited_root()
	return terrain != null and (terrain == root or terrain.owner == root)


## The location [param terrain] belongs to, and its path inside it.
func ground_home(terrain: Node) -> Array[String]:
	var root: Node = services.editor.edited_root()
	var holder: Node = terrain.get_parent()
	while holder != null and holder != root:
		if not holder.scene_file_path.is_empty():
			return [holder.scene_file_path, String(holder.get_path_to(terrain))]
		holder = holder.get_parent()
	return []


func _open_terrain() -> void:
	var terrain: Node = terrain_here()
	if terrain == null:
		open_other_ground()
		return
	if is_own_ground(terrain):
		services.editor.show_main_screen("3D")
		services.editor.select_node(terrain)
		services.say("Terrain tools are open on the 3D view. Nothing is saved until you save.")
		return
	var home: Array[String] = ground_home(terrain)
	if home.is_empty():
		services.say("This location's ground can't be opened from here.", true)
		return
	services.open_location(home[0], home[1])
	services.say("Opened %s, where the ground is." % name_of(home[0]))


## Opens a location that has sculpted ground, with it selected.
func open_other_ground() -> void:
	var scenes: PackedStringArray = SeCatalogWorld.of(services.catalog).terrain_scenes()
	if scenes.is_empty():
		services.say("No location has sculpted ground.", true)
		return
	services.open_location(scenes[0], "Terrain")


## The plain name of the location at [param path].
func name_of(path: String) -> String:
	return SeCatalogPlaces.of(services.catalog).name_of(path)


func _open_sea() -> void:
	services.open_location(SEA)


func _show_file() -> void:
	var asset: SeCatalogWorld.Asset = _chosen
	services.editor.show_file(asset.path)


func _toggle_painted_view() -> void:
	_painted_view = not _painted_view
	_present()
	services.say("Painted look %s in the 3D view." % ("on" if _painted_view else "off"))


## Whether the open location uses the painted look when it plays.
func painted_here() -> bool:
	var look: Node = WorldLooks.painted_of(services.editor.edited_root())
	return look != null and look.get(&"enabled") != false


func _toggle_painted_here() -> void:
	var root: Node = services.editor.edited_root()
	var look: Node = WorldLooks.painted_of(root)
	if look != null:
		var now: bool = look.get(&"enabled") != false
		var changes: Array[Array] = [[look, &"enabled", not now]]
		services.editor.set_undoably("Salt & Ember: painted look %s" % ("off" if now else "on"),
				root, changes)
		services.say("The painted look is now %s in this location." % ("off" if now else "on"))
	else:
		var node: Node = Node.new()
		node.name = "PaintedLook"
		node.set_script(load(PAINTED_SCRIPT))
		services.editor.add_node_undoably("Salt & Ember: add the painted look", root, node, root,
				false)
		services.say("Added the painted look. Ctrl+Z takes it out.")
	mark_stale()


func _apply_look() -> void:
	var root: Node = services.editor.edited_root()
	if root == null or _look == null:
		return
	var title: String = _look.title
	var changes: Array[Array] = _look.changes
	services.editor.set_undoably("Salt & Ember: %s" % title, root, changes)
	services.say("%s is now set in this location. Ctrl+Z undoes it." % title)
	mark_stale()


func _present() -> void:
	var painted: Dictionary[StringName, Variant] = {}
	var root: Node = services.editor.edited_root()
	if _painted_view:
		painted = PaintedPicture.settings_of(WorldLooks.painted_of(root))
	_preview.present(services.editor.view_cameras(), WorldLooks.parts(root), _look, painted)
	services.commands.refresh()
	mark_stale()
