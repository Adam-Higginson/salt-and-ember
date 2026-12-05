extends GameTestSuite
## New moment: what is written, and the form in the real dock.

const WORKSHOP: String = "res://scenes/workshop/workshop.tscn"
const WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
const BEATS: String = "res://data/beats"

# Moments are made among copies of the real ones, never in the project.
var _folder: String = "user://se_beats%s_%d" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]
var _editor: SeFakeEditor
var _services: SeServices
var _view: SeDockView
var _maker: SeMomentMaker


func before_test() -> void:
	_clear_folder()
	DirAccess.make_dir_recursive_absolute(_folder)
	for file: String in DirAccess.get_files_at(BEATS):
		if file.ends_with(".tres"):
			DirAccess.copy_absolute(BEATS.path_join(file), _folder.path_join(file))
	_editor = SeFakeEditor.new()
	_services = SeServices.new(_editor)
	_services.areas = _areas()
	SeCatalogStory.of(_services.catalog).beats_folder = _folder
	_maker = SeMomentMaker.new(_services.catalog)
	_maker.remover = _remove


func after_test() -> void:
	_services.shutdown()
	_view = null
	_clear_folder()
	await get_tree().process_frame


func test_a_made_moment_holds_what_was_picked_and_has_no_problems() -> void:
	var draft: SeMomentMaker.Draft = _draft(WORKSHOP)
	draft.spawn = &"ByTheBench"
	draft.run = "workshop.again"
	draft.story_from = &"home_ashore"

	var made: SeMomentMaker.Made = _maker.make(draft)

	var preset: BeatPreset = load(made.path) as BeatPreset
	assert_str(preset.scene).is_equal(WORKSHOP)
	assert_str(String(preset.spawn)).is_equal("ByTheBench")
	assert_str(preset.run).is_equal("workshop.again")
	assert_str(preset.chapter).is_equal("Workshop")
	assert_str(preset.title).is_equal("Workshop: Again")
	assert_int(preset.order).is_equal(910)
	assert_dict(preset.flags).contains_keys([&"quest.home_errand.started"])
	assert_array(Array(preset.problems(StoryRegistry.load_default()))).is_empty()


func test_the_story_state_is_copied_not_shared() -> void:
	var draft: SeMomentMaker.Draft = _draft(WORKSHOP)
	draft.story_from = &"home_stew"

	var preset: BeatPreset = _maker.build(draft)
	preset.flags.erase(&"home_fish")

	var source: SeCatalogStory.Moment = SeCatalogStory.of(_services.catalog).moment(&"home_stew")
	assert_dict(source.flags).contains_keys([&"home_fish"])


func test_home_waters_is_entered_ashore_whatever_the_state_came_from() -> void:
	var waters: SeMomentMaker.Draft = _draft(WATERS)
	waters.story_from = &"home_opening"
	var workshop: SeMomentMaker.Draft = _draft(WORKSHOP)
	workshop.story_from = &"home_opening"

	assert_int(_maker.build(waters).home_entry).is_equal(BeatPreset.HomeEntry.ASHORE)
	assert_int(_maker.build(workshop).home_entry).is_equal(BeatPreset.HomeEntry.NONE)


func test_the_same_picks_again_make_another_file_with_another_name() -> void:
	var draft: SeMomentMaker.Draft = _draft(WORKSHOP)
	draft.spawn = &"ByTheBench"

	var first: SeMomentMaker.Made = _maker.make(draft)
	_services.catalog.clear()
	var second: SeMomentMaker.Made = _maker.make(draft)

	assert_str(second.path).is_not_equal(first.path)
	assert_str(second.title).is_equal(first.title + " 2")
	assert_str(FileAccess.get_file_as_string(first.path)).is_equal(first.text)


func test_undoing_takes_the_file_away_and_redoing_brings_it_back() -> void:
	var made: SeMomentMaker.Made = _maker.make(_draft(WORKSHOP))

	assert_bool(_maker.unwrite(made.path, made.text)).is_true()
	assert_bool(FileAccess.file_exists(made.path)).is_false()

	_maker.write(made.path, made.text)
	assert_str(FileAccess.get_file_as_string(made.path)).is_equal(made.text)


