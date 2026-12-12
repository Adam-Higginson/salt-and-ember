extends GameTestSuite
## The Quests section and the Quest panel, worked the way the user does it:
## commands, rows and the pickers.

# Someone to talk to, as the catalog sees one: it only reads the values. (A real
# Crewmate needs its whole scene once it is in the tree.)
class Talker:
	extends Node3D
	var talk: StringName = &""

var _editor: SeFakeEditor
var _services: SeServices
var _section: Control
var _desk: SeQuestDesk
var _panel: SeQuestPanel
var _folder: String
var _root: Node3D
var _made: int = 0


func before_test() -> void:
	_made += 1
	_folder = "user://panel_quests_%s_%d_%d" \
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id(), _made]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	_editor = SeFakeEditor.new()
	_root = auto_free(Node3D.new())
	# In the tree, as an open scene is: nodes a test adds aren't left over.
	add_child(_root)
	var twin: Talker = Talker.new()
	twin.name = "Twin"
	twin.talk = &"workshop"
	_root.add_child(twin)
	twin.owner = _root
	_editor.root = _root
	_editor.root_path = "res://scenes/workshop/workshop.tscn"
	_services = SeServices.new(_editor)
	_services.location_opened(_editor.root_path)
	var script: GDScript = load("res://addons/salt_ember/quests/quests_section.gd")
	_section = script.new()
	add_child(_section)
	_section.call(&"setup", _services)
	_desk = _section.call(&"desk")
	_desk.catalog().folder = _folder
	add_child(_services.panel(&"quest"))
	_panel = _services.panel(&"quest").content() as SeQuestPanel


func after_test() -> void:
	_editor.forget_history()
	_section.free()
	for panel: SePanel in _services.panels:
		panel.free()
	for quest_file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_folder.path_join(quest_file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_folder))
	# Lets rows queued for freeing go before orphans are counted.
	await get_tree().process_frame


# The first thing said with this kind and title (or text), or {}.
func _said(items: Array[Dictionary], kind: String, title: String) -> Dictionary:
	for item: Dictionary in items:
		if item.get("kind") == kind \
				and (item.get("title") == title or item.get("text") == title):
			return item
	return {}


func _shown() -> Array[Dictionary]:
	_panel.refresh()
	return _services.panel(&"quest").report()


func test_with_no_quests_both_say_so_and_offer_one() -> void:
	var notice: Dictionary = _said(_shown(), "notice", "No quests yet.")
	assert_str(str(notice.get("action"))).is_equal("New quest")
	_section.call(&"refresh")
	assert_object(_services.commands.find(&"quest.new")).is_not_null()


func test_a_quest_is_made_and_a_stage_completed_by_talking_from_the_picker() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Ask your twin")
	var shown: Array[Dictionary] = _shown()
	assert_dict(_said(shown, "row", "Ask your twin")).is_not_empty()
	assert_dict(_said(shown, "section", "Complete when")).is_not_empty()

	assert_bool(_services.commands.run(&"quest.add_check")).is_true()
	assert_bool(_panel.picker().choose("talked:workshop")).is_true()

	assert_str(_desk.stage().done_when).is_equal("talked.workshop")
	assert_dict(_said(_shown(), "row", "Talked to Twin")).is_not_empty()
	_section.call(&"refresh")
	var rows: Array[Node] = _section.find_children("*", "PanelContainer", true, false)
	assert_int(rows.size()).is_equal(2)


func test_an_action_is_added_from_the_picker() -> void:
	_desk.create_quest("Oil")
	_desk.add_stage("Ask")
	_panel.refresh()

	_services.commands.run(&"quest.add_action")
	assert_bool(_panel.picker().choose("give:herring")).is_true()

	assert_dict(_said(_shown(), "row", "Give Herring")).is_not_empty()


func test_the_boat_tick_box_marks_the_quest() -> void:
	_desk.create_quest("Oil")
	_panel.refresh()
	var made: Quest = _desk.quest()
	var found: Array[Node] = _panel.find_children("*", "CheckBox", true, false).filter(
			func(node: Node) -> bool: return (node as CheckBox).text == "The boat waits for this" \
					and not node.is_queued_for_deletion())
	assert_int(found.size()).is_equal(1)
	var box: CheckBox = found[0] as CheckBox
	assert_bool(box.button_pressed).is_false()
	box.button_pressed = true
	assert_bool(made.holds_the_boat).is_true()


func test_a_new_point_is_listed_and_edited_in_the_panel() -> void:
	_desk.create_quest("Oil")

	assert_bool(_services.commands.run(&"quest.new_point")).is_true()

	var shown: Array[Dictionary] = _shown()
	assert_dict(_said(shown, "section", "Interaction point")).is_not_empty()
	assert_dict(_said(shown, "row", "Look")).is_not_empty()


func test_a_point_that_has_gone_says_so_with_a_way_back() -> void:
	_desk.create_quest("Oil")
	_desk.choose_point("Nowhere")

	var notice: Dictionary = _said(_shown(), "notice",
			"That interaction point isn't in this location.")

	assert_str(str(notice.get("action"))).is_equal("Back to the quest")


func test_a_stage_can_be_played_and_says_where_from() -> void:
	_desk.create_quest("Oil")
	_desk.add_stage("Ask")
	_panel.refresh()

	var labels: Array[String] = _button_texts(_panel)
	assert_array(labels).contains(["Play this stage"])
	assert_bool(_services.commands.find(&"quest.play_stage").is_enabled()).is_true()

	_section.call(&"refresh")
	var hints: Array[String] = []
	for node: Node in _section.find_children("*", "Button", true, false):
		hints.append((node as Button).tooltip_text)
	assert_array(hints).contains(["Play this stage"])


func test_with_no_moment_here_the_stage_asks_where_to_start() -> void:
	_editor.root_path = "res://scenes/nowhere.tscn"
	_desk.create_quest("Oil")
	_desk.add_stage("Ask")

	var notice: Dictionary = _said(_shown(), "notice", "No moment starts in this location.")

	assert_str(str(notice.get("action"))).is_equal("Choose where to start ▾")
	assert_bool(_services.commands.find(&"quest.play_stage").is_enabled()).is_false()


func test_a_quest_changed_on_disk_asks_which_to_keep() -> void:
	_desk.create_quest("Oil")
	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Mine")
	_desk.document().conflicted = true
	_panel.refresh()

	var labels: Array[String] = _button_texts(_panel)

	assert_array(labels).contains(["Take theirs", "Keep mine"])


func test_words_still_in_a_field_are_saved_but_an_old_field_changes_nothing() -> void:
	_desk.create_quest("Oil")
	_panel.refresh()
	var title: LineEdit = _field_holding("Oil")
	title.text = "Lamp oil"

	# As Ctrl+S does, with the caret still in the field.
	assert_array(Array(_services.documents.save_all())).is_empty()

	var path: String = _desk.document().path
	assert_str((ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Quest)
			.title).is_equal("Lamp oil")
	# Changed some other way while the field still shows the older words.
	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Newer")
	_services.documents.gather()
	assert_str(_desk.quest().title).is_equal("Newer")


func _field_holding(text: String) -> LineEdit:
	for node: Node in _panel.find_children("*", "LineEdit", true, false):
		if (node as LineEdit).text == text:
			return node as LineEdit
	return null


func _button_texts(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in root.find_children("*", "Button", true, false):
		found.append((node as Button).text)
	return found
