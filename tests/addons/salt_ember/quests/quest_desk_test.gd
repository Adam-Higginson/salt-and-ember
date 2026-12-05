extends GameTestSuite
## What the Quest panel does: making quests and stages, choosing what completes
## them from the open location, interaction points and new flags. Quests and
## the registry are copies of the test's own.

# Someone to talk to, as the catalog sees one: it only reads the values. (A real
# Crewmate needs its whole scene once it is in the tree.)
class Talker:
	extends Node3D
	var talk: StringName = &""

var _editor: SeFakeEditor
var _services: SeServices
var _desk: SeQuestDesk
var _folder: String
var _registry: String
var _root: Node3D
var _crate: Node3D
var _made: int = 0


func before_test() -> void:
	_made += 1
	var name_of_run: String = "%s_%d_%d" \
			% [OS.get_environment("TEST_SHARD"), OS.get_process_id(), _made]
	_folder = "user://desk_quests_%s" % name_of_run
	_registry = "user://desk_registry_%s.txt" % name_of_run
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	var file: FileAccess = FileAccess.open(_registry, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(StoryRegistry.PATH))
	file.close()
	_editor = SeFakeEditor.new()
	_open_location()
	_services = SeServices.new(_editor)
	_services.location_opened("res://scenes/workshop/workshop.tscn")
	# The section is what adds the quest commands.
	var script: GDScript = load("res://addons/salt_ember/quests/quests_section.gd")
	var section: Node = auto_free(script.new())
	section.call(&"setup", _services)
	_desk = section.call(&"desk")
	_desk.registry_path = _registry
	_desk.catalog().folder = _folder


func after_test() -> void:
	_editor.forget_history()
	# Frees the Quest panel's place.
	_services.shutdown()
	for quest_file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_folder.path_join(quest_file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_folder))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_registry))


# A little location: a twin to talk to, a crate, and a mark.
func _open_location() -> void:
	_root = auto_free(Node3D.new())
	_root.name = "Room"
	# In the tree, as an open scene is: nodes a test adds aren't left over.
	add_child(_root)
	var twin: Talker = Talker.new()
	twin.name = "Twin"
	twin.talk = &"workshop"
	_root.add_child(twin)
	twin.owner = _root
	_crate = Node3D.new()
	_crate.name = "Crate"
	_crate.position = Vector3(2, 0, 1)
	_root.add_child(_crate)
	_crate.owner = _root
	var mark: Marker3D = Marker3D.new()
	mark.name = "ByTheWindow"
	mark.position = Vector3(0, 0, -3)
	mark.add_to_group(WorkspaceThing.MARKS_GROUP)
	_root.add_child(mark)
	mark.owner = _root
	_editor.root = _root
	_editor.root_path = "res://scenes/workshop/workshop.tscn"


func _choice(found: Array[SePickerItem], id: String) -> SePickerItem:
	for each: SePickerItem in found:
		if each.id == id:
			return each
	return null


func test_a_new_quest_is_a_file_named_from_its_title() -> void:
	assert_str(_desk.create_quest("Fetch the lantern oil")).is_empty()

	var made: Quest = _desk.quest()
	assert_str(String(made.id)).is_equal("fetch_the_lantern_oil")
	assert_str(made.resource_path).is_equal(_folder.path_join("fetch_the_lantern_oil.tres"))
	assert_bool(FileAccess.file_exists(made.resource_path)).is_true()
	assert_array(_editor.files_updated).contains([made.resource_path])
	assert_bool(_desk.is_unsaved(made.id)).is_false()
	assert_str(_desk.create_quest("   ")).is_not_empty()
	# The same title again gets a file of its own.
	assert_str(_desk.create_quest("Fetch the lantern oil")).is_empty()
	assert_str(String(_desk.quest().id)).is_equal("fetch_the_lantern_oil_2")