# The Inspector holds on to it, and Godot saves what it holds.
func test_an_undone_moment_the_inspector_still_holds_has_no_file_to_go_to() -> void:
	var made: SeMomentMaker.Made = _maker.make(_draft(WORKSHOP))
	var held: BeatPreset = load(made.path) as BeatPreset

	_maker.unwrite(made.path, made.text)

	assert_str(held.resource_path).is_empty()
	assert_bool(ResourceLoader.has_cached(made.path)).is_false()


func test_a_moment_renamed_in_the_inspector_and_not_saved_is_left_alone() -> void:
	var made: SeMomentMaker.Made = _maker.make(_draft(WORKSHOP))
	var held: BeatPreset = load(made.path) as BeatPreset
	held.title = "Workshop: my own name"

	assert_bool(_maker.unwrite(made.path, made.text)).is_false()

	assert_bool(FileAccess.file_exists(made.path)).is_true()
	assert_str(held.resource_path).is_equal(made.path)
	assert_str(held.title).is_equal("Workshop: my own name")


func test_make_moment_lights_up_once_a_location_is_picked() -> void:
	await _open_story()
	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()
	assert_bool(_form_button("Make moment").disabled).is_true()

	_pick(SeNewMomentForm.LOCATION, WORKSHOP)

	assert_bool(_form_button("Make moment").disabled).is_false()


func test_ctrl_z_goes_back_to_the_moment_chosen_before() -> void:
	await _open_story()
	_services.workspace.set_moment(&"workshop")
	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()
	_services.commands.run(SeStoryArea.MAKE_COMMAND)
	await _settle()
	var step: Array = _editor.undoables[0]
	var target: Object = step[1]
	var undo: StringName = step[3]
	var args: Array[String] = step[4]

	# What Godot's history does on Ctrl+Z.
	target.call(undo, args[0], args[1])
	await _settle()

	assert_str(String(_services.workspace.moment)).is_equal("workshop")
	assert_bool(_services.commands.find(SeStoryArea.UNDO_COMMAND).is_enabled()).is_false()


func test_a_moment_changed_since_it_was_made_is_left_alone() -> void:
	var made: SeMomentMaker.Made = _maker.make(_draft(WORKSHOP))
	var file: FileAccess = FileAccess.open(made.path, FileAccess.WRITE)
	file.store_string(made.text + "\n")
	file.close()

	assert_bool(_maker.unwrite(made.path, made.text)).is_false()

	assert_bool(FileAccess.file_exists(made.path)).is_true()


func test_made_again_after_undo_the_lists_show_the_new_picks() -> void:
	var draft: SeMomentMaker.Draft = _draft(WORKSHOP)
	var first: SeMomentMaker.Made = _maker.make(draft)
	_maker.unwrite(first.path, first.text)
	draft.story_from = &"home_stew"

	var second: SeMomentMaker.Made = _maker.make(draft)
	_services.catalog.clear()

	assert_str(second.path).is_equal(first.path)
	var listed: SeCatalogStory.Moment = SeCatalogStory.of(_services.catalog).moment(second.id)
	assert_dict(listed.flags).contains_keys([&"home_fish"])


func test_making_a_moment_in_the_dock_from_the_one_chosen() -> void:
	await _open_story()
	_services.workspace.set_moment(&"workshop")

	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()

	var form: Dictionary = _items("form")[0]
	var fields: Dictionary = form["fields"]
	assert_str(str(fields["Location"])).is_equal("Workshop")
	assert_str(str(fields["Start at"])).is_equal("Workshop start")
	assert_str(str(fields["Runs"])).is_equal("Workshop › From the start")
	assert_str(str(fields["Story so far"])).is_equal("Workshop: try things out")
	assert_array(_items("card")).is_empty()

	_pick(SeNewMomentForm.SPAWN, "ByTheBench")
	_pick(SeNewMomentForm.RUN, "")
	assert_str(str(_items("form")[0]["summary"])).is_equal(
			"Will be called “Workshop: By the bench”, under Workshop.")
	_services.commands.run(SeStoryArea.MAKE_COMMAND)
	await _settle()

	assert_array(_items("form")).is_empty()
	assert_str(str(_items("card")[0]["title"])).is_equal("Workshop: By the bench")
	assert_int(_editor.undoables.size()).is_equal(1)
	assert_array(_editor.resources_edited).contains_exactly(
			[_folder.path_join("workshop_by_the_bench.tres")])
	assert_str(str(_items("notice")[0]["text"])).contains("under Workshop")

	_services.commands.run(SeStoryArea.UNDO_COMMAND)
	await _settle()

	assert_bool(FileAccess.file_exists(
			_folder.path_join("workshop_by_the_bench.tres"))).is_false()
	assert_object(SeCatalogStory.of(_services.catalog).moment(&"workshop_by_the_bench")) \
			.is_null()
	assert_bool(_services.commands.find(SeStoryArea.UNDO_COMMAND).is_enabled()).is_false()
	assert_str(String(_services.workspace.moment)).is_equal("workshop")


