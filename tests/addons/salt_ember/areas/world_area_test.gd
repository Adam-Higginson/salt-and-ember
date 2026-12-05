extends GameTestSuite
## The World area against a small room, with a stand-in editor.

const ROOM: String = "res://tests/fixtures/world/room.tscn"
const CRATE: String = "res://scenes/prototype/props/crate.tscn"
const LANTERN: String = "res://scenes/prototype/props/lantern.tscn"
const SKY: String = "res://data/art/environments/home_dusk.tres"
const WORLD: StringName = &"world"

var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _room: Node3D


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _areas()


func after_test() -> void:
	_services.shutdown()
	await get_tree().process_frame


func test_with_no_location_it_says_so_and_offers_one() -> void:
	await _show()

	var notice: Dictionary = _first("notice")
	assert_str(str(notice["text"])).is_equal("No location is open.")
	assert_str(str(notice["action"])).is_equal("Choose a location…")


func test_a_character_is_placed_where_the_view_looks_facing_it() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.choose(_world().character(&"twin"))

	assert_bool(_services.commands.run(SeWorldArea.PLACE_CENTRE)).is_true()

	var twin: Node3D = _room.get_node(^"Twin") as Node3D
	assert_vector(twin.position).is_equal(Vector3(1, 0, -2))
	assert_object(_editor.selected).is_same(twin)
	assert_array(_editor.added).contains_exactly(["Salt & Ember: add Your twin"])
	var front: Vector3 = twin.basis * Vector3.FORWARD
	var to_eye: Vector3 = Vector3(0, 0, 5) - Vector3(1, 0, -2)
	assert_vector(front).is_equal_approx(to_eye.normalized(), Vector3.ONE * 0.001)


func test_the_card_and_the_tile_say_who_is_already_here() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.show_page(SeWorldArea.ADD)
	await _settle()
	assert_bool(_find_browser(area).select("Your twin")).is_true()
	await _settle()
	assert_str(str(_tile("Your twin")["detail"])).is_empty()

	_services.commands.run(SeWorldArea.PLACE_CENTRE)
	await _settle()

	assert_str(str(_tile("Your twin")["detail"])).is_equal("Already here")
	assert_str(str(_first("card")["meta"])).contains("Already here")


func test_a_prop_goes_into_the_selected_group_at_a_mark() -> void:
	var area: SeWorldPanel = await _in_the_room()
	_editor.selected = _room.get_node(^"Props")
	area.choose(_world().asset(&"greybox", CRATE))

	assert_bool(_services.commands.run(SeWorldArea.PLACE_MARK)).is_true()
	assert_bool(area.mark_picker().choose("Marks/ByTheDoor")).is_true()

	var crate: Node3D = _room.get_node(^"Props/Crate") as Node3D
	# The group stands a metre to the side; the crate is still on the mark.
	assert_vector(WorldPlacement.global_of(crate).origin).is_equal_approx(
			Vector3(3, 0, 4), Vector3.ONE * 0.001)


func test_a_hanging_prop_rests_on_the_floor_rather_than_under_it() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.choose(_world().asset(&"greybox", LANTERN))

	assert_bool(_services.commands.run(SeWorldArea.PLACE_MARK)).is_true()
	assert_bool(area.mark_picker().choose("Marks/ByTheDoor")).is_true()

	var lantern: Node3D = _room.get_node(^"Lantern") as Node3D
	assert_float(WorldPlacement.global_of(lantern).origin.y).is_between(0.6, 0.9)


func test_only_the_page_shown_is_pressed() -> void:
	var area: SeWorldPanel = await _in_the_room()

	area.show_page(SeWorldArea.LOOK)

	var pressed: Array[String] = []
	for node: Node in area.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.toggle_mode and button.button_pressed:
			pressed.append(button.text)
	assert_array(pressed).contains_exactly(["Look"])


func test_a_material_cannot_be_placed() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.choose(_world().assets(&"materials")[0])

	assert_bool(_services.commands.find(SeWorldArea.PLACE_CENTRE).is_enabled()).is_false()


func test_only_somebody_with_a_scene_of_their_own_can_be_dragged() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.show_page(SeWorldArea.ADD)
	await _settle()
	var browser: SeBrowser = _find_browser(area)

	assert_object(browser.drag_data.call("character:fisherman")).is_null()
	var data: Dictionary = browser.drag_data.call("character:twin")
	var files: PackedStringArray = data["files"]
	assert_array(Array(files)).contains_exactly(["res://scenes/prototype/people/twin.tscn"])


func test_a_tile_drags_as_a_file_the_3d_view_takes() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.show_page(SeWorldArea.ADD)
	await _settle()
	var browser: SeBrowser = _find_browser(area)

	var data: Dictionary = browser.drag_data.call(CRATE)

	assert_str(str(data["type"])).is_equal("files")
	var files: PackedStringArray = data["files"]
	assert_array(Array(files)).contains_exactly([CRATE])


func test_materials_are_pictured_by_godot_itself() -> void:
	var area: SeWorldPanel = await _in_the_room()
	var material: String = _world().assets(&"materials")[0].path

	area.picture(material, func(_picture: Texture2D) -> void: pass)
	area.picture(CRATE, func(_picture: Texture2D) -> void: pass)

	assert_array(_editor.previews_asked).contains_exactly([material])