func test_talking_to_your_twin_is_a_choice_that_completes_a_stage() -> void:
	_desk.create_quest("Fetch the lantern oil")
	assert_str(_desk.add_stage("Ask your twin")).is_empty()
	var stage: QuestStage = _desk.stage()

	var talk: SePickerItem = _choice(_desk.check_choices(), "talked:workshop")
	assert_str(talk.group).is_equal("Talk to someone here")
	assert_str(talk.label).is_equal("Twin")
	assert_str(_desk.pick_check(stage, &"done_when", talk.id)).is_empty()

	assert_str(stage.done_when).is_equal("talked.workshop")
	assert_bool(_desk.is_unsaved(_desk.quest_id)).is_true()
	_editor.history.undo()
	assert_str(stage.done_when).is_empty()
	_editor.history.redo()
	assert_str(_desk.save()).starts_with("Saved")
	assert_bool(_desk.is_unsaved(_desk.quest_id)).is_false()


func test_a_new_point_goes_on_the_selected_part_and_a_stage_can_wait_for_it() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Look in the crate")
	var stage: QuestStage = _desk.stage()
	_editor.selected = _crate

	assert_str(_desk.new_point()).is_empty()

	var point: InteractionPoint = _desk.point()
	assert_object(point.get_parent()).is_same(_crate)
	assert_object(point.owner).is_same(_root)
	assert_str(point.prompt).is_equal("Look at the crate")
	assert_str(String(point.id)).is_not_empty()

	_desk.choose(_desk.quest_id, stage.id)
	var used: SePickerItem = _choice(_desk.check_choices(), "spot:%s" % _desk.point_path)
	assert_str(used.group).is_equal("Use something here")
	assert_str(_desk.pick_check(stage, &"done_when", used.id)).is_empty()
	assert_str(stage.done_when).is_equal("once.%s" % point.id)
	assert_str(WorkspaceQuestWords.condition(stage.done_when, _desk.catalog().names())) \
			.is_equal("Used “Look at the crate”")
	# Taken back: first the check, then the point itself.
	_editor.history.undo()
	assert_str(stage.done_when).is_empty()
	_editor.history.undo()
	assert_object(point.get_parent()).is_null()
	_editor.history.redo()
	assert_object(point.get_parent()).is_same(_crate)


func test_a_point_s_words_and_what_it_does_can_be_changed_and_undone() -> void:
	_editor.selected = _crate
	_desk.new_point()
	var point: InteractionPoint = _desk.point()

	_desk.set_point(&"prompt", "Open the crate")
	_editor.set_undoably("Plays", _editor.root,
			[[point, &"cutscene", &"workshop"], [point, &"section", &"again"]])

	assert_str(point.prompt).is_equal("Open the crate")
	assert_str(String(point.section)).is_equal("again")
	_editor.history.undo()
	assert_str(String(point.cutscene)).is_empty()
	_editor.history.undo()
	assert_str(point.prompt).is_equal("Look at the crate")


func test_a_point_with_something_wrong_opens_the_quest_panel_on_it() -> void:
	_editor.selected = _crate
	_desk.new_point()
	var path: String = _desk.point_path
	_desk.point_path = ""
	_desk.view = SeQuestDesk.View.QUEST
	_services.add_panel(SeQuestDesk.PANEL, "Quest",
			func() -> Control: return Control.new())
	var asked: Array[StringName] = []
	_services.panel_requested.connect(func(id: StringName) -> void: asked.append(id))
	var said: ProblemWords.Said = ProblemWords.Said.new()
	said.target = ProblemWords.Target.POINT
	said.path = _editor.root_path
	said.node = path

	assert_bool(_services.open_problem(said)).is_true()

	assert_int(_desk.view).is_equal(SeQuestDesk.View.POINT)
	assert_str(_desk.point_path).is_equal(path)
	assert_array(asked).contains_exactly([SeQuestDesk.PANEL])
	# Frees the Quest panel it opened, before leftovers are counted.
	_services.shutdown()


func test_reaching_a_mark_makes_a_trigger_there_with_a_registered_flag() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Go to the window")
	var stage: QuestStage = _desk.stage()
	var reach: SePickerItem = _choice(_desk.check_choices(), "mark:ByTheWindow")

	assert_str(_desk.pick_check(stage, &"done_when", reach.id)).is_empty()

	assert_str(stage.done_when).is_equal("home_workshop_reached_by_the_window")
	var trigger: StoryTrigger = _root.get_node(^"ReachByTheWindow") as StoryTrigger
	assert_vector(trigger.position).is_equal(Vector3(0, 0, -3))
	assert_str(String(trigger.done)).is_equal(stage.done_when)
	assert_bool(WorkspaceRegistry.new(_registry).read()
			.knows_flag(&"home_workshop_reached_by_the_window")).is_true()
	# Asked again, the same trigger serves.
	_desk.pick_check(_desk.quest(), &"starts_when", reach.id)
	assert_str(_desk.quest().starts_when).is_equal(stage.done_when)
	assert_int(_root.find_children("Reach*", "", true, false).size()).is_equal(1)