func test_the_selected_mark_of_the_open_location_is_where_a_new_moment_starts() -> void:
	var root: Node3D = auto_free(Node3D.new())
	root.scene_file_path = WORKSHOP
	var mark: Marker3D = Marker3D.new()
	mark.name = "ByTheWindow"
	mark.add_to_group(WorkspaceThing.MARKS_GROUP)
	root.add_child(mark)
	_editor.root = root
	_editor.root_path = WORKSHOP
	await _open_story()
	_services.workspace.set_location(WORKSHOP)
	_services.workspace.set_selection(WorkspaceThing.from_node(mark, root))

	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()

	var fields: Dictionary = _items("form")[0]["fields"]
	assert_str(str(fields["Start at"])).is_equal("By the window")


func test_with_nothing_to_go_on_it_asks_for_a_location() -> void:
	await _open_story()

	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()

	assert_str(str(_items("form")[0]["summary"])).is_equal("Pick a location to play it in.")
	assert_bool(_services.commands.find(SeStoryArea.MAKE_COMMAND).is_enabled()).is_false()

	_services.commands.run(SeStoryArea.CANCEL_COMMAND)
	await _settle()

	assert_array(_items("form")).is_empty()


func test_a_quest_stage_is_picked_from_the_quests() -> void:
	await _open_story()
	_services.commands.run(SeStoryArea.NEW_COMMAND)
	await _settle()

	_pick(SeNewMomentForm.LOCATION, WATERS)
	_pick(SeNewMomentForm.STAGE, "home_errand/herbs")

	var form: SeNewMomentForm = _form()
	assert_str(String(form.draft.quest)).is_equal("home_errand")
	assert_str(String(form.draft.stage)).is_equal("herbs")
	var preset: BeatPreset = _maker.build(form.draft)
	assert_array(Array(preset.problems(StoryRegistry.load_default()))).is_empty()


func _draft(location: String) -> SeMomentMaker.Draft:
	var draft: SeMomentMaker.Draft = SeMomentMaker.Draft.new()
	draft.location = location
	return draft


func _open_story() -> void:
	_view = auto_free(SeDockView.new(_services))
	_view.size = Vector2(420, 900)
	add_child(_view)
	await _settle()
	var story: SeStoryArea = _view.area(&"story") as SeStoryArea
	(story.loaded() as SeStoryPanel).maker().remover = _remove
	_services.show_area(&"story")
	await _settle()


func _form() -> SeNewMomentForm:
	var area: SeArea = _view.area(&"story")
	for node: Node in area.find_children("*", "PanelContainer", true, false):
		if node is SeNewMomentForm:
			return node as SeNewMomentForm
	return null


func _form_button(label: String) -> Button:
	for node: Node in _form().find_children("*", "Button", true, false):
		if (node as Button).text == label:
			return node as Button
	return null


# As the user does it: opens the field's chooser and takes one.
func _pick(field: StringName, id: String) -> void:
	_form().open(field)
	assert_bool(_view.open_picker().choose(id)).is_true()


func _items(kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in _view.report()["items"]:
		if item["kind"] == kind:
			found.append(item)
	return found


func _areas() -> Array[SeAreaRegistry.Info]:
	var found: Array[SeAreaRegistry.Info] = []
	for info: SeAreaRegistry.Info in SeAreaRegistry.discover():
		if info.id == SeDockView.HOME or info.id == &"story":
			found.append(info)
	return found


func _settle() -> void:
	for frame: int in 3:
		await get_tree().process_frame


func _remove(path: String) -> void:
	DirAccess.remove_absolute(path)


func _clear_folder() -> void:
	if not DirAccess.dir_exists_absolute(_folder):
		return
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
