extends GameTestSuite
## The Script panel's monitor: the shot the selected line is seen from, or the
## running game's; and pickers that know who is where the conversation plays.

## Where a conversation called workshop plays.
const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"
const TEXT: String = """~ start
twin: Before any cut.
@shot the_whole_room cut
twin: First.
lantern: Second.
@shot window
lantern: Third.
@shot free
twin: Fourth.
"""

var _editor: SeFakeEditor
var _services: SeServices
var _folder: String
var _path: String


func before_test() -> void:
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_folder = "user://script_monitor%s_%d" % [OS.get_environment("TEST_SHARD"),
			OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(_folder)
	_path = _folder.path_join("workshop.dlg")
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(TEXT)
	file.close()
	_editor.root = _room()
	_editor.root_path = WORKSHOP
	_services.location_opened(WORKSHOP)


func after_test() -> void:
	_services.shutdown()
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
	await get_tree().process_frame


func test_with_no_line_picked_it_says_to_pick_one() -> void:
	var panel: SeScriptPanel = _open()

	assert_str(_notice(panel)).contains("Pick a line")


func test_it_shows_the_shot_of_the_line_picked_as_far_as_the_section_says() -> void:
	var panel: SeScriptPanel = _open()

	_pick(panel, 0)
	assert_str(_notice(panel)).contains("No camera cut in this section up to here")

	_pick(panel, 1)
	assert_str(_shot(panel)).is_equal("TheWholeRoom")
	assert_str(str(_monitor(panel)["caption"])).contains("The whole room")
	# A line with no cut of its own is seen from the last one.
	_pick(panel, 2)
	assert_str(_shot(panel)).is_equal("TheWholeRoom")
	_pick(panel, 3)
	assert_str(_shot(panel)).is_equal("Window")
	_pick(panel, 4)
	assert_str(_notice(panel)).contains("own camera")


func test_it_follows_a_change_of_shot_and_its_undo() -> void:
	var panel: SeScriptPanel = _open()
	_pick(panel, 3)
	var cue: int = panel.selected_card().cue_ids[0]

	panel.apply(ScriptEdits.cue_args(panel.model(), cue, PackedStringArray(["the_whole_room"])))
	panel.refresh_now()
	assert_str(_shot(panel)).is_equal("TheWholeRoom")

	panel.undo()
	panel.refresh_now()
	assert_str(_shot(panel)).is_equal("Window")


func test_a_shot_in_a_location_that_is_not_open_offers_to_open_it() -> void:
	var panel: SeScriptPanel = _open()
	_services.location_opened("res://scenes/prototype/islands/cove.tscn")
	panel.refresh_now()

	_pick(panel, 1)

	var notice: Dictionary = _monitor(panel)["notice"]
	assert_str(str(notice["action"])).is_equal("Open Workshop")


func test_live_waits_for_a_game() -> void:
	var panel: SeScriptPanel = _open()
	var monitor: SeMonitor = panel.find_children("*", "", true, false) \
			.filter(func(node: Node) -> bool: return node is SeMonitor)[0]

	monitor.set_mode(SeMonitor.LIVE)

	assert_str(_notice(panel)).contains("Play a moment")
	# Picking a line meanwhile doesn't pull it off the game.
	_pick(panel, 1)
	assert_str(_notice(panel)).contains("Play a moment")


func test_it_takes_a_share_of_the_panel_and_never_makes_it_bigger_than_it_was() -> void:
	var panel: SeScriptPanel = _open()
	_pick(panel, 1)
	var side: Control = _monitor_side(panel)
	panel.size = Vector2(900.0, 600.0)
	await get_tree().process_frame
	var least: float = panel.get_combined_minimum_size().x
	assert_float(side.size.x).is_equal(270.0)

	panel.size = Vector2(2000.0, 600.0)
	await get_tree().process_frame
	assert_float(side.size.x).is_equal(float(SeStyle.px(SeScriptPanel.MONITOR_WIDEST)))
	# Having been wide doesn't stop it being narrowed again.
	assert_float(panel.get_combined_minimum_size().x).is_equal(least)

	panel.size = Vector2(least, 600.0)
	await get_tree().process_frame
	assert_float(panel.size.x).is_equal(least)
	assert_float(side.size.x) \
			.is_greater_equal(float(SeStyle.px(SeScriptPanel.MONITOR_NARROWEST)))
	assert_float(panel.get_combined_minimum_size().y) \
			.is_equal(float(SeStyle.px(SeScriptPanel.MIN_HEIGHT)))


func test_a_short_panel_shrinks_the_picture_to_keep_the_caption_in_view() -> void:
	var panel: SeScriptPanel = _open()
	_pick(panel, 1)
	var side: Control = _monitor_side(panel)
	var monitor: SeMonitor = side.get_child(0) as SeMonitor
	panel.size = Vector2(1100.0, 900.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var picture: Control = monitor.find_children("*", "AspectRatioContainer", true, false)[0]
	var full: float = picture.size.y

	panel.size = Vector2(1100.0, SeStyle.px(SeScriptPanel.MIN_HEIGHT))
	for frame: int in 4:
		await get_tree().process_frame

	assert_float(picture.size.y).is_less(full)
	assert_float(monitor.get_combined_minimum_size().y).is_less_equal(side.size.y)

	panel.size = Vector2(1100.0, 900.0)
	for frame: int in 4:
		await get_tree().process_frame
	assert_float(picture.size.y).is_equal(full)


func test_who_is_in_the_location_is_offered_before_everyone_else() -> void:
	var panel: SeScriptPanel = _open()
	_pick(panel, 1)

	panel.flows().change_speaker(panel.selected_card().id, panel)

	var report: Dictionary = panel.popups.picker.se_report()
	var groups: Dictionary[String, String] = {}
	var order: PackedStringArray = PackedStringArray()
	var items: Array = report["items"]
	for item: Dictionary in items:
		var group: String = item["group"]
		groups[str(item["label"])] = group
		if not order.has(group):
			order.append(group)
	assert_str(groups["Your twin"]).is_equal("Has lines")
	var bea: Person = Catalog.load_default().find_person(&"gardener")
	assert_str(groups[bea.display_name]).is_equal("In Workshop")
	var tom: Person = Catalog.load_default().find_person(&"fisherman")
	assert_str(groups[tom.display_name]).is_equal("Everyone")
	assert_array(Array(order)).contains_exactly(["Has lines", "In Workshop", "Everyone"])
	# Nobody's lines are yours.
	assert_bool(groups.has("You")).is_false()


func test_a_long_command_is_shortened_on_its_chip_and_whole_on_hover() -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("~ start\n@say_in 2.5 heron 2.6 Back away from the rail.\ntwin: Hm.\n")
	file.close()
	var panel: SeScriptPanel = _open()

	var chip: SeChip = null
	for node: Node in panel.card_view().find_children("*", "", true, false):
		if node is SeChip and (node as SeChip).text.begins_with("Say"):
			chip = node as SeChip

	assert_int(chip.text.length()).is_less_equal(SeScriptCards.CHIP_LETTERS)
	assert_str(chip.text).ends_with("…")
	assert_str(chip.tooltip_text).contains("Back away from the rail.")


func _open() -> SeScriptPanel:
	var panel: SeScriptPanel = auto_free(SeScriptPanel.new(_services))
	panel.size = Vector2(900.0, 600.0)
	add_child(panel)
	panel.build()
	assert_bool(panel.open_file(_path)).is_true()
	panel.refresh_now()
	return panel


func _pick(panel: SeScriptPanel, card: int) -> void:
	panel.select_card(panel.cards_now()[card].id)
	panel.refresh_now()


func _monitor(panel: SeScriptPanel) -> Dictionary:
	return panel.se_report()["monitor"]


func _monitor_side(panel: SeScriptPanel) -> Control:
	var monitors: Array[Node] = panel.find_children("*", "", true, false) \
			.filter(func(node: Node) -> bool: return node is SeMonitor)
	return monitors[0].get_parent() as Control


func _notice(panel: SeScriptPanel) -> String:
	return str(_monitor(panel)["notice"])


func _shot(panel: SeScriptPanel) -> String:
	return str(_monitor(panel)["shot"])


# A location with two shots and one person in it.
func _room() -> Node3D:
	var room: Node3D = auto_free(Node3D.new())
	room.name = "Workshop"
	room.scene_file_path = WORKSHOP
	for shot_name: String in ["TheWholeRoom", "Window"]:
		var shot: Camera3D = Camera3D.new()
		shot.name = shot_name
		shot.add_to_group(WorkspaceThing.SHOTS_GROUP)
		room.add_child(shot)
		shot.owner = room
	var script: GDScript = GDScript.new()
	script.source_code = "extends Node3D\n@export var person: Resource\n"
	script.reload()
	var gardener: Node3D = Node3D.new()
	gardener.set_script(script)
	gardener.set(&"person", load("res://data/people/gardener.tres"))
	gardener.name = "Gardener"
	room.add_child(gardener)
	gardener.owner = room
	add_child(room)
	return room