func test_a_new_flag_is_registered_with_the_edit_and_stays_after_its_undo() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Find the oil")
	var stage: QuestStage = _desk.stage()

	assert_str(_desk.add_new_flag_check(stage, &"done_when", "Oil found")).is_empty()

	assert_str(stage.done_when).is_equal("home_workshop_oil_found")
	assert_bool(_desk.catalog().registry() != null).is_true()
	assert_bool(WorkspaceRegistry.new(_registry).read()
			.knows_flag(&"home_workshop_oil_found")).is_true()
	_editor.history.undo()
	assert_str(stage.done_when).is_empty()
	# Something else may have started using it since.
	assert_bool(WorkspaceRegistry.new(_registry).read()
			.knows_flag(&"home_workshop_oil_found")).is_true()
	_editor.history.redo()
	assert_str(stage.done_when).is_equal("home_workshop_oil_found")


func test_a_flag_that_cannot_be_registered_leaves_the_quest_alone() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Find the oil")
	var stage: QuestStage = _desk.stage()
	# A folder that isn't there: nothing can be written into it.
	var run: Array = [OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	_desk.registry_path = "user://no_such_folder_%s_%d/registry.txt" % run

	var checked: String = _desk.add_new_flag_check(stage, &"done_when", "Oil found")
	var added: String = _desk.add_new_flag_action(stage, &"on_done", "Oil poured")

	assert_str(checked).is_equal(SeQuestDesk.REGISTRY_FAILED)
	assert_str(added).is_equal(SeQuestDesk.REGISTRY_FAILED)

	assert_str(stage.done_when).is_empty()
	assert_array(stage.on_done).is_empty()


func test_the_lantern_is_offered_marks_by_the_name_the_game_looks_for() -> void:
	var mark: Marker3D = Marker3D.new()
	mark.name = "ByTheWindow"
	_root.add_child(mark)
	mark.owner = _root
	mark.add_to_group(WorkspaceThing.MARKS_GROUP)

	assert_object(_choice(_desk.target_choices(), "by_the_window")).is_not_null()


func test_actions_are_offered_and_made_from_their_choices() -> void:
	_desk.create_quest("Fetch the lantern oil")
	_desk.add_stage("Ask")
	var stage: QuestStage = _desk.stage()
	assert_object(_choice(_desk.action_choices(), "play:workshop.again")).is_not_null()

	_desk.pick_action(stage, &"on_done", "give:herbs")
	_desk.pick_action(stage, &"on_done", "play:workshop.again")

	assert_int(stage.on_done.size()).is_equal(2)
	assert_str(String((stage.on_done[0] as GiveItemAction).item)).is_equal("herbs")
	assert_str(String((stage.on_done[1] as PlaySectionAction).section)).is_equal("again")
	_desk.remove_action(stage, &"on_done", 0)
	assert_int(stage.on_done.size()).is_equal(1)


func test_a_quest_s_problems_say_which_stage() -> void:
	_desk.create_quest("Fetch the lantern oil")
	assert_str(_desk.problems()[0].text).is_equal("This quest has no stages yet.")
	_desk.add_stage("Ask your twin")
	_desk.set_value("Write", _desk.stage(), &"done_when", "talked.nobody")

	var problems: Array[SeQuestDesk.Problem] = _desk.problems()

	assert_int(problems.size()).is_equal(1)
	assert_str(String(problems[0].stage)).is_equal("ask_your_twin")
	assert_str(problems[0].text).starts_with("Stage Ask your twin, complete when:")


func test_the_commands_follow_what_is_chosen() -> void:
	var save: SeCommand = _services.commands.find(&"quest.save")
	assert_bool(_services.commands.find(&"quest.add_stage").is_enabled()).is_false()
	_desk.create_quest("Fetch the lantern oil")
	assert_bool(_services.commands.find(&"quest.add_stage").is_enabled()).is_true()
	assert_bool(save.is_enabled()).is_false()
	_desk.add_stage("Ask")
	assert_bool(save.is_enabled()).is_true()
	_services.commands.run(&"quest.save")
	assert_bool(save.is_enabled()).is_false()


func test_playing_a_stage_starts_the_game_at_a_moment_in_this_location() -> void:
	_desk.create_quest("Oil")
	_desk.add_stage("Ask")
	_desk.add_stage("Look")
	var launch: String = "%s.launch" % _folder
	_services.player.launch_path = launch
	_services.documents.save_all()

	assert_bool(_services.commands.run(&"quest.play_stage")).is_true()

	assert_array(_editor.played).contains_exactly(["res://scenes/workshop/workshop.tscn"])
	var request: LaunchRequest = LaunchRequest.take(launch, true,
			Time.get_unix_time_from_system())
	assert_str(String(request.moment)).is_equal("workshop")
	assert_str(String(request.quest)).is_equal("oil")
	assert_str(String(request.stage)).is_equal("look")


func test_with_no_moment_here_playing_asks_where_to_start() -> void:
	_editor.root_path = "res://scenes/nowhere.tscn"
	_desk.create_quest("Oil")
	_desk.add_stage("Ask")
	var said: Array[String] = []
	_services.status_message.connect(func(text: String, _bad: bool) -> void:
			said.append(text))

	assert_bool(_desk.play_stage(&"oil", &"ask")).is_false()
	assert_array(_editor.played).is_empty()
	assert_array(said).contains(["No moment starts in this location: choose where to start."])

	_desk.play_from(&"oil", &"workshop")
	assert_str(String(_desk.moment_for(&"oil", &"ask").id)).is_equal("workshop")
	var offered: Array[String] = []
	for item: SePickerItem in _desk.moment_choices():
		offered.append(item.id)
	assert_array(offered).contains(["workshop", "home_ashore"])
	# Frees the Quest panel it opened, before leftovers are counted.
	_services.shutdown()


func test_a_quest_changed_outside_can_be_kept_or_taken() -> void:
	_desk.create_quest("Oil")
	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Mine")
	var path: String = _desk.document().path
	var theirs: Quest = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Quest
	theirs.title = "Theirs"
	ResourceSaver.save(theirs, path)

	assert_str(_desk.save()).contains("changed on disk")
	assert_bool(_desk.document().conflicted).is_true()
	_desk.take_theirs()
	assert_str(_desk.quest().title).is_equal("Theirs")
	assert_bool(_desk.document().conflicted).is_false()

	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Mine again")
	theirs.title = "Theirs again"
	ResourceSaver.save(theirs, path)
	assert_str(_desk.save()).contains("changed on disk")
	_desk.keep_mine()
	assert_str(_desk.save()).contains("Saved")


func test_a_quest_deleted_outside_while_edited_stays_until_you_choose() -> void:
	_desk.create_quest("Oil")
	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Mine")
	var path: String = _desk.document().path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_services.catalog.clear()
	_desk.catalog().folder = _folder

	assert_str(_desk.quest().title).is_equal("Mine")
	_desk.save()
	_desk.keep_mine()

	assert_str(_desk.save()).contains("Saved")
	assert_bool(FileAccess.file_exists(path)).is_true()


func test_a_lantern_line_on_a_point_keeps_its_file() -> void:
	_desk.create_quest("Oil")
	_desk.set_value("Choose the lantern lines", _desk.quest(), &"remarks", &"lantern_home")

	var says: LanternSaysAction = _desk.point_action_for("says:wait") as LanternSaysAction

	assert_str(String(says.file)).is_equal("lantern_home")


func test_choosing_a_quest_with_edits_lets_it_be_saved_again() -> void:
	_desk.create_quest("Oil")
	_desk.set_value("Rename the quest", _desk.quest(), &"title", "Edited")
	_desk.create_quest("Salt")
	var checked: Array[bool] = []
	_services.commands.changed.connect(func() -> void:
			checked.append(_services.commands.find(&"quest.save").is_enabled()))

	_desk.choose(&"oil")

	assert_array(checked).contains([true])