func test_a_sky_is_previewed_and_applied_only_when_asked() -> void:
	var area: SeWorldPanel = await _in_the_room()
	var air: WorldEnvironment = _room.get_node(^"Air") as WorldEnvironment
	var own: Environment = air.environment
	area.show_page(SeWorldArea.LOOK)
	await _settle()

	area.preview_look(_look(area, "sky:home_dusk"))
	await _settle()

	assert_object(air.environment).is_same(own)
	assert_str(str(_first("banner")["text"])).contains("Previewing Home dusk")

	_services.commands.run(SeWorldArea.APPLY_LOOK)
	await _settle()

	assert_object(air.environment).is_same(load(SKY))
	assert_array(_editor.changed).contains_exactly(["Salt & Ember: Home dusk"])
	assert_str(str(_first("banner")["text"])).contains("is what this location uses")
	assert_bool(_services.commands.find(SeWorldArea.APPLY_LOOK).is_enabled()).is_false()


func test_stopping_a_preview_puts_the_banner_away() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.show_page(SeWorldArea.LOOK)
	await _settle()
	area.preview_look(_look(area, "sky:home_dusk"))

	_services.commands.run(SeWorldArea.STOP_PREVIEW)
	await _settle()

	assert_object(area.previewing()).is_null()
	assert_dict(_first("banner")).is_empty()


func test_a_location_with_no_weather_says_so_and_offers_the_sea() -> void:
	var area: SeWorldPanel = await _in_the_room()
	area.show_page(SeWorldArea.LOOK)
	await _settle()

	var notice: Dictionary = _first("notice")
	assert_str(str(notice["text"])).is_equal("This location has no weather.")
	assert_str(str(notice["action"])).is_equal("Open the sea")


func test_the_painted_look_is_added_then_turned_off() -> void:
	var area: SeWorldPanel = await _in_the_room()
	assert_bool(area.painted_here()).is_false()

	_services.commands.run(SeWorldArea.PAINTED_HERE)
	assert_bool(area.painted_here()).is_true()

	_services.commands.run(SeWorldArea.PAINTED_HERE)
	assert_bool(area.painted_here()).is_false()
	assert_object(_room.get_node_or_null(^"PaintedLook")).is_not_null()


func test_no_sculpted_ground_offers_the_location_that_has_it() -> void:
	await _in_the_room()
	var notice: Dictionary = _first("notice")
	assert_str(str(notice["text"])).is_equal("This location has no sculpted ground.")

	_services.commands.run(SeWorldArea.TERRAIN)

	assert_array(_editor.opened).contains_exactly(
			["res://scenes/props/home/home_island.tscn"])


# A room with a sky, a group for props and a mark, open in the stand-in editor.
func _in_the_room() -> SeWorldPanel:
	_room = auto_free(Node3D.new())
	_room.name = "Room"
	_room.scene_file_path = ROOM
	var air: WorldEnvironment = WorldEnvironment.new()
	air.environment = Environment.new()
	_add(_room, "Air", air)
	var props: Node3D = Node3D.new()
	props.position = Vector3(1, 0, 0)
	_add(_room, "Props", props)
	var marks: Node3D = Node3D.new()
	_add(_room, "Marks", marks)
	var door: Marker3D = Marker3D.new()
	door.position = Vector3(3, 0, 4)
	door.add_to_group(WorkspaceThing.MARKS_GROUP)
	_add(marks, "ByTheDoor", door)
	var camera: Camera3D = auto_free(Camera3D.new())
	camera.position = Vector3(0, 0, 5)
	add_child(camera)
	var cameras: Array[Camera3D] = [camera]
	_editor.cameras = cameras
	_editor.hit = Vector3(1, 0, -2)
	_editor.root = _room
	_editor.root_path = ROOM
	var area: SeWorldPanel = await _show()
	_services.location_opened(ROOM)
	await _settle()
	return area


func _add(parent: Node, node_name: String, node: Node) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = _room


func _show() -> SeWorldPanel:
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	_services.show_area(WORLD)
	await _settle()
	return (_view.area(WORLD) as SeWorldArea).loaded() as SeWorldPanel


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _areas() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == WORLD:
			found.append(info)
	return found


func _world() -> SeCatalogWorld:
	return SeCatalogWorld.of(_services.catalog)


func _look(area: SeWorldPanel, id: String) -> WorldLook:
	for look: WorldLook in WorldLooks.for_scene(_room, _world().skies()):
		if look.id == id:
			return look
	assert_bool(false).override_failure_message("No look %s in %s." % [id, area]).is_true()
	return null


func _find_browser(area: SeWorldPanel) -> SeBrowser:
	for node: Node in area.find_children("*", "VBoxContainer", true, false):
		if node is SeBrowser:
			return node as SeBrowser
	return null


# The first thing of [param kind] on screen, or an empty dictionary.
func _first(kind: String) -> Dictionary:
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			return item
	return {}


func _tile(title: String) -> Dictionary:
	for tile: Dictionary in _first("browser")["tiles"]:
		if tile["title"] == title:
			return tile
	return {}
